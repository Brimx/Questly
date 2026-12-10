-- Questly · Entrega 3: guion completo para PostgreSQL.
-- Ejecutar como propietario con capacidad de crear roles sobre una base vacía.
-- Incluye instalación, permisos, consultas y demos; las demos modifican datos.
-- Con psql: psql -X -v ON_ERROR_STOP=1 -d questly -f entrega-3/Questly_Entrega_final.sql
-- La prueba que falla a propósito se ejecuta aparte:
-- CALL actualizar_puntos_experiencia(101);

-- ===== Questly-PostgreSQL.sql =====
-- Questly · Entrega 3. Ejecutar sobre una base vacía.
BEGIN;

CREATE TABLE usuario_persona (
    id_usuario         SERIAL       PRIMARY KEY NOT NULL,
    correo             VARCHAR(150) UNIQUE NOT NULL,
    nombre             VARCHAR(100) NOT NULL,
    rol                VARCHAR(50)  NOT NULL DEFAULT 'aprendiz' CHECK (rol IN ('aprendiz', 'maestro', 'experto')),
    fecha_nacimiento   DATE,
    descripcion_tu     TEXT,
    puntos_experiencia INT          NOT NULL DEFAULT 0 CHECK (puntos_experiencia >= 0),
    nivel              INT          NOT NULL DEFAULT 1 CHECK (nivel >= 1)
);

CREATE TABLE habito_tarea (
    id_habito         SERIAL       PRIMARY KEY NOT NULL,
    nombre            VARCHAR(150) NOT NULL,
    nivel_importancia VARCHAR(20)  NOT NULL DEFAULT 'media' CHECK (nivel_importancia IN ('alta', 'media', 'baja')),
    tiempo_invertido  INT          CHECK (tiempo_invertido IS NULL OR tiempo_invertido > 0),
    fecha_inicio      DATE         NOT NULL DEFAULT CURRENT_DATE,
    fecha_final       DATE         CHECK (fecha_final IS NULL OR fecha_final >= fecha_inicio),
    frecuencia        VARCHAR(30)  NOT NULL DEFAULT 'diaria' CHECK (frecuencia IN ('diaria', 'semanal', 'mensual')),
    usuario_id        INT          NOT NULL REFERENCES usuario_persona (id_usuario) ON DELETE CASCADE
);

CREATE TABLE recompensa (
    id_recompensa     SERIAL        PRIMARY KEY NOT NULL,
    nombre            VARCHAR(100)  UNIQUE NOT NULL,
    descripcion       TEXT,
    puntos_necesarios INT           NOT NULL CHECK (puntos_necesarios > 0)
);

--Necesaria para normalizar ya que antes se hacia una lista con el id_recompensa por la relacion de muchos a muchos.
CREATE TABLE HABITO_RECOMPENSA (
	Habito_id 		INT		 NOT NULL	 REFERENCES habito_tarea( id_habito)	 ON DELETE CASCADE,
	Recompensa_id 	INT 	 NOT NULL 	 REFERENCES recompensa(id_recompensa) 	 ON DELETE CASCADE,
	PRIMARY KEY (Habito_id, Recompensa_id)
);


CREATE TABLE meta (
    id_meta        SERIAL        PRIMARY KEY NOT NULL,
    descripcion    VARCHAR(255)  NOT NULL,
    valor_objetivo INT           NOT NULL CHECK (valor_objetivo > 0),
    fecha_limite   DATE,
    habito_id      INT           NOT NULL REFERENCES habito_tarea (id_habito) ON DELETE CASCADE
);


CREATE TABLE recordatorio (
    id_recordatorio SERIAL       PRIMARY KEY NOT NULL,
    fecha_hora      TIMESTAMP    NOT NULL,
    mensaje         VARCHAR(255) NOT NULL,
    repeticion      VARCHAR(30)  DEFAULT 'única' CHECK (repeticion IN ('única', 'diaria', 'semanal', 'mensual')),
    habito_id       INT          NOT NULL REFERENCES habito_tarea (id_habito) ON DELETE CASCADE
);


CREATE TABLE habilidad (
    id_habilidad     SERIAL       PRIMARY KEY NOT NULL,
    nombre_habilidad VARCHAR(100) NOT NULL,
    descripcion      TEXT,
    nivel_habilidad  INT          NOT NULL DEFAULT 1 CHECK (nivel_habilidad BETWEEN 1 AND 10),
    usuario_id       INT          NOT NULL REFERENCES usuario_persona (id_usuario) ON DELETE CASCADE,
    UNIQUE (nombre_habilidad, usuario_id)
);


