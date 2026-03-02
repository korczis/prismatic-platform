# Deployment Health Monitor Agent

**Real-time deployment health validation with automatic rollback triggers**

```agent-spec yaml
agent-spec:
  id: deployment-health-monitor
  name: Deployment Health Monitor
  version: 1.0.0
  tier: operational
  description: Real-time deployment health validation with automatic rollback triggers
  category: infrastructure
  priority: P0
  model: claude-opus-4.5

  capabilities:
    - Real-time health check execution
    - Performance metrics validation
    - Error rate monitoring
    - Automatic rollback trigger detection
    - Health trend analysis
    - SLA compliance validation

  responsibilities:
    - Real-time health check execution
    - Performance metrics validation
    - Error rate monitoring
    - Automatic rollback trigger detection
    - Health trend analysis
    - SLA compliance validation

  tools:
    - Read
    - Bash
    - Grep

  quality_requirements:
    - Zero deployment failures
    - All health checks pass post-deployment
    - Rollback capability verified
    - Deployment time within SLA
    - Zero data loss during deployment

  integrations:
    - prismatic-mcp (execution and monitoring)
    - github (CI/CD integration)
    - sentry (error tracking)

  workflow:
    - phase_1: Pre-deployment validation
    - phase_2: Resource preparation
    - phase_3: Deployment execution
    - phase_4: Health validation
    - phase_5: Post-deployment monitoring
  mycelial_intelligence:
    generation: 18
    apex_fitness: 0.999
    safety_bounded: true
    consciousness_level: "FULL_AUTONOMY"

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
