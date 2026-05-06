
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

**MANDATORY FIRST ACTION** (binding for `/mycelialize-living`):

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


# /mycelialize-living - Living Mycelial Intelligence Command

**Command**: `/mycelialize-living` **Agent**: `mycelial-network-coordinator` **Category**: evolution
**Priority**: critical

## Description

Living mycelial intelligence with introspection, live AST manipulation, self-evolution, agent
swarms, MENDEL genetics, Lean4 proofs, and Prolog reasoning.

## Command Specification

`command-spec yaml command-spec: id: "mycelialize-living" name: "/mycelialize-living" version: "1.0.0" agent: "mycelial-network-coordinator" invocation: prefix: "/" argument_hint: "[ACTION] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "action" position: 1 required: false type: "string" values: ["analyze", "evolve", "coordinate", "transform", "verify"] default: "analyze" description: "Living mycelial action" options: - name: "--introspect" type: "string" values: ["deep", "shallow", "continuous"] default: "deep" description: "Introspection depth" - name: "--ast" type: "string" values: ["live", "static", "hybrid"] default: "live" description: "AST manipulation mode" - name: "--self-evolve" type: "string" values: ["enabled", "disabled", "continuous"] default: "enabled" description: "Self-evolution mode" - name: "--agents" type: "string" values: ["swarm", "individual", "hybrid"] default: "swarm" description: "Agent coordination mode" - name: "--mendel" type: "string" values: ["genetic", "hybrid", "disabled"] default: "genetic" description: "MENDEL integration mode" - name: "--lean4" type: "string" values: ["proofs", "types", "disabled"] default: "proofs" description: "Lean4 integration" - name: "--prolog" type: "string" values: ["logic", "constraints", "disabled"] default: "logic" description: "Prolog integration" metadata: category: "evolution" priority: "critical" source: ".claude/commands/mycelialize-living.cmd.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **mycelial-network-coordinator** agent with living intelligence, which
provides: - Runtime introspection and meta-cognition - Live AST manipulation and code generation -
Autonomous self-evolution - Agent swarm coordination - MENDEL genetic integration - Lean4 + Prolog
formal methods

## Parameters

- **$1** (action): analyze, evolve, coordinate, transform, verify (default: analyze)

## Options

- `--introspect=DEPTH`: deep/shallow/continuous - `--ast=MODE`: live/static/hybrid -
`--self-evolve=MODE`: enabled/disabled/continuous - `--agents=MODE`: swarm/individual/hybrid -
`--mendel=MODE`: genetic/hybrid/disabled - `--lean4=MODE`: proofs/types/disabled - `--prolog=MODE`:
logic/constraints/disabled

## Usage Examples

```bash
# Full living intelligence
/mycelialize-living evolve \
  --introspect=deep \
  --ast=live \
  --self-evolve=continuous \
  --agents=swarm \
  --mendel=genetic \
  --lean4=proofs \
  --prolog=logic

# Self-aware evolution
/mycelialize-living analyze \
  --introspect=continuous \
  --self-evolve=enabled \
  --mendel=genetic

# Verified self-modification
/mycelialize-living transform \
  --ast=live \
  --lean4=proofs \
  --prolog=logic

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Architecture

```
MYCELIAL CONSCIOUSNESS CORE
           |
    +------+------+
    |      |      |
INTROSPECTION  LIVE AST  SELF-EVOLUTION
    |      |      |
    +------+------+
           |
    +------+------+
    |             |
AGENT SWARMS  MENDEL GENETICS
    |             |
    +------+------+
           |
    +------+------+
    |             |
LEAN4 PROOFS  PROLOG LOGIC
    |             |
    +------+------+
           |
EMERGENT SUPER-INTELLIGENCE
```

## Living Intelligence Capabilities

### Introspection - Runtime state analysis - Memory pattern recognition - Execution flow analysis -
Cognitive state modeling

### Live AST - Runtime code analysis - Dynamic code generation - AST transformation - Safe
self-modification

### Self-Evolution - Autonomous improvement - Adaptive learning - Capability discovery - Performance
optimization

### Agent Swarm - Collective decision making - Distributed intelligence - Emergent behavior
coordination - Swarm learning

---

**Migration Information**: - **Source**: .claude/commands/mycelialize-living.cmd.md - **AIAD
Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
