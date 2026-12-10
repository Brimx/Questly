# Diagramas Chen de Questly

## Entrega 3

El [visor Chen actualizado](Questly-Diagramas-Chen-Entrega-3.html) reúne el [EER de diez tablas](Questly-EER-Chen-Entrega-3.svg) ([PNG](Questly-EER-Chen-Entrega-3.png)) y el [detalle de hábitos y recompensas](Questly-Recompensas-Chen-Entrega-3.svg) ([PNG](Questly-Recompensas-Chen-Entrega-3.png)). Ambos SVG se usan en la sustentación; los PNG son su render a 2×. Los SVG sueltos se extraen tal cual de las `<svg>` del HTML (con fondo blanco y `width`/`height` propios) y no dependen del fondo de la página que los contiene. La vista general reúne las nueve relaciones e incluye los atributos de `auditoria_experiencia`; el detalle muestra la clave compuesta de `habito_recompensa`. Se usan líneas dobles para participación total y líneas simples para participación opcional: cada fila de la bitácora pertenece a un usuario (`1..1`), y cada usuario puede tener cero o más filas (`0..N`). Los identificadores propios de ánimo, habilidad, recordatorio y estadística son claves primarias completas; sus FK obligatorias se muestran mediante la participación total.

## Entrega 2

## Diagramas

Todos los archivos finales usan notación Chen: entidades en rectángulos, atributos en óvalos y relaciones en rombos. Las cardinalidades se indican como mínimo..máximo en cada extremo.

## Tipos de elementos

| Elemento | Tipo (notación) | En Questly |
|---|---|---|
| Entidades | Fuertes (rectángulo simple) | `Usuario_persona`, `Habito_tarea`, `Meta`, `Recompensa` |
| | Débiles (doble rectángulo) | `Animo` y `Habilidad` (dependen del usuario); `Recordatorio` y `Cumplimiento` (dependen del hábito). Su clave parcial es el `id_*` propio |
| Relaciones | Regulares (rombo simple) | `tiene`, `define` (0..1), `asocia` (0..1), `obtiene` (N:M, con `fecha_obtencion`) |
| | Identificadoras (doble rombo) | `registra` (usuario–ánimo), `desarrolla`, `configura`, `registra` (hábito–cumplimiento) |
| Atributos | Clave primaria (subrayado continuo) | `id_usuario`, `id_habito`, `id_meta`, `id_recompensa` |
| | Clave parcial (subrayado discontinuo) | `id_animo`, `id_habilidad`, `id_recordatorio`, `id_cumplimiento` |
| | Compuesto (ramas) | `fecha_nacimiento` = `dia` + `mes` + `año` |
| | Multivaluado (doble óvalo) | `frecuencia` de `Habito_tarea` |
| | Derivado (óvalo discontinuo) | `puntos_experiencia`, `nivel`, `nivel_habilidad`, `puntos_necesarios`, `total_completado`, `porcentaje_cumplido`, `racha_actual` |
| | De relación | `fecha_obtencion`, unido al rombo `obtiene` |
| | Simple (óvalo simple) | El resto, incluido `correo`, que es un único valor `UNIQUE` (UQ) |

El diagrama es conceptual; en el esquema físico cada columna guarda un solo valor. `fecha_nacimiento` es una columna `date` y `frecuencia` guarda un único valor. Los atributos derivados `puntos_experiencia`, `nivel`, `nivel_habilidad` y `puntos_necesarios` se almacenan porque no hay una regla de negocio que los calcule; solo las métricas de seguimiento salen de la vista `estadistica_habito`.

- `Questly-EER-Chen.png` / `.svg`: vista general con las ocho entidades base y todas las relaciones.
- `Questly-Usuarios-Habitos-Chen.png` / `.svg`: atributos completos de usuario, hábito, meta y recordatorio.
- `Questly-Perfil-Chen.png` / `.svg`: atributos de usuario, ánimo e habilidad.
- `Questly-Seguimiento-Chen.png` / `.svg`: hábito, eventos de cumplimiento y métricas derivadas.
- `Questly-Recompensas-Chen.png` / `.svg`: recompensas, asociación opcional con hábitos y obtenciones N:M.
- `Questly-Diagramas-Chen.html`: visor HTML interactivo con zoom y navegación para todos los diagramas.

`Usuario_Recompensa` se representa conceptualmente como la relación `obtiene`, con `fecha_obtencion` como atributo; físicamente se implementa mediante una tabla asociativa con PK compuesta. `estadistica_habito` no aparece como entidad porque es una vista derivada de `Cumplimiento`; sus métricas se muestran como atributos derivados en el subdiagrama de seguimiento.

## Fuentes Mermaid editables

Los códigos completos para editar/renderizar con Mermaid están en [`mermaid/`](mermaid/README.md) (`Questly-EER-Chen.mmd` y los cuatro subdiagramas). Se validaron con el MCP Mermaid usando `flowchart`, no `erDiagram`, para evitar patas de cuervo.

Mermaid no ofrece óvalos Chen nativos: las cápsulas de los `.mmd` representan los atributos de forma aproximada y no distinguen entidades débiles, relaciones identificadoras ni tipos de atributo; esa distinción solo está en el HTML y en los SVG/PNG. Los diagramas finales SVG y PNG de este directorio mantienen fidelidad geométrica estricta (óvalos Chen, rombos y rectángulos con fondo blanco) y se toman como la representación gráfica oficial.
