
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

**MANDATORY FIRST ACTION** (binding for `/issues`):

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


# /issues - Issue Tracking Command

**Command**: `/issues` **Agent**: `issue-tracking-specialist` **Category**: project_management
**Priority**: high

## Description

Intelligent issue tracking command for automatic extraction, management, and synchronization of
issues with external systems (GitHub, GitLab, Jira, Linear).

## Command Specification

`command-spec yaml command-spec: id: "issues" name: "/issues" version: "1.0.0" agent: "issue-tracking-specialist" invocation: prefix: "/" argument_hint: "[ACTION] [TARGET] [OPTIONS]" model: "claude-sonnet-4-20250514" tools: [Bash, Read, Write, Grep, Glob] parameters: - name: "action" position: 1 required: true type: "string" values: ["extract", "list", "start", "complete", "progress", "sync", "report"] description: "Action to perform" - name: "target" position: 2 required: false type: "string" description: "Issue ID, hierarchical ID, or file path" options: - name: "--status" type: "string" values: ["todo", "in_progress", "blocked", "review", "done"] description: "Filter by status" - name: "--priority" type: "string" values: ["p0", "p1", "p2", "p3"] description: "Filter by priority" - name: "--labels" type: "string" description: "Filter by labels (comma-separated)" - name: "--mode" type: "string" values: ["pattern", "llm", "hybrid"] default: "hybrid" description: "Extraction mode" metadata: category: "project_management" priority: "high" source: ".claude/commands/issues.cmd.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **issue-tracking-specialist** agent, which provides: - Issue extraction
from specifications - Hierarchical issue management - External system synchronization - Progress
tracking - Report generation

## Parameters

- **$1** (action): extract, list, start, complete, progress, sync, report - **$2** (target): Issue
ID, hierarchical ID, or file path

## Options

- `--status=STATUS`: Filter by status - `--priority=PRIORITY`: Filter by priority -
`--labels=LABELS`: Filter by labels - `--mode=MODE`: Extraction mode (pattern, llm, hybrid)

## Usage Examples

```bash
# Extract issues from spec
/issues extract path/to/specification.md

# List all issues
/issues list

# List in-progress issues
/issues list --status in_progress

# Start working on issue
/issues start L1.2.3

# Update progress
/issues progress L1.2.3 75

# Complete issue
/issues complete L1.2.3

# Sync to GitLab
/issues sync gitlab

# Generate report
/issues report

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Actions

### extract Extract issues from a file or text with pattern, LLM, or hybrid mode.

### list List issues with optional filters (status, priority, labels).

### start Begin work on an issue, updating status to in_progress.

### progress Update issue progress percentage (auto-completes at 100%).

### complete Mark issue as done with pre-completion checks.

### sync Synchronize issues with external system (github, gitlab, jira, linear).

### report Generate comprehensive issue tracking report.

## External System Sync

| System | Labels | Milestones | Assignees | |--------|--------|------------|-----------| | GitHub |
Yes | Yes | Yes | | GitLab | Yes (scoped) | Yes | Yes | | Jira | Projects | Sprints | Yes | | Linear
| Yes | Cycles | Yes |

## Integration

Triggers pipelines: - `issue-created.pipe` - After extraction - `issue-started.pipe` - On start -
`issue-completed.pipe` - On completion - `issue-blocked.pipe` - When blocked

---

**Migration Information**: - **Source**: .claude/commands/issues.cmd.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
