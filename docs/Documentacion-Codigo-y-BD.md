# Guía Técnica y de Estudio por Bloques — Questly (Entrega 3)

Documentación completa del código SQL/PL/pgSQL y del modelo de base de datos vigente de **Questly** (PostgreSQL 16+, **Entrega 3**), organizada en **4 bloques generales** para estudio y sustentación entre los 4 integrantes.

## Mapa de los 4 bloques

| Bloque | Integrante | Enfoque principal | Archivos fuente |
| --- | --- | --- | --- |
| **Bloque 1** | Juan Tamayo Córdoba | Modelo relacional, dominios, tablas, relaciones `ON DELETE CASCADE` y `JOIN`s | `entrega-3/Questly-PostgreSQL.sql`, `entrega-3/Consultas-Questly.sql` |
| **Bloque 2** | María Romero Fuentes | Diccionario de columnas/variables, restricciones `CHECK`/`UNIQUE`, normalización BCNF, índices y subconsultas | `entrega-3/Questly-PostgreSQL.sql`, `entrega-3/Consultas-Questly.sql` |
| **Bloque 3** | Santiago Montenegro Muñoz | Triggers, funciones, procedimiento y bloques anónimos PL/pgSQL con sus variables | `entrega-3/Questly-PostgreSQL.sql`, `entrega-3/Demos-Questly.sql` |
| **Bloque 4** | Cristian Andrés Pérez | Transacciones, atomicidad, niveles de aislamiento, seguridad (roles/vista) y operación | `entrega-3/Demos-Questly.sql`, `entrega-3/Permisos-Questly.sql` |

---

# Bloque 1 — Modelo Relacional, Dominios y `JOIN`s *(Juan Tamayo Córdoba)*

## 1.1 Visión del sistema y dominios de datos

Questly gestiona perfiles y hábitos, metas y recompensas, y seguimiento de ánimo y progreso. El [EER final en notación Chen](../diagramas/Questly-EER-Chen-Entrega-3.svg) reúne nueve tablas de dominio y la bitácora `auditoria_experiencia`. Las categorías `aprendiz`, `maestro` y `experto` son valores del perfil; comparten atributos y no necesitan subtipos ni representan permisos de PostgreSQL.

## 1.2 Mapa de relaciones e integridad referencial

Las **nueve claves foráneas** son obligatorias (`NOT NULL`) y aplican `ON DELETE CASCADE`. Cada fila hija referencia a exactamente un padre; un padre puede tener cero o más filas hijas. La relación N:M hábito–recompensa se representa con dos relaciones N:1 desde la tabla puente.

| Tabla hija | Columna FK | Tabla padre | Columna referenciada | Cardinalidad | `ON DELETE` |
| --- | --- | --- | --- | --- | --- |
| `habito_tarea` | `usuario_id` | `usuario_persona` | `id_usuario` | `N : 1` | `CASCADE` |
| `habito_recompensa` | `habito_id` | `habito_tarea` | `id_habito` | `N : 1` | `CASCADE` |
| `habito_recompensa` | `recompensa_id` | `recompensa` | `id_recompensa` | `N : 1` | `CASCADE` |
| `meta` | `habito_id` | `habito_tarea` | `id_habito` | `N : 1` | `CASCADE` |
| `recordatorio` | `habito_id` | `habito_tarea` | `id_habito` | `N : 1` | `CASCADE` |
| `habilidad` | `usuario_id` | `usuario_persona` | `id_usuario` | `N : 1` | `CASCADE` |
| `animo` | `usuario_id` | `usuario_persona` | `id_usuario` | `N : 1` | `CASCADE` |
| `estadistica` | `usuario_id` | `usuario_persona` | `id_usuario` | `N : 1` | `CASCADE` |
| `auditoria_experiencia` | `usuario_id` | `usuario_persona` | `id_usuario` | `N : 1` | `CASCADE` |

- Los hábitos, habilidades, estados de ánimo, resúmenes y registros de auditoría pertenecen a un perfil. Se eliminan con él, incluidos los hábitos y sus dependencias, para no conservar datos personales sin su titular.
- Las metas y los recordatorios necesitan un hábito para tener sentido en el alcance actual. El borrado del hábito también elimina sus vínculos con recompensas; al borrar una recompensa solo desaparecen sus vínculos, no los hábitos.
- La bitácora usa `ON UPDATE CASCADE` para conservar el vínculo si cambia el identificador del perfil. Las demás FK usan `ON UPDATE NO ACTION`.