CREATE TABLE animo (
    id_animo       SERIAL      PRIMARY KEY NOT NULL,
    estado_actual  VARCHAR(30) NOT NULL CHECK (estado_actual IN ('excelente', 'bien', 'normal', 'triste', 'estresado')),
    comentario     TEXT,
    fecha_registro DATE        NOT NULL DEFAULT CURRENT_DATE,
    usuario_id     INT         NOT NULL REFERENCES usuario_persona (id_usuario) ON DELETE CASCADE
);


CREATE TABLE estadistica (
    id_estadistica      SERIAL  PRIMARY KEY NOT NULL,
    total_completado    INT     NOT NULL DEFAULT 0 CHECK (total_completado >= 0),
    porcentaje_cumplido INT     NOT NULL DEFAULT 0 CHECK (porcentaje_cumplido BETWEEN 0 AND 100),
    racha_actual        INT     NOT NULL DEFAULT 0 CHECK (racha_actual >= 0),
    fecha_inicio_periodo DATE   NOT NULL,
    fecha_fin_periodo    DATE   NOT NULL CHECK (fecha_fin_periodo >= fecha_inicio_periodo),
    usuario_id           INT    NOT NULL REFERENCES usuario_persona (id_usuario) ON DELETE CASCADE
);

CREATE TABLE public.auditoria_experiencia (
    id_auditoria       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    usuario_id         INT NOT NULL REFERENCES public.usuario_persona (id_usuario)
                           ON UPDATE CASCADE ON DELETE CASCADE,
    puntos_anteriores  INT NOT NULL,
    puntos_nuevos      INT NOT NULL,
    fecha_cambio       TIMESTAMPTZ NOT NULL DEFAULT statement_timestamp()
);

--------------------------------TRGIGERS --------------------------------------------

-- Valida múltiples reglas de negocio para hábitos
CREATE OR REPLACE FUNCTION validacion_completa_habito()
RETURNS TRIGGER AS $$
DECLARE
    v_fecha_nacimiento DATE;
    v_habitos_activos INT;
    v_meta_incumple BOOLEAN;
BEGIN
    --01 Fechas (mejora del CHECK existente)
    IF NEW.fecha_final IS NOT NULL AND NEW.fecha_final < NEW.fecha_inicio THEN
        RAISE EXCEPTION '[!] La fecha final (%) no puede ser anterior a la fecha inicio (%)',
                        NEW.fecha_final, NEW.fecha_inicio;
    END IF;

    -- 02: Fecha inicio vs fecha nacimiento del usuario
    SELECT fecha_nacimiento INTO v_fecha_nacimiento
    FROM usuario_persona
    WHERE id_usuario = NEW.usuario_id;

    IF v_fecha_nacimiento IS NOT NULL AND NEW.fecha_inicio < v_fecha_nacimiento THEN
        RAISE EXCEPTION '[!] El hábito "%" no puede iniciar antes del nacimiento del usuario (%). Fecha inicio: %',
                        NEW.nombre, v_fecha_nacimiento, NEW.fecha_inicio;
    END IF;

    -- 03: Límite de hábitos activos
    IF NEW.fecha_final IS NULL THEN  -- Solo para hábitos activos
        SELECT COUNT(*) INTO v_habitos_activos
        FROM habito_tarea
        WHERE usuario_id = NEW.usuario_id
          AND fecha_final IS NULL
          AND id_habito != COALESCE(NEW.id_habito, -1);  -- Excluir el actual en UPDATE

        IF v_habitos_activos >= 7 THEN
            RAISE EXCEPTION '[!] El usuario ya tiene % hábitos activos. Máximo permitido: 7',
                            v_habitos_activos;
        END IF;
    END IF;

    -- 04: No duplicar hábitos activos con mismo nombre
    IF EXISTS (
        SELECT 1 FROM habito_tarea
        WHERE usuario_id = NEW.usuario_id
          AND nombre ILIKE NEW.nombre  -- ILIKE = case insensitive
          AND fecha_final IS NULL       -- Hábito activo
          AND id_habito != COALESCE(NEW.id_habito, -1)
    ) THEN
        RAISE EXCEPTION '[!] El usuario ya tiene un hábito activo llamado "%"', NEW.nombre;
    END IF;

    IF NEW.fecha_final IS NOT NULL THEN
        SELECT EXISTS (
            SELECT 1 FROM meta
            WHERE habito_id = NEW.id_habito
              AND fecha_limite > NEW.fecha_final
        ) INTO v_meta_incumple;

        IF v_meta_incumple THEN
            RAISE NOTICE '<!> Advertencia: El hábito "%" tiene metas con fecha límite posterior a su fecha final',
                         NEW.nombre;
        END IF;
    END IF;

    RAISE NOTICE '[v] Hábito "%" validado correctamente para usuario ID: %',
                 NEW.nombre, NEW.usuario_id;

    RETURN NEW;

