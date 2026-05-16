
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/deploy`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# Deploy Command

**Deploy application to target environment with health validation**

`command-spec yaml command-spec: id: deploy name: Deploy version: 1.0.0 description: Deploy application to target environment with health validation category: infrastructure priority: P0 agent: deployment-commander parameters: - name: environment type: string required: true description: Target environment (staging/production) - name: version type: string required: false description: Version to deploy (default: latest) - name: strategy type: string required: false description: Deployment strategy (rolling/blue-green/canary) usage: /deploy [environment] [version] [strategy] examples: - usage: /deploy staging description: Deploy latest version to staging environment - usage: /deploy production v2.1.0 description: Deploy specific version to production - usage: /deploy production latest canary description: Deploy using canary strategy quality_gates: - All pre-deployment checks pass - Health validation successful - Zero deployment errors - Rollback capability verified related_commands:`

## Overview

The deploy command orchestrates safe application deployment to any environment with comprehensive
health validation and automatic rollback capabilities.

## Parameters

### environment - **Type**: string - **Required**: True - **Description**: Target environment

(staging/production)

### version - **Type**: string - **Required**: False - **Description**: Version to deploy (default:

latest)

### strategy - **Type**: string - **Required**: False - **Description**: Deployment strategy

(rolling/blue-green/canary)

## Workflow

1. Pre-deployment validation 2. Database migrations 3. Application deployment 4. Health check execution
  5. Post-deployment monitoring

## Examples

### Deploy to Staging

```bash
/deploy staging

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Deploy latest version to staging environment

### Deploy Specific Version

```bash
/deploy production v2.1.0
```

Deploy specific version to production

### Canary Deployment

```bash
/deploy production latest canary
```

Deploy using canary strategy

## Quality Gates

- All pre-deployment checks pass - Health validation successful - Zero deployment errors - Rollback
  capability verified

## Best Practices

1. Always deploy to staging first 2. Verify health checks before production 3. Use canary deployments
  for critical changes 4. Monitor metrics post-deployment 5. Have rollback plan ready

## Related Commands

- `/rollback` - Rollback failed deployment - `/health` - Check system health - `/deploy-production`
- Production deployment shortcut

## Metadata

- **Created**: 2025-11-13 - **Wave**: 5 (Infrastructure & Operations Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
