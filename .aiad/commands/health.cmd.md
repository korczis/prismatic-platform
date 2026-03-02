# Health Check Command

**Execute comprehensive system health validation**

`command-spec yaml command-spec: id: health name: Health Check version: 1.0.0 description: Execute comprehensive system health validation category: infrastructure priority: P0 agent: health-monitoring-specialist parameters: - name: scope type: string required: false description: Health check scope (full/quick/targeted) - name: detailed type: boolean required: false description: Include detailed metrics usage: /health [scope] [detailed] examples: - usage: /health description: Execute quick system health check - usage: /health full true description: Comprehensive health check with detailed metrics - usage: /health targeted description: Check specific components quality_gates: - All critical services responding - Database connections healthy - Memory within limits - No critical errors related_commands:`

## Overview

Comprehensive health check command validating all system components.

## Parameters

### scope - **Type**: string - **Required**: False - **Description**: Health check scope

(full/quick/targeted)

### detailed - **Type**: boolean - **Required**: False - **Description**: Include detailed metrics

## Workflow

1. Check service availability 2. Validate database health 3. Monitor resource usage 4. Check error
  rates 5. Generate health report

## Examples

### Quick Health Check

```bash
/health

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Execute quick system health check

### Full Health Audit

```bash
/health full true
```

Comprehensive health check with detailed metrics

### Targeted Check

```bash
/health targeted
```

Check specific components

## Quality Gates

- All critical services responding - Database connections healthy - Memory within limits - No critical
  errors

## Best Practices

1. Run health checks regularly 2. Set up automated monitoring 3. Act on degraded health immediately
1. Track health trends 5. Document health baselines

## Related Commands

- `/deploy` - Deployment command - `/performance-profile` - Performance analysis

## Metadata

- **Created**: 2025-11-13 - **Wave**: 5 (Infrastructure & Operations Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
