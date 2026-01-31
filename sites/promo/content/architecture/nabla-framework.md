+++
title = "NABLA Framework"
weight = 9
[extra]
icon = "cpu"
color = "purple"
description = "Epistemic uncertainty framework with 7 axioms and Trinity Gate validation"
+++

## Overview

NABLA (∇∞) is Prismatic Platform's epistemic framework that governs how agents reason about uncertainty. Every belief has provenance, confidence levels decay over time, and conclusions require multi-source validation.

## Core Axioms

### The 7 Non-Negotiable Axioms

| # | Axiom | Enforcement |
|---|-------|-------------|
| 1 | **Signal Plurality** | Minimum 2 independent signals for any belief |
| 2 | **Contradiction Preservation** | Never discard contradicting evidence |
| 3 | **Absence Is Informative** | Missing signals carry meaning |
| 4 | **Time Decay** | All beliefs have mandatory timestamps |
| 5 | **Unknown Is Valid** | "I don't know" is a valid answer |
| 6 | **Source Independence** | Weight independent sources higher |
| 7 | **Provenance Required** | All beliefs must be traceable |

## Trinity Gate

Before any conclusion is accepted, it must pass all three gates:

```
Input Belief
     │
     ├──→ Gate 1: Structural Consistency (Graph Theory)
     │         └──→ Check: No cycles in belief graph
     │
     ├──→ Gate 2: Logical Consistency (Rule-Based)
     │         └──→ Check: No contradictions unresolved
     │
     └──→ Gate 3: Formal Necessity (Modal Logic)
               └──→ Check: Conclusion follows necessarily
                    │
                    ↓
              ACCEPTED / REJECTED
```

### Implementation

```elixir
defmodule PrismaticNabla.TrinityGate do
  def validate(belief) do
    with :ok <- check_structural(belief),
         :ok <- check_logical(belief),
         :ok <- check_formal(belief) do
      {:ok, :trinity_passed}
    else
      {:error, gate, reason} -> {:rejected, gate, reason}
    end
  end

  defp check_structural(belief) do
    if has_cycles?(belief.graph) do
      {:error, :structural, :cyclic_belief_graph}
    else
      :ok
    end
  end

  defp check_logical(belief) do
    contradictions = find_contradictions(belief)
    if contradictions == [] do
      :ok
    else
      {:error, :logical, {:unresolved_contradictions, contradictions}}
    end
  end

  defp check_formal(belief) do
    if modal_necessity_holds?(belief) do
      :ok
    else
      {:error, :formal, :insufficient_necessity}
    end
  end
end
```

## Confidence Thresholds

| Context | Threshold (τ) | Description |
|---------|---------------|-------------|
| Critical Decisions | 0.95 | Security, compliance actions |
| Standard Operations | 0.80 | Normal agent decisions |
| Exploratory Analysis | 0.60 | Research, hypothesis testing |
| Initial Signals | 0.50 | Raw, unvalidated data |

### Confidence Calculation

```elixir
defmodule PrismaticNabla.Confidence do
  def calculate(signals) do
    signals
    |> apply_time_decay()
    |> apply_source_independence()
    |> apply_plurality_bonus()
    |> normalize()
  end

  defp apply_time_decay(signals) do
    Enum.map(signals, fn signal ->
      age_hours = DateTime.diff(DateTime.utc_now(), signal.timestamp, :hour)
      decay_factor = :math.exp(-age_hours / @half_life_hours)
      %{signal | weight: signal.weight * decay_factor}
    end)
  end

  defp apply_source_independence(signals) do
    signals
    |> group_by_source_family()
    |> Enum.flat_map(fn {_family, family_signals} ->
      # Diminishing returns for same-source signals
      family_signals
      |> Enum.with_index()
      |> Enum.map(fn {s, i} -> %{s | weight: s.weight * (1 / (i + 1))} end)
    end)
  end
end
```

## Belief Graph

```elixir
defmodule PrismaticNabla.BeliefGraph do
  @moduledoc "Tracks belief provenance and dependencies"

  defstruct [:nodes, :edges, :metadata]

  def add_belief(graph, belief, sources) do
    node = %{
      id: belief.id,
      content: belief,
      confidence: calculate_confidence(sources),
      timestamp: DateTime.utc_now()
    }

    edges = Enum.map(sources, fn source ->
      %{from: source.id, to: belief.id, relation: :supports}
    end)

    %{graph |
      nodes: Map.put(graph.nodes, belief.id, node),
      edges: graph.edges ++ edges
    }
  end

  def trace_provenance(graph, belief_id) do
    # BFS to find all supporting beliefs
    traverse_backwards(graph, belief_id, [])
  end
end
```

## Epistemic Violations

| Level | Description | Action |
|-------|-------------|--------|
| **E1** | Single-source belief | Warning + seek additional sources |
| **E2** | Axiom breach | Block + rejection |
| **E3** | Trinity Gate failure | Halt + review |
| **E4** | Provenance missing | Reject immediately |

### Violation Handler

```elixir
defmodule PrismaticNabla.ViolationHandler do
  def handle(%{level: :E1} = violation) do
    Logger.warning("E1: #{violation.message}")
    request_additional_sources(violation.belief)
  end

  def handle(%{level: :E2} = violation) do
    Logger.error("E2: #{violation.message}")
    block_and_reject(violation.belief)
  end

  def handle(%{level: :E3} = violation) do
    Logger.critical("E3: #{violation.message}")
    halt_and_escalate(violation.belief)
  end
end
```

## Integration with Agents

Every agent must respect NABLA:

```elixir
defmodule PrismaticAgents.Archer do
  use PrismaticAgents.Base

  def make_decision(context) do
    signals = gather_signals(context)

    with {:ok, belief} <- form_belief(signals),
         {:ok, :trinity_passed} <- TrinityGate.validate(belief),
         {:ok, confidence} <- check_threshold(belief, @decision_threshold) do
      execute_decision(belief)
    else
      {:rejected, gate, reason} ->
        {:error, {:nabla_violation, gate, reason}}
    end
  end
end
```
