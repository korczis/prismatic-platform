+++
title = "Lean 4"
weight = 42
[extra]
category = "ai-ml"
description = "Theorem prover and programming language for formal verification of platform invariants and proofs"
url = "https://lean-lang.org"
version = "4.x"
icon = "lean"
color = "blue"
+++

## Overview

Lean 4 is the [formal verification](@/glossary/formal-verification.md) system integrated into the Prismatic Platform's [QEVE](@/glossary/qeve.md) (Quality Evidence Verification Engine) for mathematically proving properties about critical system components. Unlike traditional testing that checks specific cases, Lean 4 proves properties hold for all possible inputs, providing the highest level of assurance for the platform's safety-critical operations.

The Prismatic Platform uses Lean 4 within its [Trinity Gate](@/capabilities/trinity-gate.md) verification system, where formal proofs complement structural consistency checks and logical consistency validation. This three-layer verification ensures that platform invariants -- from data structure correctness to agent behavior guarantees -- are mathematically proven rather than merely tested.

Lean 4's dual nature as both a theorem prover and a general-purpose programming language enables the platform to express and verify complex properties about concurrent systems, data transformations, and security protocols in a unified framework.

## Key Features

- **Dependent Types**: Types that depend on values for precise specifications
- **Tactic Mode**: Interactive proof construction with automation tactics
- **Term Mode**: Direct proof term construction for simple proofs
- **Metaprogramming**: Lean 4 macros and elaboration for proof automation
- **Interop**: Foreign function interface for C and other languages
- **Lake Build System**: Package management and project build tool

## Platform Integration

Lean 4 proves formal properties within the QEVE verification engine.

```lean
-- Formal proof of agent supervision invariant
theorem supervisor_restart_preserves_state
    (s : SupervisorState)
    (child : ChildSpec)
    (h : child ∈ s.children) :
    let s' := restart_child s child
    s'.children.length = s.children.length ∧
    ∀ c ∈ s.children, c ≠ child → c ∈ s'.children := by
  constructor
  · exact restart_preserves_count s child h
  · intro c hc hne
    exact restart_preserves_others s child c h hc hne
```

## Configuration

```toml
# lakefile.lean - Lean 4 project configuration
require mathlib from git "https://github.com/leanprover-community/mathlib4"

lean_lib PrismaticProofs where
  srcDir := "lean/src"

lean_exe verify where
  root := `PrismaticProofs.Verify
```

## Related Technologies

- [Dialyzer](@/technologies/dialyzer.md) - Static type analysis complement
- [Claude](@/technologies/claude.md) - AI-assisted proof generation
- [ExUnit](@/technologies/exunit.md) - Testing complement to formal proofs

## Related Apps

- [prismatic_safety](@/apps/prismatic-safety.md) - QEVE verification engine
