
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

**MANDATORY FIRST ACTION** (binding for `/deploy-unified`):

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


# /deploy-unified - Unified Deployment Control Center

**Command**: `/deploy-unified`
**Version**: 1.0.0
**Agent**: deployment-coordinator
**Authority**: SUPREME COMMAND + PRODUCTION SAFETY
**Classification**: DEPLOYMENT INFRASTRUCTURE

## Command Specification

```yaml
command-spec:
  id: deploy-unified
  name: Unified Deployment Control Center
  version: 1.0.0
  description: Safe, validated, traceable deployment for all environments

  agent: deployment-coordinator
  authority: supreme_command
  classification: deployment_infrastructure

  invocations:
    - /deploy
    - /deploy-unified
    - mix deploy
    - mix deploy.staging
    - mix deploy.production
    - ./scripts/deploy.sh

  parameters:
    - name: environment
      type: enum
      required: false
      default: status
      values: [status, staging, production, rollback, logs, ssh, health, config]
      description: Deployment command or target environment

    - name: target
      type: enum
      required: false
      values: [staging, production]
      description: Target for rollback, logs, ssh, health commands

    - name: dry_run
      type: boolean
      required: false
      default: false
      description: Show what would be done without executing

    - name: skip_quality
      type: boolean
      required: false
      default: false
      description: Skip quality gates (dangerous! requires explicit confirmation)

    - name: force
      type: boolean
      required: false
      default: false
      description: Skip confirmation prompts

    - name: verbose
      type: boolean
      required: false
      default: false
      description: Show detailed output

  capabilities:
    - multi_environment_deployment
    - quality_gate_integration
    - automatic_health_checks
    - emergency_rollback
    - deployment_tracing

  safety_gates:
    - clean_working_directory
    - quality_gates_pass
    - production_confirmation
    - post_deploy_health_check
    - rollback_preparation

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Core Mission

**ORCHESTRATE** safe deployments across all environments with mandatory quality gates, health checks, and traceable rollback capability. One command for all deployment scenarios.

## Usage Examples

### Status Check

```bash
# Show deployment status for all environments
/deploy-unified status
mix deploy.status
./scripts/deploy.sh status
```

### Staging Deployment

```bash
# Deploy to staging
/deploy-unified staging
mix deploy.staging
./scripts/deploy.sh staging

# Quick staging deploy (skip prompts)
/deploy-unified staging --force
./scripts/deploy.sh staging --force
```

### Production Deployment

```bash
# Deploy to production (with safety gates)
/deploy-unified production
mix deploy.production
./scripts/deploy.sh production

# See what production deploy would do
/deploy-unified production --dry-run
./scripts/deploy.sh production --dry-run
```

### Emergency Rollback

```bash
# Rollback staging
/deploy-unified rollback staging
mix deploy.rollback staging
./scripts/deploy.sh rollback staging

# Rollback production (with confirmation)
/deploy-unified rollback production
./scripts/deploy.sh rollback production
```

### Monitoring

```bash
# Stream logs from staging
/deploy-unified logs staging
mix deploy.logs staging
./scripts/deploy.sh logs staging

# Health check
/deploy-unified health production
mix deploy.health production
./scripts/deploy.sh health production
```

## Safety Framework

### Pre-Deployment Validation

1. **Clean Working Directory**: No uncommitted changes
2. **Quality Gates**: All quality checks must pass
3. **Production Confirmation**: Explicit "yes" required for production
4. **Dry-Run Preview**: Available for all operations

### Post-Deployment Validation

1. **Health Check**: Automatic health endpoint verification
2. **Rollback Readiness**: Previous version always available
3. **Failure Detection**: Automatic failure detection and alerting

### Environment Protection

| Environment | Confirmation | Quality Gates | Health Check |
|-------------|:------------:|:-------------:|:------------:|
| staging | No | Yes | Yes |
| production | YES | Yes | Yes (10s) |
| rollback | Yes* | No | Yes |

*Production rollback always requires confirmation

## Integration Points

### Mix Tasks

```elixir
# Status
mix deploy
mix deploy.status

# Deploy
mix deploy.staging
mix deploy.production

# Rollback
mix deploy.rollback [env]

# Monitoring
mix deploy.logs [env]
mix deploy.health [env]
```

### Shell Scripts

```bash
# Direct execution
./scripts/deploy.sh [command] [options]
```

### Quality Gates Integration

Before any deployment:
```bash
# Automatic quality validation
./scripts/quality.sh pre-commit
mix quality.gates --quick
```

### CI/CD Pipeline

```yaml
# .gitlab-ci.yml
deploy_staging:
  script:
    - ./scripts/deploy.sh staging --force
  environment:
    name: staging
    url: https://prismatic-staging.fly.dev

deploy_production:
  script:
    - ./scripts/deploy.sh production --force
  environment:
    name: production
    url: https://prismatic-prod.fly.dev
  when: manual
```

## Deployment Targets

### Fly.io Configuration

| Environment | App Name | Config |
|-------------|----------|--------|
| Staging | prismatic-staging | fly.staging.toml |
| Production | prismatic | fly.toml |

### URLs

- **Staging**: https://prismatic-staging.fly.dev
- **Production**: https://prismatic-prod.fly.dev
- **Health Endpoint**: /health

## Exit Codes

- **0**: Deployment successful, health check passed
- **1**: Deployment failed or health check failed

---

**Authority**: ARCHER SUPREME | **Domain**: Deployment Infrastructure | **Mission**: Safe, Validated, Traceable Deployments

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
