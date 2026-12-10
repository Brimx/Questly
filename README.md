# Questly — Sistema de progreso y gestión de hábitos

Questly permite dar seguimiento a hábitos, tareas y metas con mecánicas de progreso y recompensas. Proyecto académico para Base de Datos I, PostgreSQL 16+.

**Integrantes:** Juan Tamayo Córdoba, María Romero Fuentes, Santiago Montenegro Muñoz y Cristian Andrés Pérez.

## Entrega 3

| Entregable | Ruta |
| --- | --- |
| Informe | [Questly-Entrega-3.pdf](docs/Questly-Entrega-3.pdf) |
| EER final | [Diagrama Chen](diagramas/Questly-EER-Chen-Entrega-3.svg) |
| Esquema, diccionario, normalización y guía de estudio | [Documentación técnica](docs/Documentacion-Codigo-y-BD.md) |
| Cambios respecto a entregas previas, restauración y uso de IA | [Preparación de Entrega 3](docs/Preparacion-Entrega-3.md) |
| Medición de índices | [Planes de Entrega 3](docs/Evidencia-Indices.md#entrega-3) |
| Demo en vivo | [Presentación](presentacion/Sustentacion-Questly-Entrega-3.html) |

Ejecutar como propietario con capacidad de crear roles, sobre una base de ensayo vacía. Los cuatro scripts de esta entrega forman un flujo independiente de `migraciones/`, que conserva la Entrega 2:

```sh
createdb questly
psql -X -v ON_ERROR_STOP=1 -d questly \
  -f entrega-3/Questly-PostgreSQL.sql \
  -f entrega-3/Permisos-Questly.sql \
  -f entrega-3/Consultas-Questly.sql
psql -X -v ON_ERROR_STOP=1 -d questly -f entrega-3/Demos-Questly.sql
```

También se puede ejecutar el mismo flujo en un solo archivo, como el SQL de referencia:

```sh
createdb questly
psql -X -v ON_ERROR_STOP=1 -d questly -f entrega-3/Questly_Entrega_final.sql
```

Usar una de las dos opciones sobre una base vacía; no ejecutar ambas en la misma base. El archivo completo reúne los cuatro scripts y debe mantenerse sincronizado con ellos.

Para reconstruir la versión final mediante migraciones numeradas sobre una base vacía:

```sh
createdb questly
psql -X -v ON_ERROR_STOP=1 -d questly \
  -f entrega-3/migraciones/001_esquema_y_semillas.sql \
  -f entrega-3/migraciones/002_permisos_y_vista.sql \
  -f entrega-3/Consultas-Questly.sql \
  -f entrega-3/Demos-Questly.sql
```

Estas migraciones son una instalación independiente de la versión final; no se aplican encima de las migraciones históricas de Entrega 2. Sus dos archivos reproducen el esquema y los permisos de los scripts separados y deben mantenerse sincronizados.

Las demos modifican registros de ejemplo. Los avisos «Auditoría verificada» y «Atomicidad verificada» confirman las comprobaciones de cambio de experiencia y de alta conjunta de hábito y meta.

## Archivos de Entrega 2

- `docs/Planteamiento.md`: descripción del dominio y problema.
- `docs/Requisitos-y-Supuestos.md`: requisitos y decisiones de diseño.
- `docs/Esquema-Relacional-Questly.md`: relaciones, claves, restricciones y correspondencia con el EER.
- `docs/Normalizacion-y-Dependencias.md`: auditoría de normalización.
- `docs/Evidencia-Indices.md`: índices y mediciones de consultas.
- `docs/historico/`: fuentes de Entrega 1 conservadas como referencia; no ejecutar.
- `diagramas/Questly-EER-Chen.png` y cuatro subdiagramas: EER y detalles por dominio, exclusivamente en notación Chen. Las fuentes editables Mermaid están en `diagramas/mermaid/`. Véase `diagramas/README.md`.
- `migraciones/001_esquema_questly.sql`: crea el esquema en una base vacía.
- `migraciones/002_datos_semilla.sql`: carga datos de demostración.
- `consultas/001_consultas_negocio.sql`: consultas de ejemplo.

## Instalación local de la Entrega 2

Ejecutar en orden sobre una base PostgreSQL vacía:

```sh
psql -d questly -f migraciones/001_esquema_questly.sql
psql -d questly -f migraciones/002_datos_semilla.sql
```

Las consultas de negocio se ejecutan aparte. No ejecutar los SQL archivados en `docs/historico/`.
