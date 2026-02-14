+++
title = "NABLA Axioms"
weight = 4
[extra]
icon = "cube"
color = "cyan"
description = "Seven non-negotiable epistemic axioms governing all belief formation"
+++

## Overview

NABLA (∇∞) defines seven axioms that govern how the platform reasons about uncertainty. These axioms are non-negotiable - every agent, every decision, every belief must comply.

## The Seven Axioms

### 1. Signal Plurality

> No belief without at least two independent signals.

| Requirement | Enforcement |
|-------------|-------------|
| Minimum 2 signals | HARD |
| Independent sources | SOFT |
| Cross-validation | HARD |

```elixir
# Violation: Single source
{:error, :insufficient_signals}

# Valid: Multiple sources
{:ok, belief} when length(signals) >= 2
```

### 2. Contradiction Preservation

> Never discard contradicting evidence.

Both sides of a contradiction must be preserved and tracked. Resolution requires explicit reconciliation, not deletion.

### 3. Absence Is Informative

> Missing signals carry meaning.

The absence of expected data is itself data. Track what you expected but didn't find.

### 4. Time Decay

> All beliefs have mandatory timestamps.

Confidence decays over time. Recent signals weight more than old ones.

```elixir
decay_factor = :math.exp(-age_hours / @half_life)
adjusted_confidence = base_confidence * decay_factor
```

### 5. Unknown Is Valid

> "I don't know" is a valid answer.

Never fabricate certainty. Explicit uncertainty is always preferable to false confidence.

### 6. Source Independence

> Independent sources weight higher.

Signals from the same source family get diminishing returns. True independence increases confidence.

### 7. Provenance Required

> All beliefs must be traceable.

Every belief traces back to its originating signals. No orphan beliefs allowed.

## Confidence Thresholds

| Context | Threshold (τ) |
|---------|---------------|
| Critical Decisions | 0.95 |
| Standard Operations | 0.80 |
| Exploratory Analysis | 0.60 |
| Initial Signals | 0.50 |

## Violation Protocol

| Level | Description | Action |
|-------|-------------|--------|
| **E1** | Single-source belief | Warning + seek sources |
| **E2** | Axiom breach | Block + rejection |
| **E3** | [Trinity Gate](@/glossary/trinity-gate.md) failure | Halt + review |
| **E4** | Provenance missing | Immediate rejection |

## Commands

| Command | Purpose |
|---------|---------|
| `/nabla-check` | Validate belief against axioms |
| `/nabla-trace` | Trace belief provenance |
