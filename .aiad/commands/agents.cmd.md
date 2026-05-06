
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 2
  max_agents: 4
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/agents`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (2) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 2 and 4 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /agents - Agent Discovery and Management Command

**Command**: `/agents` **Agent**: `agent-discovery-specialist` **Category**: orchestration
**Priority**: high

## Description

Discover, list, and manage the 258+ AIAD agents in the Prismatic Platform ecosystem with filtering,
search, and capability analysis.

## Command Specification

`command-spec yaml command-spec: id: "agents" name: "/agents" version: "1.0.0" agent: "agent-discovery-specialist" invocation: prefix: "/" argument_hint: "[ACTION] [FILTER or AGENT-ID]" model: "claude-sonnet-4-20250514" tools: [Read, Grep, Glob, Bash] parameters: - name: "action" position: 1 required: false type: "string" values: ["list", "search", "show", "capabilities", "status", "stats"] default: "list" description: "Action to perform" - name: "filter_or_id" position: 2 required: false type: "string" description: "Filter pattern or agent ID" metadata: category: "orchestration" priority: "high" source: ".claude/commands/agents.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **agent-discovery-specialist** agent, which provides: - Complete agent
registry access (258+ agents) - Domain-based filtering (OSINT, Storage, Web, Analytics, etc.) -
Capability matching for task requirements - Agent hierarchy visualization - Status and health
monitoring

## Parameters

- **$1** (action): list, search, show, capabilities, status, stats (default: list) - **$2**
(filter_or_id): Filter pattern for search or agent ID for show

## Usage Examples

```bash
# List all agents
/agents list

# Search agents by domain
/agents search osint

# Show specific agent details
/agents show intel-osint-specialist

# List agent capabilities
/agents capabilities storage

# Check agent status
/agents status

# Get agent statistics
/agents stats

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Output Format

```markdown
Agent Registry: 258 agents across 12 domains

SUPREME COMMAND (5 agents)
- supreme-commander
- prismatic-supreme-commander
- strategic-command
- tactical-command
- unified-orchestrator

OSINT OPERATIONS (45 agents)
- intel-osint-specialist
- multi-engine-osint-specialist
- [...]

STORAGE DOMAIN (32 agents)
- storage-core-architect
- database-core-specialist
- [...]
```

## Domain Categories

- Supreme Command - Strategic Planning - Tactical Operations - OSINT Intelligence - Storage &
Database - Web & Frontend - Analytics & Intelligence - Testing & QA - Documentation - DevOps & CI/CD
- Security - Performance

---

**Migration Information**: - **Source**: .claude/commands/agents.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