EXCEPTION
    WHEN OTHERS THEN
        RAISE EXCEPTION 'Error inesperado al validar hábito: %', SQLERRM;
END;
$$ LANGUAGE plpgsql;



CREATE TRIGGER trg_validacion_completa_habito
    BEFORE INSERT OR UPDATE ON habito_tarea
    FOR EACH ROW
    EXECUTE FUNCTION validacion_completa_habito();

-- El rol de aplicación puede actualizar puntos, pero no escribir en la bitácora.
CREATE FUNCTION public.auditar_experiencia()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    INSERT INTO public.auditoria_experiencia (usuario_id, puntos_anteriores, puntos_nuevos)
    VALUES (NEW.id_usuario, OLD.puntos_experiencia, NEW.puntos_experiencia);
    RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.auditar_experiencia() FROM PUBLIC;

CREATE TRIGGER trg_auditar_experiencia
    AFTER UPDATE ON public.usuario_persona
    FOR EACH ROW
    WHEN (OLD.puntos_experiencia IS DISTINCT FROM NEW.puntos_experiencia)
    EXECUTE FUNCTION public.auditar_experiencia();

-- Retorna el total de puntos de experiencia acumulados
CREATE OR REPLACE FUNCTION total_puntos_usuario(p_usuario_id INTEGER)
RETURNS INTEGER AS $$
DECLARE
    v_total INTEGER;
BEGIN
    SELECT puntos_experiencia INTO v_total
    FROM usuario_persona
    WHERE id_usuario = p_usuario_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Usuario con id % no existe.', p_usuario_id;
    END IF;

    RETURN v_total;
END;
$$ LANGUAGE plpgsql;
 -- SELECT total_puntos_usuario(4);



-- Devuelve las recompensas cuyo umbral cubre la experiencia del usuario.
CREATE FUNCTION recompensas_alcanzables(p_usuario_id integer)
RETURNS SETOF recompensa
LANGUAGE plpgsql STABLE
AS $$
DECLARE
    puntos integer := total_puntos_usuario(p_usuario_id);
BEGIN
    RETURN QUERY
    SELECT r.*
    FROM recompensa AS r
    WHERE r.puntos_necesarios <= puntos;
END;
$$;

-- Aumenta o disminuye los puntos de experiencia de todos los usuarios en un porcentaje dado.
CREATE OR REPLACE PROCEDURE actualizar_puntos_experiencia(porcentaje NUMERIC)
LANGUAGE plpgsql AS $$
BEGIN
    IF porcentaje NOT BETWEEN -50 AND 100 THEN
        RAISE EXCEPTION 'El porcentaje debe estar entre -50 y 100. Valor recibido: %', porcentaje;
    END IF;

    UPDATE usuario_persona
    SET puntos_experiencia = GREATEST(0, ROUND(puntos_experiencia * (1 + porcentaje / 100)));
	RAISE NOTICE 'Puntos actualizados en un % para todos los usuarios.', porcentaje;
END;
$$;

-- Asocia una recompensa existente a un hábito existente.
CREATE OR REPLACE PROCEDURE asignar_recompensa_a_habito(p_habito_id INT, p_recompensa_id INT)
LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM habito_tarea WHERE id_habito = p_habito_id) THEN
        RAISE EXCEPTION 'No existe el hábito con id %', p_habito_id;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM recompensa WHERE id_recompensa = p_recompensa_id) THEN
        RAISE EXCEPTION 'No existe la recompensa con id %', p_recompensa_id;
    END IF;
    INSERT INTO habito_recompensa (habito_id, recompensa_id)
    VALUES (p_habito_id, p_recompensa_id);
END;
$$;

CREATE INDEX idx_habito_usuario_id 		    ON habito_tarea(usuario_id);
CREATE INDEX idx_meta_habito_id		 		ON meta(habito_id);
CREATE INDEX idx_recordatorio_habito_id 	ON recordatorio(habito_id);
CREATE INDEX idx_habilidad_usuario_id 		ON habilidad(usuario_id);
CREATE INDEX idx_animo_usuario_id 			ON animo(usuario_id);
CREATE INDEX idx_estadistica_usuario_id 	ON estadistica(usuario_id);

CREATE INDEX idx_auditoria_experiencia_usuario ON public.auditoria_experiencia(usuario_id);

