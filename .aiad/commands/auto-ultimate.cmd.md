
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

**MANDATORY FIRST ACTION** (binding for `/auto-ultimate`):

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


# /auto-ultimate - Ultimate Autonomous Development Command

**Command**: `/auto-ultimate` **Agent**: `autonomous-evolution-commander` **Category**: automation
**Priority**: critical

## Description

Ultimate autonomous development with full integration of MENDEL genetics, mycelial intelligence,
Lean4 formal verification, and Prolog logical reasoning for mathematically proven evolution.

## Command Specification

`command-spec yaml command-spec: id: "auto-ultimate" name: "/auto-ultimate" version: "1.0.0" agent: "autonomous-evolution-commander" invocation: prefix: "/" argument_hint: "[MISSION] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "mission" position: 1 required: false type: "string" description: "Mission description for ultimate autonomous operation" options: - name: "--mendel" type: "boolean" default: true description: "Enable MENDEL genetic evolution" - name: "--mycelial" type: "boolean" default: true description: "Enable mycelial pattern propagation" - name: "--lean4" type: "boolean" default: true description: "Enable Lean4 formal verification" - name: "--prolog" type: "boolean" default: true description: "Enable Prolog logical reasoning" - name: "--generations" type: "integer" default: 10 description: "Number of genetic generations" - name: "--proofs" type: "string" default: "verified" values: ["verified", "generated", "cached"] description: "Proof verification level" metadata: category: "automation" priority: "critical" source: ".claude/commands/auto-ultimate.cmd.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **autonomous-evolution-commander** agent with ultimate capabilities: -
MENDEL genetic algorithm (multi-objective optimization) - Mycelial network (collective intelligence)
- Lean4 theorem proving (formal correctness) - Prolog inference engine (logical reasoning) -
Machine-checkable proof certificates

## Parameters

- **$1** (mission): Mission description for ultimate autonomous operation

## Options

- `--mendel=true`: Enable MENDEL genetic evolution - `--mycelial=true`: Enable mycelial pattern
propagation - `--lean4=true`: Enable Lean4 formal verification - `--prolog=true`: Enable Prolog
logical reasoning - `--generations=N`: Number of genetic generations (default: 10) -
`--proofs=level`: Proof verification level (verified/generated/cached)

## Usage Examples

```bash
# Ultimate autonomous evolution
/auto-ultimate

# With mission description
/auto-ultimate "Achieve 100% type safety across platform"

# Full formal verification
/auto-ultimate --lean4=true --prolog=true --proofs=verified

# Extended evolution
/auto-ultimate --generations=20

# Selective features
/auto-ultimate --lean4=true --mycelial=false

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Comparison Matrix

| Feature | /auto | /auto-pro | /auto-ultimate | |---------|-------|-----------|----------------| |
Evolution Cycles | 3 | 5 | 10+ | | MENDEL Genetics | No | Yes | Yes | | Mycelial Network | No | Yes
| Yes | | Lean4 Proofs | No | No | Yes | | Prolog Reasoning | No | No | Yes | | Quality Floor | 95 |
100 | 100 | | Proof Certificates | No | No | Yes | | Formal Verification | No | Partial | Full |

## Ultimate Workflow

```
/auto-ultimate [mission]
    |
    v
PHASE 1: FORMAL FOUNDATION
    - Load Lean4 type system
    - Initialize Prolog knowledge base
    - Define formal properties
    |
    v
PHASE 2: GENETIC + MYCELIAL INIT
    - Initialize MENDEL population
    - Connect to mycelial network
    - Synthesize collective intelligence
    |
    v
PHASE 3: VERIFIED EVOLUTION
    - Genetic operations with proofs
    - Lean4 verification per generation
    - Prolog constraint satisfaction
    |
    v
PHASE 4: PROVEN PROPAGATION
    - Propagate with correctness certificates
    - Machine-checkable proofs
    - Cross-domain verification
    |
    v
PHASE 5: ULTIMATE VALIDATION
    - Formal proof compilation
    - 100% quality verification
    - Evolution proof certificates
```

## Formal Verification Output

```lean4
-- Pattern soundness theorem
theorem evolution_preserves_semantics
  (p : Pattern) (g : Generation) :
  semantics (evolve p g) = semantics p := by
  induction g with
  | zero => simp [evolve_zero]
  | succ n ih => exact evolution_step_sound ih
```

---

**Migration Information**: - **Source**: .claude/commands/auto-ultimate.cmd.md - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
