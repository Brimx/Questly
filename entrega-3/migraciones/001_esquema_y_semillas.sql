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
