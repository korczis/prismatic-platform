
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

**MANDATORY FIRST ACTION** (binding for `/gitlab-sync`):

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


# /gitlab-sync Command

**Classification**: Strategic Milestone Integration
**Authority**: ARCHER SUPREME Strategic Intelligence
**Status**: Production Ready + Strategic Analysis (2026-01-28)
**Intelligence Coverage**: 20 milestones, 6 active projects, 102+ issues

---

## Command Specification

```command-spec yaml
id: "gitlab-sync"
name: "/gitlab-sync"
version: 1.0.0
classification: integration-command
agent: gitlab-issue-sync-specialist

parameters:
  - name: mode
    type: enum
    values: [sync, dry-run, status, list]
    default: sync
    description: Operation mode

  - name: filters
    type: object
    optional: true
    description: Filter issues by status, priority, labels

triggers:
  - slash-command: /gitlab-sync
  - cli: mix issues sync gitlab

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Purpose

**ENHANCED STRATEGIC INTELLIGENCE**: Synchronize GitLab milestones, issues, and strategic data with platform intelligence system. Provides comprehensive milestone analysis, critical path optimization, and phase-based execution planning with ARCHER SUPREME authority.

### Strategic Capabilities (NEW)
- **Milestone Intelligence**: 20 milestones with P0-P2 classification
- **Critical Path Analysis**: MVP Prismatic Perimeter → Czech Registry → AI Drift MVP
- **Phase-Based Planning**: 4-phase execution strategy (Emergency → Foundation → Feature → Integration)
- **Risk Assessment**: Continuous monitoring and mitigation for P0 security issues
- **Resource Allocation**: Strategic resource planning and optimization

## Usage

### Slash Command
```
/gitlab-sync                    # Full sync to GitLab
/gitlab-sync dry-run            # Preview changes
/gitlab-sync status             # Show sync status
/gitlab-sync list               # List synced issues

# STRATEGIC INTELLIGENCE COMMANDS (NEW)
/gitlab-sync analyze            # Strategic milestone analysis
/gitlab-sync critical-path      # Critical path identification
/gitlab-sync risk-assessment    # Risk evaluation and mitigation
/gitlab-sync plan-phases        # 4-phase execution planning
/gitlab-sync monitor            # Real-time milestone monitoring
```

### CLI Equivalent
```bash
mix issues sync gitlab          # Full sync
mix issues sync gitlab --dry-run # Preview
mix issues list                 # List all issues
```

## Workflow

1. **Load Issues**: Fetch all internal issues from tracker
2. **Filter**: Apply status/priority/label filters
3. **Map Labels**: Convert internal labels to GitLab scoped labels
4. **Translate State**: Convert 8-state to GitLab open/closed
5. **Sync**: Create/update/close issues on GitLab
6. **Report**: Display sync results

## Output

### Sync Mode
```
GitLab Issue Sync Complete
  Created: 3 issues
  Updated: 5 issues
  Closed: 1 issue
  Errors: 0
```

### Dry-Run Mode
```
GitLab Issue Sync (DRY RUN)
  Would create: 3 issues
  Would update: 5 issues
  Would close: 1 issue
```

### Status Mode
```
GitLab AutoSync Status
  Enabled: true
  Auto-sync: true
  Sync on completion: true
  Last sync: 2025-12-11 08:15:00
  Sync count: 42
  Error count: 0
```

## Configuration

Requires environment variables:
- `GITLAB_TOKEN` - GitLab Personal Access Token
- `GITLAB_PROJECT_ID` - Target project (e.g., korczis/prismatic-platform)
- `GITLAB_ENABLED` - Enable/disable integration
- `GITLAB_AUTO_SYNC` - Enable automatic sync

## Error Handling

- Non-blocking operation (doesn't stop on errors)
- Comprehensive logging
- Retry with exponential backoff
- Telemetry events emitted

## Related

### Agents (ENHANCED)
- **Primary**: `gitlab-strategic-coordinator` (SUPREME authority)
- **Intelligence**: `milestone-intelligence-analyst` (COMMAND authority)
- **Mapping**: `issue-dependency-mapper` (TACTICAL authority)
- **Sync**: `gitlab-api-synchronizer` (OPERATIONAL authority)
- **Planning**: `phase-execution-planner` (STRATEGIC authority)
- **Risk**: `risk-assessment-monitor` (INTELLIGENCE authority)
- **Legacy**: `gitlab-issue-sync-specialist` (Issue tracking)

### Documentation
- **Strategic Analysis**: `.claude/session-context/2026-01-28-archer-supreme-gitlab-milestone-strategic-analysis-session.md`
- **Agent Specifications**: `.claude/agents/gitlab/GITLAB_STRATEGIC_AGENTS.md`
- **Issue Tracking**: `docs/GITLAB_ISSUE_TRACKING.md`
- **CLAUDE.md Integration**: `CLAUDE.md#gitlab-milestone-strategic-intelligence`

### Workflows
- **Strategic Intelligence**: `gitlab-strategic-intelligence.workflow.md`
- **Legacy Sync**: `gitlab-sync-workflow`

---

**Authority**: ARCHER SUPREME
**Created**: 2025-12-11
**Status**: Production Ready

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
