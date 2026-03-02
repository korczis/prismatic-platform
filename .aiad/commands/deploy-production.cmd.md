# Deploy Production Command

**Safe production deployment with comprehensive validation and monitoring**

`command-spec yaml command-spec: id: deploy-production name: Deploy Production version: 1.0.0 description: Safe production deployment with comprehensive validation and monitoring category: infrastructure priority: P0 agent: deployment-commander parameters: - name: version type: string required: true description: Version to deploy - name: rollback_strategy type: string required: false description: Rollback strategy (auto/manual) usage: /deploy-production [version] [rollback_strategy] examples: - usage: /deploy-production v2.1.0 description: Deploy version to production with auto-rollback - usage: /deploy-production v2.1.0 manual description: Deploy with manual rollback control quality_gates: - All staging tests passed - Production health checks passing - Database migrations validated - Rollback tested and ready related_commands:`

## Overview

Production deployment command with enhanced safety checks and monitoring.

## Parameters

### version - **Type**: string - **Required**: True - **Description**: Version to deploy

### rollback_strategy - **Type**: string - **Required**: False - **Description**: Rollback strategy

(auto/manual)

## Workflow

1. Verify staging deployment 2. Execute production deployment 3. Monitor health metrics 4. Validate
  performance 5. Enable auto-rollback if needed

## Examples

### Production Deploy

```bash
/deploy-production v2.1.0

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Deploy version to production with auto-rollback

### Manual Rollback

```bash
/deploy-production v2.1.0 manual
```

Deploy with manual rollback control

## Quality Gates

- All staging tests passed - Production health checks passing - Database migrations validated -
  Rollback tested and ready

## Best Practices

1. Deploy during low-traffic windows 2. Monitor continuously for 24 hours 3. Have team on standby 4.
  Communicate with stakeholders 5. Document deployment notes

## Related Commands

- `/deploy` - General deployment command - `/rollback` - Rollback deployment - `/health` - Health
  check

## Metadata

- **Created**: 2025-11-13 - **Wave**: 5 (Infrastructure & Operations Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