## 1.3 Datos semilla cargados

| Tabla | Filas | Contenido |
| --- | --- | --- |
| `usuario_persona` | 5 | 5 perfiles (`Ada Lumen`, `Bruno Nadir`, `Celia Ámbar`, `Diego Prisma`, `Elena Boreal`) con roles `aprendiz`, `maestro` y `experto`. |
| `recompensa` | 5 | Umbrales de 500 a 8000 puntos (`Insignia Bronce` a `Titulo Maestro`). |
| `habito_tarea` | 10 | 9 hábitos activos (`fecha_final IS NULL`) y 1 acotado, cubriendo prioridades alta/media/baja y frecuencias diaria/semanal/mensual. |
| `habito_recompensa` | 8 | Asociaciones N:M entre hábitos y recompensas. |
| `meta` | 8 | Objetivos cuantificables vinculados a hábitos. |
| `recordatorio` | 6 | Alertas diarias programadas para hábitos 1–6. |
| `habilidad` | 12 | Niveles entre 2 y 7 repartidos en los 5 usuarios. |
| `animo` | 15 | 3 días de registros cubriendo los 5 estados válidos. |
| `estadistica` | 8 | Resúmenes de dos semanas (`2026-04-11..17` y `2026-04-18..24`). |
| `auditoria_experiencia` | 0 | Empieza vacía. La demo de transferencia registra los dos cambios de saldo. |

## 1.4 Consultas `JOIN` (`entrega-3/Consultas-Questly.sql:98-198, 263-299`)

- **`INNER JOIN`** (`líneas 100-127, 144-150, 264-268, 295-299`): hábito-usuario, meta-hábito, recordatorio-hábito, habilidad-usuario, hábitos de prioridad alta, y JOIN de 3 tablas (`habito_tarea` ↔ `habito_recompensa` ↔ `recompensa` y `meta` ↔ `habito_tarea` ↔ `usuario_persona`).
- **`LEFT JOIN`** (`líneas 130-141, 153-156, 161-164, 288-292`): usuarios con o sin estadísticas, hábitos con o sin metas, anti-join para hábitos sin metas (`WHERE m.id_meta IS NULL`) y usuarios sin habilidades (`WHERE habilidad.nombre_habilidad IS NULL`), recompensas con o sin hábito.
- **`RIGHT JOIN`** (`líneas 167-169`): todas las metas junto a su hábito.
- **`FULL OUTER JOIN`** (`líneas 172-183`): todos los usuarios con todos los ánimos; todos los hábitos con todas las recompensas a través de `habito_recompensa`.
- **`CROSS JOIN`** (`líneas 188-197`): combinaciones de usuarios × estados de ánimo distintos y hábitos × `VALUES ('diaria'), ('semanal'), ('mensual')`.

---

# Bloque 2 — Diccionario de Variables, Restricciones, Normalización e Índices *(María Romero Fuentes)*

## 2.1 Diccionario de datos

Fuente: [DDL de la Entrega 3](../entrega-3/Questly-PostgreSQL.sql). `PK` = clave primaria; `FK` = clave foránea. Un atributo `id_*` propio identifica la fila de su tabla. `SERIAL` indica un entero generado por secuencia; las FK tienen las políticas del §1.2. «Admite `NULL`» significa que el valor puede omitirse y queda nulo salvo que se indique otro valor por defecto.

### `usuario_persona`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `id_usuario` | `SERIAL` | PK | `NOT NULL`; generado por secuencia |
| `correo` | `VARCHAR(150)` | `UNIQUE` | `NOT NULL` |
| `nombre` | `VARCHAR(100)` | — | `NOT NULL` |
| `rol` | `VARCHAR(50)` | `CHECK` | `NOT NULL`; `aprendiz`, `maestro` o `experto`; por defecto `aprendiz` |
| `fecha_nacimiento` | `DATE` | — | Admite `NULL` |
| `descripcion_tu` | `TEXT` | — | Admite `NULL` |
| `puntos_experiencia` | `INTEGER` | `CHECK (puntos_experiencia >= 0)` | `NOT NULL`; por defecto `0` |
| `nivel` | `INTEGER` | `CHECK (nivel >= 1)` | `NOT NULL`; por defecto `1` |

