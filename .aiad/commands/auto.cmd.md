
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 4
  max_agents: 8
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/auto`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (4) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 4 and 8 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /auto - Autonomous Development Command

**Command**: `/auto` **Agent**: `autonomous-evolution-commander` **Category**: automation
**Priority**: critical

## Description

Autonomous self-improving development command that automatically evolves and enhances the platform
through intelligent code analysis, improvement identification, and implementation.

## Command Specification

`command-spec yaml command-spec: id: "auto" name: "/auto" version: "1.0.0" agent: "autonomous-evolution-commander" invocation: prefix: "/" argument_hint: "[ACTION] [SCOPE] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "action" position: 1 required: false type: "string" values: ["evolve", "analyze", "improve", "status", "report"] default: "evolve" description: "Autonomous action to perform" - name: "scope" position: 2 required: false type: "string" description: "Scope of autonomous operation" options: - name: "--cycles" type: "integer" default: 3 description: "Number of evolution cycles" - name: "--dry-run" type: "boolean" default: false description: "Preview changes without applying" metadata: category: "automation" priority: "critical" source: ".claude/commands/auto.cmd.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **autonomous-evolution-commander** agent, which provides: - Autonomous code
improvement identification - Quality-preserving evolution cycles - Self-healing capabilities -
Intelligent pattern discovery - Continuous enhancement

## Parameters

- **$1** (action): evolve, analyze, improve, status, report (default: evolve) - **$2** (scope):
Scope of operation (module, app, platform)

## Options

- `--cycles=N`: Number of evolution cycles (default: 3) - `--dry-run`: Preview changes without
applying

## Usage Examples

```bash
# Start autonomous evolution (default)
/auto

# Evolve specific scope
/auto evolve apps/prismatic

# Analyze without making changes
/auto analyze --dry-run

# Check autonomous system status
/auto status

# Generate evolution report
/auto report

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Evolution Workflow

```
/auto evolve
    |
    v
PHASE 1: ANALYSIS
    - Scan codebase for improvement opportunities
    - Identify quality debt
    - Detect patterns and anti-patterns
    |
    v
PHASE 2: PLANNING
    - Prioritize improvements by impact
    - Create evolution roadmap
    - Estimate effort and risk
    |
    v
PHASE 3: IMPLEMENTATION
    - Apply safe improvements
    - Verify quality gates
    - Run tests
    |
    v
PHASE 4: VALIDATION
    - Confirm zero regressions
    - Update documentation
    - Log evolution metrics
```

## GitLab Issue Integration (v2.0)

The `/auto` command integrates with GitLab issues for autonomous development:

### GitLab-Driven Development Loop

```
/auto gitlab
    |
    v
PICK ISSUE (priority::critical > high > medium > low)
    |
    v
ANALYZE (read issue, classify, plan implementation)
    |
    v
IMPLEMENT (create branch auto/{iid}-{slug}, apply changes)
    |
    v
TEST (mix compile + mix test + mix check.doctrines)
    |
    v
COMMIT (conventional format + Refs: #NNN)
    |
    v
SYNC TO GITLAB (comment, update labels, optionally close)
    |
    v
LOOP -> pick next issue
```

### Dashboard

Real-time monitoring at `/hub/auto`:
- Current work item with phase indicator
- Queue of upcoming issues sorted by priority
- History of completed/failed items
- Real-time progress log
- Start/Stop/Pause controls

### API

```elixir
Prismatic.Auto.Coordinator.start_loop()    # Begin auto loop
Prismatic.Auto.Coordinator.stop_loop()     # Stop after current item
Prismatic.Auto.Coordinator.pause_loop()    # Pause after current item
Prismatic.Auto.Coordinator.get_state()     # Get full state
Prismatic.Auto.Coordinator.refresh_queue() # Re-fetch from GitLab
```

### Configuration

Requires `GITLAB_TOKEN` environment variable. Optional:
- `GITLAB_PROJECT_ID` (default: "korczis/prismatic-platform")

### Modules

- `Prismatic.Auto.Coordinator` - GenServer orchestrating the loop
- `Prismatic.Auto.Picker` - Fetches and ranks GitLab issues
- `Prismatic.Auto.Executor` - Analyze + test + validate
- `Prismatic.Auto.Committer` - Git operations with GITL compliance
- `Prismatic.Auto.GitLabSync` - Writeback to GitLab issues
- `Prismatic.Auto.WorkItem` - Struct + state machine
- `Prismatic.Auto.Supervisor` - OTP supervision

## Quality Preservation

- Maintains quality score via doctrine checks
- Zero regression policy - tests must pass before commit
- Automatic rollback on failures
- GITL doctrine compliance (all commits reference issues)
- TACH compliance (test coverage for changed modules)

---

**Migration Information**: - **Source**: .claude/commands/auto.cmd.md - **AIAD Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
