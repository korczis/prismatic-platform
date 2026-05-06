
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

**MANDATORY FIRST ACTION** (binding for `/mycelialize-formal`):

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


# /mycelialize-formal - Lean4 + Prolog Mycelial Intelligence Command

**Command**: `/mycelialize-formal` **Agent**: `mycelial-network-coordinator` **Category**:
formal_verification **Priority**: high

## Description

Mycelial pattern propagation with Lean4 formal verification and Prolog logic programming for
mathematically proven evolution.

## Command Specification

`command-spec yaml command-spec: id: "mycelialize-formal" name: "/mycelialize-formal" version: "1.0.0" agent: "mycelial-network-coordinator" invocation: prefix: "/" argument_hint: "[ACTION] [SCOPE] [OPTIONS]" model: "claude-opus-4-5-20251101" tools: [Task, Bash, Grep, Glob, Read, Edit, Write] parameters: - name: "action" position: 1 required: false type: "string" values: ["propagate", "analyze", "evolve", "heal", "verify"] default: "analyze" description: "Formal mycelial action" - name: "scope" position: 2 required: false type: "string" description: "Scope of formal analysis" options: - name: "--lean4" type: "string" values: ["enabled", "disabled"] default: "enabled" description: "Enable Lean4 theorem proving" - name: "--prolog" type: "string" values: ["inference", "validation", "synthesis", "disabled"] default: "inference" description: "Prolog operation mode" - name: "--proofs" type: "string" values: ["verified", "generated", "cached"] default: "verified" description: "Proof verification level" - name: "--logic-depth" type: "integer" default: 5 description: "Maximum inference depth" - name: "--reasoning" type: "string" values: ["deductive", "abductive", "inductive"] default: "deductive" description: "Reasoning strategy" metadata: category: "formal_verification" priority: "high" source: ".claude/commands/mycelialize-formal.cmd.md" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **mycelial-network-coordinator** agent with formal methods, which provides:
- Lean4 theorem proving for pattern soundness - Prolog logical inference and constraint solving -
Machine-checkable correctness certificates - Abductive reasoning for emergence detection -
Meta-pattern generation

## Parameters

- **$1** (action): propagate, analyze, evolve, heal, verify (default: analyze) - **$2** (scope):
Scope of formal analysis

## Options

- `--lean4=MODE`: Enable Lean4 (enabled/disabled) - `--prolog=MODE`: Prolog mode
(inference/validation/synthesis/disabled) - `--proofs=LEVEL`: Proof verification
(verified/generated/cached) - `--logic-depth=N`: Max inference depth (default: 5) -
`--reasoning=STRATEGY`: deductive/abductive/inductive

## Usage Examples

```bash
# Verified propagation
/mycelialize-formal propagate --lean4=enabled --proofs=verified

# Prolog-powered emergence detection
/mycelialize-formal analyze --prolog=inference --logic-depth=10

# Hybrid formal methods
/mycelialize-formal evolve --lean4=enabled --prolog=inference

# Constraint-optimized healing
/mycelialize-formal heal --prolog=inference --reasoning=deductive

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Lean4 Capabilities

- **Pattern Soundness Proofs**: Mathematically verify pattern correctness - **Type-Theoretic
Guarantees**: Dependent types for pattern safety - **Termination Proofs**: Guarantee evolution cycle
completion - **Correctness Certificates**: Machine-checkable proofs

## Prolog Capabilities

- **Logical Pattern Inference**: Deduce new patterns - **Abductive Reasoning**: Hypothesize emergent
behaviors - **Constraint Logic Programming**: Optimize propagation - **Meta-Programming**: Patterns
that generate patterns

## Formal Process

```
PHASE 1: Lean4 Initialization
PHASE 2: Prolog Knowledge Base Loading
PHASE 3: Pattern Type Verification
PHASE 4: Logical Consistency Check
PHASE 5: Theorem Proving Phase
PHASE 6: Logical Inference Phase
PHASE 7: Constraint Optimization
PHASE 8: Formal Verification
PHASE 9: Meta-Pattern Synthesis
PHASE 10: Certified Execution
```

---

**Migration Information**: - **Source**: .claude/commands/mycelialize-formal.cmd.md - **AIAD
Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