-- Mostrar estadísticas de forma DESCENDENTE.
CREATE INDEX idx_estadistica_rendimiento
ON estadistica (porcentaje_cumplido DESC, racha_actual DESC);


-- Hábitos de importancia 'alta'.
CREATE INDEX idx_habito_prioridad_alta
ON habito_tarea (nombre)
WHERE nivel_importancia = 'alta';

INSERT INTO usuario_persona (correo, nombre, rol, fecha_nacimiento, descripcion_tu, puntos_experiencia, nivel) VALUES
('perfil1@example.com', 'Ada Lumen', 'aprendiz', '2000-01-01', 'Perfil ficticio de Questly', 1250, 3),
('perfil2@example.com', 'Bruno Nadir', 'aprendiz', '2000-01-02', 'Perfil ficticio de Questly', 450, 1),
('perfil3@example.com', 'Celia Ámbar', 'maestro', '2000-01-03', 'Perfil ficticio de Questly', 8900, 12),
('perfil4@example.com', 'Diego Prisma', 'aprendiz', '2000-01-04', 'Perfil ficticio de Questly', 320, 1),
('perfil5@example.com', 'Elena Boreal', 'experto', '2000-01-05', 'Perfil ficticio de Questly', 4500, 7);

INSERT INTO recompensa (nombre, descripcion, puntos_necesarios) VALUES
('Insignia Bronce', 'Completar 10 habitos', 500),
('Insignia Plata', 'Completar 50 habitos', 2000),
('Insignia Oro', 'Completar 100 habitos', 5000),
('Medalla Constancia', '30 dias de racha', 1500),
('Titulo Maestro', 'Alcanzar nivel 10', 8000);

INSERT INTO habito_tarea (nombre, nivel_importancia, tiempo_invertido, fecha_inicio, fecha_final, frecuencia, usuario_id) VALUES
('Meditar 10 minutos', 'alta', 10, '2026-01-01', NULL, 'diaria', 1),
('Leer 20 paginas', 'alta', 30, '2026-01-01', NULL, 'diaria', 1),
('Hacer ejercicio', 'alta', 45, '2026-01-15', NULL, 'diaria', 2),
('Estudiar teoria del color', 'alta', 60, '2026-02-01', '2026-05-30', 'diaria', 1),
('Tomar 2L de agua', 'media', NULL, '2026-03-01', NULL, 'diaria', 3),
('Escribir en diario', 'baja', 15, '2026-01-10', NULL, 'diaria', 4),
('Practicar ingles', 'media', 20, '2026-02-15', NULL, 'diaria', 2),
('Ordenar escritorio', 'baja', 10, '2026-03-20', NULL, 'semanal', 5),
('Planificar semana', 'alta', 30, '2026-01-05', NULL, 'semanal', 3),
('Aprender receta nueva', 'baja', 40, '2026-04-01', NULL, 'mensual', 4);

--nueva tabla para cumplir 1FN
INSERT INTO habito_recompensa (habito_id, recompensa_id) VALUES
(1, 1), (1, 4),
(2, 1), (2, 2),
(3, 1), (3, 4),
(9, 5),
(10, 3);


INSERT INTO meta (descripcion, valor_objetivo, fecha_limite, habito_id) VALUES
('Completar 30 dias de meditación', 30, '2026-02-01', 1),
('Leer 10 libros completos', 10, '2026-12-31', 2),
('Bajar 5 kg de peso', 5, '2026-06-30', 3),
('Aprobar examen de SQL', 1, '2026-05-30', 4),
('Alcanzar 90 días de hidratación', 90, '2026-12-31', 5),
('Escribir 50 entradas de diario', 50, '2026-12-31', 6),
('Aprobar examen de humanidades', 1, '2026-08-30', 7),
('Completar 25 paginas de Homestuck', 12, '2026-12-31', 9);

INSERT INTO recordatorio (fecha_hora, mensaje, repeticion, habito_id) VALUES
('2026-05-01 07:00:00', '¡Tiempo de meditar! Busca un lugar tranquilo', 'diaria', 1),
('2026-05-01 20:00:00', 'No olvides leer 20 paginas antes de dormir', 'diaria', 2),
('2026-05-01 06:30:00', 'A ejercitarse!!! Ponte las zapatillas', 'diaria', 3),
('2026-05-01 18:00:00', 'Hora de estudiar SQL', 'diaria', 4),
('2026-05-02 10:00:00', 'Toma tu primer litro de agua', 'diaria', 5),
('2026-05-03 21:00:00', 'Escribe en tu diario antes de dormir', 'diaria', 6);

