# Questly — Preparación de la Entrega 3

[Questly-PostgreSQL.sql](../entrega-3/Questly-PostgreSQL.sql) incorpora el esquema PostgreSQL revisado por el equipo y carga semillas con perfiles ficticios. Los permisos, las consultas y las demostraciones tienen archivos propios. Se retiraron los borrados de tablas y roles y las contraseñas del script recibido. El [informe Questly](Questly-Entrega-3.pdf) actualiza el informe de trabajo con el esquema y el equipo confirmados en el repositorio.

## Alineación con la primera entrega

| Compromiso de la Entrega 1 | Qué cubre el esquema vigente |
| --- | --- |
| Usuarios con hábitos y metas cuantificables | `usuario_persona → habito_tarea → meta`. Cada meta exige un hábito y un objetivo positivo. |
| Experiencia, nivel y recompensas | Experiencia y nivel se guardan en el perfil. `habito_recompensa` asocia recompensas con hábitos. Queda pendiente decidir cómo registrar la fecha y el motivo de obtención. La asignación de ejemplo usa puntos. |
| Registrar cumplimiento y consultar evolución | `estadistica` conserva totales, porcentaje y racha por usuario y período. El compromiso de registrar eventos individuales sigue abierto. |
| Apoyar el seguimiento con recordatorios, habilidades y ánimo | Hay datos para las tres áreas. El alcance verificado es PostgreSQL. |
| Incorporar correcciones del segundo corte | Comparar con la retroalimentación del docente. El esquema revisado vuelve a estadísticas almacenadas y metas obligatoriamente ligadas a hábitos. La documentación de Entrega 2 describe su propia versión. |

## Dependencias y modelo vigente

Las nueve tablas tienen clave primaria. Cada FK indicada es obligatoria y usa `ON DELETE CASCADE`. Los atributos fuera de las claves dependen de las claves candidatas siguientes según las restricciones declaradas.

| Tabla | Determinantes y relación |
| --- | --- |
| usuario_persona | `id_usuario` y `correo` son claves candidatas. |
| habito_tarea | `id_habito`; `usuario_id` referencia al propietario. |
| recompensa | `id_recompensa` y `nombre` son claves candidatas. |
| habito_recompensa | `(habito_id, recompensa_id)` identifica cada asociación N:M. Ambos atributos son FK; la tabla está en BCNF. |
| meta | `id_meta`; `habito_id` referencia al hábito. |
| recordatorio | `id_recordatorio`; `habito_id` referencia al hábito. |
| habilidad | `id_habilidad` y `(nombre_habilidad, usuario_id)` son claves candidatas. |
| animo | `id_animo`; `usuario_id` referencia al usuario. |
| estadistica | `id_estadistica`; `usuario_id` referencia al usuario. Acordar si usuario y período deben formar una clave alternativa. |

La separación de atributos repetidos en la relación N:M mantiene valores atómicos. Con las DF enumeradas, cada determinante es superclave y las relaciones cumplen BCNF bajo esas dependencias. La auditoría final debe confirmar otras reglas del dominio, en particular si las estadísticas representan observaciones repetibles o un único resumen por período. La demo de nivel usa umbrales de experiencia y conserva el nivel ya alcanzado, por lo que la experiencia actual por sí sola no determina el nivel almacenado.

## Ensayo para la sustentación

1. Ejecutar el `LEFT JOIN` de hábitos sin metas y el JOIN de tres tablas entre hábito, relación puente y recompensa. Mostrar el agrupamiento con `HAVING` y la subconsulta de experiencia si preguntan por variedad.
2. Explicar `correo → id_usuario` y la clave compuesta de `habito_recompensa`.
3. Probar `SELECT total_puntos_usuario(1)` y `SELECT * FROM recompensas_alcanzables(1)`. Como propietario, ejecutar `CALL actualizar_puntos_experiencia(10)` dentro de `BEGIN` y `ROLLBACK`. Mostrar el trigger intentando iniciar un hábito antes del nacimiento del propietario.
4. Ejecutar el último bloque de [Demos-Questly.sql](../entrega-3/Demos-Questly.sql). La meta con objetivo cero falla y el bloque comprueba que el hábito tampoco quedó guardado.
5. Para explicar `READ COMMITTED`, leer el mismo dato en dos sentencias mientras otra sesión confirma un cambio. Distinguir `FOR UPDATE` de `SERIALIZABLE` y explicar el reintento completo si hay un error de serialización.

Reparto sugerido. Juan Tamayo Córdoba presenta modelo y JOINs. María Romero Fuentes explica dependencias y normalización. Santiago Montenegro Muñoz presenta rutinas y disparador. Cristian Andrés Pérez conduce la demo de transacción y aislamiento. La guía exige que todos puedan responder por cualquier parte.

## Seguridad y restauración

`questly_analista` solo recibe acceso a la vista agregada `resumen_estadisticas`. `questly_api` tiene permisos operativos y acceso a las secuencias. Los roles son `NOLOGIN` y se asignan a cuentas provisionadas fuera del SQL. El correo, el nombre, la fecha de nacimiento, la descripción del perfil y los textos libres de ánimo, hábitos, metas y recordatorios quedan fuera de la vista. La rutina que modifica todos los puntos se reserva al propietario.

Propuesta de operación. Generar un respaldo diario y otro antes de cada cambio de esquema. Conservarlos fuera del repositorio, en almacenamiento privado con acceso restringido. En otro clúster se deben aprovisionar primero los roles de grupo definidos en `Permisos-Questly.sql`, porque `pg_dump` de una base no exporta los roles globales.

```sh
pg_dump -Fc -d questly -f questly.dump
createdb questly_restaurada
pg_restore --exit-on-error -d questly_restaurada questly.dump
```

Validado localmente con PostgreSQL 18.7. Se ejecutaron la instalación, las consultas y las demos con `ON_ERROR_STOP`. En una base vacía se restauró el respaldo y se compararon conteos y resultados de la vista con la original. Con `SET ROLE` se comprobó que el analista puede leer la vista, carece de SELECT sobre usuarios y ánimo, y la API puede insertar un hábito usando su secuencia. La demo registró «Atomicidad verificada».

## Estado frente a la guía (pp. 6–12)

| Área | Estado |
| --- | --- |
| SQL, JOINs, procedimiento y transacción | Esquema reproducible, consultas ejecutadas y reversión de las dos escrituras comprobada. El banco incluye dos JOIN de tres tablas, búsqueda de hábitos sin metas, HAVING, subconsulta y vista. Falta revalidar los índices con planes medidos sobre este esquema. |
| Aislamiento | Los ejemplos de ambos niveles ejecutan. Queda ensayar la comparación simultánea en dos sesiones para mostrar la diferencia en vivo. |
| Funciones y triggers | Hay dos funciones de dominio (`total_puntos_usuario` y `recompensas_alcanzables`), un procedimiento y un disparador. Falta un segundo disparador justificado. |
| Roles y respaldo | Incorporados y probados localmente. |
| Documentación integradora | Informe, comparación histórica, DF y [EER vigente](../diagramas/Questly-EER-Chen-Entrega-3.svg) disponibles. Falta el diccionario completo por columna y cerrar los compromisos pendientes de la primera entrega. |
| Cierre académico | Ensayo grupal, revisión de retroalimentación y etiqueta `entrega-final` pendientes. |

## Uso de IA

Se usó Codex para cotejar fuentes, organizar y revisar SQL, preparar el informe y adaptar la presentación. La validación técnica incluyó PostgreSQL local, pruebas de permisos, ejecución de consultas, transacción y restauración. El equipo debe revisar y poder explicar el contenido antes de entregar.
