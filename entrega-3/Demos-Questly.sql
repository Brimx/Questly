-- Ejemplos de modificación. Ejecutar sobre una base de ensayo.

----------------------------------------------Funciones-------------------------------------------------------------


-- ----------------------------------------------------------------------------------
-- BLOQUE 1: SUBIR DE NIVEL AL USUARIO
-- Revisa los puntos de experiencia de cada usuario y sube su nivel automáticamente
-- si acumuló suficientes puntos (cada 500 puntos = 1 nivel).
-- ----------------------------------------------------------------------------------
DO $$
DECLARE
    v_usuario     usuario_persona%ROWTYPE;
    v_nivel_nuevo INT;
BEGIN

    FOR v_usuario IN SELECT * FROM usuario_persona ORDER BY id_usuario LOOP

        v_nivel_nuevo := GREATEST(1, v_usuario.puntos_experiencia / 500);

        IF v_nivel_nuevo > v_usuario.nivel THEN
            UPDATE usuario_persona
            SET nivel = v_nivel_nuevo
            WHERE id_usuario = v_usuario.id_usuario;

            RAISE NOTICE 'Usuario % subió al nivel % (puntos: %)',
                v_usuario.nombre, v_nivel_nuevo, v_usuario.puntos_experiencia;
        ELSE
            RAISE NOTICE 'Usuario % permanece en nivel % (puntos: %)',
                v_usuario.nombre, v_usuario.nivel, v_usuario.puntos_experiencia;
        END IF;

    END LOOP;
END;
$$;


-- ----------------------------------------------------------------------------------
-- BLOQUE 2: ASIGNAR RECOMPENSAS AUTOMÁTICAMENTE
-- Recorre todos los usuarios y revisa si sus puntos alcanzan para alguna recompensa.
-- La asigna al primer hábito activo (sin fecha_final) que encuentre del usuario.
-- Evita duplicados gracias a la PRIMARY KEY de habito_recompensa.
-- ----------------------------------------------------------------------------------
DO $$
DECLARE
    v_usuario_id INT;
    v_habito_id  INT;
    v_recompensa recompensa%ROWTYPE;
BEGIN

    FOR v_usuario_id IN
        SELECT id_usuario FROM usuario_persona
    LOOP

        SELECT id_habito INTO v_habito_id
        FROM habito_tarea
        WHERE usuario_id = v_usuario_id AND fecha_final IS NULL
        LIMIT 1;

        IF v_habito_id IS NOT NULL THEN

            FOR v_recompensa IN
                SELECT * FROM recompensas_alcanzables(v_usuario_id)
                ORDER BY puntos_necesarios DESC
            LOOP

                INSERT INTO habito_recompensa (habito_id, recompensa_id)
                VALUES (v_habito_id, v_recompensa.id_recompensa)
                ON CONFLICT DO NOTHING;

                IF FOUND THEN
                    RAISE NOTICE 'Recompensa "%" asignada al hábito % del usuario %',
                        v_recompensa.nombre, v_habito_id, v_usuario_id;
                END IF;

            END LOOP;
        END IF;

    END LOOP;
END;
$$;


-- ----------------------------------------------------------------------------------
-- BLOQUE 3: RESUMEN DE RENDIMIENTO POR USUARIO
-- Muestra un reporte en consola con: nombre del usuario, total de hábitos activos,
-- habilidades registradas, mejor racha alcanzada y estado de ánimo más frecuente.
-- ----------------------------------------------------------------------------------
DO $$
DECLARE
    v_usuario         usuario_persona%ROWTYPE;
    v_habitos         INT;
    v_habilidades     INT;
    v_racha_max       INT;
    v_animo_frecuente VARCHAR(30);
BEGIN
    RAISE NOTICE '======= REPORTE DE RENDIMIENTO =======';


    FOR v_usuario IN SELECT * FROM usuario_persona ORDER BY nivel DESC LOOP


        SELECT COUNT(*) INTO v_habitos
        FROM habito_tarea
        WHERE usuario_id = v_usuario.id_usuario AND fecha_final IS NULL;


        SELECT COUNT(*) INTO v_habilidades
        FROM habilidad
        WHERE usuario_id = v_usuario.id_usuario;


        SELECT COALESCE(MAX(racha_actual), 0) INTO v_racha_max
        FROM estadistica
        WHERE usuario_id = v_usuario.id_usuario;


        SELECT estado_actual INTO v_animo_frecuente
        FROM animo
        WHERE usuario_id = v_usuario.id_usuario
        GROUP BY estado_actual
        ORDER BY COUNT(*) DESC
        LIMIT 1;

        IF v_animo_frecuente IS NULL THEN
            v_animo_frecuente := 'sin registros';
        END IF;

        RAISE NOTICE '--- % (Nivel %) ---  Hábitos activos: % | Habilidades: % | Mejor racha: % días | Ánimo frecuente: %',
            v_usuario.nombre, v_usuario.nivel,
            v_habitos, v_habilidades,
            v_racha_max, v_animo_frecuente;

    END LOOP;

    RAISE NOTICE '======================================';
