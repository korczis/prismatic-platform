---
"name": "backup"
"description": "command-spec yaml command-spec: id: backup name: Database Backup version: 1.0.0 description: Create database backup with verification category: infrastructure priority: P0 agent: backup-restore-speci"
---

# Database Backup Command

**Create database backup with verification**

`command-spec yaml command-spec: id: backup name: Database Backup version: 1.0.0 description: Create database backup with verification category: infrastructure priority: P0 agent: backup-restore-specialist parameters: - name: type type: string required: false description: Backup type (full/incremental) - name: destination type: string required: false description: Backup destination usage: /backup [type] [destination] examples: - usage: /backup full description: Create full database backup - usage: /backup incremental s3://backups description: Create incremental backup to S3 quality_gates: - Backup completed successfully - Backup verified - Backup size reasonable - Backup accessible related_commands:`

## Overview

Database backup command with automatic verification and retention management.

## Parameters

### type - **Type**: string - **Required**: False - **Description**: Backup type (full/incremental)

### destination - **Type**: string - **Required**: False - **Description**: Backup destination

## Workflow

1. Initiate backup 2. Monitor progress 3. Verify backup integrity 4. Store backup securely 5. Update
  backup catalog

## Examples

### Full Backup

```bash
/backup full
```

Create full database backup

### Incremental Backup

```bash
/backup incremental s3://backups
```

Create incremental backup to S3

## Quality Gates

- Backup completed successfully - Backup verified - Backup size reasonable - Backup accessible

## Best Practices

1. Automate regular backups 2. Test restore procedures 3. Maintain multiple backup copies 4. Monitor
  backup storage 5. Document backup schedule

## Related Commands

- `/deploy` - Deployment command

## Metadata

- **Created**: 2025-11-13 - **Wave**: 5 (Infrastructure & Operations Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