`correo` identifica alternativamente la cuenta; `nombre` es el nombre visible, `rol` su categoría de progreso, `fecha_nacimiento` permite validar el inicio de sus hábitos y `descripcion_tu` es su biografía. `puntos_experiencia` es el saldo de XP y `nivel` el nivel alcanzado. Son datos del perfil: el analista no consulta esta tabla; la API dispone de acceso operativo.

### `habito_tarea`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `id_habito` | `SERIAL` | PK | `NOT NULL`; generado por secuencia |
| `nombre` | `VARCHAR(150)` | Trigger: compara con nombres de hábitos activos del mismo usuario mediante `ILIKE` | `NOT NULL` |
| `nivel_importancia` | `VARCHAR(20)` | `CHECK` | `NOT NULL`; `alta`, `media` o `baja`; por defecto `media` |
| `tiempo_invertido` | `INTEGER` | `CHECK (tiempo_invertido IS NULL OR tiempo_invertido > 0)` | Admite `NULL`; si se informa, entero positivo |
| `fecha_inicio` | `DATE` | Trigger: no anterior al nacimiento conocido del usuario | `NOT NULL`; por defecto `CURRENT_DATE` |
| `fecha_final` | `DATE` | `CHECK (fecha_final IS NULL OR fecha_final >= fecha_inicio)` | Admite `NULL`; `NULL` indica que el hábito está activo |
| `frecuencia` | `VARCHAR(30)` | `CHECK` | `NOT NULL`; `diaria`, `semanal` o `mensual`; por defecto `diaria` |
| `usuario_id` | `INTEGER` | FK → `usuario_persona(id_usuario)` | `NOT NULL` |

`nombre` titula la actividad; `nivel_importancia` indica su prioridad, `tiempo_invertido` los minutos registrados, `fecha_inicio` y `fecha_final` su intervalo, `frecuencia` su periodicidad y `usuario_id` su propietario. La actividad y sus textos se vinculan a un perfil; quedan fuera de la vista del analista.

### `recompensa`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `id_recompensa` | `SERIAL` | PK | `NOT NULL`; generado por secuencia |
| `nombre` | `VARCHAR(100)` | `UNIQUE` | `NOT NULL` |
| `descripcion` | `TEXT` | — | Admite `NULL` |
| `puntos_necesarios` | `INTEGER` | `CHECK (puntos_necesarios > 0)` | `NOT NULL`; entero positivo |

`nombre` y `descripcion` identifican y explican el premio en el catálogo. `puntos_necesarios` es su umbral de experiencia.

### `habito_recompensa`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `habito_id` | `INTEGER` | Parte de PK compuesta; FK → `habito_tarea(id_habito)` | `NOT NULL` |
| `recompensa_id` | `INTEGER` | Parte de PK compuesta; FK → `recompensa(id_recompensa)` | `NOT NULL` |

La PK `(habito_id, recompensa_id)` identifica una asociación entre la actividad y el premio. La relación no registra la fecha de obtención.

### `meta`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `id_meta` | `SERIAL` | PK | `NOT NULL`; generado por secuencia |
| `descripcion` | `VARCHAR(255)` | — | `NOT NULL` |
| `valor_objetivo` | `INTEGER` | `CHECK (valor_objetivo > 0)` | `NOT NULL`; entero positivo |
| `fecha_limite` | `DATE` | El trigger del hábito advierte si el límite de una meta ya asociada excede el cierre del hábito | Admite `NULL` |
| `habito_id` | `INTEGER` | FK → `habito_tarea(id_habito)` | `NOT NULL` |

`descripcion` indica lo que se busca lograr, `valor_objetivo` la cantidad esperada, `fecha_limite` el plazo y `habito_id` la actividad asociada. La meta se vincula a un perfil por su hábito y queda fuera de la vista del analista.

