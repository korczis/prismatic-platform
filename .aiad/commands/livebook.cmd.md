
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

**MANDATORY FIRST ACTION** (binding for `/livebook`):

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


# /livebook - Livebook Development Environment Command

**Command**: `/livebook` **Agent**: `livebook-coordinator` **Category**: development **Priority**:
medium

## Description

Launch and manage Livebook development environment for interactive Elixir development and tactical
operations.

## Command Specification

`command-spec yaml command-spec: id: "livebook" name: "/livebook" version: "1.0.0" agent: "livebook-coordinator" invocation: prefix: "/" argument_hint: "[ACTION] [LIVEBOOK-NAME]" model: "claude-sonnet-4-20250514" tools: [Bash, Read, Write, Edit] parameters: - name: "action" position: 1 required: false type: "string" values: ["start", "stop", "open", "create", "list"] default: "list" description: "Livebook action to perform" - name: "livebook_name" position: 2 required: false type: "string" description: "Specific livebook name" options: - name: "--port" type: "integer" default: 8080 description: "Port for Livebook server" - name: "--template" type: "string" description: "Template for new livebook" metadata: category: "development" priority: "medium" source: ".claude/commands/livebook.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **livebook-coordinator** agent, which provides: - Livebook server
management - Interactive notebook creation - Template-based livebook generation - Connection to live
Elixir systems

## Parameters

- **$1** (action): start, stop, open, create, list (default: list) - **$2** (livebook_name):
Specific livebook name

## Options

- `--port=PORT`: Port for Livebook server (default: 8080) - `--template=TEMPLATE`: Template for new
livebook

## Usage Examples

```bash
# List available livebooks
/livebook list

# Start Livebook server
/livebook start

# Stop Livebook server
/livebook stop

# Open specific livebook
/livebook open ghost-recon-osint

# Create new livebook from template
/livebook create my-investigation --template osint

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Tactical Livebook Library

| Livebook | Description | |----------|-------------| | ghost-recon-osint | OSINT intelligence
operations | | prismatic-connect | Connect to live Elixir systems | | performance-siege | System
performance testing | | migration-ops | Legacy system migration tools |

## Actions

### start Start Livebook server with optional port configuration.

```bash
/livebook start
# Starts at http://localhost:8080
```

### stop Stop running Livebook server.

### open Open specific livebook or Livebook home interface.

### create Create new livebook from template.

### list List available tactical livebooks.

## Livebook Templates

- **osint**: OSINT investigation template - **performance**: Performance testing template -
**migration**: Data migration template - **storage**: Storage adapter testing template

## Integration

- Connects to running Prismatic nodes - Access to platform modules and data - Real-time
experimentation - Interactive debugging

---

**Migration Information**: - **Source**: .claude/commands/livebook.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
