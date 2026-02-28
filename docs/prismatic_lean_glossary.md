
# 📚 Prismatic × Lean Combined Glossary

## 🔧 Core Logic Concepts

| Term | Definition |
|------|------------|
| **Congruence Closure (`cc_state`)** | Manages equality relations under functional congruence; supports proof generation. |
| **E-Matching** | Instantiates quantified lemmas by matching term patterns in the goal or context. |
| **Pattern-Driven Instantiation** | Restricts E-matching to relevant matches to avoid combinatorial explosion. |
| **SMT Solver** | Solver for satisfiability problems with logical + theory constraints. |
| **SAT Solving** | Solves pure Boolean satisfiability problems. |
| **DPLL(T)** | Combines SAT solving (DPLL) with modular theory solvers. |
| **T-theory Solver** | Specialized subsolvers for specific theories (e.g., arithmetic, equality). |

## ⚙️ Tactic Engine

| Term | Definition |
|------|------------|
| **`tactic α`** | Monadic construct for goal manipulation. |
| **`apply`, `intro`** | Basic proof steps: introduce variables, apply lemmas. |
| **`repeat`, `try`, `<|>`** | Control flow combinators for tactic composition. |

## 🔍 Automation Tactics

| Term | Definition |
|------|------------|
| **`simp`** | Simplifier using `@[simp]` lemmas. |
| **`@[simp]`** | Marks a lemma for use in simplification. |
| **`rsimp`** | Advanced simplifier using `cc_state`, `ematch`, and simplification. |
| **`super`** | Superposition-based automated proof search engine. |
| **Superposition Prover** | Clause-resolution system with unification and rewriting. |
| **Clause Normalization** | Converts logical statements into a normalized clause form. |
| **Best-First Search** | Chooses inference paths using heuristics. |
| **mk_relevant_lemmas** | Collects only goal-relevant lemmas from the environment. |

## 🔬 Tactic Variants

| Term | Definition |
|------|------------|
| **`nano_crush`** | Fast tactic that combines `induction`, `cases`, `rsimp`, and goal search. |
| **`induction`, `cases`, `constructor`** | Pattern matching or recursive breakdown of goals. |

## 🧠 Runtime, State, Agent Control

| Term | Definition |
|------|------------|
| **`vm_monitor`** | Hooks into the VM to trace tactic execution. |
| **`trace_step`** | Captures proof state during specific tactic calls. |
| **Blackboard Memory** | Persistent Mnesia-based distributed term store for shared reasoning. |
| **Agent Persona System** | Embeds traits, behaviors, and strategic styles into agents. |
| **Replay Timeline** | Chronological tracing of beliefs, steps, and tactic applications. |
| **Tactic Agent** | A modular reasoning unit that encapsulates a particular strategy (`simp`, `super`, etc). |

## 🧠 Prismatic ⇄ Lean Mapping Diagram

```mermaid
graph TD
  subgraph Lean Tactic Engine
    TS[tactic_state]
    CC[cc_state]
    SIMP[simp]
    RSIMP[rsimp]
    SUPER[super]
    NANO[nano_crush]
    VM[vm_monitor / trace_step]
  end

  subgraph Prismatic Reasoning System
    A1[Agent.State]
    A2[Agent.Memory.EqualityGraph]
    A3[SimpleRewriterAgent]
    A4[SmartRewriterAgent]
    A5[SuperAgent]
    A6[NanoPlannerAgent]
    A7[TraceMonitor / ReplayTimelineLive]
  end

  TS --> A1
  CC --> A2
  SIMP --> A3
  RSIMP --> A4
  SUPER --> A5
  NANO --> A6
  VM --> A7
```

## 🎯 Scenario Example: `nano_crush` + `cc_state` + Traits

**Persona**: “Cautious Planner”  
**Goal**: Validate an agent’s intention graph  
**Steps**:
1. Use `NanoPlannerAgent` to detect an induction structure in the belief graph.
2. Use `Agent.Memory.EqualityGraph` to canonicalize trust/distrust expressions.
3. Use `SmartRewriterAgent` (i.e., `rsimp`) to simplify goals.
4. Log results using `TraceMonitor` into `ReplayTimelineLive`.

**Result**: The agent deduces the intention was not malicious.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
