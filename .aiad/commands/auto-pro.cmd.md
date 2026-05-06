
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

**MANDATORY FIRST ACTION** (binding for `/auto-pro`):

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


# /auto-pro - Professional Autonomous Development Command

**Command**: `/auto-pro` **Agent**: `autonomous-evolution-commander` **Category**: automation
**Priority**: critical

## Description

Professional-grade autonomous development with enhanced MENDEL genetic evolution, mycelial pattern
propagation, and comprehensive quality enforcement.

## Command Specification

`command-spec yaml command-spec: id: "auto-pro" name: "/auto-pro" version: "1.0.0" agent: "autonomous-evolution-commander" invocation: prefix: "/" argument_hint: "[MISSION] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "mission" position: 1 required: false type: "string" description: "Mission description for autonomous operation" options: - name: "--mendel" type: "boolean" default: true description: "Enable MENDEL genetic evolution" - name: "--mycelial" type: "boolean" default: true description: "Enable mycelial pattern propagation" - name: "--generations" type: "integer" default: 5 description: "Number of genetic generations" - name: "--quality-floor" type: "integer" default: 100 description: "Minimum quality score to maintain" metadata: category: "automation" priority: "critical" source: ".claude/commands/auto-pro.cmd.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **autonomous-evolution-commander** agent with professional enhancements: -
MENDEL genetic algorithm integration - Mycelial network pattern propagation - Multi-objective
fitness optimization - Cross-domain intelligence synthesis

## Parameters

- **$1** (mission): Mission description for autonomous operation

## Options

- `--mendel=true`: Enable MENDEL genetic evolution (default: true) - `--mycelial=true`: Enable
mycelial pattern propagation (default: true) - `--generations=N`: Number of genetic generations
(default: 5) - `--quality-floor=N`: Minimum quality score (default: 100)

## Usage Examples

```bash
# Professional autonomous evolution
/auto-pro

# With custom mission
/auto-pro "Optimize storage layer performance"

# Extended generations
/auto-pro --generations=10

# Without mycelial propagation
/auto-pro --mycelial=false

# Custom quality floor
/auto-pro --quality-floor=95

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Enhanced Features vs /auto

| Feature | /auto | /auto-pro | |---------|-------|-----------| | Evolution Cycles | 3 | 5+ | |
MENDEL Genetics | No | Yes | | Mycelial Network | No | Yes | | Quality Floor | 95 | 100 | |
Cross-Domain Intel | Limited | Full | | Fitness Optimization | Single | Multi-objective |

## Workflow

```
/auto-pro [mission]
    |
    v
PHASE 1: GENETIC INITIALIZATION
    - Initialize MENDEL population
    - Define fitness functions
    - Set evolution parameters
    |
    v
PHASE 2: MYCELIAL ANALYSIS
    - Connect to mycelial network
    - Discover cross-domain patterns
    - Aggregate collective intelligence
    |
    v
PHASE 3: EVOLUTION CYCLES
    - Selection based on fitness
    - Crossover for combination
    - Mutation for exploration
    - Verify quality floor
    |
    v
PHASE 4: PATTERN PROPAGATION
    - Propagate successful patterns
    - Update mycelial knowledge
    - Sync across domains
    |
    v
PHASE 5: VALIDATION & REPORT
    - Comprehensive testing
    - Quality gate verification
    - Evolution report generation
```

---

**Migration Information**: - **Source**: .claude/commands/auto-pro.cmd.md - **AIAD Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