END;
$$;


-- ----------------------------------------------------------------------------------
-- BLOQUE 4: ALERTAS DE METAS PRÓXIMAS A VENCER
-- Revisa todas las metas y clasifica su urgencia:
--   - VENCIDA  → fecha_limite ya pasó
--   - URGENTE  → vence en 7 días o menos
--   - PRÓXIMA  → vence entre 8 y 30 días
-- Solo muestra metas con fecha_limite definida.
-- ----------------------------------------------------------------------------------
DO $$
DECLARE
    v_meta           meta%ROWTYPE;
    v_habito_nombre  VARCHAR(150);
    v_usuario_nombre VARCHAR(100);
    v_dias_restantes INT;
    v_estado         VARCHAR(20);
BEGIN
    RAISE NOTICE '======= ALERTAS DE METAS =======';

    FOR v_meta IN
        SELECT * FROM meta
        WHERE fecha_limite IS NOT NULL
        ORDER BY fecha_limite ASC
    LOOP

        v_dias_restantes := v_meta.fecha_limite - CURRENT_DATE;

        -- Clasificar urgencia
        IF v_dias_restantes < 0 THEN
            v_estado := 'VENCIDA';
        ELSIF v_dias_restantes <= 7 THEN
            v_estado := 'URGENTE';
        ELSIF v_dias_restantes <= 30 THEN
            v_estado := 'PRÓXIMA';
        ELSE
            CONTINUE; -- Más de 30 días: no generar alerta
        END IF;


        SELECT ht.nombre, up.nombre
        INTO v_habito_nombre, v_usuario_nombre
        FROM habito_tarea ht
        JOIN usuario_persona up ON ht.usuario_id = up.id_usuario
        WHERE ht.id_habito = v_meta.habito_id;

        RAISE NOTICE '[%] Meta: "%" | Hábito: % | Usuario: % | Días restantes: %',
            v_estado,
            v_meta.descripcion,
            v_habito_nombre,
            v_usuario_nombre,
            v_dias_restantes;

    END LOOP;

    RAISE NOTICE '=================================';
END;
$$;

------------------------------------TRANSACCIONES-------------------------------------

--TRANSFERIR PUNTOS ENTRE USUARIOS

DO $$
DECLARE
    v_puntos_origen INT;
BEGIN
    SELECT puntos_experiencia INTO v_puntos_origen
    FROM usuario_persona
    WHERE id_usuario = 1;

    IF v_puntos_origen < 300 THEN
        RAISE NOTICE 'OPERACIÓN CANCELADA: saldo insuficiente. El usuario tiene solo % puntos.', v_puntos_origen;
    ELSE
        UPDATE usuario_persona
        SET puntos_experiencia = puntos_experiencia - 300
        WHERE id_usuario = 1;

        UPDATE usuario_persona
        SET puntos_experiencia = puntos_experiencia + 300
        WHERE id_usuario = 2;

        RAISE NOTICE 'Transferencia de 300 puntos completada. Puntos origen antes: %.', v_puntos_origen;
    END IF;
END;
$$;



-- Auditoría: solo se registra el cambio real. El ensayo se revierte al terminar.
BEGIN;
DO $$
DECLARE
    puntos_iniciales integer;
    ultima_auditoria bigint;
    cambio auditoria_experiencia%ROWTYPE;
BEGIN
    SELECT puntos_experiencia INTO STRICT puntos_iniciales
    FROM usuario_persona
    WHERE id_usuario = 1;

    SELECT COALESCE(MAX(id_auditoria), 0) INTO ultima_auditoria
    FROM auditoria_experiencia
    WHERE usuario_id = 1;

    UPDATE usuario_persona SET puntos_experiencia = puntos_iniciales WHERE id_usuario = 1;

    IF EXISTS (
        SELECT 1 FROM auditoria_experiencia
        WHERE usuario_id = 1 AND id_auditoria > ultima_auditoria
    ) THEN
        RAISE EXCEPTION 'Guardar los mismos puntos no debe generar una entrada de auditoría';
    END IF;

    UPDATE usuario_persona SET puntos_experiencia = puntos_iniciales + 10 WHERE id_usuario = 1;

    SELECT * INTO STRICT cambio
    FROM auditoria_experiencia
    WHERE usuario_id = 1 AND id_auditoria > ultima_auditoria;

    IF cambio.puntos_anteriores <> puntos_iniciales OR cambio.puntos_nuevos <> puntos_iniciales + 10 THEN
        RAISE EXCEPTION 'La auditoría no registró el saldo anterior y el nuevo correctamente';
    END IF;

    RAISE NOTICE 'Auditoría verificada: usuario %, % → % puntos, fecha %.',
        cambio.usuario_id, cambio.puntos_anteriores, cambio.puntos_nuevos, cambio.fecha_cambio;
END;
$$;
ROLLBACK;


