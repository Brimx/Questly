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
