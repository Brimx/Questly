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
