# Questly — Preparación de la Entrega 3

[Questly-PostgreSQL.sql](../entrega-3/Questly-PostgreSQL.sql) instala el esquema vigente y carga semillas ficticias. El [README](../README.md#entrega-3) indica el orden de los cuatro scripts. Este flujo parte de una base vacía; las migraciones numeradas de la Entrega 2 permanecen como su versión histórica y no forman parte de la instalación de la Entrega 3. El [informe](Questly-Entrega-3.pdf) y la [documentación técnica](Documentacion-Codigo-y-BD.md) describen el esquema vigente.

## Alineación con la primera entrega

| Compromiso de la Entrega 1 | Qué cubre el esquema vigente |
| --- | --- |
| Usuarios con hábitos y metas cuantificables | `usuario_persona → habito_tarea → meta`. Cada meta exige un hábito y un objetivo positivo. |
| Experiencia, nivel y recompensas | El perfil guarda experiencia y nivel. La bitácora registra cambios de XP y `habito_recompensa` asocia premios con hábitos. La asignación de ejemplo usa puntos; no existe un historial de obtención con fecha y motivo. |
| Registrar cumplimiento y consultar evolución | `estadistica` conserva totales, porcentaje y racha por usuario y período. No se implementó el registro de cada cumplimiento ni el cálculo de métricas por hábito en esta versión. |
| Apoyar el seguimiento con recordatorios, habilidades y ánimo | Hay datos para las tres áreas. El alcance verificado es PostgreSQL. |
| Incorporar correcciones del segundo corte | El cotejo con las observaciones del docente sigue pendiente: el repositorio no incluye esa retroalimentación. |

## Decisiones respecto a la Entrega 2

| Entrega 2 | Entrega 3 y consecuencia |
| --- | --- |
| Eventos en `cumplimiento` y vista `estadistica_habito` | El SQL revisado usa `estadistica` para presentar resúmenes ya registrados por perfil y período. Permite comparar períodos, pero no reconstruir qué hábito se completó cada día ni recalcular las métricas desde los eventos. |
| Historial en `usuario_recompensa`, con `fecha_obtencion` | El SQL revisado enfoca los premios en su asociación N:M con los hábitos y muestra los alcanzables por XP. Se conserva el catálogo y se evita repetir una pareja hábito–premio, pero no se puede fechar la obtención. |
| Meta opcionalmente vinculada mediante `SET NULL` | En el alcance vigente la meta mide un hábito concreto: `meta.habito_id` es obligatorio y se elimina en cascada con su hábito. |
| SQL básico separado del ensayo | Se mantuvo la separación de responsabilidades en los scripts finales. Se retiraron los borrados iniciales de tablas y roles y las contraseñas del SQL recibido. Se añadieron una vista analítica limitada y la bitácora de XP. |

El [EER Chen](../diagramas/Questly-EER-Chen-Entrega-3.svg), el [diccionario](Documentacion-Codigo-y-BD.md#21-diccionario-de-datos) y las [dependencias funcionales](Documentacion-Codigo-y-BD.md#22-dependencias-funcionales-y-normalización-1fn--bcnf) corresponden a la versión vigente. Las observaciones que se incorporen después deben reflejarse en esos tres artefactos.

## Ensayo para la sustentación

1. Ejecutar el `LEFT JOIN` de hábitos sin metas y el JOIN de tres tablas entre hábito, relación puente y recompensa. Mostrar el agrupamiento con `HAVING` y la subconsulta de experiencia si preguntan por variedad.
2. Explicar `correo → id_usuario` y la clave compuesta de `habito_recompensa`.
3. Probar `SELECT total_puntos_usuario(1)` y `SELECT * FROM recompensas_alcanzables(1)`. Como propietario, ejecutar `CALL actualizar_puntos_experiencia(10)` dentro de `BEGIN` y `ROLLBACK`. Mostrar la validación de la fecha anterior al nacimiento y la [demo de auditoría](../entrega-3/Demos-Questly.sql#L228): guardar los mismos puntos no genera una fila; cambiar el saldo sí.
4. Ejecutar el bloque «Prueba de atomicidad» de [Demos-Questly.sql](../entrega-3/Demos-Questly.sql). La meta con objetivo cero falla y el bloque comprueba que el hábito tampoco quedó guardado.
5. Para explicar `READ COMMITTED`, leer el mismo dato en dos sentencias mientras otra sesión confirma un cambio. Distinguir `FOR UPDATE` de `SERIALIZABLE` y explicar el reintento completo si hay un error de serialización.

Reparto sugerido. Juan Tamayo Córdoba presenta modelo y JOINs. María Romero Fuentes explica dependencias y normalización. Santiago Montenegro Muñoz presenta rutinas y disparadores. Cristian Andrés Pérez conduce la demo de transacción y aislamiento. La guía exige que todos puedan responder por cualquier parte.

## Seguridad y restauración

`questly_analista` solo recibe acceso a la vista agregada `resumen_estadisticas`. `questly_api` tiene permisos operativos y acceso a las secuencias necesarias. Los roles son `NOLOGIN` y se asignan a cuentas provisionadas fuera del SQL. El correo, el nombre, la fecha de nacimiento, la descripción del perfil y los textos libres quedan fuera de la vista. La bitácora individual se reserva al propietario: la API puede cambiar XP y el trigger escribe el historial sin darle acceso directo a la tabla. El procedimiento que modifica los puntos de todos los usuarios también se reserva al propietario.

Propuesta de operación. Generar un respaldo diario y otro antes de cada cambio de esquema. Conservarlos fuera del repositorio, en almacenamiento privado con acceso restringido. En otro clúster se deben aprovisionar primero los roles de grupo definidos en `Permisos-Questly.sql`, porque `pg_dump` de una base no exporta los roles globales.

```sh
pg_dump -Fc -d questly -f questly.dump
createdb questly_restaurada
pg_restore --exit-on-error -d questly_restaurada questly.dump
```

Ejecución verificada con PostgreSQL 18.7 el 3 de diciembre de 2026. Los cuatro scripts terminaron con `ON_ERROR_STOP`. `pg_restore --exit-on-error` reconstruyó una base vacía y coincidieron los conteos y las huellas del contenido ordenado de las diez tablas y la vista.

| Tabla o vista restaurada | Filas | Tabla o vista restaurada | Filas |
| --- | ---: | --- | ---: |
| `usuario_persona` | 5 | `habito_tarea` | 11 |
| `meta` | 9 | `recordatorio` | 6 |
| `recompensa` | 5 | `habito_recompensa` | 17 |
| `habilidad` | 12 | `animo` | 15 |
| `estadistica` | 8 | `auditoria_experiencia` | 2 |
| `resumen_estadisticas` (vista) | 2 | | |

Con `SET ROLE`, el analista leyó la vista pero carecía de lectura sobre usuarios, estados de ánimo y bitácora. La API insertó un hábito y actualizó XP sin acceso a la bitácora. El `ROLLBACK` retiró tanto el cambio de saldo como su fila de auditoría. La primera validación rechazó un hábito anterior al nacimiento de su dueño. La demo de hábito y meta emitió «Atomicidad verificada».

El [caso de índice medido](Evidencia-Indices.md#entrega-3) usa la versión vigente. El ensayo con los cuatro integrantes, el cotejo con las observaciones del docente y la etiqueta `entrega-final` se cierran antes de la entrega.
## Uso de IA

Se usó un asistente de IA para cotejar fuentes, adaptar y revisar SQL, incorporar la auditoría de experiencia y preparar el diccionario, el EER, el informe y la presentación. Se utilizó OpenAI Codex para revisar la rúbrica y el repositorio, añadir el procedimiento, la consulta y la demo con SAVEPOINT, y revisar el informe. Se contrastó la documentación con el DDL y se ejecutaron en PostgreSQL local la instalación, las consultas, las comprobaciones de permisos y triggers, la transacción, la restauración y la medición del índice. El equipo debe revisar y poder explicar lo entregado.

Para mostrar el procedimiento fallando durante la sustentación, ejecutar aparte del guion automático (que usa `ON_ERROR_STOP`):

```sql
CALL actualizar_puntos_experiencia(101);
```

Debe mostrar la excepción del rango permitido. La demo también muestra `CALL asignar_recompensa_a_habito(4, 2)` y la reversión parcial con `SAVEPOINT`: solo se confirma el primer aumento de 10 XP y su auditoría.

## Validación de los cambios de la rúbrica

En PostgreSQL 16, sobre una base vacía, se ejecutaron los cuatro scripts en el orden del README con `ON_ERROR_STOP=1`. La demo mostró 950 → 960 XP y una sola fila de auditoría para ese aumento tras revertir el segundo. También se comprobaron las excepciones para porcentaje 101, hábito inexistente y recompensa inexistente; las pruebas de auditoría y atomicidad emitieron sus avisos de verificación. Esta ejecución no repitió la prueba de restauración ni la medición del índice descritas arriba.

## Cotejo con la guía del proyecto integrador

- La versión final se reconstruye sobre una base vacía con las migraciones numeradas de `entrega-3/migraciones/`; también se ofrece `Questly_Entrega_final.sql` con consultas y demos. Son rutas alternativas, no deben ejecutarse juntas. Las migraciones históricas de Entrega 2 permanecen separadas.
- Las funciones, los disparadores, la atomicidad, los roles y la vista se describen en la documentación técnica; el plan y la evidencia previa de restauración aparecen arriba.
- Pendiente del equipo: incorporar y documentar las observaciones reales de la Entrega 2, ensayar la sustentación con los cuatro integrantes y comprobar la participación individual en el historial. No es posible inferir estas evidencias de los archivos.
- La guía exige la etiqueta `entrega-final`; debe crearse y publicarse cuando el grupo cierre la versión que presentará. La guía no prescribe un nombre específico para el SQL.

En una nueva prueba con PostgreSQL 16 se ejecutaron por separado el SQL único y las migraciones finales seguidas de consultas y demos, cada uno sobre su propia base vacía. Ambas ejecuciones terminaron con `ON_ERROR_STOP=1`. Se generó un respaldo de la base del SQL único y se restauró en otra base vacía con `pg_restore --exit-on-error`. En las tres bases se comprobaron estos valores: 5 usuarios, 11 hábitos, 3 filas de auditoría y 960 XP para el usuario 1. Esta comprobación puntual no sustituye una comparación completa de todos los datos.

Para la rúbrica adicional, explicar en vivo que los dos triggers son por fila e inmediatos, y preparar un ejemplo de actualización perdida y su tratamiento con bloqueos o `SERIALIZABLE` (con reintento). Ejecutar el procedimiento que falla por separado y mostrar el trigger y la transacción deshecha.
