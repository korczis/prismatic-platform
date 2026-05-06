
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

**MANDATORY FIRST ACTION** (binding for `/connect`):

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


# /connect - Multi-Instance Coordination Command

**Command**: `/connect` **Agent**: `mcp-coordination-specialist` **Category**: coordination
**Priority**: high

## Description

Connect and coordinate multiple Claude Code instances for parallel development operations using MCP
protocol and blackboard coordination.

## Command Specification

`command-spec yaml command-spec: id: "connect" name: "/connect" version: "1.0.0" agent: "mcp-coordination-specialist" invocation: prefix: "/" argument_hint: "[ACTION] [INSTANCE-ID or OPTIONS]" model: "claude-sonnet-4-20250514" tools: [Bash, Read, Write, Grep] parameters: - name: "action" position: 1 required: false type: "string" values: ["status", "list", "join", "leave", "broadcast", "sync"] default: "status" description: "Connection action to perform" - name: "instance_id" position: 2 required: false type: "string" description: "Target instance ID for join/leave/broadcast" options: - name: "--role" type: "string" values: ["coordinator", "worker", "observer"] default: "worker" description: "Role in multi-instance coordination" metadata: category: "coordination" priority: "high" source: ".claude/commands/connect.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **mcp-coordination-specialist** agent, which provides: - Multi-instance
coordination via MCP protocol - Blackboard-based shared state management - Role-based coordination
(coordinator/worker/observer) - Real-time synchronization - Conflict resolution

## Parameters

- **$1** (action): status, list, join, leave, broadcast, sync (default: status) - **$2**
(instance_id): Target instance ID

## Options

- `--role=ROLE`: Role in coordination (coordinator, worker, observer)

## Usage Examples

```bash
# Check coordination status
/connect status

# List active instances
/connect list

# Join as worker
/connect join --role worker

# Join as coordinator
/connect join --role coordinator

# Broadcast message to all instances
/connect broadcast "Starting integration phase"

# Sync state with all instances
/connect sync

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Coordination Architecture

```
MCP COORDINATION NETWORK
========================

Coordinator Instance
    |
    +-- Blackboard (Shared State)
    |   |
    |   +-- Active Tasks
    |   +-- Instance Registry
    |   +-- Sync State
    |   +-- Messages
    |
    +-- Worker Instance 1
    |   |
    |   +-- Local State
    |   +-- Task Queue
    |
    +-- Worker Instance 2
    |   |
    |   +-- Local State
    |   +-- Task Queue
    |
    +-- Observer Instance
        |
        +-- Read-only Access
```

## Status Output

```
MULTI-INSTANCE COORDINATION STATUS
==================================

This Instance:
  ID: claude-instance-a7b3
  Role: worker
  Status: connected

Connected Instances: 3
  - claude-instance-f2c1 (coordinator) [active]
  - claude-instance-a7b3 (worker) [active] <- YOU
  - claude-instance-e9d4 (worker) [active]

Blackboard:
  Active Tasks: 5
  Pending Sync: 0
  Last Sync: 2 seconds ago

Health: EXCELLENT
```

## Multi-Instance Workflows

1. **Launch instances**: `./scripts/dev/launch-multi-claude.sh` 2. **Join coordination**: `/connect
join --role worker` 3. **Check status**: `/connect status` 4. **Coordinate work**: Via blackboard
and broadcasts 5. **Sync state**: `/connect sync`

---

**Migration Information**: - **Source**: .claude/commands/connect.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
