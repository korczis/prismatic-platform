---
"name": "rollback"
"description": "command-spec yaml command-spec: id: rollback name: Rollback Deployment version: 1.0.0 description: Safe rollback to previous stable version category: infrastructure priority: P0 agent: deployment-rol"
---

# Rollback Deployment Command

**Safe rollback to previous stable version**

`command-spec yaml command-spec: id: rollback name: Rollback Deployment version: 1.0.0 description: Safe rollback to previous stable version category: infrastructure priority: P0 agent: deployment-rollback-specialist parameters: - name: target_version type: string required: true description: Version to rollback to - name: preserve_data type: boolean required: false description: Preserve data during rollback usage: /rollback [target_version] [preserve_data] examples: - usage: /rollback v2.0.9 description: Rollback to specific version - usage: /rollback v2.0.9 true description: Rollback while preserving data quality_gates: - Target version validated - Data integrity preserved - Health checks passing post-rollback - All services operational related_commands:`

## Overview

Safe rollback command for reverting to previous stable versions.

## Parameters

### target_version - **Type**: string - **Required**: True - **Description**: Version to rollback to

### preserve_data - **Type**: boolean - **Required**: False - **Description**: Preserve data during

rollback

## Workflow

1. Validate target version 2. Backup current state 3. Execute rollback 4. Restore configuration 5.
  Validate health

## Examples

### Rollback to Previous

```bash
/rollback v2.0.9
```

Rollback to specific version

### Rollback with Data Preservation

```bash
/rollback v2.0.9 true
```

Rollback while preserving data

## Quality Gates

- Target version validated - Data integrity preserved - Health checks passing post-rollback - All
  services operational

## Best Practices

1. Always test rollback procedures 2. Document rollback reasons 3. Preserve data when possible 4.
  Communicate rollback to team 5. Investigate root cause

## Related Commands

- `/deploy` - Deployment command - `/health` - Health check

## Metadata

- **Created**: 2025-11-13 - **Wave**: 5 (Infrastructure & Operations Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
