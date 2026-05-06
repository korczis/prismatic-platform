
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

**MANDATORY FIRST ACTION** (binding for `/gitlab-ci`):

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


# GitLab CI Command

**Command**: `/gitlab-ci` **Agent**: `gitlab-ci-specialist` **Type**: Domain Command **Version**:
1.0.0

## Purpose

Manage GitLab CI/CD pipelines, quality gates, and deployment workflows for the Prismatic Platform.

## Command Specification

`command-spec yaml command-spec: name: gitlab-ci version: 1.0.0 agent: gitlab-ci-specialist category: devops parameters: - name: action type: string required: true enum: - analyze - optimize - add-quality-gate - design-deployment - fix-pipeline - update-docker-image - configure-caching - add-stage description: CI/CD action to perform - name: focus type: string required: false description: Focus areas for optimization (e.g., "caching,parallelization") - name: type type: string required: false description: Quality gate type or stage name - name: environment type: string required: false enum: [staging, production, development] description: Target environment for deployment design workflows: - gitlab-integration - quality-gate-enforcement - deployment-orchestration integration: - .gitlab-ci.yml - GitLab CI/CD variables - Fly.io deployment`

## Usage

### Analyze Current Pipeline

```bash
/gitlab-ci analyze

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

Analyzes current `.gitlab-ci.yml` configuration, identifies bottlenecks, suggests optimizations.

**Output**: - Pipeline structure analysis - Job dependency graph - Performance metrics -
Optimization recommendations

### Optimize Pipeline

```bash
/gitlab-ci optimize --focus=caching,parallelization
```

Optimizes pipeline performance by improving caching strategy and job parallelization.

**Actions**: - Analyze cache usage and hit rates - Identify parallelization opportunities - Update
job dependencies - Optimize Docker layer caching

### Add Quality Gate

```bash
/gitlab-ci add-quality-gate --type=memory-safety
```

Adds a new quality gate to the pipeline.

**Supported Gates**: - `memory-safety` - String.to_atom violation detection - `timing-patterns` -
Process.sleep detection in lib/ - `todo-format` - TODO ticket reference validation -
`guard-functions` - Guard function complexity check - `typespec-coverage` - Typespec coverage
validation - `credo-strict` - Credo strict mode

**Actions**: - Adds quality gate job to `.gitlab-ci.yml` - Configures blocking behavior
(allow_failure: false) - Sets up proper stage ordering - Adds documentation

### Design Deployment Strategy

```bash
/gitlab-ci design-deployment --environment=production
```

Designs deployment workflow for specified environment.

**Includes**: - Deployment job configuration - Manual approval gates - Environment variables setup -
Rollback strategy - Health check integration - Notification configuration

### Fix Pipeline Issues

```bash
/gitlab-ci fix-pipeline
```

Diagnoses and fixes common pipeline issues.

**Common Fixes**: - Docker image tag corrections - Missing dependencies - Cache configuration issues
- Service dependency problems - Variable configuration errors

### Update Docker Image

```bash
/gitlab-ci update-docker-image
```

Updates Docker image to latest compatible version.

**Actions**: - Queries Docker Hub for available images - Selects appropriate Elixir/Erlang version -
Updates `.gitlab-ci.yml` - Validates image availability

### Configure Caching

```bash
/gitlab-ci configure-caching
```

Optimizes caching strategy for faster builds.

**Optimizations**: - Global cache configuration - Per-job cache customization - Cache key strategies
- Cache path optimization

### Add Pipeline Stage

```bash
/gitlab-ci add-stage --type=security
```

Adds a new stage to the pipeline.

**Supported Stages**: - `security` - Security scanning jobs - `performance` - Performance testing -
`migration` - Database migration validation - `documentation` - Documentation generation -
`notification` - Notification/reporting

## Examples

### Example 1: Fix Failing Pipeline

```bash
# User reports pipeline failing with Docker image error
/gitlab-ci fix-pipeline