-- REGISTRAR NUEVO HÁBITO + META EN UNA SOLA OPERACIÓN

DO $$
DECLARE
    v_id_habito INT;
BEGIN
    INSERT INTO habito_tarea (nombre, nivel_importancia, tiempo_invertido, fecha_inicio, frecuencia, usuario_id)
    VALUES ('Revisar correos importantes', 'media', 15, CURRENT_DATE, 'diaria', 1)
    RETURNING id_habito INTO v_id_habito;

    INSERT INTO meta (descripcion, valor_objetivo, fecha_limite, habito_id)
    VALUES ('Revisar correos durante 60 días seguidos', 60, '2026-12-31', v_id_habito);

    RAISE NOTICE 'Hábito (id: %) y meta registrados correctamente en la misma transacción.', v_id_habito;

EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE '%', 'ERROR: ' || SQLERRM || '. Se deshizo toda la operación.';
END;
$$;


-- DEMOSTRACIÓN DE ROLLBACK
-- insertar un hábito con usuario_id inexistente (id=999).

DO $$
BEGIN
    -- usuario inexistente
    INSERT INTO habito_tarea (nombre, nivel_importancia, fecha_inicio, frecuencia, usuario_id)
    VALUES ('Hábito fantasma', 'alta', CURRENT_DATE, 'diaria', 999);

EXCEPTION
    WHEN foreign_key_violation THEN
        RAISE NOTICE 'ERROR capturado: usuario inexistente. La operación fue deshecha automáticamente.';
    WHEN OTHERS THEN
        RAISE NOTICE '%', 'ERROR inesperado: ' || SQLERRM || '. Operación deshecha.';
END;
$$;

------------------------------------NIVELES DE AISLAMIENTO--------------------------------------------------


-- Reporte de experiencia — acepta que datos cambien entre dos lecturas pero solo lee datos ya confirmados. Nivel mínimo: READ COMMITTED.
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
    SELECT nombre, puntos_experiencia
	FROM usuario_persona
	ORDER BY puntos_experiencia DESC;
COMMIT;


-- simultáneas modifiquen el mismo registro
BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
    SELECT * FROM habito_recompensa
	WHERE habito_id = 1 FOR UPDATE;
    INSERT INTO habito_recompensa (habito_id, recompensa_id) VALUES (1, 3) ON CONFLICT DO NOTHING;
COMMIT;

-- Prueba de atomicidad: la meta inválida debe revertir el alta del hábito.
DO $$
DECLARE
    nuevo_habito integer;
BEGIN
    BEGIN
        INSERT INTO habito_tarea (nombre, usuario_id)
        VALUES ('Ensayo Questly: meta inválida', 5)
        RETURNING id_habito INTO nuevo_habito;

        INSERT INTO meta (descripcion, valor_objetivo, habito_id)
        VALUES ('Objetivo inválido de prueba', 0, nuevo_habito);

        RAISE EXCEPTION 'La meta inválida debió ser rechazada';
    EXCEPTION
        WHEN check_violation THEN
            IF EXISTS (SELECT 1 FROM habito_tarea WHERE id_habito = nuevo_habito) THEN
                RAISE EXCEPTION 'El hábito de prueba quedó persistido';
            END IF;
            RAISE NOTICE 'Atomicidad verificada: la meta falló y el hábito se revirtió';
    END;
END;
$$;

-- Procedimiento: asignación de ejemplo, revertida para poder repetir la demo.
BEGIN;
DELETE FROM habito_recompensa WHERE habito_id = 4 AND recompensa_id = 2;
CALL asignar_recompensa_a_habito(4, 2);
SELECT * FROM habito_recompensa WHERE habito_id = 4 AND recompensa_id = 2;
ROLLBACK;

-- El segundo aumento y su auditoría se deshacen; el primero queda confirmado.
CREATE TEMP TABLE demo_savepoint_inicio AS
SELECT puntos_experiencia, (SELECT COALESCE(MAX(id_auditoria), 0) FROM auditoria_experiencia) AS ultima_auditoria
FROM usuario_persona WHERE id_usuario = 1;
BEGIN;
UPDATE usuario_persona SET puntos_experiencia = puntos_experiencia + 10 WHERE id_usuario = 1;
SAVEPOINT parcial;
UPDATE usuario_persona SET puntos_experiencia = puntos_experiencia + 10 WHERE id_usuario = 1;
ROLLBACK TO SAVEPOINT parcial;
COMMIT;
SELECT u.id_usuario, i.puntos_experiencia AS puntos_iniciales, u.puntos_experiencia AS puntos_finales,
       a.puntos_anteriores, a.puntos_nuevos, a.fecha_cambio
FROM usuario_persona AS u
CROSS JOIN demo_savepoint_inicio AS i
LEFT JOIN auditoria_experiencia AS a ON a.usuario_id = u.id_usuario AND a.id_auditoria > i.ultima_auditoria
WHERE u.id_usuario = 1;
DROP TABLE demo_savepoint_inicio;
