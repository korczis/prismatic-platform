defmodule PrismaticNabla.FailureHandler do
  @moduledoc """
  # Level 0: Failure Handler - Graceful Epistemic Failure Management

  Handles failure scenarios gracefully within the NABLA epistemic framework.
  **Failures are NOT errors** - they are valid epistemic outcomes that inform reasoning.

  ## Overview

  The FailureHandler module transforms failure states into structured, informative
  outputs. Instead of crashing or returning opaque errors, failures become valuable
  epistemic signals that explain why analysis could not proceed and what would help.

  ## CRITICAL DESIGN PRINCIPLE

  ```
  +-----------------------------------------------------------------+
  |  Failures are VALID epistemic outcomes, not system errors.       |
  |                                                                  |
  |  A failure that explains why we cannot know something is         |
  |  MORE valuable than a guess that pretends to know.               |
  |                                                                  |
  |  Never fail silently. Always explain. Always suggest remediation.|
  +-----------------------------------------------------------------+
  ```

  ## Failure Types

  | Type | Cause | Impact | Remediation |
  |------|-------|--------|-------------|
  | `:insufficient_signals` | < 2 signals (Axiom 1) | Cannot form hypothesis | Add more signals |
  | `:no_convergence` | Signals don't align | No coherent conclusion | Different signal types |
  | `:axiom_violation` | Core axiom breached | Pipeline blocked | Fix violation |
  | `:trinity_blocked` | Trinity Gate rejected | Hypothesis invalid | Address gate feedback |
  | `:expired_data` | All signals too old | Time decay exceeded | Fresh signals needed |
  | `:missing_provenance` | No traceable origin (Axiom 7) | Cannot verify | Add provenance |

  ## Usage Example

      # Handle a failure type
      iex> failure = {:failure, :insufficient_signals, %{signal_count: 1}}
      iex> {:ok, output} = FailureHandler.handle(:insufficient_signals, %{signal_count: 1})
      iex> output.recommendation
      :defer

      # Get human-readable explanation
      iex> FailureHandler.explain(:axiom_violation)
      "FAILURE: Axiom Violation\\n\\nOne or more of the 7 non-negotiable..."

      # Get remediation suggestions
      iex> FailureHandler.suggest_remediation(:expired_data)
      ["Collect fresh signals from current time period", ...]

      # Convert to full NABLA Output format
      iex> failure_context = %{failure_type: :no_convergence, signals: [...]}
      iex> {:ok, nabla_output} = FailureHandler.to_output(failure_context)

  ## Cross-References

  - `PrismaticNabla.Axioms` - The 7 axioms that trigger failures when violated
  - `PrismaticNabla.Refusal` - Refuses invalid requests (complementary to failures)
  - `PrismaticNabla.TrinityGate` - Gate that can trigger `:trinity_blocked` failures
  - `PrismaticNabla.Output` - Output format that failures convert to
  - `PrismaticNabla.Confidence` - Failures result in zero/negative confidence

  ## Design Rationale

  Failures are handled explicitly rather than with exceptions because:

  1. **Epistemic value**: A well-explained failure is informative
  2. **No silent failures**: Every failure must explain itself
  3. **Actionable guidance**: Users learn how to improve their queries
  4. **System reliability**: Graceful degradation over crashes
  5. **Axiom protection**: Failures enforce non-negotiable constraints

  See: NABLA-Infinity Architecture Specification, Section 0.4 (Failure Handling)
  """

  alias PrismaticNabla.Output

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  Failure type classification for NABLA epistemic failures.

  ## Values

  - `:insufficient_signals` - Less than 2 signals present (violates Axiom 1)
  - `:no_convergence` - Signals do not converge to coherent conclusion
  - `:axiom_violation` - One or more of the 7 axioms has been violated
  - `:trinity_blocked` - Trinity Gate rejected the hypothesis
  - `:expired_data` - All signals have exceeded time decay threshold
  - `:missing_provenance` - Evidence lacks traceable origin (violates Axiom 7)
  """
  @type failure_type ::
          :insufficient_signals
          | :no_convergence
          | :axiom_violation
          | :trinity_blocked
          | :expired_data
          | :missing_provenance

  @typedoc """
  Structured failure response with full epistemic context.

  ## Fields

  - `failure_type` - The classified failure type
  - `explanation` - Human-readable explanation of the failure
  - `remediation` - List of suggested actions to resolve the failure
  - `context` - Additional failure context (signal counts, violated axioms, etc.)
  - `recommendation` - Decision recommendation (always :defer for failures)
  - `timestamp` - When the failure was handled
  """
  @type failure_response :: %{
          failure_type: failure_type(),
          explanation: String.t(),
          remediation: [String.t()],
          context: map(),
          recommendation: :defer,
          timestamp: DateTime.t()
        }

  # ---------------------------------------------------------------------------
  # Module Constants
  # ---------------------------------------------------------------------------

  # All valid failure types - exhaustive list
  @failure_types [
    :insufficient_signals,
    :no_convergence,
    :axiom_violation,
    :trinity_blocked,
    :expired_data,
    :missing_provenance
  ]

  # Time decay threshold in days
  @time_decay_threshold_days 30

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Returns all valid failure types.

  ## Returns

  List of atoms representing all recognized failure types.

  ## Example

      iex> FailureHandler.failure_types()
      [:insufficient_signals, :no_convergence, :axiom_violation, :trinity_blocked, :expired_data, :missing_provenance]
  """
  @spec failure_types() :: [failure_type()]
  def failure_types, do: @failure_types

  @doc """
  Handles a specific failure type and generates a structured response.

  This is the primary entry point for failure handling. It takes a failure type
  and context, then produces a comprehensive failure response with explanation
  and remediation suggestions.

  ## Parameters

  - `failure_type` - One of the recognized failure types
  - `context` - Map containing failure-specific context:
    - For `:insufficient_signals`: `%{signal_count: integer()}`
    - For `:no_convergence`: `%{signals: list(), convergence_score: float()}`
    - For `:axiom_violation`: `%{violated_axiom: atom(), details: String.t()}`
    - For `:trinity_blocked`: `%{layer: atom(), outcome: atom(), failure: map()}`
    - For `:expired_data`: `%{oldest_signal: DateTime.t(), newest_signal: DateTime.t()}`
    - For `:missing_provenance`: `%{signals_without_provenance: integer()}`

  ## Returns

  - `{:ok, failure_response()}` - Structured failure response
  - `{:error, :unknown_failure_type}` - Failure type not recognized

  ## Examples

      # Insufficient signals
      iex> {:ok, response} = FailureHandler.handle(:insufficient_signals, %{signal_count: 1})
      iex> response.failure_type
      :insufficient_signals
      iex> response.recommendation
      :defer

      # Axiom violation with details
      iex> context = %{violated_axiom: :signal_plurality, details: "Only 1 signal"}
      iex> {:ok, response} = FailureHandler.handle(:axiom_violation, context)
      iex> response.context.violated_axiom
      :signal_plurality
  """
  @spec handle(failure_type(), map()) ::
          {:ok, failure_response()} | {:error, :unknown_failure_type}
  def handle(failure_type, context \\ %{})

  def handle(failure_type, context) when failure_type in @failure_types do
    response = %{
      failure_type: failure_type,
      explanation: explain(failure_type),
      remediation: suggest_remediation(failure_type),
      context: enrich_context(failure_type, context),
      recommendation: :defer,
      timestamp: DateTime.utc_now()
    }

    {:ok, response}
  end

  def handle(_unknown_type, _context) do
    {:error, :unknown_failure_type}
  end

  @doc """
  Generates a human-readable explanation for a failure type.

  Explanations follow NABLA principles:
  1. State what failed
  2. Explain WHY it failed (epistemic rationale)
  3. Reinforce the principle being protected

  ## Parameters

  - `failure_type` - The failure type to explain

  ## Returns

  A multi-line string with detailed explanation.

  ## Examples

      iex> explanation = FailureHandler.explain(:insufficient_signals)
      iex> String.contains?(explanation, "Axiom 1")
      true

      iex> explanation = FailureHandler.explain(:missing_provenance)
      iex> String.contains?(explanation, "Axiom 7")
      true
  """
  @spec explain(failure_type()) :: String.t()
  def explain(:insufficient_signals) do
    """
    FAILURE: Insufficient Signals

    Analysis cannot proceed because fewer than 2 signals are present.
    This violates Axiom 1 (Signal Plurality): "No single signal is meaningful."

    A single observation, no matter how strong, cannot establish a belief.
    This constraint exists to prevent overreliance on single sources and
    requires corroboration from multiple independent signals.

    Epistemic impact: Analysis deferred until sufficient signals available.
    """
  end

  def explain(:no_convergence) do
    """
    FAILURE: No Signal Convergence

    The available signals do not converge to a coherent conclusion.
    While individual signals may be valid, they point in different directions
    without establishing a dominant pattern.

    This is NOT an error - divergent signals are informative. They indicate:
    - The subject may have multiple valid interpretations
    - Additional context is needed to resolve ambiguity
    - The current signal set is insufficient for this query type

    Epistemic impact: Analysis deferred pending convergent evidence.
    """
  end

  def explain(:axiom_violation) do
    """
    FAILURE: Axiom Violation

    One or more of the 7 non-negotiable operating axioms has been violated.
    The axioms are absolute constraints that cannot be bypassed:

    1. Signal Plurality - No single signal is meaningful
    2. Contradiction Evidence - Contradiction is evidence
    3. Absence Informative - Absence of evidence is informative
    4. Time Decay - Time decay applies to all beliefs
    5. Unknown Valid - Unknown is a valid and often correct state
    6. Source Independence - Independent sources > correlated sources
    7. Provenance Mandatory - All data must have traceable origin

    Axiom violations block the epistemic pipeline to preserve system integrity.

    Epistemic impact: Processing halted until axiom compliance restored.
    """
  end

  def explain(:trinity_blocked) do
    """
    FAILURE: Trinity Gate Blocked

    The hypothesis was rejected by one of the three Trinity Gate layers:

    Layer 1 (Structural): Can this exist coherently in the knowledge graph?
    Layer 2 (Logical): Does this contradict existing rules or prior hypotheses?
    Layer 3 (Formal): Is this conclusion NECESSARY, or merely possible?

    Trinity Gate is a defensive mechanism that prevents invalid, inconsistent,
    or merely possible conclusions from contaminating the epistemic state.
    Passing Trinity does NOT increase confidence - it only removes invalids.

    Epistemic impact: Hypothesis rejected, confidence set to zero or negative.
    """
  end

  def explain(:expired_data) do
    """
    FAILURE: Expired Data

    All available signals have exceeded the time decay threshold.
    Per Axiom 4 (Time Decay): "Time decay applies to all beliefs."

    Evidence ages. What was true yesterday may not be true today.
    Signals older than the decay threshold cannot support confident conclusions
    because the underlying reality may have changed.

    This failure type is especially important for:
    - Identity verification (people change)
    - Risk assessment (circumstances evolve)
    - Behavioral patterns (behaviors shift)

    Epistemic impact: Analysis requires fresh signals from current time period.
    """
  end

  def explain(:missing_provenance) do
    """
    FAILURE: Missing Provenance

    Evidence lacks traceable origin, violating Axiom 7 (Provenance Mandatory):
    "All data must have traceable origin."

    Anonymous claims, orphan data, and unattributed assertions cannot enter
    the epistemic pipeline without explicit provenance markers. Even if the
    source is "unknown source", that must be explicitly stated.

    Provenance enables:
    - Source quality assessment
    - Correlation detection (same upstream source = 1 signal, not 2)
    - Audit trails for conclusions
    - Trust chain verification

    Epistemic impact: Signals without provenance excluded from analysis.
    """
  end

  @doc """
  Suggests remediation actions for a specific failure type.

  Remediation suggestions guide users toward valid epistemic queries.
  Each set of suggestions is tailored to the specific failure type and
  provides actionable steps to resolve the failure.

  ## Parameters

  - `failure_type` - The failure type to get remediation for

  ## Returns

  List of remediation suggestion strings.

  ## Examples

      iex> suggestions = FailureHandler.suggest_remediation(:insufficient_signals)
      iex> length(suggestions) >= 3
      true

      iex> suggestions = FailureHandler.suggest_remediation(:expired_data)
      iex> Enum.any?(suggestions, &String.contains?(&1, "fresh"))
      true
  """
  @spec suggest_remediation(failure_type()) :: [String.t()]
  def suggest_remediation(:insufficient_signals) do
    [
      "Add at least 2 signals from different modalities (textual, visual, structured, etc.)",
      "Request an observation period to collect additional signals",
      "Defer analysis until more evidence becomes available",
      "Consider if the question can be reformulated with available data"
    ]
  end

  def suggest_remediation(:no_convergence) do
    [
      "Add signals from different modalities to provide cross-validation",
      "Narrow the scope of the query to reduce ambiguity",
      "Accept that 'unknown' is a valid current state",
      "Request time to observe which signal pattern becomes dominant",
      "Consider that divergence itself may be the answer (complex/multifaceted subject)"
    ]
  end

  def suggest_remediation(:axiom_violation) do
    [
      "Review which specific axiom was violated and address it directly",
      "Ensure all signals have timestamps (Axiom 4)",
      "Ensure all signals have provenance (Axiom 7)",
      "Provide at least 2 signals (Axiom 1)",
      "Preserve contradictions rather than averaging them (Axiom 2)",
      "Allow 'unknown' as a valid conclusion (Axiom 5)"
    ]
  end

  def suggest_remediation(:trinity_blocked) do
    [
      "Address the specific layer failure (structural, logical, or formal)",
      "For Layer 1: Ensure hypothesis connects to existing knowledge graph",
      "For Layer 2: Make all assumptions explicit, resolve contradictions",
      "For Layer 3: Strengthen evidence to move from 'possible' to 'necessary'",
      "Consider reformulating hypothesis with stronger supporting signals"
    ]
  end

  def suggest_remediation(:expired_data) do
    [
      "Collect fresh signals from the current time period",
      "Verify if the subject/context has changed since signals were collected",
      "Request new observations if original sources are still accessible",
      "Consider the query with explicit temporal constraints",
      "Use historical signals only for historical questions"
    ]
  end

  def suggest_remediation(:missing_provenance) do
    [
      "Add source/provenance field to each signal",
      "Even 'unknown source' is valid provenance - make it explicit",
      "Document the origin of each piece of evidence",
      "If signals come from the same upstream source, mark as correlated",
      "Create an audit trail for how evidence was obtained"
    ]
  end

  @doc """
  Converts a failure context to a full NABLA Output format.

  This allows failures to flow through the same output pipeline as successful
  analyses. The output will have:
  - Entity estimate marked as failed
  - Empty signal clusters (or partial if some valid)
  - Failure context in epistemic state
  - Recommendation of :defer
  - Explicit confidence of 0.0

  ## Parameters

  - `failure_context` - Map containing:
    - `:failure_type` - The type of failure (required)
    - `:signals` - Any signals that were present (optional)
    - `:context` - Additional failure context (optional)

  ## Returns

  - `{:ok, %Output{}}` - NABLA Output struct representing the failure
  - `{:error, :missing_failure_type}` - failure_type not provided

  ## Examples

      iex> ctx = %{failure_type: :insufficient_signals, signals: [%{data: "x"}]}
      iex> {:ok, output} = FailureHandler.to_output(ctx)
      iex> output.recommendation
      :defer
      iex> output.entity_estimate.classification
      :failed

      iex> FailureHandler.to_output(%{})
      {:error, :missing_failure_type}
  """
  @spec to_output(map()) :: {:ok, Output.t()} | {:error, :missing_failure_type}
  def to_output(%{failure_type: failure_type} = failure_context) do
    signals = Map.get(failure_context, :signals, [])
    context = Map.get(failure_context, :context, %{})

    output = %Output{
      entity_estimate: build_failed_entity_estimate(failure_type, context),
      signal_clusters: build_partial_signal_clusters(signals),
      contradictions: [],
      epistemic_state: build_failure_epistemic_state(failure_type, context),
      recommendation: :defer,
      confidence_boundaries: build_failure_confidence_boundaries(failure_type),
      generated_at: DateTime.utc_now()
    }

    {:ok, output}
  end

  def to_output(_) do
    {:error, :missing_failure_type}
  end

  @doc """
  Checks if signals are expired based on time decay threshold.

  Signals older than the threshold (default 30 days) are considered expired.
  This is a utility function for detecting `:expired_data` failures.

  ## Parameters

  - `signals` - List of signal maps with `:timestamp` or `:created_at` fields
  - `opts` - Options:
    - `:threshold_days` - Days until expiration (default: 30)
    - `:reference_time` - Reference time for comparison (default: now)

  ## Returns

  - `true` - All signals are expired
  - `false` - At least one signal is fresh

  ## Examples

      iex> old_time = DateTime.add(DateTime.utc_now(), -60, :day)
      iex> signals = [%{timestamp: old_time}]
      iex> FailureHandler.all_signals_expired?(signals)
      true

      iex> signals = [%{timestamp: DateTime.utc_now()}]
      iex> FailureHandler.all_signals_expired?(signals)
      false
  """
  @spec all_signals_expired?([map()], keyword()) :: boolean()
  def all_signals_expired?(signals, opts \\ [])

  def all_signals_expired?([], _opts), do: true

  def all_signals_expired?(signals, opts) do
    threshold_days = Keyword.get(opts, :threshold_days, @time_decay_threshold_days)
    reference_time = Keyword.get(opts, :reference_time, DateTime.utc_now())

    Enum.all?(signals, fn signal ->
      timestamp = Map.get(signal, :timestamp) || Map.get(signal, :created_at)

      case timestamp do
        nil -> true
        ts -> DateTime.diff(reference_time, ts, :day) > threshold_days
      end
    end)
  end

  @doc """
  Checks if any signals are missing provenance.

  Signals must have `:source`, `:provenance`, or `:origin` field to pass.
  This is a utility function for detecting `:missing_provenance` failures.

  ## Parameters

  - `signals` - List of signal maps

  ## Returns

  - `true` - At least one signal lacks provenance
  - `false` - All signals have provenance

  ## Examples

      iex> signals = [%{data: "x", source: "api"}]
      iex> FailureHandler.any_missing_provenance?(signals)
      false

      iex> signals = [%{data: "x"}]
      iex> FailureHandler.any_missing_provenance?(signals)
      true
  """
  @spec any_missing_provenance?([map()]) :: boolean()
  def any_missing_provenance?(signals) do
    Enum.any?(signals, fn signal ->
      not (Map.has_key?(signal, :source) or
             Map.has_key?(signal, :provenance) or
             Map.has_key?(signal, :origin))
    end)
  end

  @doc """
  Detects the appropriate failure type from a context map.

  Analyzes the context to determine which failure type (if any) applies.
  Checks failures in order of precedence.

  ## Parameters

  - `context` - Map containing:
    - `:signals` - List of signals
    - `:convergence_score` - Optional convergence metric
    - `:trinity_result` - Optional Trinity Gate result
    - `:axiom_check` - Optional axiom check result

  ## Returns

  - `{:failure, failure_type, details}` - Failure detected with type and details
  - `:ok` - No failure detected

  ## Examples

      iex> ctx = %{signals: [%{data: "x"}]}
      iex> FailureHandler.detect_failure(ctx)
      {:failure, :insufficient_signals, %{signal_count: 1}}

      iex> ctx = %{signals: [%{timestamp: now, source: "a"}, %{timestamp: now, source: "b"}]}
      iex> FailureHandler.detect_failure(ctx)
      :ok
  """
  @spec detect_failure(map()) :: {:failure, failure_type(), map()} | :ok
  def detect_failure(context) do
    signals = Map.get(context, :signals, [])

    cond do
      # Check for insufficient signals first (Axiom 1)
      length(signals) < 2 ->
        {:failure, :insufficient_signals, %{signal_count: length(signals)}}

      # Check for missing provenance (Axiom 7)
      any_missing_provenance?(signals) ->
        count = Enum.count(signals, &missing_provenance?/1)
        {:failure, :missing_provenance, %{signals_without_provenance: count}}

      # Check for expired data (Axiom 4)
      all_signals_expired?(signals) ->
        timestamps = extract_timestamps(signals)

        {:failure, :expired_data,
         %{
           oldest_signal: Enum.min(timestamps, DateTime, fn -> nil end),
           newest_signal: Enum.max(timestamps, DateTime, fn -> nil end)
         }}

      # Check for axiom violation from context
      Map.has_key?(context, :axiom_check) and elem(context.axiom_check, 0) == :violation ->
        {:violation, axiom, details} = context.axiom_check
        {:failure, :axiom_violation, %{violated_axiom: axiom, details: details}}

      # Check for Trinity Gate block
      Map.has_key?(context, :trinity_result) and elem(context.trinity_result, 0) == :blocked ->
        {:blocked, layer, outcome, failure} = context.trinity_result
        {:failure, :trinity_blocked, %{layer: layer, outcome: outcome, failure: failure}}

      # Check for convergence failure
      Map.has_key?(context, :convergence_score) and context.convergence_score < 0.3 ->
        {:failure, :no_convergence,
         %{signals: signals, convergence_score: context.convergence_score}}

      # No failure detected
      true ->
        :ok
    end
  end

  # ===========================================================================
  # Private: Context Enrichment
  # ===========================================================================

  defp enrich_context(:insufficient_signals, context) do
    Map.merge(
      %{
        minimum_required: 2,
        axiom_reference: "Axiom 1: Signal Plurality"
      },
      context
    )
  end

  defp enrich_context(:no_convergence, context) do
    Map.merge(
      %{
        convergence_threshold: 0.3,
        recommendation: "Add cross-modal signals or narrow query scope"
      },
      context
    )
  end

  defp enrich_context(:axiom_violation, context) do
    Map.merge(
      %{
        axiom_count: 7,
        axiom_documentation: "See PrismaticNabla.Axioms for full details"
      },
      context
    )
  end

  defp enrich_context(:trinity_blocked, context) do
    Map.merge(
      %{
        trinity_layers: [:structural, :logical, :formal],
        trinity_documentation: "See PrismaticNabla.TrinityGate for layer details"
      },
      context
    )
  end

  defp enrich_context(:expired_data, context) do
    Map.merge(
      %{
        time_decay_threshold_days: @time_decay_threshold_days,
        axiom_reference: "Axiom 4: Time Decay"
      },
      context
    )
  end

  defp enrich_context(:missing_provenance, context) do
    Map.merge(
      %{
        required_fields: [:source, :provenance, :origin],
        axiom_reference: "Axiom 7: Provenance Mandatory"
      },
      context
    )
  end

  # ===========================================================================
  # Private: Output Building Helpers
  # ===========================================================================

  defp build_failed_entity_estimate(failure_type, context) do
    %{
      classification: :failed,
      subject: Map.get(context, :subject, :unknown),
      confidence_range: {0.0, 0.0},
      confidence_level: :none,
      failure_type: failure_type,
      alternatives: []
    }
  end

  defp build_partial_signal_clusters(signals) do
    signals
    |> Enum.group_by(&Map.get(&1, :modality, :unknown))
    |> Enum.map(fn {modality, cluster_signals} ->
      %{
        modality: modality,
        signals: cluster_signals,
        count: length(cluster_signals),
        status: :partial
      }
    end)
  end

  defp build_failure_epistemic_state(failure_type, context) do
    %{
      current_state: :failed,
      failure_type: failure_type,
      justification: explain(failure_type),
      context: context,
      last_transition: DateTime.utc_now()
    }
  end

  defp build_failure_confidence_boundaries(failure_type) do
    %{
      would_change_if: suggest_remediation(failure_type),
      would_invalidate_if: ["Failure conditions persist"],
      current_factors: %{failure_type: failure_type},
      stability: :blocked
    }
  end

  # ===========================================================================
  # Private: Utility Functions
  # ===========================================================================

  defp missing_provenance?(signal) do
    not (Map.has_key?(signal, :source) or
           Map.has_key?(signal, :provenance) or
           Map.has_key?(signal, :origin))
  end

  defp extract_timestamps(signals) do
    signals
    |> Enum.map(fn signal ->
      Map.get(signal, :timestamp) || Map.get(signal, :created_at)
    end)
    |> Enum.reject(&is_nil/1)
  end
end