### `recordatorio`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `id_recordatorio` | `SERIAL` | PK | `NOT NULL`; generado por secuencia |
| `fecha_hora` | `TIMESTAMP` | — | `NOT NULL` |
| `mensaje` | `VARCHAR(255)` | — | `NOT NULL` |
| `repeticion` | `VARCHAR(30)` | `CHECK` | Admite `NULL`; `única`, `diaria`, `semanal` o `mensual`; por defecto `única` |
| `habito_id` | `INTEGER` | FK → `habito_tarea(id_habito)` | `NOT NULL` |

`fecha_hora` indica cuándo avisar, `mensaje` es el contenido del aviso, `repeticion` su periodicidad y `habito_id` la actividad recordada. Los horarios, mensajes y vínculos quedan fuera de la vista del analista.

### `habilidad`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `id_habilidad` | `SERIAL` | PK | `NOT NULL`; generado por secuencia |
| `nombre_habilidad` | `VARCHAR(100)` | `UNIQUE (nombre_habilidad, usuario_id)` | `NOT NULL` |
| `descripcion` | `TEXT` | — | Admite `NULL` |
| `nivel_habilidad` | `INTEGER` | `CHECK (nivel_habilidad BETWEEN 1 AND 10)` | `NOT NULL`; `1` a `10`; por defecto `1` |
| `usuario_id` | `INTEGER` | FK → `usuario_persona(id_usuario)` | `NOT NULL` |

`nombre_habilidad` y `descripcion` definen la destreza; `nivel_habilidad` indica el dominio alcanzado y `usuario_id` identifica a su titular. El analista no lee detalles de habilidades por perfil.

### `animo`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `id_animo` | `SERIAL` | PK | `NOT NULL`; generado por secuencia |
| `estado_actual` | `VARCHAR(30)` | `CHECK` | `NOT NULL`; `excelente`, `bien`, `normal`, `triste` o `estresado` |
| `comentario` | `TEXT` | — | Admite `NULL` |
| `fecha_registro` | `DATE` | — | `NOT NULL`; por defecto `CURRENT_DATE` |
| `usuario_id` | `INTEGER` | FK → `usuario_persona(id_usuario)` | `NOT NULL` |

`estado_actual` clasifica el ánimo, `comentario` añade contexto, `fecha_registro` indica el día del reporte y `usuario_id` lo vincula al perfil. El estado, el texto y la fecha son datos del perfil: solo la API y el propietario consultan la tabla entre los roles definidos.

### `estadistica`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `id_estadistica` | `SERIAL` | PK | `NOT NULL`; generado por secuencia |
| `total_completado` | `INTEGER` | `CHECK (total_completado >= 0)` | `NOT NULL`; por defecto `0` |
| `porcentaje_cumplido` | `INTEGER` | `CHECK (porcentaje_cumplido BETWEEN 0 AND 100)` | `NOT NULL`; `0` a `100`; por defecto `0` |
| `racha_actual` | `INTEGER` | `CHECK (racha_actual >= 0)` | `NOT NULL`; por defecto `0` |
| `fecha_inicio_periodo` | `DATE` | — | `NOT NULL` |
| `fecha_fin_periodo` | `DATE` | `CHECK (fecha_fin_periodo >= fecha_inicio_periodo)` | `NOT NULL` |
| `usuario_id` | `INTEGER` | FK → `usuario_persona(id_usuario)` | `NOT NULL` |

`total_completado`, `porcentaje_cumplido` y `racha_actual` guardan las métricas del perfil `usuario_id` en el intervalo delimitado por `fecha_inicio_periodo` y `fecha_fin_periodo`. Las filas individuales quedan protegidas: el analista recibe agregados por intervalo que omiten `usuario_id`.

### `auditoria_experiencia`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `id_auditoria` | `BIGINT` | PK; `GENERATED ALWAYS AS IDENTITY` | `NOT NULL`; generado por identidad |
| `usuario_id` | `INTEGER` | FK → `usuario_persona(id_usuario)` | `NOT NULL` |
| `puntos_anteriores` | `INTEGER` | — | `NOT NULL`; saldo anterior tomado de `OLD` |
| `puntos_nuevos` | `INTEGER` | — | `NOT NULL`; saldo actualizado tomado de `NEW` |
| `fecha_cambio` | `TIMESTAMPTZ` | — | `NOT NULL`; por defecto `statement_timestamp()` |

