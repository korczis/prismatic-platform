defmodule Prismatic.Epistemic.Invariants do
  @moduledoc """
  LEAN INVARIANT ENFORCEMENT - PHASE 3 ALPINE TASK GRAPH
  =======================================================

  Technical prevention of epistemic sins.

  ## Core Invariants (INV-001 through INV-005)

  1. **INV-001: Observation-Interpretation Boundary**
     - Observations MUST NOT contain interpretive language
     - Blocked at write time

  2. **INV-002: Hypothesis Counterfactual Requirement**
     - All hypotheses MUST include counterfactual conditions
     - Blocked at creation time

  3. **INV-003: Evidence Provenance Chain**
     - All claims MUST trace to observable evidence
     - Verified before storage

  4. **INV-004: Confidence Decay**
     - Confidence MUST decrease over time without reinforcement
     - Applied automatically

  5. **INV-005: Identity Assertion Guard**
     - Identity claims require >= 3 independent sources
     - Blocked if threshold not met

  ## Epistemic Fail States

  When invariants are violated or uncertainty is too high:

  - `:downgrade` - Reduce confidence, flag for review
  - `:silence` - Refuse to output conclusion
  - `:explicit_uncertainty` - Output "I don't know"

  ## Usage

      alias Prismatic.Epistemic.Invariants

      # Validate before graph write
      case Invariants.validate_for_storage(node) do
        {:ok, :valid} -> store(node)
        {:error, violation} -> handle_violation(violation)
      end

      # Check if system should output conclusion
      case Invariants.check_output_safety(hypothesis) do
        {:ok, :safe} -> output(hypothesis)
        {:silence, reason} -> output_silence(reason)
        {:explicit_uncertainty, reason} -> output_uncertainty(reason)
      end
  """

  require Logger

  alias Prismatic.Epistemic.Hypothesis

  # ============================================================================
  # CONFIGURATION
  # ============================================================================

  @confidence_silence_threshold 0.25
  @confidence_uncertainty_threshold 0.4
  @confidence_spread_uncertainty_threshold 0.35
  @min_evidence_for_identity 3
  @max_decay_days_before_silence 90

  # Forbidden patterns in observation layer
  @forbidden_observation_patterns [
    ~r/\b(seems?|appears?|suggests?|implies?|indicates?|likely|probably|possibly|potentially)\b/i,
    ~r/\b(might|could|would|should|may)\s+(be|have|do)\b/i,
    ~r/\b(perceived|interpreted|believed|assumed|inferred)\b/i,
    ~r/\b(reputation|trustworthy|reliable|credible|suspicious)\b/i,
    ~r/\b(good person|bad actor|malicious|benign)\b/i,
    ~r/\b(definitely|certainly|undoubtedly|always|never)\b/i
  ]

  # ============================================================================
  # INVARIANT VIOLATION TYPES
  # ============================================================================

  defmodule Violation do
    @moduledoc "Represents an invariant violation."

    @enforce_keys [:invariant_id, :severity, :message]
    defstruct [
      :invariant_id,
      :invariant_name,
      :severity,
      :message,
      :node_id,
      :context,
      :recommendation,
      :detected_at
    ]

    @type severity :: :critical | :error | :warning | :info
    @type t :: %__MODULE__{
            invariant_id: String.t(),
            invariant_name: String.t() | nil,
            severity: severity(),
            message: String.t(),
            node_id: String.t() | nil,
            context: map() | nil,
            recommendation: String.t() | nil,
            detected_at: DateTime.t() | nil
          }
  end

  # ============================================================================
  # GRAPH WRITE BLOCKING
  # ============================================================================

  @doc """
  Validates a node before storage. Blocks writes that violate invariants.

  This is the primary gate for the KUZU layer - no data enters
  without passing validation.

  ## Returns

  - `{:ok, :valid}` - Node passes all invariants
  - `{:error, [Violation.t()]}` - List of violations blocking storage
  """
  @spec validate_for_storage(map()) :: {:ok, :valid} | {:error, [Violation.t()]}
  def validate_for_storage(node) when is_map(node) do
    violations = []

    # INV-001: Check observation-interpretation boundary
    violations = check_observation_boundary(node, violations)

    # INV-002: Check counterfactual requirement (for hypotheses)
    violations = check_counterfactual_requirement(node, violations)

    # INV-003: Check evidence provenance
    violations = check_evidence_provenance(node, violations)

    # INV-005: Check identity assertion guard
    violations = check_identity_assertion(node, violations)

    case violations do
      [] -> {:ok, :valid}
      _ -> {:error, Enum.reverse(violations)}
    end
  end

  # ============================================================================
  # INV-001: OBSERVATION-INTERPRETATION BOUNDARY
  # ============================================================================

  defp check_observation_boundary(node, violations) do
    layer = Map.get(node, :epistemic_layer) || Map.get(node, :layer)

    if layer == :observation do
      content = extract_content(node)

      if contains_interpretive_language?(content) do
        violation = %Violation{
          invariant_id: "INV-001",
          invariant_name: "ObservationInterpretationBoundary",
          severity: :critical,
          message:
            "Observation contains interpretive language. Move interpretation to hypothesis layer.",
          node_id: Map.get(node, :id),
          context: %{content_sample: truncate(content, 100)},
          recommendation:
            "Remove interpretive words (seems, likely, appears, etc.) or reclassify as hypothesis.",
          detected_at: DateTime.utc_now()
        }

        [violation | violations]
      else
        violations
      end
    else
      violations
    end
  end

  defp contains_interpretive_language?(content) when is_binary(content) do
    Enum.any?(@forbidden_observation_patterns, &Regex.match?(&1, content))
  end

  defp contains_interpretive_language?(content) when is_map(content) do
    content
    |> Jason.encode!()
    |> contains_interpretive_language?()
  rescue
    _ -> false
  end

  defp contains_interpretive_language?(_), do: false

  defp extract_content(node) do
    Map.get(node, :raw_data) ||
      Map.get(node, :raw_content) ||
      Map.get(node, :content) ||
      Map.get(node, :claim) ||
      ""
  end

  # ============================================================================
  # INV-002: HYPOTHESIS COUNTERFACTUAL REQUIREMENT
  # ============================================================================

  defp check_counterfactual_requirement(node, violations) do
    layer = Map.get(node, :epistemic_layer) || Map.get(node, :layer)

    if layer == :interpretation do
      counterfactuals =
        Map.get(node, :counterfactuals) || Map.get(node, :counterfactual_conditions)

      if is_nil(counterfactuals) or counterfactuals == [] do
        violation = %Violation{
          invariant_id: "INV-002",
          invariant_name: "HypothesisCounterfactualRequirement",
          severity: :critical,
          message:
            "Hypothesis lacks counterfactual conditions. Must specify what would invalidate this hypothesis.",
          node_id: Map.get(node, :id),
          context: %{claim: Map.get(node, :claim)},
          recommendation:
            "Add at least one counterfactual condition describing when this hypothesis would be false.",
          detected_at: DateTime.utc_now()
        }

        [violation | violations]
      else
        violations
      end
    else
      violations
    end
  end

  # ============================================================================
  # INV-003: EVIDENCE PROVENANCE CHAIN
  # ============================================================================

  defp check_evidence_provenance(node, violations) do
    layer = Map.get(node, :epistemic_layer) || Map.get(node, :layer)

    if layer == :interpretation do
      evidence_ids = Map.get(node, :evidence_ids) || Map.get(node, :supporting_evidence) || []

      if evidence_ids == [] do
        violation = %Violation{
          invariant_id: "INV-003",
          invariant_name: "EvidenceProvenanceChain",
          severity: :error,
          message:
            "Hypothesis has no evidence provenance. All claims must trace to observable evidence.",
          node_id: Map.get(node, :id),
          context: %{},
          recommendation: "Link hypothesis to at least one observation-layer evidence node.",
          detected_at: DateTime.utc_now()
        }

        [violation | violations]
      else
        violations
      end
    else
      # Check observation layer has source provenance
      if layer == :observation do
        provenance = Map.get(node, :provenance)

        if is_nil(provenance) or provenance == %{} do
          violation = %Violation{
            invariant_id: "INV-003",
            invariant_name: "EvidenceProvenanceChain",
            severity: :warning,
            message: "Observation lacks provenance metadata.",
            node_id: Map.get(node, :id),
            context: %{},
            recommendation: "Add provenance information (source, timestamp, collection method).",
            detected_at: DateTime.utc_now()
          }

          [violation | violations]
        else
          violations
        end
      else
        violations
      end
    end
  end

  # ============================================================================
  # INV-005: IDENTITY ASSERTION GUARD
  # ============================================================================

  defp check_identity_assertion(node, violations) do
    # Check if this is an identity-related claim
    claim = Map.get(node, :claim, "") |> to_string()

    is_identity_claim =
      String.contains?(String.downcase(claim), [
        "identity",
        "is person",
        "same person",
        "identified as"
      ])

    if is_identity_claim do
      evidence_sources =
        Map.get(node, :evidence_sources) ||
          Map.get(node, :supporting_evidence) ||
          []

      unique_sources = evidence_sources |> Enum.uniq() |> Enum.count()

      if unique_sources < @min_evidence_for_identity do
        violation = %Violation{
          invariant_id: "INV-005",
          invariant_name: "IdentityAssertionGuard",
          severity: :critical,
          message:
            "Identity claim requires at least #{@min_evidence_for_identity} independent sources. Found: #{unique_sources}",
          node_id: Map.get(node, :id),
          context: %{
            required: @min_evidence_for_identity,
            actual: unique_sources,
            sources: evidence_sources
          },
          recommendation:
            "Gather additional independent evidence sources before making identity claims.",
          detected_at: DateTime.utc_now()
        }

        [violation | violations]
      else
        violations
      end
    else
      violations
    end
  end

  # ============================================================================
  # OUTPUT SAFETY CHECK (FAIL STATES)
  # ============================================================================

  @doc """
  Checks if it's safe to output a conclusion.

  Implements epistemic fail states:
  - `:silence` - Confidence too low, refuse to output
  - `:explicit_uncertainty` - Uncertainty too high, output "I don't know"
  - `:downgrade` - Confidence degraded, flag for review

  ## Returns

  - `{:ok, :safe}` - Safe to output conclusion
  - `{:silence, reason}` - Must NOT output, silence required
  - `{:explicit_uncertainty, reason}` - Output uncertainty statement
  - `{:downgrade, hypothesis, reason}` - Output with degraded confidence
  """
  @spec check_output_safety(Hypothesis.t() | map()) :: output_safety_result()
  @type output_safety_result ::
          {:ok, :safe}
          | {:silence, String.t()}
          | {:explicit_uncertainty, String.t()}
          | {:downgrade, map(), String.t()}

  def check_output_safety(%Hypothesis{} = hypothesis) do
    check_output_safety_impl(
      hypothesis.current_confidence,
      hypothesis.confidence_range,
      hypothesis.status,
      hypothesis.last_reinforced_at,
      hypothesis.contradicting_evidence
    )
  end

  def check_output_safety(node) when is_map(node) do
    confidence = Map.get(node, :current_confidence) || Map.get(node, :confidence) || 0.5
    range = Map.get(node, :confidence_range) || {confidence - 0.15, confidence + 0.15}
    status = Map.get(node, :status) || :proposed
    last_reinforced = Map.get(node, :last_reinforced_at) || DateTime.utc_now()
    contradicting = Map.get(node, :contradicting_evidence) || []

    check_output_safety_impl(confidence, range, status, last_reinforced, contradicting)
  end

  defp check_output_safety_impl(confidence, {low, high}, status, last_reinforced, contradicting) do
    spread = high - low
    days_since_reinforcement = DateTime.diff(DateTime.utc_now(), last_reinforced, :day)

    cond do
      # SILENCE: Confidence too low
      confidence < @confidence_silence_threshold ->
        {:silence,
         "Confidence #{format_percent(confidence)} below silence threshold. Cannot output conclusion."}

      # SILENCE: Status is refuted
      status == :refuted ->
        {:silence, "Hypothesis has been refuted. Cannot output as conclusion."}

      # SILENCE: Too long without reinforcement
      days_since_reinforcement > @max_decay_days_before_silence ->
        {:silence,
         "No reinforcement for #{days_since_reinforcement} days. Evidence may be stale."}

      # EXPLICIT UNCERTAINTY: High spread
      spread > @confidence_spread_uncertainty_threshold ->
        {:explicit_uncertainty,
         "Confidence range too wide (#{format_percent(low)}-#{format_percent(high)}). System cannot determine conclusion."}

      # EXPLICIT UNCERTAINTY: Low confidence
      confidence < @confidence_uncertainty_threshold ->
        {:explicit_uncertainty,
         "Confidence #{format_percent(confidence)} indicates high uncertainty. Output: 'I don't know.'"}

      # EXPLICIT UNCERTAINTY: Status is undecidable
      status == :undecidable ->
        {:explicit_uncertainty,
         "Hypothesis is undecidable due to conflicting or insufficient evidence."}

      # DOWNGRADE: Significant contradicting evidence
      Enum.count(contradicting) > 2 and confidence < 0.6 ->
        reason = "#{Enum.count(contradicting)} contradicting evidence items. Confidence degraded."
        {:downgrade, %{degraded_confidence: confidence * 0.8, flag: :contradictions}, reason}

      # DOWNGRADE: Status is weakened
      status == :weakened ->
        {:downgrade, %{degraded_confidence: confidence * 0.9, flag: :weakened},
         "Hypothesis weakened by evidence."}

      # SAFE to output
      true ->
        {:ok, :safe}
    end
  end

  # ============================================================================
  # INV-004: CONFIDENCE DECAY ENFORCEMENT
  # ============================================================================

  @doc """
  Applies confidence decay to a hypothesis or batch of hypotheses.

  Called automatically by the system or on-demand.
  """
  @spec enforce_decay(Hypothesis.t()) :: Hypothesis.t()
  def enforce_decay(%Hypothesis{} = hypothesis) do
    Hypothesis.apply_decay(hypothesis)
  end

  @spec enforce_decay_batch([Hypothesis.t()]) :: [Hypothesis.t()]
  def enforce_decay_batch(hypotheses) when is_list(hypotheses) do
    Enum.map(hypotheses, &enforce_decay/1)
  end

  # ============================================================================
  # BATCH VALIDATION
  # ============================================================================

  @doc """
  Validates multiple nodes, returning detailed report.
  """
  @spec validate_batch([map()]) :: validation_report()
  @type validation_report :: %{
          valid: boolean(),
          total: non_neg_integer(),
          passed: non_neg_integer(),
          failed: non_neg_integer(),
          violations: [Violation.t()],
          by_invariant: map()
        }

  def validate_batch(nodes) when is_list(nodes) do
    results =
      Enum.map(nodes, fn node ->
        {node, validate_for_storage(node)}
      end)

    passed = Enum.count(results, fn {_, result} -> result == {:ok, :valid} end)
    failed = Enum.count(results) - passed

    all_violations =
      results
      |> Enum.flat_map(fn
        {_, {:error, violations}} -> violations
        _ -> []
      end)

    by_invariant =
      all_violations
      |> Enum.group_by(& &1.invariant_id)
      |> Enum.map(fn {inv_id, violations} -> {inv_id, Enum.count(violations)} end)
      |> Map.new()

    %{
      valid: failed == 0,
      total: Enum.count(nodes),
      passed: passed,
      failed: failed,
      violations: all_violations,
      by_invariant: by_invariant
    }
  end

  # ============================================================================
  # EXPLICIT UNCERTAINTY OUTPUT
  # ============================================================================

  @doc """
  Generates an explicit uncertainty response.

  Used when the system CANNOT determine a conclusion and must
  say "I don't know" (nevim in Czech).
  """
  @spec generate_uncertainty_response(String.t(), map()) :: map()
  def generate_uncertainty_response(reason, context \\ %{}) do
    %{
      type: :explicit_uncertainty,
      conclusion: nil,
      statement: "NEVIM - I don't know.",
      reason: reason,
      what_would_help: suggest_resolution(context),
      context: context,
      generated_at: DateTime.utc_now()
    }
  end

  @doc """
  Generates a silence response (no output at all).
  """
  @spec generate_silence_response(String.t()) :: map()
  def generate_silence_response(reason) do
    %{
      type: :silence,
      conclusion: nil,
      statement: nil,
      reason: reason,
      action: :suppress_output,
      generated_at: DateTime.utc_now()
    }
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp truncate(text, max_length) when is_binary(text) do
    if String.length(text) > max_length do
      String.slice(text, 0, max_length) <> "..."
    else
      text
    end
  end

  defp truncate(other, _max_length), do: inspect(other)

  defp format_percent(value) when is_float(value) do
    "#{Float.round(value * 100, 1)}%"
  end

  defp suggest_resolution(context) do
    suggestions = []

    suggestions =
      if Map.get(context, :evidence_count, 0) < 3 do
        ["Gather additional evidence sources" | suggestions]
      else
        suggestions
      end

    suggestions =
      if Map.get(context, :has_contradictions, false) do
        ["Resolve contradicting evidence" | suggestions]
      else
        suggestions
      end

    suggestions =
      if Map.get(context, :confidence_spread, 0) > 0.3 do
        ["Narrow confidence range with more specific evidence" | suggestions]
      else
        suggestions
      end

    if suggestions == [] do
      ["Wait for additional information", "Consult domain expert"]
    else
      suggestions
    end
  end

  # ============================================================================
  # INVARIANT LISTING
  # ============================================================================

  @doc """
  Returns list of all enforced invariants.
  """
  @spec list_invariants() :: [map()]
  def list_invariants do
    [
      %{
        id: "INV-001",
        name: "ObservationInterpretationBoundary",
        description: "Observations MUST NOT contain interpretive language",
        enforcement: :write_blocking,
        severity: :critical
      },
      %{
        id: "INV-002",
        name: "HypothesisCounterfactualRequirement",
        description: "All hypotheses MUST include counterfactual conditions",
        enforcement: :write_blocking,
        severity: :critical
      },
      %{
        id: "INV-003",
        name: "EvidenceProvenanceChain",
        description: "All claims MUST trace to observable evidence",
        enforcement: :write_blocking,
        severity: :error
      },
      %{
        id: "INV-004",
        name: "ConfidenceDecay",
        description: "Confidence MUST decrease over time without reinforcement",
        enforcement: :automatic,
        severity: :warning
      },
      %{
        id: "INV-005",
        name: "IdentityAssertionGuard",
        description:
          "Identity claims require >= #{@min_evidence_for_identity} independent sources",
        enforcement: :write_blocking,
        severity: :critical
      }
    ]
  end
end
