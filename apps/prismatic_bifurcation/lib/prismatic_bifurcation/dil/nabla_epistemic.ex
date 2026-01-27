defmodule PrismaticBifurcation.DIL.NablaEpistemic do
  @moduledoc """
  Decision Integrity Layer - NABLA Epistemic Enhancement.

  Provides epistemic uncertainty handling for orchestration decisions
  using the NABLA framework with counterfactual analysis, enhanced
  provenance tracking, and confidence-gated execution.

  ## NABLA Integration

  This module enhances the 7 NABLA axioms for orchestration decisions:

  1. **Signal Plurality** - Multiple decision signals required
  2. **Contradiction Evidence** - Preserve conflicting recommendations
  3. **Absence Informative** - Track missing expected information
  4. **Time Decay** - Decision confidence decays over time
  5. **Unknown Valid** - "Unknown" is a valid decision state
  6. **Source Independence** - Weight independent sources higher
  7. **Provenance Mandatory** - All decisions traceable to source

  ## Counterfactual Analysis

  For every decision, analyze:
  - What if we chose differently?
  - What alternatives were available?
  - What would change the decision?

  ## Confidence Gating

  Decisions are gated by confidence thresholds:
  - Critical decisions: tau >= 0.95
  - Standard operations: tau >= 0.80
  - Exploratory analysis: tau >= 0.60
  - Research queries: tau >= 0.50

  ## Usage

      # Epistemic assessment of decision
      {:ok, assessment} = NablaEpistemic.assess_decision(decision_context)

      # Counterfactual analysis
      {:ok, counterfactuals} = NablaEpistemic.analyze_counterfactuals(
        decision, alternatives
      )

      # Confidence-gated execution
      {:ok, result} = NablaEpistemic.execute_gated(
        decision, tau: 0.85, execution_fn
      )

  """

  require Logger

  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.Nabla.AxiomEnforcement

  # ---------------------------------------------------------------------------
  # Types
  # ---------------------------------------------------------------------------

  @typedoc "Decision context for epistemic assessment"
  @type decision_context :: %{
          decision_id: String.t(),
          decision_type: atom(),
          signals: [signal()],
          alternatives: [alternative()],
          constraints: [constraint()],
          timestamp: DateTime.t(),
          source: String.t()
        }

  @typedoc "Signal supporting a decision"
  @type signal :: %{
          id: String.t(),
          source: String.t(),
          timestamp: DateTime.t(),
          value: term(),
          confidence: float(),
          provenance: map()
        }

  @typedoc "Alternative decision option"
  @type alternative :: %{
          id: String.t(),
          description: String.t(),
          expected_outcome: map(),
          risk_level: atom(),
          confidence: float()
        }

  @typedoc "Constraint on decision"
  @type constraint :: %{
          type: atom(),
          description: String.t(),
          satisfied: boolean(),
          impact: atom()
        }

  @typedoc "Epistemic assessment result"
  @type epistemic_assessment :: %{
          decision_id: String.t(),
          epistemic_confidence: float(),
          epistemic_uncertainty: float(),
          axiom_compliance: axiom_compliance(),
          counterfactual_summary: counterfactual_summary(),
          provenance_chain: [provenance_entry()],
          gating_result: gating_result(),
          timestamp: DateTime.t()
        }

  @typedoc "NABLA axiom compliance status"
  @type axiom_compliance :: %{
          signal_plurality: boolean(),
          contradiction_preserved: boolean(),
          absence_tracked: boolean(),
          time_decay_applied: boolean(),
          unknown_valid: boolean(),
          sources_independent: boolean(),
          provenance_complete: boolean(),
          overall_compliant: boolean()
        }

  @typedoc "Counterfactual analysis summary"
  @type counterfactual_summary :: %{
          alternatives_analyzed: non_neg_integer(),
          best_alternative: alternative() | nil,
          decision_stability: float(),
          sensitivity_factors: [String.t()],
          what_if_scenarios: [what_if_scenario()]
        }

  @typedoc "What-if scenario"
  @type what_if_scenario :: %{
          condition: String.t(),
          outcome_change: String.t(),
          probability: float()
        }

  @typedoc "Provenance entry"
  @type provenance_entry :: %{
          source: String.t(),
          timestamp: DateTime.t(),
          action: String.t(),
          data_hash: String.t()
        }

  @typedoc "Confidence gating result"
  @type gating_result :: %{
          gate_passed: boolean(),
          threshold: float(),
          actual_confidence: float(),
          gate_type: atom()
        }

  # ---------------------------------------------------------------------------
  # Confidence Thresholds
  # ---------------------------------------------------------------------------

  @critical_threshold 0.95
  @standard_threshold 0.80
  @exploratory_threshold 0.60
  @research_threshold 0.50

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Perform comprehensive epistemic assessment of a decision.

  Evaluates the decision against all 7 NABLA axioms, performs
  counterfactual analysis, and applies confidence gating.

  ## Parameters

  - `context` - Decision context with signals, alternatives, constraints

  ## Returns

  - `{:ok, epistemic_assessment()}` - Assessment complete
  - `{:error, reason}` - Assessment failed

  ## Examples

      iex> context = %{
      ...>   decision_id: "dec_123",
      ...>   decision_type: :orchestration,
      ...>   signals: [signal1, signal2],
      ...>   alternatives: [alt1, alt2]
      ...> }
      iex> {:ok, assessment} = NablaEpistemic.assess_decision(context)
      iex> assessment.epistemic_confidence > 0
      true

  """
  @spec assess_decision(decision_context()) ::
          {:ok, epistemic_assessment()} | {:error, term()}
  def assess_decision(context) do
    Logger.debug("[DIL.NablaEpistemic] Assessing decision #{context.decision_id}")

    # Step 1: Check NABLA axiom compliance
    axiom_compliance = check_axiom_compliance(context)

    # Step 2: Calculate epistemic confidence and uncertainty
    {confidence, uncertainty} = calculate_epistemic_values(context, axiom_compliance)

    # Step 3: Perform counterfactual analysis
    counterfactual_summary = analyze_counterfactuals_internal(context)

    # Step 4: Build provenance chain
    provenance_chain = build_provenance_chain(context)

    # Step 5: Determine gating result
    gate_type = determine_gate_type(context.decision_type)
    gating_result = check_confidence_gate(confidence, gate_type)

    assessment = %{
      decision_id: context.decision_id,
      epistemic_confidence: confidence,
      epistemic_uncertainty: uncertainty,
      axiom_compliance: axiom_compliance,
      counterfactual_summary: counterfactual_summary,
      provenance_chain: provenance_chain,
      gating_result: gating_result,
      timestamp: DateTime.utc_now()
    }

    {:ok, assessment}
  end

  @doc """
  Analyze counterfactual scenarios for a decision.

  For each alternative, analyzes what would happen if it were
  chosen instead of the primary decision.

  ## Parameters

  - `decision` - The primary decision being made
  - `alternatives` - List of alternative decisions

  ## Returns

  - `{:ok, counterfactual_analysis}` - Analysis complete

  """
  @spec analyze_counterfactuals(map(), [alternative()]) ::
          {:ok, map()}
  def analyze_counterfactuals(decision, alternatives) do
    Logger.debug("[DIL.NablaEpistemic] Analyzing #{length(alternatives)} counterfactuals")

    scenarios = Enum.map(alternatives, fn alt ->
      %{
        alternative_id: alt.id,
        condition: "If #{alt.description} were chosen",
        outcome_change: compare_outcomes(decision, alt),
        probability: alt.confidence,
        risk_delta: compare_risks(decision, alt)
      }
    end)

    # Find best alternative
    best_alternative = find_best_alternative(alternatives)

    # Calculate decision stability
    stability = calculate_decision_stability(decision, alternatives)

    # Identify sensitivity factors
    sensitivity_factors = identify_sensitivity_factors(decision, alternatives)

    analysis = %{
      decision_id: Map.get(decision, :id, "unknown"),
      alternatives_analyzed: length(alternatives),
      scenarios: scenarios,
      best_alternative: best_alternative,
      decision_stability: stability,
      sensitivity_factors: sensitivity_factors,
      analysis_timestamp: DateTime.utc_now()
    }

    {:ok, analysis}
  end

  @doc """
  Execute decision with confidence gating.

  Only executes if confidence meets the specified threshold.

  ## Parameters

  - `decision` - Decision to execute
  - `execution_fn` - Function to execute
  - `opts` - Options including `:tau` threshold

  ## Returns

  - `{:ok, result}` - Gate passed, execution succeeded
  - `{:gate_failed, gating_result}` - Confidence below threshold
  - `{:error, reason}` - Execution failed

  """
  @spec execute_gated(map(), (-> term()), keyword()) ::
          {:ok, term()} | {:gate_failed, gating_result()} | {:error, term()}
  def execute_gated(decision, execution_fn, opts \\ []) do
    tau = Keyword.get(opts, :tau, @standard_threshold)
    gate_type = Keyword.get(opts, :gate_type, :standard)

    confidence = Map.get(decision, :confidence, 0.0)

    gating_result = %{
      gate_passed: confidence >= tau,
      threshold: tau,
      actual_confidence: confidence,
      gate_type: gate_type
    }

    if gating_result.gate_passed do
      Logger.debug("[DIL.NablaEpistemic] Gate passed, executing decision")
      try do
        result = execution_fn.()
        {:ok, result}
      rescue
        error -> {:error, error}
      end
    else
      Logger.warning("[DIL.NablaEpistemic] Gate failed: confidence=#{confidence} tau=#{tau}")
      {:gate_failed, gating_result}
    end
  end

  @doc """
  Apply time decay to decision confidence.

  Per NABLA Axiom 4, confidence decays over time.

  ## Parameters

  - `decision` - Decision with confidence and timestamp
  - `current_time` - Current time for decay calculation

  ## Returns

  Decision with decayed confidence.

  """
  @spec apply_time_decay(map(), DateTime.t()) :: map()
  def apply_time_decay(decision, current_time \\ DateTime.utc_now()) do
    original_confidence = Map.get(decision, :confidence, 1.0)
    decision_time = Map.get(decision, :timestamp, current_time)

    # Calculate age in hours
    age_hours = DateTime.diff(current_time, decision_time, :hour)

    # Apply decay (1% per hour, minimum 50% confidence)
    decay_rate = 0.01
    decay_factor = min(1.0, age_hours * decay_rate)
    decayed_confidence = max(0.5, original_confidence * (1.0 - decay_factor))

    decision
    |> Map.put(:confidence, decayed_confidence)
    |> Map.put(:original_confidence, original_confidence)
    |> Map.put(:time_decay_applied, true)
    |> Map.put(:age_hours, age_hours)
  end

  @doc """
  Check if decision meets signal plurality requirement.

  Per NABLA Axiom 1, at least 2 independent signals required.

  ## Parameters

  - `signals` - List of signals supporting decision

  ## Returns

  - `{:ok, :plural}` - Signal plurality satisfied
  - `{:error, :insufficient_signals}` - Not enough signals

  """
  @spec check_signal_plurality([signal()]) ::
          {:ok, :plural} | {:error, :insufficient_signals}
  def check_signal_plurality(signals) when length(signals) >= 2 do
    # Also check source independence
    sources = Enum.map(signals, & &1.source) |> Enum.uniq()

    if length(sources) >= 2 do
      {:ok, :plural}
    else
      {:error, :insufficient_signals}
    end
  end

  def check_signal_plurality(_signals) do
    {:error, :insufficient_signals}
  end

  @doc """
  Preserve contradiction evidence for decision.

  Per NABLA Axiom 2, contradictions must be preserved.

  ## Parameters

  - `decision` - Primary decision
  - `contradicting_signals` - Signals that contradict the decision

  ## Returns

  Decision with contradictions preserved in metadata.

  """
  @spec preserve_contradictions(map(), [signal()]) :: map()
  def preserve_contradictions(decision, contradicting_signals) do
    contradictions = Enum.map(contradicting_signals, fn signal ->
      %{
        signal_id: signal.id,
        source: signal.source,
        value: signal.value,
        confidence: signal.confidence,
        contradiction_type: determine_contradiction_type(decision, signal)
      }
    end)

    decision
    |> Map.update(:metadata, %{}, fn meta ->
      Map.put(meta, :preserved_contradictions, contradictions)
    end)
    |> Map.put(:has_contradictions, length(contradictions) > 0)
    |> Map.put(:contradiction_count, length(contradictions))
  end

  @doc """
  Track absence of expected information.

  Per NABLA Axiom 3, absence is informative.

  ## Parameters

  - `context` - Decision context
  - `expected_signals` - List of expected signal types

  ## Returns

  Absence tracking result.

  """
  @spec track_absence(decision_context(), [atom()]) :: map()
  def track_absence(context, expected_signals) do
    actual_signal_types = context.signals
    |> Enum.map(& &1.type)
    |> Enum.uniq()

    missing_signals = expected_signals -- actual_signal_types

    %{
      expected: expected_signals,
      present: actual_signal_types,
      missing: missing_signals,
      absence_count: length(missing_signals),
      absence_significance: calculate_absence_significance(missing_signals),
      tracked_at: DateTime.utc_now()
    }
  end

  @doc """
  Build comprehensive provenance chain for decision.

  Per NABLA Axiom 7, all decisions must be traceable.

  ## Parameters

  - `context` - Decision context

  ## Returns

  List of provenance entries tracing decision lineage.

  """
  @spec build_full_provenance(decision_context()) :: [provenance_entry()]
  def build_full_provenance(context) do
    # Start with signal provenance
    signal_provenance = Enum.map(context.signals, fn signal ->
      %{
        source: signal.source,
        timestamp: signal.timestamp,
        action: "signal_received",
        data_hash: hash_data(signal.value)
      }
    end)

    # Add decision creation entry
    decision_entry = %{
      source: context.source,
      timestamp: context.timestamp,
      action: "decision_created",
      data_hash: hash_data(context)
    }

    [decision_entry | signal_provenance]
    |> Enum.sort_by(& &1.timestamp, DateTime)
  end

  @doc """
  Create DIL-compliant DecisionEnvelope with epistemic enhancement.

  ## Parameters

  - `assessment` - Epistemic assessment result
  - `payload` - Decision payload

  ## Returns

  - `{:ok, envelope}` - DIL-compliant envelope
  - `{:error, reason}` - Creation failed

  """
  @spec to_decision_envelope(epistemic_assessment(), map()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  def to_decision_envelope(assessment, payload) do
    # Determine decision type based on gating
    decision_type = if assessment.gating_result.gate_passed do
      :state_change
    else
      :no_decision
    end

    # Apply epistemic cap
    {confidence, uncertainty} = apply_epistemic_cap(
      assessment.epistemic_confidence,
      assessment.epistemic_uncertainty
    )

    # Build uncertainty sources from assessment
    uncertainty_sources = build_uncertainty_sources(assessment)

    envelope = DecisionEnvelope.new(
      decision_type: decision_type,
      confidence: confidence,
      uncertainty: uncertainty,
      source: "#{__MODULE__}.to_decision_envelope/2",
      payload: payload,
      evidence: %{
        axiom_compliance: assessment.axiom_compliance.overall_compliant,
        counterfactuals_analyzed: assessment.counterfactual_summary.alternatives_analyzed,
        decision_stability: assessment.counterfactual_summary.decision_stability,
        provenance_entries: length(assessment.provenance_chain),
        gate_passed: assessment.gating_result.gate_passed
      },
      uncertainty_sources: uncertainty_sources,
      metadata: %{
        decision_id: assessment.decision_id,
        gate_type: assessment.gating_result.gate_type,
        assessment_timestamp: assessment.timestamp
      }
    )

    case DecisionEnvelope.validate(envelope, level: :l2) do
      {:ok, validated} -> DecisionEnvelope.seal(validated)
      {:error, violations} -> {:error, {:validation_failed, violations}}
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Axiom Compliance
  # ---------------------------------------------------------------------------

  defp check_axiom_compliance(context) do
    signals = Map.get(context, :signals, [])

    # Build detection context for AxiomEnforcement
    detection_context = %{
      signals: signals,
      timestamp: context.timestamp,
      source: context.source,
      track_absence: true,
      force_conclusion: false
    }

    # Check with AxiomEnforcement
    enforcement_result = AxiomEnforcement.enforce_all(detection_context)

    # Build detailed compliance status
    %{
      signal_plurality: length(signals) >= 2,
      contradiction_preserved: not Map.get(context, :contradictions_hidden, false),
      absence_tracked: Map.get(context, :track_absence, true),
      time_decay_applied: Map.get(context, :time_decay_applied, false),
      unknown_valid: not Map.get(context, :force_conclusion, false),
      sources_independent: check_source_independence(signals),
      provenance_complete: all_have_provenance?(signals),
      overall_compliant: enforcement_result == :ok
    }
  end

  defp check_source_independence(signals) do
    sources = Enum.map(signals, & &1.source) |> Enum.reject(&is_nil/1)
    unique_sources = Enum.uniq(sources)
    length(sources) == length(unique_sources)
  end

  defp all_have_provenance?(signals) do
    Enum.all?(signals, fn signal ->
      Map.has_key?(signal, :source) or
      Map.has_key?(signal, :provenance) or
      Map.has_key?(signal, :origin)
    end)
  end

  # ---------------------------------------------------------------------------
  # Private: Epistemic Calculations
  # ---------------------------------------------------------------------------

  defp calculate_epistemic_values(context, compliance) do
    signals = Map.get(context, :signals, [])

    # Base confidence from signals
    base_confidence = if Enum.empty?(signals) do
      0.5
    else
      signals
      |> Enum.map(& &1.confidence)
      |> Enum.sum()
      |> Kernel./(length(signals))
    end

    # Adjust for axiom compliance
    compliance_bonus = count_compliant_axioms(compliance) / 7.0 * 0.1

    # Calculate final confidence
    confidence = min(1.0, base_confidence + compliance_bonus)

    # Calculate uncertainty
    uncertainty = calculate_base_uncertainty(context, compliance)

    # Apply epistemic cap
    apply_epistemic_cap(confidence, uncertainty)
  end

  defp count_compliant_axioms(compliance) do
    [
      compliance.signal_plurality,
      compliance.contradiction_preserved,
      compliance.absence_tracked,
      compliance.time_decay_applied,
      compliance.unknown_valid,
      compliance.sources_independent,
      compliance.provenance_complete
    ]
    |> Enum.count(& &1)
  end

  defp calculate_base_uncertainty(context, compliance) do
    base = 0.2

    # Add uncertainty for axiom violations
    violations = 7 - count_compliant_axioms(compliance)
    axiom_uncertainty = violations * 0.05

    # Add uncertainty for few signals
    signal_count = length(Map.get(context, :signals, []))
    signal_uncertainty = if signal_count < 3, do: 0.1, else: 0.0

    # Add uncertainty for alternatives
    alt_count = length(Map.get(context, :alternatives, []))
    alt_uncertainty = if alt_count > 3, do: 0.05, else: 0.0

    min(0.5, base + axiom_uncertainty + signal_uncertainty + alt_uncertainty)
  end

  defp apply_epistemic_cap(confidence, uncertainty) do
    bounded_conf = min(1.0, max(0.0, confidence))
    bounded_unc = min(1.0, max(0.0, uncertainty))

    if bounded_conf + bounded_unc > 1.0 do
      total = bounded_conf + bounded_unc
      {bounded_conf / total, bounded_unc / total}
    else
      {bounded_conf, bounded_unc}
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Counterfactual Analysis
  # ---------------------------------------------------------------------------

  defp analyze_counterfactuals_internal(context) do
    alternatives = Map.get(context, :alternatives, [])

    what_if_scenarios = Enum.map(alternatives, fn alt ->
      %{
        condition: "If #{alt.description}",
        outcome_change: "Different outcome expected",
        probability: alt.confidence
      }
    end)

    %{
      alternatives_analyzed: length(alternatives),
      best_alternative: find_best_alternative(alternatives),
      decision_stability: calculate_decision_stability_from_context(context),
      sensitivity_factors: identify_sensitivity_factors_from_context(context),
      what_if_scenarios: what_if_scenarios
    }
  end

  defp find_best_alternative([]), do: nil
  defp find_best_alternative(alternatives) do
    alternatives
    |> Enum.max_by(fn alt ->
      # Score based on confidence and risk
      confidence = Map.get(alt, :confidence, 0.5)
      risk_penalty = case Map.get(alt, :risk_level, :medium) do
        :low -> 0.0
        :medium -> 0.1
        :high -> 0.2
        :critical -> 0.4
      end
      confidence - risk_penalty
    end)
  end

  defp calculate_decision_stability(_decision, []), do: 1.0
  defp calculate_decision_stability(decision, alternatives) do
    decision_confidence = Map.get(decision, :confidence, 0.5)
    best_alt = find_best_alternative(alternatives)

    if best_alt do
      alt_confidence = Map.get(best_alt, :confidence, 0.0)
      # Stability is higher when decision clearly better than alternatives
      margin = decision_confidence - alt_confidence
      min(1.0, max(0.0, 0.5 + margin))
    else
      0.8
    end
  end

  defp calculate_decision_stability_from_context(context) do
    alternatives = Map.get(context, :alternatives, [])
    if Enum.empty?(alternatives), do: 1.0, else: 0.7
  end

  defp identify_sensitivity_factors(_decision, []), do: []
  defp identify_sensitivity_factors(_decision, alternatives) do
    alternatives
    |> Enum.filter(fn alt -> Map.get(alt, :confidence, 0.0) > 0.6 end)
    |> Enum.map(fn alt -> "Alternative: #{alt.description}" end)
  end

  defp identify_sensitivity_factors_from_context(context) do
    alternatives = Map.get(context, :alternatives, [])
    Enum.map(alternatives, fn alt ->
      "Alternative with #{alt.confidence} confidence: #{alt.description}"
    end)
  end

  defp compare_outcomes(_decision, alt) do
    "Outcome would change to: #{Map.get(alt, :expected_outcome, %{})}"
  end

  defp compare_risks(_decision, alt) do
    case Map.get(alt, :risk_level, :medium) do
      :low -> -0.1
      :medium -> 0.0
      :high -> 0.1
      :critical -> 0.2
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Provenance
  # ---------------------------------------------------------------------------

  defp build_provenance_chain(context) do
    signals = Map.get(context, :signals, [])

    signal_entries = Enum.map(signals, fn signal ->
      %{
        source: Map.get(signal, :source, "unknown"),
        timestamp: Map.get(signal, :timestamp, DateTime.utc_now()),
        action: "signal_contributed",
        data_hash: hash_data(signal)
      }
    end)

    decision_entry = %{
      source: context.source,
      timestamp: context.timestamp,
      action: "decision_assessed",
      data_hash: hash_data(%{id: context.decision_id, type: context.decision_type})
    }

    [decision_entry | signal_entries]
  end

  defp hash_data(data) do
    data
    |> :erlang.term_to_binary()
    |> :crypto.hash(:sha256)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  # ---------------------------------------------------------------------------
  # Private: Gating
  # ---------------------------------------------------------------------------

  defp determine_gate_type(decision_type) do
    case decision_type do
      :critical -> :critical
      :standard -> :standard
      :exploratory -> :exploratory
      :research -> :research
      :orchestration -> :standard
      _ -> :standard
    end
  end

  defp check_confidence_gate(confidence, gate_type) do
    threshold = case gate_type do
      :critical -> @critical_threshold
      :standard -> @standard_threshold
      :exploratory -> @exploratory_threshold
      :research -> @research_threshold
      _ -> @standard_threshold
    end

    %{
      gate_passed: confidence >= threshold,
      threshold: threshold,
      actual_confidence: confidence,
      gate_type: gate_type
    }
  end

  # ---------------------------------------------------------------------------
  # Private: Helpers
  # ---------------------------------------------------------------------------

  defp determine_contradiction_type(_decision, signal) do
    # Simplified contradiction type determination
    if Map.get(signal, :confidence, 0.0) > 0.7 do
      :strong_contradiction
    else
      :weak_contradiction
    end
  end

  defp calculate_absence_significance(missing_signals) do
    case length(missing_signals) do
      0 -> :none
      1 -> :low
      2 -> :medium
      _ -> :high
    end
  end

  defp build_uncertainty_sources(assessment) do
    sources = []

    # Add axiom-based sources
    sources = if not assessment.axiom_compliance.overall_compliant do
      ["nabla_axiom_violations" | sources]
    else
      sources
    end

    # Add counterfactual sources
    sources = if assessment.counterfactual_summary.decision_stability < 0.7 do
      ["low_decision_stability" | sources]
    else
      sources
    end

    # Add gating sources
    sources = if not assessment.gating_result.gate_passed do
      ["confidence_gate_failed" | sources]
    else
      sources
    end

    # Ensure at least one source
    if Enum.empty?(sources), do: ["epistemic_assessment"], else: sources
  end
end