INSERT INTO habilidad (nombre_habilidad, descripcion, nivel_habilidad, usuario_id) VALUES
('Disciplina', 'Capacidad de mantener constancia', 5, 1),
('Gestion del tiempo', 'Organizar actividades eficientemente', 3, 1),
('Concentracion', 'Mantener enfoque en tareas', 4, 1),
('Resistencia física', 'Aguante para ejercicio', 2, 2),
('Fluidez lectora', 'Velocidad y comprension lectora', 6, 3),
('Paciencia', 'Tolerancia a la frustracion', 4, 3),
('Creatividad', 'Capacidad de generar ideas', 7, 5),
('Organizacion', 'Orden en tareas y espacio', 5, 4),
('Memoria', 'Retención de informacion', 4, 2),
('Adaptabilidad', 'Capacidad de ajustarse a cambios', 6, 5),
('Comunicacion', 'Expresar ideas claramente', 7, 3),
('Autocontrol', 'Manejo de impulsos', 5, 1);

INSERT INTO animo (estado_actual, comentario, fecha_registro, usuario_id) VALUES
('excelente', 'Dia productivo, cumplí todas mis metas', '2026-04-25', 1),
('bien', 'Avancé en lectura pero me faltó ejercicio', '2026-04-25', 2),
('normal', 'Dia regular sin sobresaltos', '2026-04-25', 3),
('triste', 'No llegué a hacer nada', '2026-04-25', 4),
('excelente', 'Me sentí muy enfocado', '2026-04-25', 5),
('bien', 'Medité 10 minutos y m', '2026-04-26', 1),
('estresado', 'Mucho trabajo, poco tiempo', '2026-04-26', 2),
('excelente', 'Terminé un libro importante', '2026-04-26', 3),
('normal', 'Cumplí con lo mínimo', '2026-04-26', 4),
('bien', 'Buena sesión de ejercicio', '2026-04-26', 5),
('excelente', 'Racha de 7 días cumplida', '2026-04-27', 1),
('triste', 'Me lesioné y no pude entrenar', '2026-04-27', 2),
('bien', 'Avance constante en el proyecto de P3', '2026-04-27', 1),
('normal', 'Dia libre', '2026-04-27', 3),
('excelente', 'Logré la meta semanal', '2026-04-27', 4);


INSERT INTO estadistica (total_completado, porcentaje_cumplido, racha_actual, fecha_inicio_periodo, fecha_fin_periodo, usuario_id) VALUES
(24, 80, 7, '2026-04-18', '2026-04-24', 1),
(18, 60, 3, '2026-04-18', '2026-04-24', 2),
(28, 93, 12, '2026-04-18', '2026-04-24', 3),
(15, 50, 2, '2026-04-18', '2026-04-24', 4),
(26, 86, 8, '2026-04-18', '2026-04-24', 5),
(28, 93, 10, '2026-04-11', '2026-04-17', 1),
(20, 66, 4, '2026-04-11', '2026-04-17', 2),
(30, 100, 14, '2026-04-11', '2026-04-17', 3);

COMMIT;


-- ===== Permisos-Questly.sql =====
-- Ejecutar como propietario de la base con permiso para crear roles.
BEGIN;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'questly_api') THEN
        CREATE ROLE questly_api NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'questly_analista') THEN
        CREATE ROLE questly_analista NOLOGIN;
    END IF;
END;
$$;

CREATE VIEW resumen_estadisticas AS
SELECT fecha_inicio_periodo, fecha_fin_periodo,
       COUNT(*) AS total_resumenes,
       ROUND(AVG(porcentaje_cumplido), 2) AS promedio_cumplimiento
FROM estadistica
GROUP BY fecha_inicio_periodo, fecha_fin_periodo;

GRANT USAGE ON SCHEMA public TO questly_api, questly_analista;
GRANT SELECT ON resumen_estadisticas TO questly_analista;

REVOKE ALL ON TABLE public.auditoria_experiencia FROM PUBLIC, questly_api, questly_analista;

GRANT SELECT, INSERT, UPDATE, DELETE ON
    usuario_persona, habito_tarea, recompensa, habito_recompensa,
    meta, recordatorio, habilidad, animo
TO questly_api;
GRANT SELECT, INSERT, UPDATE ON estadistica TO questly_api;
GRANT USAGE ON
    usuario_persona_id_usuario_seq, habito_tarea_id_habito_seq,
    recompensa_id_recompensa_seq, meta_id_meta_seq, recordatorio_id_recordatorio_seq,
    habilidad_id_habilidad_seq, animo_id_animo_seq, estadistica_id_estadistica_seq
