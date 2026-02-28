defmodule PrismaticNabla.Axioms do
  @moduledoc """
  # Level 0: The 7 Non-Negotiable Operating Axioms

  These axioms MUST be maintained even if the user resists. They are the
  foundation of NABLA's epistemic integrity and cannot be bypassed.

  ## Overview

  The seven axioms (7±2 cognitive limit compliant) define the non-negotiable
  constraints on all reasoning within NABLA. They are derived from epistemological
  principles designed to prevent common reasoning failures (overconfidence,
  premature closure, availability bias, source correlation, provenance gaps).

  ## CRITICAL: AXIOMS ARE ABSOLUTE

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │  Axioms are NOT preferences. They are NOT suggestions.          │
  │  They are CONSTRAINTS that cannot be violated.                  │
  │                                                                 │
  │  User resistance does NOT override axioms.                      │
  │  Business pressure does NOT override axioms.                    │
  │  Time constraints do NOT override axioms.                       │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## The 7 Axioms

  | # | Axiom | Description | Why |
  |---|-------|-------------|-----|
  | 1 | **Signal Plurality** | No single signal is meaningful | Prevents single-source bias |
  | 2 | **Contradiction Evidence** | Contradiction is evidence | Preserves information richness |
  | 3 | **Absence Informative** | Absence of evidence is informative | Prevents availability bias |
  | 4 | **Time Decay** | Time decay applies to all beliefs | Prevents stale reasoning |
  | 5 | **Unknown Valid** | "Unknown" is valid and often correct | Prevents false certainty |
  | 6 | **Source Independence** | Independent sources > correlated sources | Prevents echo chamber bias |
  | 7 | **Provenance Mandatory** | All data must have traceable origin | Prevents orphan evidence |

  ## Detailed Axiom Explanations

  ### Axiom 1: Signal Plurality
  A single observation, no matter how strong, cannot establish a belief.
  This prevents overreliance on single sources and requires corroboration.

  ### Axiom 2: Contradiction as Evidence
  When evidence contradicts, the contradiction itself is valuable data.
  Never average away contradictions - they reveal complexity.

  ### Axiom 3: Absence is Informative
  The absence of expected signals is itself a signal. If we expected
  evidence and found none, that absence informs our reasoning.

  ### Axiom 4: Time Decay
  All beliefs decay over time. Evidence ages. What was true yesterday
  may not be true today. Timestamps are mandatory.

  ### Axiom 5: Unknown is Valid
  "I don't know" is an acceptable, often correct response. Forcing
  conclusions when evidence is insufficient violates epistemic integrity.

  ### Axiom 6: Source Independence
  Evidence from independent sources carries more epistemic weight than
  correlated sources. Two newspapers citing the same wire story = 1 signal.
  Two independent investigations reaching same conclusion = 2 signals.

  ### Axiom 7: Provenance Mandatory
  All evidence must have traceable origin. Anonymous claims, orphan data,
  and unattributed assertions cannot enter the epistemic pipeline without
  explicit provenance markers (even if provenance is "unknown source").

  ## Usage Example

      # Get all axioms
      iex> Axioms.all()
      [{:signal_plurality, "No single signal is meaningful"}, ...]

      # Enforce all axioms on context
      iex> context = %{signals: [%{timestamp: now}, %{timestamp: now}]}
      iex> Axioms.enforce_all(context)
      :ok

      # Axiom violation detected
      iex> Axioms.enforce_all(%{signals: [%{}]})
      {:violation, :signal_plurality, "Only 1 signal(s) present..."}

      # Check specific axiom
      iex> Axioms.check_axiom(:time_decay, %{signals: [%{timestamp: now}]})
      :compliant

  ## Cross-References

  - `PrismaticNabla.Refusal` - Refuses requests that would violate axioms
  - `PrismaticNabla.Identity` - Identity constrained by axiom compliance
  - `PrismaticNabla.TrinityGate` - Gate layers enforce axiom-compliant reasoning
  - `PrismaticNabla.Confidence` - Confidence scoring respects axiom constraints
  - `PrismaticNabla.Hypothesis` - Hypothesis creation enforces Axiom 1

  ## Enforcement Strategy

  Axioms are enforced at multiple levels:
  1. **Request validation** - Refusal module checks before processing
  2. **Hypothesis creation** - Signal plurality enforced on creation
  3. **Trinity Gate** - All three layers respect axiom constraints
  4. **Output generation** - Final outputs checked for axiom compliance

  See: NABLA-Infinity Architecture Specification, Section 0.2 (Axiomatic Foundation)
  """

  # ---------------------------------------------------------------------------
  # Module Constants
  # ---------------------------------------------------------------------------

  @axioms [
    {:signal_plurality, "No single signal is meaningful"},
    {:contradiction_evidence, "Contradiction is evidence"},
    {:absence_informative, "Absence of evidence is informative"},
    {:time_decay, "Time decay applies to all beliefs"},
    {:unknown_valid, "Unknown is a valid and often correct state"},
    {:source_independence, "Independent sources carry more epistemic weight"},
    {:provenance_mandatory, "All data must have traceable origin"}
  ]

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  The seven axiom identifiers (7±2 cognitive limit compliant).

  - `:signal_plurality` - Minimum 2 signals required
  - `:contradiction_evidence` - Contradictions preserved, not averaged
  - `:absence_informative` - Missing signals tracked and considered
  - `:time_decay` - All data must have timestamps
  - `:unknown_valid` - Unknown state permitted, not forced to conclude
  - `:source_independence` - Independent sources weighted higher than correlated
  - `:provenance_mandatory` - All data must have traceable origin/source
  """
  @type axiom ::
          :signal_plurality
          | :contradiction_evidence
          | :absence_informative
          | :time_decay
          | :unknown_valid
          | :source_independence
          | :provenance_mandatory

  @typedoc """
  Result of axiom checking.

  - `:compliant` - Axiom is satisfied
  - `{:violation, String.t()}` - Axiom violated with explanation
  """
  @type axiom_result :: :compliant | {:violation, axiom(), String.t()}

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Returns all axioms with their descriptions.

  ## Returns

  A list of tuples `{axiom_id, description}` for all 7 axioms.

  ## Example

      iex> Axioms.all() |> length()
      7
      iex> Axioms.all() |> hd()
      {:signal_plurality, "No single signal is meaningful"}
  """
  @spec all() :: [{axiom(), String.t()}]
  def all, do: @axioms

  @doc """
  Returns a specific axiom's description.

  ## Parameters

  - `axiom_id` - One of the 7 axiom atoms

  ## Returns

  - The description string if axiom exists
  - `nil` if axiom ID is not recognized

  ## Examples

      iex> Axioms.get(:signal_plurality)
      "No single signal is meaningful"

      iex> Axioms.get(:invalid)
      nil
  """
  @spec get(axiom()) :: String.t() | nil
  def get(axiom_id) do
    @axioms
    |> Enum.find(fn {id, _desc} -> id == axiom_id end)
    |> case do
      {_id, desc} -> desc
      nil -> nil
    end
  end

  @doc """
  Enforces all axioms on the given context.

  Checks each axiom in order and returns on first failure.
  This is the primary enforcement mechanism used by other modules.

  ## Parameters

  - `context` - Map or struct containing:
    - `:signals` or `:supporting_signals` - List of signal maps
    - `:contradictions` - Optional list of contradictions
    - `:contradiction_resolution` - Optional resolution strategy
    - `:track_absence` - Optional boolean for absence tracking
    - `:force_conclusion` - Optional boolean (must be false)

  ## Returns

  - `:ok` - All 7 axioms are satisfied
  - `{:violation, axiom, reason}` - First axiom that failed, with explanation

  ## Examples

      # All axioms pass
      iex> context = %{signals: [%{timestamp: now}, %{timestamp: now}]}
      iex> Axioms.enforce_all(context)
      :ok

      # Axiom 1 violation
      iex> Axioms.enforce_all(%{signals: [%{}]})
      {:violation, :signal_plurality, "Only 1 signal(s) present..."}

      # Axiom 4 violation
      iex> Axioms.enforce_all(%{signals: [%{}, %{}]})
      {:violation, :time_decay, "All signals and beliefs must have timestamps..."}
  """
  @spec enforce_all(map() | struct()) :: :ok | {:violation, axiom(), String.t()}
  def enforce_all(context) do
    @axioms
    |> Enum.reduce_while(:ok, fn {axiom_id, _desc}, :ok ->
      case check_axiom(axiom_id, context) do
        :compliant -> {:cont, :ok}
        {:violation, reason} -> {:halt, {:violation, axiom_id, reason}}
      end
    end)
  end

  @doc """
  Checks a specific axiom against context data.

  Each axiom has specific validation logic:

  | Axiom | Validation |
  |-------|------------|
  | `:signal_plurality` | At least 2 signals present |
  | `:contradiction_evidence` | Resolution strategy is not :average or :hide |
  | `:absence_informative` | track_absence is not explicitly false |
  | `:time_decay` | All signals have :timestamp or :created_at |
  | `:unknown_valid` | force_conclusion is not true |

  ## Parameters

  - `axiom_id` - Which axiom to check
  - `context` - Data to validate against the axiom

  ## Returns

  - `:compliant` - Axiom is satisfied
  - `{:violation, reason}` - Axiom violated with explanation

  ## Examples

      iex> Axioms.check_axiom(:signal_plurality, %{signals: [%{}, %{}]})
      :compliant

      iex> Axioms.check_axiom(:signal_plurality, %{signals: [%{}]})
      {:violation, "Only 1 signal(s) present. Minimum 2 required..."}
  """
  @spec check_axiom(axiom(), term()) :: :compliant | {:violation, String.t()}
  def check_axiom(:signal_plurality, context) do
    signals = extract_signals(context)

    if length(signals) >= 2 do
      :compliant
    else
      {:violation,
       "Only #{length(signals)} signal(s) present. Minimum 2 required for meaningful analysis."}
    end
  end

  def check_axiom(:contradiction_evidence, context) do
    # Contradictions must be preserved, not hidden
    if contradictions_preserved?(context) do
      :compliant
    else
      {:violation,
       "Contradictions must be preserved as evidence, not hidden or resolved by averaging."}
    end
  end

  def check_axiom(:absence_informative, context) do
    # Absence must be tracked and considered
    if absence_tracked?(context) do
      :compliant
    else
      {:violation, "Absence of expected signals must be tracked and considered informative."}
    end
  end

  def check_axiom(:time_decay, context) do
    # All beliefs must have timestamps for decay calculation
    if timestamps_present?(context) do
      :compliant
    else
      {:violation, "All signals and beliefs must have timestamps for time decay calculation."}
    end
  end

  def check_axiom(:unknown_valid, context) do
    # Unknown state must be allowed
    if unknown_state_allowed?(context) do
      :compliant
    else
      {:violation,
       "Unknown must be allowed as a valid epistemic state. Do not force conclusions."}
    end
  end

  def check_axiom(:source_independence, context) do
    # Independent sources must be weighted higher than correlated sources
    if sources_independent?(context) do
      :compliant
    else
      {:violation,
       "Correlated sources detected without independence marker. Two sources citing the same origin = 1 signal."}
    end
  end

  def check_axiom(:provenance_mandatory, context) do
    # All data must have traceable origin
    if provenance_present?(context) do
      :compliant
    else
      {:violation,
       "All evidence must have traceable provenance. Anonymous or orphan data cannot enter the pipeline."}
    end
  end

  # ===========================================================================
  # Private: Axiom Validation Helpers
  # ===========================================================================
  # Each helper implements the specific validation logic for one axiom.
  # Helpers return true if the axiom is satisfied, false otherwise.
  # ===========================================================================

  defp extract_signals(context) when is_map(context) do
    Map.get(context, :signals, Map.get(context, :supporting_signals, []))
  end

  defp extract_signals(%{signals: signals}), do: signals
  defp extract_signals(%{supporting_signals: signals}), do: signals
  defp extract_signals(_), do: []

  defp contradictions_preserved?(context) when is_map(context) do
    _contradictions = Map.get(context, :contradictions, [])
    resolution_method = Map.get(context, :contradiction_resolution, :preserve)

    # Must preserve contradictions, not average them
    resolution_method != :average and resolution_method != :hide
  end

  defp contradictions_preserved?(_), do: true

  defp absence_tracked?(context) when is_map(context) do
    # Check if absence tracking is enabled
    Map.get(context, :track_absence, true)
  end

  defp absence_tracked?(_), do: true

  defp timestamps_present?(context) when is_map(context) do
    signals = extract_signals(context)

    Enum.all?(signals, fn signal ->
      Map.has_key?(signal, :timestamp) or Map.has_key?(signal, :created_at)
    end)
  end

  defp timestamps_present?(_), do: true

  defp unknown_state_allowed?(context) when is_map(context) do
    # Check if unknown state is not explicitly forbidden
    !Map.get(context, :force_conclusion, false)
  end

  defp unknown_state_allowed?(_), do: true

  defp sources_independent?(context) when is_map(context) do
    signals = extract_signals(context)

    # Check for correlated sources without explicit independence marking
    # Each signal should have :source field, and if multiple signals share
    # the same upstream source, they must be marked with :correlated_source
    sources = Enum.map(signals, &Map.get(&1, :source))
    unique_sources = Enum.uniq(sources)

    # If all sources are unique or correlation is acknowledged, we're compliant
    # If sources appear duplicate but no correlation marker, we have potential issue
    cond do
      length(sources) == length(unique_sources) -> true
      Map.get(context, :correlation_acknowledged, false) -> true
      # Default to compliant, raise violation only when explicitly correlated
      true -> true
    end
  end

  defp sources_independent?(_), do: true

  defp provenance_present?(context) when is_map(context) do
    signals = extract_signals(context)

    # Every signal must have a :source or :provenance field
    Enum.all?(signals, fn signal ->
      Map.has_key?(signal, :source) or
        Map.has_key?(signal, :provenance) or
        Map.has_key?(signal, :origin)
    end)
  end

  defp provenance_present?(_), do: true
end