Cada fila registra un cambio efectivo de saldo de `usuario_id`, con los valores anterior y nuevo y el instante de la sentencia. Como el historial se liga al perfil, la API y el analista carecen de acceso directo; la función del trigger escribe con permisos del propietario.

### Vista `resumen_estadisticas`

| Atributo | Tipo | Restricciones | Valores |
| --- | --- | --- | --- |
| `fecha_inicio_periodo` | `DATE` | — | No nulo en los resultados |
| `fecha_fin_periodo` | `DATE` | — | No nulo en los resultados |
| `total_resumenes` | `BIGINT` | — | `COUNT(*)` de los resúmenes del intervalo |
| `promedio_cumplimiento` | `NUMERIC` | — | Promedio del porcentaje, redondeado a dos decimales |

Solo incluye intervalos presentes en `estadistica`, la cantidad de filas por intervalo y su cumplimiento promedio. La vista omite identificadores y lecturas individuales; no aplica un umbral mínimo de tamaño de grupo.

## 2.2 Dependencias funcionales y normalización (1FN → BCNF)

Todas las tablas mantienen valores atómicos (1FN) y cada determinante de las dependencias declaradas es superclave (BCNF):

| Tabla | Claves candidatas / Determinantes | Justificación |
| --- | --- | --- |
| `usuario_persona` | `id_usuario`, `correo` | `correo → id_usuario` y todos los atributos del perfil dependen de ambas claves candidatas. |
| `habito_tarea` | `id_habito` | `id_habito → usuario_id` y configuración del hábito; los datos del propietario permanecen en `usuario_persona`. |
| `recompensa` | `id_recompensa`, `nombre` | Ambas identifican unívocamente cada recompensa del catálogo. |
| `habito_recompensa` | `(habito_id, recompensa_id)` | Elimina listas repetidas (1FN) y modela la relación N:M en BCNF sin atributos redundantes. |
| `meta` | `id_meta` | Determina descripción, objetivo, fecha límite y hábito propietario. |
| `recordatorio` | `id_recordatorio` | Determina horario, mensaje, repetición y hábito asociado. |
| `habilidad` | `id_habilidad`, `(nombre_habilidad, usuario_id)` | Un usuario no puede duplicar la misma habilidad. |
| `animo` | `id_animo` | Cada registro representa una entrada del historial emocional del usuario. |
| `estadistica` | `id_estadistica` | Identifica un resumen guardado. El usuario y el intervalo no forman una clave candidata declarada: el esquema admite varias observaciones en el mismo intervalo. |
| `auditoria_experiencia` | `id_auditoria` | Identifica un cambio histórico. El usuario o la fecha no determinan los saldos: una sentencia puede cambiar varios usuarios y cada usuario puede cambiar más de una vez. |

El saldo actual del perfil y sus saldos históricos son hechos distintos. La bitácora conserva los valores de cada actualización, sin copiarlos como atributos adicionales del perfil. El nivel almacenado representa progresión alcanzada y la demo solo lo incrementa, por lo que el saldo actual no lo determina.

## 2.3 Índices explícitos

| Índice | Tabla | Definición | Propósito |
| --- | --- | --- | --- |
| `idx_habito_usuario_id` | `habito_tarea` | `(usuario_id)` | Joins y borrados en cascada por usuario. |
| `idx_meta_habito_id` | `meta` | `(habito_id)` | Metas por hábito y cascada. |
| `idx_recordatorio_habito_id` | `recordatorio` | `(habito_id)` | Recordatorios por hábito y cascada. |
| `idx_habilidad_usuario_id` | `habilidad` | `(usuario_id)` | Habilidades por usuario (complementa `UNIQUE(nombre_habilidad, usuario_id)`). |
| `idx_animo_usuario_id` | `animo` | `(usuario_id)` | Historial de ánimo por usuario. |
| `idx_estadistica_usuario_id` | `estadistica` | `(usuario_id)` | Resúmenes por usuario. |
| `idx_auditoria_experiencia_usuario` | `auditoria_experiencia` | `(usuario_id)` | Consultar la bitácora por perfil y resolver el borrado en cascada. |
| `idx_estadistica_rendimiento` | `estadistica` | `(porcentaje_cumplido DESC, racha_actual DESC)` | Índice compuesto descendente para rankings de cumplimiento y racha. |
| `idx_habito_prioridad_alta` | `habito_tarea` | `(nombre) WHERE nivel_importancia = 'alta'` | Índice parcial reducido solo para hábitos prioritarios. |

