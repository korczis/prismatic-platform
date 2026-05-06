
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

**MANDATORY FIRST ACTION** (binding for `/reconnaissance`):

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


# /reconnaissance - Command Specification

**Command**: `/reconnaissance` **Agent**: `code-reconnaissance-specialist` **Category**: development
**Priority**: high

## Description

Code reconnaissance and quality intelligence gathering with AI-enhanced TODO injection for optimal
AIAD workflows

## Command Specification

`command-spec yaml command-spec: id: "reconnaissance" name: "/reconnaissance" version: "1.0.0" agent: "code-reconnaissance-specialist" invocation: prefix: "/" argument_hint: "[OPTIONS] [SCOPE]" model: "sonnet" tools: [Read, Write, Edit, Bash, Grep, Glob, Task] parameters: - name: "options" position: 1 required: false type: "string" description: "Analysis options (--priority, --categories, --format, etc.)" - name: "scope" position: 2 required: false type: "string" description: "Target scope for reconnaissance (directory or file pattern)" metadata: category: "development" priority: "high" source: ".claude/commands/reconnaissance.md" migrated_at: "2025-11-13T00:00:00Z" migration_tool: "archer-supreme-manual" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **code-reconnaissance-specialist** agent, which provides: - Comprehensive
codebase intelligence gathering - AI-enhanced TODO injection - Quality metrics and analysis - AIAD
workflow integration

## Parameters

- **$1** (options): (optional) Analysis options like --priority, --categories, --format - **$2**
(scope): (optional) Target directory or file pattern for reconnaissance

## Usage Examples

```bash
# Basic reconnaissance mission
/reconnaissance

# High-priority security and performance scan
/reconnaissance --priority high --categories security,performance,antipattern

# Generate AI-enhanced TODOs for critical issues
/reconnaissance --inject-todos --priority critical

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Original Documentation

# /reconnaissance - Code Reconnaissance & Quality Intelligence

**Category**: Development Quality **Priority**: High **Authority**: Tactical Intelligence

Comprehensive codebase reconnaissance and quality intelligence gathering with AI-enhanced TODO
injection for optimal AIAD workflows.

[See full documentation in .claude/commands/reconnaissance.md]

---

**Migration Information**: - **Source**: .claude/commands/reconnaissance.md - **Migrated**:
2025-11-13T00:00:00Z - **Tool**: ARCHER SUPREME Manual Migration (Wave 3) - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
