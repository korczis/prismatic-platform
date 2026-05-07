---
"name": "migrate-db"
"description": "command-spec yaml command-spec: id: migrate-db name: Database Migration version: 1.0.0 description: Execute safe database schema migration category: infrastructure priority: P0 agent: database-migrat"
---

# Database Migration Command

**Execute safe database schema migration**

`command-spec yaml command-spec: id: migrate-db name: Database Migration version: 1.0.0 description: Execute safe database schema migration category: infrastructure priority: P0 agent: database-migration-specialist parameters: - name: direction type: string required: false description: Migration direction (up/down) - name: target type: string required: false description: Target migration version usage: /migrate-db [direction] [target] examples: - usage: /migrate-db description: Run pending migrations - usage: /migrate-db down description: Rollback last migration - usage: /migrate-db up 20251113 description: Migrate to specific version quality_gates: - Migration successful - Data integrity validated - Performance within SLA - Rollback tested related_commands:`

## Overview

Safe database migration command with validation and rollback capabilities.

## Parameters

### direction - **Type**: string - **Required**: False - **Description**: Migration direction

(up/down)

### target - **Type**: string - **Required**: False - **Description**: Target migration version

## Workflow

1. Validate migration scripts 2. Backup database 3. Execute migration 4. Validate data integrity 5.
  Monitor performance

## Examples

### Run Migrations

```bash
/migrate-db
```

Run pending migrations

### Rollback Migration

```bash
/migrate-db down
```

Rollback last migration

### Migrate to Version

```bash
/migrate-db up 20251113
```

Migrate to specific version

## Quality Gates

- Migration successful - Data integrity validated - Performance within SLA - Rollback tested

## Best Practices

1. Test migrations in staging 2. Always backup before migration 3. Use transactions when possible 4.
  Monitor migration performance 5. Have rollback plan ready

## Related Commands

- `/deploy` - Deployment command - `/backup` - Database backup

## Metadata

- **Created**: 2025-11-13 - **Wave**: 5 (Infrastructure & Operations Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