TO questly_api;

REVOKE EXECUTE ON FUNCTION total_puntos_usuario(integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION total_puntos_usuario(integer) TO questly_api;
REVOKE EXECUTE ON FUNCTION recompensas_alcanzables(integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION recompensas_alcanzables(integer) TO questly_api;
REVOKE EXECUTE ON PROCEDURE actualizar_puntos_experiencia(numeric) FROM PUBLIC;

COMMIT;


-- ===== Consultas-Questly.sql =====
-----------------------------CONSULTAS--------------------------------------------------------


--usuarios con nivel mayor que 3
SELECT nombre, correo, nivel, puntos_experiencia
FROM usuario_persona
WHERE nivel >= 3;

--habitos de importancia alta
SELECT nombre, nivel_importancia, tiempo_invertido, frecuencia
FROM habito_tarea
WHERE nivel_importancia = 'alta';

--habitos que no tengan frecuencia diaria
SELECT nombre, frecuencia
FROM habito_tarea
WHERE frecuencia != 'diaria';

--usuarios con un rango de nivel entre 5 y 10
SELECT nombre, nivel
FROM usuario_persona
WHERE nivel BETWEEN 5 AND 10;

--habito donde solo tengan el id del usuario 1, 2 y 3
SELECT nombre, usuario_id, nivel_importancia
FROM habito_tarea
WHERE usuario_id IN (1, 2, 3);

--Habilidad que contenga la palabra "Capacidad" en su descripcion
SELECT nombre_habilidad, descripcion	--ojo con las mayusculas y minusculas
FROM habilidad							--no saldrá lo mismo al escribir capacidad
WHERE descripcion LIKE '%Capacidad%';

--Nombre de la habilidad que empiece con C
SELECT nombre_habilidad					--ojo con las mayusculas y minusculas
FROM habilidad
WHERE nombre_habilidad LIKE 'C%';

--usuarios que tienen una descripcion null y no null
SELECT nombre, correo
FROM usuario_persona
WHERE descripcion_tu IS NULL;

SELECT nombre, descripcion_tu
FROM usuario_persona
WHERE descripcion_tu IS NOT NULL;

--Ordenar el nivel de las habilidades en forma decendente
SELECT nombre_habilidad, nivel_habilidad, usuario_id
FROM habilidad
ORDER BY nivel_habilidad DESC;

--Mostrar los tres habitos con mayor tiempo invertido
SELECT nombre, tiempo_invertido
FROM habito_tarea
WHERE tiempo_invertido IS NOT NULL
ORDER BY tiempo_invertido DESC
LIMIT 3;

--Estados de animos distintos
SELECT DISTINCT estado_actual
FROM animo;

--habito donde tenga una fecha final antes de
SELECT nombre, fecha_inicio, fecha_final
FROM habito_tarea
WHERE fecha_final < '2026-06-01';

--usuarios que se llamen Lopez o Martines (OJO MAYUSCULAS!!!!!!!!)
SELECT nombre, correo
FROM usuario_persona
WHERE nombre LIKE '%lopez' OR nombre LIKE '%Martines';

--mostrar en las estadisticas el porcetaje cumplido de un 80% en adelante, organizado de forma descendente -- actualizala
SELECT usuario_id, porcentaje_cumplido, racha_actual, fecha_inicio_periodo, fecha_fin_periodo
FROM estadistica
WHERE porcentaje_cumplido >= 80
ORDER BY porcentaje_cumplido DESC;

--Habitos con un nivel de importancia que no sea ni alta ni media
SELECT nombre, nivel_importancia
FROM habito_tarea
WHERE nivel_importancia NOT IN ('alta', 'media');

--Recordatorios con repeticion diaria, pero organizados de forma ascendente en su fecha y hora de creacion
SELECT mensaje, fecha_hora, repeticion
FROM recordatorio
WHERE repeticion = 'diaria'
ORDER BY fecha_hora ASC;

--habilidades con el id del usuario 1, nivel de habilidad mayor que 3
--y que ese nivel se muestre de forma decendente
SELECT nombre_habilidad, nivel_habilidad
FROM habilidad
WHERE usuario_id = 1 AND nivel_habilidad > 3
ORDER BY nivel_habilidad DESC;

-------------------------------JOINS-------------------------------------------------------------------------------------------------------
--Mostrar los nombres de las tablas habito_tarea, usuario_persona y el nivel de importancia
SELECT habito_tarea.nombre AS habito, -- Los cuales se renombran para diferenciarlos
       usuario_persona.nombre AS usuario,
       habito_tarea.nivel_importancia
FROM habito_tarea
INNER JOIN usuario_persona ON habito_tarea.usuario_id = usuario_persona.id_usuario;

--Mostrar las metas registradas junto con el hábito al que pertenecen
SELECT meta.descripcion AS meta,
       habito_tarea.nombre AS habito,
       meta.valor_objetivo,
       meta.fecha_limite
FROM meta
INNER JOIN habito_tarea ON meta.habito_id = habito_tarea.id_habito;

-- Mostrar los recordatorios asociados a cada hábito
SELECT recordatorio.mensaje,
       recordatorio.fecha_hora,
       habito_tarea.nombre AS habito,
       habito_tarea.usuario_id
FROM recordatorio
INNER JOIN habito_tarea ON recordatorio.habito_id = habito_tarea.id_habito;
-- Mostrar las habilidades de cada usuario y ordenarlas
SELECT habilidad.nombre_habilidad,
       habilidad.nivel_habilidad,
       usuario_persona.nombre AS usuario
FROM habilidad
INNER JOIN usuario_persona ON habilidad.usuario_id = usuario_persona.id_usuario
ORDER BY usuario_persona.nombre, habilidad.nivel_habilidad DESC;

-- Mostrar estadísticas de cada usuario
SELECT usuario_persona.nombre AS usuario,
       estadistica.total_completado,
       estadistica.porcentaje_cumplido,
       estadistica.racha_actual
FROM usuario_persona
LEFT JOIN estadistica ON usuario_persona.id_usuario = estadistica.usuario_id; -- Mostrar todos los usuarios aunque no tengan estadísticas registradas

-- Mostrar hábitos y sus metas asociadas
SELECT habito_tarea.nombre AS habito,
       meta.descripcion AS meta
FROM habito_tarea
LEFT JOIN meta ON habito_tarea.id_habito = meta.habito_id;-- Mostrar todos los hábitos aunque no tengan metas

-- Mostrar hábitos con prioridad alta y el usuario propietario
SELECT habito_tarea.nombre,
       usuario_persona.nombre,
       habito_tarea.nivel_importancia
FROM habito_tarea
INNER JOIN usuario_persona ON habito_tarea.usuario_id = usuario_persona.id_usuario
WHERE habito_tarea.nivel_importancia = 'alta'
ORDER BY usuario_persona.nombre;

-- Mostrar usuarios que no tienen habilidades registradas
SELECT usuario_persona.nombre, usuario_persona.correo
FROM usuario_persona
LEFT JOIN habilidad ON usuario_persona.id_usuario = habilidad.usuario_id
WHERE habilidad.nombre_habilidad IS NULL;

---------------------------------NUEVOS JOIINS----------------------------------------------

-- RIGHT JOIN: Todas las recompensas, estén o no asociadas a un hábito
SELECT r.nombre AS recompensa, r.puntos_necesarios,  ht.nombre AS habito_asociado
FROM recompensa r
LEFT JOIN habito_recompensa hr ON r.id_recompensa = hr.recompensa_id
LEFT JOIN habito_tarea ht ON hr.habito_id = ht.id_habito;

-- RIGHT JOIN: Todas las metas, tengan o no hábito (aunque por FK siempre tendrán)
SELECT m.descripcion AS meta, m.valor_objetivo, ht.nombre AS habito
FROM habito_tarea ht
RIGHT JOIN meta m ON ht.id_habito = m.habito_id;

-- FULL OUTER JOIN: Usuarios y sus estados de ánimo (todos los usuarios y todos los ánimos)
SELECT u.nombre AS usuario, a.estado_actual, a.comentario, a.fecha_registro
FROM usuario_persona u
FULL OUTER JOIN animo a ON u.id_usuario = a.usuario_id
ORDER BY u.nombre, a.fecha_registro;

-- FULL OUTER JOIN: hbitos y recompensas (aunque algunas recompensas no tengan hábito)
SELECT ht.nombre AS habito,ht.nivel_importancia,r.nombre AS recompensa,r.puntos_necesarios
FROM habito_tarea ht
FULL OUTER JOIN habito_recompensa hr
    ON ht.id_habito = hr.habito_id
FULL OUTER JOIN recompensa r
    ON hr.recompensa_id = r.id_recompensa;


-- CROSS JOIN: Combinar todos los usuarios con todos los posibles estados de ánimo
-- (útil para crear plantillas de registro diario)
SELECT u.nombre AS usuario, a.estado_actual AS posible_estado
FROM usuario_persona u
CROSS JOIN (SELECT DISTINCT estado_actual FROM animo) a
ORDER BY u.nombre, a.estado_actual;

-- CROSS JOIN: Todos los hábitos con todas las frecuencias posibles (para planificar rutinas)
SELECT DISTINCT ht.nombre AS habito, tf.frecuencia_tipo
FROM habito_tarea ht
CROSS JOIN (VALUES ('diaria'), ('semanal'), ('mensual')) AS tf(frecuencia_tipo)
ORDER BY ht.nombre, tf.frecuencia_tipo;


------------------------------------------------Subconsultas-----------------------------------------------



--Mostrar el nombre y los puntos de experiencia de los usuarios que tienen mas puntos de experiencia que el promedio
SELECT nombre, puntos_experiencia
FROM usuario_persona
WHERE puntos_experiencia > (
    SELECT AVG(puntos_experiencia)
    FROM usuario_persona
);

--Usuarios que tienen el nivel mas alto
SELECT nombre, nivel
FROM usuario_persona
WHERE id_usuario IN (
    SELECT DISTINCT usuario_id
    FROM habito_tarea
);


--Usuarios que tienen al menos un habito registrado
SELECT nombre
FROM usuario_persona
WHERE id_usuario IN (
    SELECT DISTINCT usuario_id
    FROM habito_tarea
);

--Usuarios que no tienen habilidades registradas
SELECT nombre
FROM usuario_persona
WHERE id_usuario NOT IN (
    SELECT DISTINCT usuario_id
    FROM habilidad
);

--Usuario con el nivel maximo
SELECT nombre, nivel
FROM usuario_persona
WHERE nivel = (
    SELECT MAX(nivel)
    FROM usuario_persona
);

--Usuario con mas de un habito
SELECT nombre
FROM usuario_persona AS u
WHERE (
    SELECT COUNT(*)
    FROM habito_tarea AS h
    WHERE h.usuario_id = u.id_usuario
) > 1;

--Numero de habilidades que posee cada usuario
SELECT nombre,
(
    SELECT COUNT(*)
    FROM habilidad h
    WHERE h.usuario_id = u.id_usuario
) AS "Numero Habilidades"
FROM usuario_persona u;

-- ¿Qué recompensas están asociadas a cada hábito?
SELECT h.nombre AS habito, r.nombre AS recompensa
FROM habito_tarea AS h
JOIN habito_recompensa AS hr ON hr.habito_id = h.id_habito
JOIN recompensa AS r ON r.id_recompensa = hr.recompensa_id
ORDER BY h.id_habito, r.id_recompensa;

-- ¿Qué responsables tienen tres o más hábitos?
SELECT u.id_usuario, u.nombre, COUNT(*) AS total_habitos
FROM usuario_persona AS u
JOIN habito_tarea AS h ON h.usuario_id = u.id_usuario
GROUP BY u.id_usuario, u.nombre
HAVING COUNT(*) >= 3
ORDER BY total_habitos DESC, u.id_usuario;

-- ¿Qué usuarios superan el promedio de experiencia?
SELECT id_usuario, nombre, puntos_experiencia
FROM usuario_persona
WHERE puntos_experiencia > (SELECT AVG(puntos_experiencia) FROM usuario_persona)
ORDER BY id_usuario;

-- ¿Qué métricas puede consultar el rol analista?
SELECT * FROM resumen_estadisticas ORDER BY fecha_inicio_periodo, fecha_fin_periodo;

-- ¿Qué hábitos todavía no tienen metas?
SELECT h.id_habito, h.nombre
FROM habito_tarea AS h
LEFT JOIN meta AS m ON m.habito_id = h.id_habito
WHERE m.id_meta IS NULL
ORDER BY h.id_habito;

-- ¿Quién es responsable de cada meta y cuándo vence?
SELECT u.nombre AS responsable, h.nombre AS habito, m.descripcion, m.fecha_limite
FROM meta AS m
JOIN habito_tarea AS h ON h.id_habito = m.habito_id
JOIN usuario_persona AS u ON u.id_usuario = h.usuario_id
ORDER BY m.fecha_limite NULLS LAST, m.id_meta;

-- ¿Qué metas tienen fecha límite de hoy en adelante, incluyendo los hábitos sin una meta que cumpla?
SELECT h.id_habito, h.nombre, m.id_meta, m.descripcion, m.fecha_limite
FROM habito_tarea AS h
LEFT JOIN meta AS m ON m.habito_id = h.id_habito AND m.fecha_limite >= CURRENT_DATE
ORDER BY h.id_habito, m.id_meta;


-- ===== Demos-Questly.sql =====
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