La comparación antes y después para `idx_habito_usuario_id` está en [Evidencia de índices, Entrega 3](Evidencia-Indices.md#entrega-3).

## 2.4 Filtros, agregaciones y subconsultas (`entrega-3/Consultas-Questly.sql:4-96, 200-285`)

- **Filtros y ordenamiento** (`líneas 4-96`): `>=`, `=`, `!=`, `BETWEEN`, `IN`, `NOT IN`, `LIKE`, `IS NULL` / `IS NOT NULL`, `DISTINCT`, `ORDER BY`, `LIMIT 3`.
- **Subconsultas** (`líneas 205-261, 279-282`): escalares con `AVG(puntos_experiencia)` y `MAX(nivel)`, pertenencia con `IN`/`NOT IN`, y correlacionadas con `COUNT(*)` en `WHERE` y en lista `SELECT`.
- **Agrupamiento** (`líneas 271-276`): `GROUP BY u.id_usuario, u.nombre HAVING COUNT(*) >= 3`.

---

# Bloque 3 — Lógica Programada en PL/pgSQL *(Santiago Montenegro Muñoz)*

## 3.1 Triggers de validación y auditoría

### `trg_validacion_completa_habito`

Ubicación: [`Questly-PostgreSQL.sql:100`](../entrega-3/Questly-PostgreSQL.sql#L100).
- **Disparo:** `BEFORE INSERT OR UPDATE ON habito_tarea FOR EACH ROW`.

| Variable | Tipo | Uso |
| --- | --- | --- |
| `NEW` | `RECORD` | Fila entrante a insertar o actualizar. |
| `v_fecha_nacimiento` | `DATE` | Fecha de nacimiento del usuario propietario. |
| `v_habitos_activos` | `INT` | Cantidad de hábitos activos (`fecha_final IS NULL`) del usuario, excluyendo `COALESCE(NEW.id_habito, -1)`. |
| `v_meta_incumple` | `BOOLEAN` | Indica si existe alguna meta del hábito con `fecha_limite > NEW.fecha_final`. |
| `SQLERRM` | `TEXT` | Mensaje de error capturado en `EXCEPTION WHEN OTHERS`. |

**Las 5 reglas que aplica:**
1. Rechaza `NEW.fecha_final < NEW.fecha_inicio` con mensaje detallado.
2. Rechaza `NEW.fecha_inicio < v_fecha_nacimiento` si el usuario tiene fecha de nacimiento registrada.
3. Limita a **máximo 7 hábitos activos** (`fecha_final IS NULL`) por usuario.
4. Impide duplicar el nombre de un hábito activo del mismo usuario usando `ILIKE` (insensible a mayúsculas).
5. Si el hábito tiene `fecha_final`, emite `RAISE NOTICE` de advertencia cuando alguna meta asociada vence después de `fecha_final` (sin bloquear la operación).

### `trg_auditar_experiencia`

[`Questly-PostgreSQL.sql:180`](../entrega-3/Questly-PostgreSQL.sql#L180) registra `OLD.puntos_experiencia`, `NEW.puntos_experiencia`, el usuario y el momento de la sentencia. Se ejecuta `AFTER UPDATE` por fila únicamente si los saldos difieren. La escritura comparte transacción con el cambio de XP y se revierte junto con él. Un `CHECK` solo evalúa condiciones de validez: no puede conservar el saldo anterior ni escribir un hecho histórico en otra tabla.

[`Demos-Questly.sql:228`](../entrega-3/Demos-Questly.sql#L228) comprueba una escritura sin cambio y una subida de diez puntos. Después hace `ROLLBACK` para dejar el saldo y la bitácora como estaban al inicio de ese bloque.

Ambos triggers son inmediatos y no son triggers de restricción diferibles: no hace falta aplazarlos. La validación `BEFORE` debe rechazar la fila antes de guardarla; la auditoría `AFTER` registra cada cambio efectivo dentro de la misma transacción y se revierte con ella.

## 3.2 Funciones de dominio y procedimientos almacenados

| Objeto | Firma y ubicación | Parámetros / Variables | Comportamiento |
| --- | --- | --- | --- |
| **Función** | `total_puntos_usuario(p_usuario_id INTEGER) RETURNS INTEGER` | `p_usuario_id`, `v_total INTEGER` | Devuelve `puntos_experiencia` del usuario; si `NOT FOUND`, lanza `RAISE EXCEPTION`. |
| **Función** | `recompensas_alcanzables(p_usuario_id integer) RETURNS SETOF recompensa STABLE` | `p_usuario_id`, `puntos integer := total_puntos_usuario(p_usuario_id)` | Reutiliza `total_puntos_usuario` y retorna todas las recompensas con `puntos_necesarios <= puntos`. |
| **Procedimiento** | `actualizar_puntos_experiencia(porcentaje NUMERIC)` | `porcentaje NUMERIC` | Valida el rango de −50 a 100. Actualiza a todos los usuarios con `GREATEST(0, ROUND(puntos_experiencia * (1 + porcentaje / 100)))`. Se ejecuta con `CALL`. |
| **Procedimiento** | `asignar_recompensa_a_habito(p_habito_id INT, p_recompensa_id INT)` | Identificadores de hábito y recompensa | Verifica la existencia de ambos y lanza una excepción específica si falta alguno; inserta la asociación y se ejecuta con `CALL`. |

## 3.3 Bloques anónimos operativos (`entrega-3/Demos-Questly.sql:11-196`)

| Bloque | Líneas | Variables declaradas | Lógica |
| --- | --- | --- | --- |
| **1. Subir de nivel** | `11–35` | `v_usuario usuario_persona%ROWTYPE`, `v_nivel_nuevo INT` | Calcula `GREATEST(1, puntos_experiencia / 500)`; solo actualiza si `v_nivel_nuevo > v_usuario.nivel`. |
| **2. Asignar recompensas** | `44–81` | `v_usuario_id INT`, `v_habito_id INT`, `v_recompensa recompensa%ROWTYPE` | Asigna las `recompensas_alcanzables` al primer hábito activo del usuario usando `ON CONFLICT DO NOTHING` e `IF FOUND`. |
| **3. Reporte de rendimiento** | `89–138` | `v_usuario usuario_persona%ROWTYPE`, `v_habitos INT`, `v_habilidades INT`, `v_racha_max INT`, `v_animo_frecuente VARCHAR(30)` | Imprime resumen por usuario: hábitos activos, habilidades, mejor racha (`COALESCE(MAX(...), 0)`) y estado de ánimo más frecuente. |
| **4. Alertas de metas** | `149–196` | `v_meta meta%ROWTYPE`, `v_habito_nombre VARCHAR(150)`, `v_usuario_nombre VARCHAR(100)`, `v_dias_restantes INT`, `v_estado VARCHAR(20)` | Calcula `fecha_limite - CURRENT_DATE` y clasifica en `VENCIDA` (`< 0`), `URGENTE` (`<= 7`), `PRÓXIMA` (`<= 30`) o salta con `CONTINUE`. |

---

# Bloque 4 — Transacciones, Aislamiento, Seguridad y Operación *(Cristian Andrés Pérez)*

## 4.1 Transacciones y atomicidad

- **Transferencia de puntos** (`líneas 202–224`, variable `v_puntos_origen INT`): verifica saldo `>= 300` en usuario 1 antes de debitar 300 y acreditar 300 al usuario 2.
- **Alta conjunta hábito + meta** ([`Demos-Questly.sql:270`](../entrega-3/Demos-Questly.sql#L270)): captura el ID con `RETURNING` y lo usa para insertar la meta en la misma unidad atómica. Sin esa unidad, el hábito podría quedar guardado mientras falla su meta.
- **Rollback por llave foránea** ([`Demos-Questly.sql:292`](../entrega-3/Demos-Questly.sql#L292)): intenta insertar un hábito con `usuario_id = 999`; `WHEN foreign_key_violation` captura el fallo.
- **Prueba de atomicidad** ([`Demos-Questly.sql:327`](../entrega-3/Demos-Questly.sql#L327)): una meta con `valor_objetivo = 0` viola un `CHECK`; el bloque captura `check_violation` y verifica que el hábito tampoco quedó guardado.

- **Reversión parcial** ([`Demos-Questly.sql`](../entrega-3/Demos-Questly.sql)): un `SAVEPOINT` permite deshacer la segunda subida de 10 XP y su auditoría, conservando la primera tras `COMMIT`.

## 4.2 Niveles de aislamiento y bloqueo

- **`READ COMMITTED`** ([`Demos-Questly.sql:313`](../entrega-3/Demos-Questly.sql#L313)): dos lecturas dentro de la misma transacción pueden ver resultados distintos si otra sesión confirmó un cambio entre ambas.
- **`SERIALIZABLE` + `FOR UPDATE`** ([`Demos-Questly.sql:321`](../entrega-3/Demos-Questly.sql#L321)): `FOR UPDATE` bloquea las filas seleccionadas de `habito_recompensa`; `SERIALIZABLE` controla que las transacciones confirmadas produzcan un resultado equivalente a un orden serial. Ante `SQLSTATE 40001`, corresponde reintentar la transacción completa.

Un ejemplo de anomalía es que dos sesiones lean el mismo saldo y calculen por separado una actualización que pisa el resultado de la otra (actualización perdida). Se pueden bloquear las filas afectadas con `SELECT ... FOR UPDATE` antes de leer y modificar, o ejecutar ambas transacciones en `SERIALIZABLE` y reintentar la transacción completa si PostgreSQL devuelve `40001`. El bloqueo de las filas existentes de `habito_recompensa` no bloquea por sí solo una pareja que aún no existe; la clave primaria y `ON CONFLICT` evitan duplicarla.

## 4.3 Seguridad, roles y vista (`entrega-3/Permisos-Questly.sql`)

- **Roles `NOLOGIN`** (`líneas 4–13`): `questly_api` (aplicación) y `questly_analista` (analítica), asignables a usuarios con credenciales gestionadas fuera del código.
- **Vista `resumen_estadisticas`** (`líneas 15–20`): agrupa `estadistica` por intervalo y expone `total_resumenes` y `promedio_cumplimiento`. No contiene identificadores personales ni textos libres.

| Objeto | `PUBLIC` | `questly_analista` | `questly_api` | Propietario |
| --- | --- | --- | --- | --- |
| Esquema `public` | — | `USAGE` | `USAGE` | Todos |
| Vista `resumen_estadisticas` | — | `SELECT` | — | Todos |
| 8 tablas operativas | — | Sin acceso | `SELECT, INSERT, UPDATE, DELETE` | Todos |
| `estadistica` | — | Sin acceso | `SELECT, INSERT, UPDATE` (sin `DELETE`) | Todos |
| `auditoria_experiencia` | Sin acceso | Sin acceso | Sin acceso directo | Todos |
| 8 secuencias `*_seq` | — | Sin acceso | `USAGE` | Todos |
| `auditar_experiencia` | `REVOKE EXECUTE` | Sin acceso directo | Sin acceso directo | Ejecuta como propietario desde el trigger |
| `total_puntos_usuario`, `recompensas_alcanzables` | `REVOKE EXECUTE` | Sin acceso | `EXECUTE` | Todos |
| `actualizar_puntos_experiencia` | `REVOKE EXECUTE` | Sin acceso | Sin acceso | **Exclusivo** |

## 4.4 Ejecución, respaldo y restauración

```sh
# 1. Crear base e instalar esquema, permisos y consultas
createdb questly
psql -X -v ON_ERROR_STOP=1 -d questly \
  -f entrega-3/Questly-PostgreSQL.sql \
  -f entrega-3/Permisos-Questly.sql \
  -f entrega-3/Consultas-Questly.sql

# 2. Ejecutar demostraciones en base de ensayo
psql -X -v ON_ERROR_STOP=1 -d questly -f entrega-3/Demos-Questly.sql

# 3. Respaldo y restauración verificada
pg_dump -Fc -d questly -f questly.dump
createdb questly_restaurada
pg_restore --exit-on-error -d questly_restaurada questly.dump
```

La [prueba de restauración](Preparacion-Entrega-3.md#seguridad-y-restauración) compara las diez tablas y la vista con la base original. Si se restaura en otro clúster, se deben crear antes los dos roles `NOLOGIN`; `pg_dump` exporta una sola base y no crea roles globales.
