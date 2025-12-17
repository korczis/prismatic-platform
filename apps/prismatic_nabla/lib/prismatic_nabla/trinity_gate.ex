defmodule PrismaticNabla.TrinityGate do
  @moduledoc """
  # Level 2: Trinity Gate Orchestrator

  Three independent resistance layers that filter hypotheses before
  they can influence the belief system. **Failure at ANY layer blocks escalation.**

  ## Overview

  The Trinity Gate is a defensive mechanism that prevents invalid, inconsistent,
  or merely possible conclusions from contaminating the epistemic state.
  It operates as a series of increasingly strict filters.

  ## The Three Layers

  | Layer | Name | Question Asked | Failure Modes |
  |-------|------|----------------|---------------|
  | **1** | Structural (GRAPH) | Can this exist coherently? | orphan_entity, role_ambiguity, semantic_cycle |
  | **2** | Logical (RULES) | Does this contradict rules? | implicit_assumption, prior_contradiction, invalid_transitive |
  | **3** | Formal (MODEL) | Is this NECESSARY? | possible_not_necessary, contingent, logical_impossibility |

  ## CRITICAL DESIGN PRINCIPLE

  ```
  ┌─────────────────────────────────────────────────────────┐
  │  Passing Trinity does NOT increase confidence.          │
  │  It only removes invalid conclusions.                   │
  │                                                         │
  │  Trinity is a BRAKE, not an engine.                     │
  │  confidence_impact({:passed, _}) => 0.0                 │
  │  confidence_impact({:blocked, _, :hold, _}) => -0.1     │
  │  confidence_impact({:blocked, _, :drop, _}) => -1.0     │
  └─────────────────────────────────────────────────────────┘
  ```

  ## Gate Outcomes

  - **:passed** - Hypothesis cleared all three layers (confidence unchanged)
  - **:blocked/:hold** - Temporary block, may resolve with more data (-0.1)
  - **:blocked/:drop** - Permanent rejection, hypothesis is invalid (-1.0)

  ## Usage Example

      iex> hypothesis = %Hypothesis{subject: "user_123", supporting_signals: signals}
      iex> TrinityGate.evaluate(hypothesis)
      {:passed, %{layer1: ..., layer2: ..., layer3: ..., trinity_passed: true}}

      iex> weak_hypothesis = %Hypothesis{subject: nil, supporting_signals: []}
      iex> TrinityGate.evaluate(weak_hypothesis)
      {:blocked, :layer1, :hold, %{failure_mode: :orphan_entity, ...}}

  ## Cross-References

  - `PrismaticNabla.Hypothesis` - Input hypothesis structure
  - `PrismaticNabla.Confidence` - Confidence scoring (Trinity affects this)
  - `PrismaticNabla.Refusal` - Uses Trinity outcomes for refusal decisions
  - `PrismaticNabla.Levels.ContradictionDetection` - Level 4 contradiction handling

  ## Layer Details

  ### Layer 1: Structural Consistency (Graph Theory)
  Validates that the hypothesis can exist in a coherent knowledge graph:
  - No orphan entities (disconnected nodes)
  - Clear role definitions (unambiguous relationships)
  - No meaningless cycles (A→B→C→A with no semantic content)

  ### Layer 2: Logical Consistency (Rule-Based)
  Validates logical coherence against existing rules:
  - All assumptions must be explicit
  - Cannot contradict previously validated hypotheses
  - Transitive inferences must be valid (A→B, B→C implies A→C)

  ### Layer 3: Formal Necessity (Modal Logic)
  Validates epistemic strength using modal logic:
  - **Necessary**: Must be true in all possible worlds (passes)
  - **Possible**: Could be true but isn't required (held)
  - **Contingent**: Depends on unverified factors (held)
  - **Impossible**: Cannot be true (dropped)

  See: NABLA-Infinity Architecture Specification, Section 2.3
  """

  alias PrismaticNabla.Hypothesis

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  Result of Trinity Gate evaluation.

  - `{:passed, analysis}` - All three layers passed, analysis contains layer details
  - `{:blocked, layer, outcome, failure}` - Blocked at specified layer
    - `layer` - :layer1, :layer2, or :layer3
    - `outcome` - :hold (temporary) or :drop (permanent)
    - `failure` - Details about why it was blocked
  """
  @type gate_result ::
          {:passed, map()}
          | {:blocked, atom(), atom(), map()}

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Evaluates a hypothesis through all three Trinity Gate layers.

  Each layer must pass for the hypothesis to proceed. Layers are evaluated
  in order (1→2→3), and evaluation stops at the first failure.

  ## Parameters

  - `hypothesis` - The hypothesis to evaluate (see `PrismaticNabla.Hypothesis`)
  - `context` - Optional keyword list with prior hypotheses for contradiction checks

  ## Returns

  - `{:passed, analysis}` - Hypothesis cleared all gates
  - `{:blocked, :layer1, outcome, failure}` - Failed structural consistency
  - `{:blocked, :layer2, outcome, failure}` - Failed logical consistency
  - `{:blocked, :layer3, outcome, failure}` - Failed formal necessity

  ## Examples

      # Strong hypothesis passes all layers
      iex> h = %Hypothesis{subject: "entity", supporting_signals: multi_modal_signals}
      iex> {:passed, analysis} = TrinityGate.evaluate(h)
      iex> analysis.trinity_passed
      true

      # Weak hypothesis blocked at Layer 1
      iex> weak = %Hypothesis{subject: nil, supporting_signals: []}
      iex> {:blocked, :layer1, :hold, failure} = TrinityGate.evaluate(weak)
      iex> failure.failure_mode
      :orphan_entity
  """
  @spec evaluate(Hypothesis.t(), keyword()) :: gate_result()
  def evaluate(hypothesis, context \\ []) do
    with {:layer1, {:pass, l1_analysis}} <- {:layer1, layer1_validate(hypothesis)},
         {:layer2, {:pass, l2_analysis}} <- {:layer2, layer2_validate(hypothesis, context)},
         {:layer3, {:pass, l3_analysis}} <- {:layer3, layer3_validate(hypothesis, context)} do
      {:passed, consolidate_analysis(l1_analysis, l2_analysis, l3_analysis)}
    else
      {:layer1, {outcome, failure}} -> {:blocked, :layer1, outcome, failure}
      {:layer2, {outcome, failure}} -> {:blocked, :layer2, outcome, failure}
      {:layer3, {outcome, failure}} -> {:blocked, :layer3, outcome, failure}
    end
  end

  @doc """
  Calculates the confidence impact of a Trinity Gate result.

  **Key principle**: Passing Trinity does NOT increase confidence!
  It only prevents invalid conclusions. Blocking reduces confidence.

  ## Impact Values

  | Result | Impact | Meaning |
  |--------|--------|---------|
  | `:passed` | 0.0 | No change - Trinity is a filter, not a booster |
  | `:hold` | -0.1 | Temporary reduction - may resolve with more data |
  | `:drop` | -1.0 | Complete rejection - hypothesis is invalid |

  ## Examples

      iex> TrinityGate.confidence_impact({:passed, %{}})
      0.0

      iex> TrinityGate.confidence_impact({:blocked, :layer2, :hold, %{}})
      -0.1

      iex> TrinityGate.confidence_impact({:blocked, :layer1, :drop, %{}})
      -1.0
  """
  @spec confidence_impact(gate_result()) :: float()
  def confidence_impact({:passed, _}), do: 0.0
  def confidence_impact({:blocked, _, :hold, _}), do: -0.1
  def confidence_impact({:blocked, _, :drop, _}), do: -1.0

  # ===========================================================================
  # Layer 1: Structural Consistency (Graph Theory)
  # ===========================================================================
  # Validates that the hypothesis forms a coherent node in the knowledge graph.
  # Checks for:
  # - Orphan entities: Nodes with < 2 connections (disconnected from graph)
  # - Role ambiguity: Unclear subject/object relationships
  # - Semantic cycles: Meaningless circular references (A→B→C→A)
  #
  # Outcomes:
  # - :pass - Hypothesis is structurally valid
  # - :hold - Temporary issue that may resolve
  # - :drop - Permanent structural invalidity (semantic cycle)
  # ===========================================================================
  defp layer1_validate(hypothesis) do
    cond do
      orphan_entities?(hypothesis) ->
        {:hold, %{failure_mode: :orphan_entity, details: "Entity lacks connections"}}

      role_ambiguity?(hypothesis) ->
        {:hold, %{failure_mode: :role_ambiguity, details: "Entity roles unclear"}}

      semantic_cycle?(hypothesis) ->
        {:drop, %{failure_mode: :semantic_cycle, details: "Meaningless circular reference"}}

      true ->
        {:pass, %{layer: :structural, status: :consistent}}
    end
  end

  # ===========================================================================
  # Layer 2: Logical Consistency (Rule-Based Reasoning)
  # ===========================================================================
  # Validates that the hypothesis is logically consistent with existing rules
  # and prior hypotheses. Uses classical logic principles:
  # - No hidden premises (all assumptions must be explicit)
  # - No contradictions with validated prior hypotheses
  # - Valid transitive inferences (A→B ∧ B→C ⊢ A→C)
  #
  # Outcomes:
  # - :pass - Hypothesis is logically consistent
  # - :hold - Implicit assumptions need to be made explicit
  # - :drop - Invalid logical structure (bad transitive chain)
  # ===========================================================================
  defp layer2_validate(hypothesis, context) do
    cond do
      implicit_assumptions?(hypothesis) ->
        {:hold, %{failure_mode: :implicit_assumption, details: "Hidden premises detected"}}

      contradicts_prior?(hypothesis, context) ->
        {:hold, %{failure_mode: :prior_contradiction, details: "Conflicts with prior hypotheses"}}

      invalid_transitive?(hypothesis, context) ->
        {:drop, %{failure_mode: :invalid_transitive, details: "Invalid transitive inference"}}

      true ->
        {:pass, %{layer: :logical, status: :consistent}}
    end
  end

  # ===========================================================================
  # Layer 3: Formal Necessity (Modal Logic)
  # ===========================================================================
  # Evaluates epistemic strength using modal logic categories:
  # - Necessary: □P - True in ALL possible worlds (strongest)
  # - Possible: ◇P - True in SOME possible world (weaker)
  # - Contingent: P depends on unverified conditions (held)
  # - Impossible: ¬◇P - Cannot be true (dropped)
  #
  # The modality is determined by signal diversity:
  # - 3+ modalities with 5+ signals → Necessary (strong multi-source agreement)
  # - 2+ modalities → Possible (some cross-validation)
  # - 2+ signals single modality → Contingent (unverified)
  # - Less → Impossible (insufficient evidence)
  # ===========================================================================
  defp layer3_validate(hypothesis, _context) do
    modality = determine_modality(hypothesis)

    case modality do
      :necessary ->
        {:pass, %{layer: :formal, modality: :necessary, status: :valid}}

      :possible ->
        {:hold, %{failure_mode: :possible_not_necessary, details: "Possible but not necessary"}}

      :contingent ->
        {:hold, %{failure_mode: :contingent, details: "Depends on unverified factors"}}

      :impossible ->
        {:drop, %{failure_mode: :logical_impossibility, details: "Logically impossible"}}
    end
  end

  # ===========================================================================
  # Private: Structural Consistency Checks (Layer 1)
  # ===========================================================================

  # Orphan check: Requires at least 2 supporting signals for graph connectivity
  # Single-signal hypotheses are "orphan nodes" in the knowledge graph
  defp orphan_entities?(%{supporting_signals: signals}) when length(signals) < 2, do: true
  defp orphan_entities?(_), do: false

  # Role ambiguity: Subject must be defined and non-empty
  # Hypotheses without clear subjects cannot form valid relationships
  defp role_ambiguity?(%{subject: nil}), do: true
  defp role_ambiguity?(%{subject: ""}), do: true
  defp role_ambiguity?(_), do: false

  # Semantic cycle detection: Checks metadata flag for circular references
  # Example: "A is caused by B" + "B is caused by A" with no external anchor
  defp semantic_cycle?(%{metadata: %{has_cycle: true}}), do: true
  defp semantic_cycle?(_), do: false

  # ===========================================================================
  # Private: Logical Consistency Checks (Layer 2)
  # ===========================================================================

  # Implicit assumptions: Empty assumptions list means hidden premises
  # All reasoning chains must explicitly state their assumptions
  defp implicit_assumptions?(%{assumptions: []}), do: true
  defp implicit_assumptions?(_), do: false

  # Prior contradiction: Checks if this hypothesis conflicts with validated priors
  # Uses metadata flag set during hypothesis formation
  defp contradicts_prior?(%{metadata: %{contradicts_prior: true}}, _context), do: true
  defp contradicts_prior?(_hypothesis, _context), do: false

  # Invalid transitive: Checks for broken inference chains (A→B, B→C but not A→C)
  # Example: "Alice knows Bob" + "Bob knows Carol" doesn't imply "Alice knows Carol"
  defp invalid_transitive?(%{metadata: %{invalid_transitive: true}}, _context), do: true
  defp invalid_transitive?(_hypothesis, _context), do: false

  # ===========================================================================
  # Private: Modality Determination (Layer 3)
  # ===========================================================================

  # Determines modal logic category based on evidence strength.
  # Uses signal count and modality diversity as proxies for epistemic strength:
  #
  # | Modalities | Signals | Result     | Meaning                           |
  # |------------|---------|------------|-----------------------------------|
  # | >= 3       | >= 5    | :necessary | Strong multi-source agreement     |
  # | >= 2       | any     | :possible  | Some cross-validation             |
  # | any        | >= 2    | :contingent| Single-source, needs verification |
  # | < 2        | < 2     | :impossible| Insufficient evidence             |
  defp determine_modality(hypothesis) do
    signals = hypothesis.supporting_signals
    modalities = signals |> Enum.map(&Map.get(&1, :modality, :unknown)) |> Enum.uniq()

    cond do
      length(modalities) >= 3 and length(signals) >= 5 -> :necessary
      length(modalities) >= 2 -> :possible
      length(signals) >= 2 -> :contingent
      true -> :impossible
    end
  end

  # ===========================================================================
  # Private: Result Consolidation
  # ===========================================================================

  # Combines individual layer results into a unified analysis structure.
  # Includes all layer details plus overall pass status and confidence impact.
  defp consolidate_analysis(l1, l2, l3) do
    %{
      layer1: l1,
      layer2: l2,
      layer3: l3,
      trinity_passed: true,
      confidence_impact: 0.0
    }
  end
end
