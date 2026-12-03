# Questly — Sistema de progreso y gestión de hábitos

Questly permite dar seguimiento a hábitos, tareas y metas con mecánicas de progreso y recompensas. Proyecto académico para Base de Datos I, PostgreSQL 16+.

**Integrantes:** Juan Tamayo Córdoba, María Romero Fuentes, Santiago Montenegro Muñoz y Cristian Andrés Pérez.

## Entrega 3

El esquema vigente está en [Questly-PostgreSQL.sql](entrega-3/Questly-PostgreSQL.sql), incorporado a partir del SQL revisado por el equipo. Consulta el [informe de Entrega 3](docs/Questly-Entrega-3.pdf), la [revisión de requisitos](docs/Preparacion-Entrega-3.md) y la [presentación](presentacion/Sustentacion-Questly-Entrega-3.html).

Ejecutar como propietario con capacidad de crear roles, sobre una base de ensayo vacía:

```sh
createdb questly
psql -X -v ON_ERROR_STOP=1 -d questly \
  -f entrega-3/Questly-PostgreSQL.sql \
  -f entrega-3/Permisos-Questly.sql \
  -f entrega-3/Consultas-Questly.sql
psql -X -v ON_ERROR_STOP=1 -d questly -f entrega-3/Demos-Questly.sql
```

Las demos modifican registros de ejemplo. Ejecutarlas en una base de ensayo.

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