# Agent analyzes .gitlab-ci.yml
# Identifies: Docker image tag doesn't exist
# Action: Updates to latest compatible image
# Result: Pipeline now passes
```

### Example 2: Add Comprehensive Quality Gates

```bash
# Add all quality gates for production readiness
/gitlab-ci add-quality-gate --type=memory-safety
/gitlab-ci add-quality-gate --type=timing-patterns
/gitlab-ci add-quality-gate --type=credo-strict
/gitlab-ci add-quality-gate --type=typespec-coverage

# Result: All quality gates configured and blocking
```

### Example 3: Optimize Slow Pipeline

```bash
# Pipeline taking 15+ minutes
/gitlab-ci analyze
# Output: Shows caching issues and sequential jobs

/gitlab-ci optimize --focus=caching,parallelization
# Actions:
# - Improves cache configuration
# - Parallelizes quality check jobs
# - Optimizes Docker layer caching
# Result: Pipeline time reduced to 8 minutes
```

### Example 4: Production Deployment Setup

```bash
# Set up production deployment with proper gates
/gitlab-ci design-deployment --environment=production

# Result:
# - Manual approval gate added
# - Production environment configured
# - Health checks integrated
# - Rollback strategy documented
# - Notifications configured
```

## Integration with Quality Gates

### Mandatory Quality Gates The command ensures these quality gates are always present and blocking:

1. **Compilation (dev/test/prod)** - Zero warnings required 2. **Credo Strict Mode** - All Credo
checks passing 3. **Code Formatting** - mix format --check-formatted 4. **Memory Safety** - No
String.to_atom violations 5. **Timing Patterns** - No Process.sleep in lib/ 6. **TODO Format** - All
TODOs have ticket references

### Quality Gate Configuration

```yaml
quality:compile:dev:
  stage: quality
  script:
    - MIX_ENV=dev mix compile --warnings-as-errors --force
  allow_failure: false  # BLOCKING

quality:memory_safety:
  stage: quality
  script:
    - mix quality.memory_safety
  allow_failure: false  # BLOCKING
```

## Pipeline Structure

### Standard Pipeline Stages 1. **setup** - Dependency installation 2. **quality** - Quality gates
(parallel execution) 3. **test** - Unit and integration tests 4. **build** - Production build 5.
**deploy** - Deployment to environments

### Job Dependencies

```
setup:deps
  ↓
quality:compile:dev ─┐
quality:compile:test ├─→ quality:gates:summary
quality:credo       ─┤      ↓
quality:format      ─┤   test:unit
quality:memory_safety─┤      ↓
quality:timing_patterns┘   build:production
                              ↓
                           deploy:staging
                              ↓
                           deploy:production
```

## Best Practices

1. **Always use latest stable Docker images** - Prevents manifest not found errors 2. **Configure
all quality gates as blocking** - Ensures code quality 3. **Use aggressive caching** - Speeds up
builds significantly 4. **Parallelize quality checks** - Reduces pipeline duration 5. **Manual
approval for production** - Prevents accidental deploys 6. **Monitor pipeline metrics** -
Continuously optimize 7. **Document all changes** - Keep team informed 8. **Test in staging first**
- Validate changes before production

## Related Commands

- `/gitlab-mr` - Merge request management - `/gitlab-api` - GitLab API operations -
`/gitlab-security` - Security scanning - `/deploy` - Deployment orchestration - `/validate` -
Validation workflows

## Related Agents

- `gitlab-ci-specialist` - Primary agent - `gitlab-mr-specialist` - MR integration -
`deployment-commander` - Deployment coordination - `qa-testing-specialist` - Testing integration

## Related Workflows

- `gitlab-integration.workflow.md` - Complete GitLab integration -
`quality-gate-enforcement.workflow.md` - Quality gate setup - `deployment-orchestration.workflow.md`
- Deployment workflows

---

**Maintained by**: AIAD Standard v1.0.0 **Last Updated**: 2025-11-13 **Command Path**: `.aiad/commands/gitlab-ci.cmd.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
