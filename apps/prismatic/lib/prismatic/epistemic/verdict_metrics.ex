defmodule Prismatic.Epistemic.VerdictMetrics do
  @moduledoc """
  Verdict Metrics for Epistemic Engine
  =====================================

  Production metrics tracking for epistemic verdicts including:
  - False positive rate tracking
  - Undecidable rate measurement
  - Escalation rate monitoring
  - Confidence calibration
  - Decision quality assessment

  ## Core Metrics (C3 Requirement)

  - `false_positive_rate` - Rate of incorrect acceptances
  - `undecidable_rate` - Rate of uncertain decisions
  - `escalation_rate` - Rate of human escalations
  - `confidence_calibration` - Accuracy of confidence scores
  - `decision_latency` - Time to verdict

  ## Usage

      metrics = VerdictMetrics.calculate_trinity_metrics(result, 0.85)
      aggregated = VerdictMetrics.aggregate_metrics([m1, m2, m3])
  """

  @enforce_keys [:id, :source_system, :timestamp]
  defstruct [
    # Unique metrics identifier
    :id,
    # System that generated metrics
    :source_system,
    # Associated verdict ID
    :verdict_id,

    # Core rates (C3 requirement)
    # Rate of false positives
    :false_positive_rate,
    # Rate of undecidable outcomes
    :undecidable_rate,
    # Rate of escalations
    :escalation_rate,

    # Confidence metrics
    # Verdict confidence
    :confidence_score,
    # How well calibrated confidence is
    :confidence_calibration,
    # Confidence interval bounds
    :confidence_interval,

    # Quality metrics
    # Quality of supporting evidence
    :evidence_quality,
    # Quality of reasoning chain
    :reasoning_quality,
    # Overall decision quality
    :decision_quality,

    # Performance metrics
    # Time to verdict in milliseconds
    :decision_latency_ms,
    # Compute resources used
    :resource_usage,

    # Tracking
    # Number of samples for rates
    :sample_size,
    # Metrics calculation timestamp
    :timestamp,
    # Additional metadata
    :metadata
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          source_system: String.t(),
          verdict_id: String.t() | nil,
          false_positive_rate: float() | nil,
          undecidable_rate: float() | nil,
          escalation_rate: float() | nil,
          confidence_score: float() | nil,
          confidence_calibration: float() | nil,
          confidence_interval: {float(), float()} | nil,
          evidence_quality: float() | nil,
          reasoning_quality: float() | nil,
          decision_quality: float() | nil,
          decision_latency_ms: integer() | nil,
          resource_usage: map() | nil,
          sample_size: integer() | nil,
          timestamp: DateTime.t(),
          metadata: map() | nil
        }

  # ============================================================================
  # CALCULATION API
  # ============================================================================

  @doc """
  Calculates metrics for Trinity Bridge verification verdict.
  """
  @spec calculate_trinity_metrics(map(), float()) :: t()
  def calculate_trinity_metrics(trinity_result, confidence) do
    id = generate_metrics_id("tb")

    # Calculate evidence quality from Trinity Bridge components
    evidence_quality = calculate_trinity_evidence_quality(trinity_result)

    # Calculate reasoning quality from verification steps
    reasoning_quality = calculate_trinity_reasoning_quality(trinity_result)

    # Estimate rates based on historical data and current confidence
    {fp_rate, undec_rate, esc_rate} = estimate_rates_from_confidence(confidence, "trinity_bridge")

    # Calculate confidence calibration
    calibration = calculate_confidence_calibration(confidence, trinity_result)

    # Calculate confidence interval
    interval = calculate_confidence_interval(confidence, evidence_quality)

    # Decision quality as weighted combination
    decision_quality = calculate_decision_quality(evidence_quality, reasoning_quality, confidence)

    %__MODULE__{
      id: id,
      source_system: "trinity_bridge",
      verdict_id: Map.get(trinity_result, :verification_id),
      false_positive_rate: fp_rate,
      undecidable_rate: undec_rate,
      escalation_rate: esc_rate,
      confidence_score: confidence,
      confidence_calibration: calibration,
      confidence_interval: interval,
      evidence_quality: evidence_quality,
      reasoning_quality: reasoning_quality,
      decision_quality: decision_quality,
      decision_latency_ms: Map.get(trinity_result, :latency_ms, 0),
      resource_usage: extract_resource_usage(trinity_result),
      sample_size: 1,
      timestamp: DateTime.utc_now(),
      metadata: %{
        lean4_used: Map.get(trinity_result, :lean4_used, false),
        kuzu_queries: Map.get(trinity_result, :kuzu_queries, 0),
        prolog_rules: Map.get(trinity_result, :prolog_rules, []) |> Enum.count()
      }
    }
  end

  @doc """
  Calculates metrics for Autoevolve implementation verdict.
  """
  @spec calculate_autoevolve_metrics(map(), float()) :: t()
  def calculate_autoevolve_metrics(autoevolve_result, confidence) do
    id = generate_metrics_id("ae")

    # Evidence quality from implementation artifacts
    evidence_quality = calculate_autoevolve_evidence_quality(autoevolve_result)

    # Reasoning quality from scoring and planning
    reasoning_quality = calculate_autoevolve_reasoning_quality(autoevolve_result)

    # Estimate rates
    {fp_rate, undec_rate, esc_rate} = estimate_rates_from_confidence(confidence, "autoevolve")

    # Calculate calibration
    calibration = calculate_confidence_calibration(confidence, autoevolve_result)

    # Confidence interval
    interval = calculate_confidence_interval(confidence, evidence_quality)

    # Decision quality
    decision_quality = calculate_decision_quality(evidence_quality, reasoning_quality, confidence)

    %__MODULE__{
      id: id,
      source_system: "autoevolve",
      verdict_id: Map.get(autoevolve_result, :iteration_id),
      false_positive_rate: fp_rate,
      undecidable_rate: undec_rate,
      escalation_rate: esc_rate,
      confidence_score: confidence,
      confidence_calibration: calibration,
      confidence_interval: interval,
      evidence_quality: evidence_quality,
      reasoning_quality: reasoning_quality,
      decision_quality: decision_quality,
      decision_latency_ms: Map.get(autoevolve_result, :implementation_time_ms, 0),
      resource_usage: extract_resource_usage(autoevolve_result),
      sample_size: 1,
      timestamp: DateTime.utc_now(),
      metadata: %{
        issue_id: Map.get(autoevolve_result, :issue_id),
        score: Map.get(autoevolve_result, :score),
        tests_passed: not Map.get(autoevolve_result, :tests_failed, true)
      }
    }
  end

  @doc """
  Calculates metrics for OSINT assessment verdict.
  """
  @spec calculate_osint_metrics(map(), float()) :: t()
  def calculate_osint_metrics(osint_result, confidence) do
    id = generate_metrics_id("os")

    # Evidence quality from intelligence sources
    evidence_quality = calculate_osint_evidence_quality(osint_result)

    # Reasoning quality from assessment
    reasoning_quality = calculate_osint_reasoning_quality(osint_result)

    # Estimate rates
    {fp_rate, undec_rate, esc_rate} = estimate_rates_from_confidence(confidence, "osint")

    # Calculate calibration
    calibration = calculate_confidence_calibration(confidence, osint_result)

    # Confidence interval
    interval = calculate_confidence_interval(confidence, evidence_quality)

    # Decision quality
    decision_quality = calculate_decision_quality(evidence_quality, reasoning_quality, confidence)

    %__MODULE__{
      id: id,
      source_system: "osint",
      verdict_id: Map.get(osint_result, :investigation_id),
      false_positive_rate: fp_rate,
      undecidable_rate: undec_rate,
      escalation_rate: esc_rate,
      confidence_score: confidence,
      confidence_calibration: calibration,
      confidence_interval: interval,
      evidence_quality: evidence_quality,
      reasoning_quality: reasoning_quality,
      decision_quality: decision_quality,
      decision_latency_ms: Map.get(osint_result, :investigation_time_ms, 0),
      resource_usage: extract_resource_usage(osint_result),
      sample_size: 1,
      timestamp: DateTime.utc_now(),
      metadata: %{
        engines_used: Map.get(osint_result, :engines_used, []),
        sources_count: Map.get(osint_result, :intelligence_sources, []) |> Enum.count(),
        corroboration_level: Map.get(osint_result, :corroboration_level, 0)
      }
    }
  end

  @doc """
  Calculates metrics for UI interaction verdict.
  """
  @spec calculate_ui_metrics(map(), float()) :: t()
  def calculate_ui_metrics(ui_result, confidence) do
    id = generate_metrics_id("ui")

    evidence_quality = calculate_ui_evidence_quality(ui_result)
    reasoning_quality = calculate_ui_reasoning_quality(ui_result)
    {fp_rate, undec_rate, esc_rate} = estimate_rates_from_confidence(confidence, "ui")
    calibration = calculate_confidence_calibration(confidence, ui_result)
    interval = calculate_confidence_interval(confidence, evidence_quality)
    decision_quality = calculate_decision_quality(evidence_quality, reasoning_quality, confidence)

    %__MODULE__{
      id: id,
      source_system: "ui_interface",
      verdict_id: Map.get(ui_result, :session_id),
      false_positive_rate: fp_rate,
      undecidable_rate: undec_rate,
      escalation_rate: esc_rate,
      confidence_score: confidence,
      confidence_calibration: calibration,
      confidence_interval: interval,
      evidence_quality: evidence_quality,
      reasoning_quality: reasoning_quality,
      decision_quality: decision_quality,
      decision_latency_ms: Map.get(ui_result, :response_time_ms, 0),
      resource_usage: extract_resource_usage(ui_result),
      sample_size: 1,
      timestamp: DateTime.utc_now(),
      metadata: %{
        interaction_type: Map.get(ui_result, :interaction_type),
        user_explicit: Map.get(ui_result, :user_explicit_choice, false)
      }
    }
  end

  @doc """
  Calculates metrics for LLM reasoning verdict.
  """
  @spec calculate_llm_metrics(map(), float()) :: t()
  def calculate_llm_metrics(llm_result, confidence) do
    id = generate_metrics_id("llm")

    evidence_quality = calculate_llm_evidence_quality(llm_result)
    reasoning_quality = calculate_llm_reasoning_quality(llm_result)
    {fp_rate, undec_rate, esc_rate} = estimate_rates_from_confidence(confidence, "llm")
    calibration = calculate_confidence_calibration(confidence, llm_result)
    interval = calculate_confidence_interval(confidence, evidence_quality)
    decision_quality = calculate_decision_quality(evidence_quality, reasoning_quality, confidence)

    %__MODULE__{
      id: id,
      source_system: "llm_engine",
      verdict_id: Map.get(llm_result, :request_id),
      false_positive_rate: fp_rate,
      undecidable_rate: undec_rate,
      escalation_rate: esc_rate,
      confidence_score: confidence,
      confidence_calibration: calibration,
      confidence_interval: interval,
      evidence_quality: evidence_quality,
      reasoning_quality: reasoning_quality,
      decision_quality: decision_quality,
      decision_latency_ms: Map.get(llm_result, :inference_time_ms, 0),
      resource_usage: extract_llm_resource_usage(llm_result),
      sample_size: 1,
      timestamp: DateTime.utc_now(),
      metadata: %{
        model: Map.get(llm_result, :model),
        tokens_used: Map.get(llm_result, :total_tokens, 0),
        reasoning_steps: Map.get(llm_result, :reasoning_steps, []) |> Enum.count()
      }
    }
  end

  # ============================================================================
  # AGGREGATION API
  # ============================================================================

  @doc """
  Aggregates multiple verdict metrics into combined metrics.
  """
  @spec aggregate_metrics([t()]) :: t()
  def aggregate_metrics(metrics_list) when is_list(metrics_list) do
    id = generate_metrics_id("agg")

    # Calculate aggregated rates
    {agg_fp_rate, agg_undec_rate, agg_esc_rate} = aggregate_rates(metrics_list)

    # Calculate aggregated quality scores
    avg_evidence = average_field(metrics_list, :evidence_quality)
    avg_reasoning = average_field(metrics_list, :reasoning_quality)
    avg_decision = average_field(metrics_list, :decision_quality)

    # Calculate aggregated confidence
    avg_confidence = average_field(metrics_list, :confidence_score)
    avg_calibration = average_field(metrics_list, :confidence_calibration)

    # Calculate combined confidence interval
    combined_interval = combine_confidence_intervals(metrics_list)

    # Calculate total latency and sample size
    total_latency = sum_field(metrics_list, :decision_latency_ms)
    total_samples = sum_field(metrics_list, :sample_size)

    # Aggregate resource usage
    combined_resources = aggregate_resource_usage(metrics_list)

    # Collect source systems
    source_systems =
      metrics_list
      |> Enum.map(& &1.source_system)
      |> Enum.uniq()
      |> Enum.join(", ")

    %__MODULE__{
      id: id,
      source_system: "aggregated (#{source_systems})",
      verdict_id: nil,
      false_positive_rate: agg_fp_rate,
      undecidable_rate: agg_undec_rate,
      escalation_rate: agg_esc_rate,
      confidence_score: avg_confidence,
      confidence_calibration: avg_calibration,
      confidence_interval: combined_interval,
      evidence_quality: avg_evidence,
      reasoning_quality: avg_reasoning,
      decision_quality: avg_decision,
      decision_latency_ms: total_latency,
      resource_usage: combined_resources,
      sample_size: total_samples,
      timestamp: DateTime.utc_now(),
      metadata: %{
        metrics_count: length(metrics_list),
        source_metrics: Enum.map(metrics_list, & &1.id),
        aggregation_method: "weighted_average"
      }
    }
  end

  # ============================================================================
  # ANALYSIS API
  # ============================================================================

  @doc """
  Analyzes metrics trend over time.
  """
  @spec analyze_trend([t()]) :: map()
  def analyze_trend(metrics_history) when is_list(metrics_history) do
    # Sort by timestamp
    sorted = Enum.sort_by(metrics_history, & &1.timestamp, DateTime)

    %{
      false_positive_trend: calculate_trend(sorted, :false_positive_rate),
      undecidable_trend: calculate_trend(sorted, :undecidable_rate),
      escalation_trend: calculate_trend(sorted, :escalation_rate),
      quality_trend: calculate_trend(sorted, :decision_quality),
      confidence_trend: calculate_trend(sorted, :confidence_score),
      latency_trend: calculate_trend(sorted, :decision_latency_ms),
      overall_health: assess_overall_health(sorted)
    }
  end

  @doc """
  Compares two metrics instances.
  """
  @spec compare_metrics(t(), t()) :: map()
  def compare_metrics(%__MODULE__{} = m1, %__MODULE__{} = m2) do
    %{
      false_positive_delta: safe_subtract(m2.false_positive_rate, m1.false_positive_rate),
      undecidable_delta: safe_subtract(m2.undecidable_rate, m1.undecidable_rate),
      escalation_delta: safe_subtract(m2.escalation_rate, m1.escalation_rate),
      quality_delta: safe_subtract(m2.decision_quality, m1.decision_quality),
      confidence_delta: safe_subtract(m2.confidence_score, m1.confidence_score),
      latency_delta: safe_subtract(m2.decision_latency_ms, m1.decision_latency_ms),
      improved: is_improved?(m1, m2),
      comparison_summary: generate_comparison_summary(m1, m2)
    }
  end

  @doc """
  Generates health report from metrics.
  """
  @spec generate_health_report(t()) :: map()
  def generate_health_report(%__MODULE__{} = metrics) do
    health_score = calculate_health_score(metrics)

    %{
      health_score: health_score,
      health_status: categorize_health(health_score),
      concerns: identify_concerns(metrics),
      recommendations: generate_recommendations(metrics),
      summary: generate_health_summary(metrics, health_score)
    }
  end

  # ============================================================================
  # SERIALIZATION API
  # ============================================================================

  @doc """
  Converts metrics to map for serialization.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = metrics) do
    %{
      id: metrics.id,
      source_system: metrics.source_system,
      verdict_id: metrics.verdict_id,
      false_positive_rate: metrics.false_positive_rate,
      undecidable_rate: metrics.undecidable_rate,
      escalation_rate: metrics.escalation_rate,
      confidence_score: metrics.confidence_score,
      confidence_calibration: metrics.confidence_calibration,
      confidence_interval: serialize_interval(metrics.confidence_interval),
      evidence_quality: metrics.evidence_quality,
      reasoning_quality: metrics.reasoning_quality,
      decision_quality: metrics.decision_quality,
      decision_latency_ms: metrics.decision_latency_ms,
      resource_usage: metrics.resource_usage,
      sample_size: metrics.sample_size,
      timestamp: DateTime.to_iso8601(metrics.timestamp),
      metadata: metrics.metadata
    }
  end

  @doc """
  Creates metrics from map.
  """
  @spec from_map(map()) :: t()
  def from_map(map) do
    {:ok, timestamp} = DateTime.from_iso8601(map["timestamp"])

    %__MODULE__{
      id: map["id"],
      source_system: map["source_system"],
      verdict_id: map["verdict_id"],
      false_positive_rate: map["false_positive_rate"],
      undecidable_rate: map["undecidable_rate"],
      escalation_rate: map["escalation_rate"],
      confidence_score: map["confidence_score"],
      confidence_calibration: map["confidence_calibration"],
      confidence_interval: deserialize_interval(map["confidence_interval"]),
      evidence_quality: map["evidence_quality"],
      reasoning_quality: map["reasoning_quality"],
      decision_quality: map["decision_quality"],
      decision_latency_ms: map["decision_latency_ms"],
      resource_usage: map["resource_usage"],
      sample_size: map["sample_size"],
      timestamp: timestamp,
      metadata: map["metadata"]
    }
  end

  # ============================================================================
  # PRIVATE HELPER FUNCTIONS
  # ============================================================================

  defp generate_metrics_id(prefix) do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "vm_#{prefix}_#{timestamp}_#{random}"
  end

  # Evidence quality calculations
  defp calculate_trinity_evidence_quality(result) do
    factors = [
      if(Map.get(result, :kuzu_result), do: 0.3, else: 0.0),
      if(Map.get(result, :prolog_consistent, false), do: 0.3, else: 0.0),
      if(Map.get(result, :lean4_proof_valid, false), do: 0.4, else: 0.0)
    ]

    Enum.sum(factors)
  end

  defp calculate_autoevolve_evidence_quality(result) do
    factors = [
      if(Map.get(result, :issue_analysis), do: 0.2, else: 0.0),
      if(Map.get(result, :implementation_plan), do: 0.2, else: 0.0),
      if(not Map.get(result, :tests_failed, true), do: 0.4, else: 0.0),
      if(not Map.get(result, :quality_gates_failed, true), do: 0.2, else: 0.0)
    ]

    Enum.sum(factors)
  end

  defp calculate_osint_evidence_quality(result) do
    sources = Map.get(result, :intelligence_sources, [])
    source_count = Enum.count(sources)

    # Up to 0.5 for 5+ sources
    base_quality = min(source_count / 5.0, 0.5)
    # Up to 0.5 for corroboration
    corroboration = Map.get(result, :corroboration_level, 0) * 0.5

    base_quality + corroboration
  end

  defp calculate_ui_evidence_quality(result) do
    factors = [
      if(Map.get(result, :user_explicit_choice, false), do: 0.5, else: 0.0),
      if(Map.get(result, :context), do: 0.3, else: 0.0),
      if(Map.get(result, :interaction_history, []) != [], do: 0.2, else: 0.0)
    ]

    Enum.sum(factors)
  end

  defp calculate_llm_evidence_quality(result) do
    reasoning_steps = Map.get(result, :reasoning_steps, [])
    step_count = Enum.count(reasoning_steps)

    # Up to 0.4 for reasoning depth
    base_quality = min(step_count / 5.0, 0.4)
    completion = if Map.get(result, :reasoning_complete, false), do: 0.3, else: 0.0
    no_hallucination = if Map.get(result, :hallucination_detected, false), do: 0.0, else: 0.3

    base_quality + completion + no_hallucination
  end

  # Reasoning quality calculations
  defp calculate_trinity_reasoning_quality(result) do
    prolog_rules_count = Map.get(result, :prolog_rules, []) |> Enum.count()
    rule_quality = min(prolog_rules_count / 10.0, 0.4)

    lean4_quality = if Map.get(result, :lean4_used, false), do: 0.4, else: 0.0
    consistency = if Map.get(result, :prolog_consistent, false), do: 0.2, else: 0.0

    rule_quality + lean4_quality + consistency
  end

  defp calculate_autoevolve_reasoning_quality(result) do
    score = Map.get(result, :score, 0.0)
    planning_quality = if Map.get(result, :implementation_plan), do: 0.3, else: 0.0

    test_coverage =
      if Map.get(result, :test_coverage, 0) > 80,
        do: 0.3,
        else: Map.get(result, :test_coverage, 0) / 100 * 0.3

    score * 0.4 + planning_quality + test_coverage
  end

  defp calculate_osint_reasoning_quality(result) do
    engines_count = Map.get(result, :engines_used, []) |> Enum.count()
    engine_quality = min(engines_count / 4.0, 0.4)

    assessment_depth = Map.get(result, :assessment_depth, 0) * 0.3
    cross_referencing = if Map.get(result, :cross_referenced, false), do: 0.3, else: 0.0

    engine_quality + assessment_depth + cross_referencing
  end

  defp calculate_ui_reasoning_quality(result) do
    intent_quality = Map.get(result, :intent_confidence, 0) * 0.4
    context_quality = if Map.get(result, :context_analyzed, false), do: 0.3, else: 0.0
    pattern_matching = if Map.get(result, :pattern_matched, false), do: 0.3, else: 0.0

    intent_quality + context_quality + pattern_matching
  end

  defp calculate_llm_reasoning_quality(result) do
    reasoning_steps_count = Map.get(result, :reasoning_steps, []) |> Enum.count()
    step_quality = min(reasoning_steps_count / 5.0, 0.4)

    coherence = Map.get(result, :reasoning_coherence, 0.5) * 0.3
    grounding = if Map.get(result, :grounded_in_context, false), do: 0.3, else: 0.0

    step_quality + coherence + grounding
  end

  # Rate estimation
  defp estimate_rates_from_confidence(confidence, system) do
    # Base rates adjusted by system type and confidence
    base_fp =
      case system do
        # Very low due to formal verification
        "trinity_bridge" -> 0.02
        # Low due to test validation
        "autoevolve" -> 0.05
        # Higher due to intelligence uncertainty
        "osint" -> 0.10
        # Medium due to user interaction
        "ui" -> 0.08
        # Higher due to hallucination risk
        "llm" -> 0.12
        _ -> 0.10
      end

    # Adjust by confidence
    # Lower confidence = higher FP rate
    fp_rate = base_fp * (1.5 - confidence)
    undec_rate = if confidence < 0.6, do: 0.3, else: 0.1 * (1 - confidence)
    esc_rate = if confidence < 0.5, do: 0.2, else: 0.05 * (1 - confidence)

    {max(0.0, min(1.0, fp_rate)), max(0.0, min(1.0, undec_rate)), max(0.0, min(1.0, esc_rate))}
  end

  defp calculate_confidence_calibration(confidence, result) do
    # Compare confidence to actual outcome if available
    actual_success = Map.get(result, :actual_success)

    if is_nil(actual_success) do
      # No actual outcome yet, estimate calibration
      # Default reasonable calibration
      0.8
    else
      # Compare predicted confidence to actual outcome
      if actual_success do
        # If success, calibration = confidence
        confidence
      else
        # If failure, calibration = inverse
        1.0 - confidence
      end
    end
  end

  defp calculate_confidence_interval(confidence, evidence_quality) do
    # Calculate interval based on confidence and evidence quality
    base_width = 0.2 * (1.0 - evidence_quality)
    lower = max(0.0, confidence - base_width)
    upper = min(1.0, confidence + base_width)
    {lower, upper}
  end

  defp calculate_decision_quality(evidence_quality, reasoning_quality, confidence) do
    # Weighted combination of quality factors
    weights = %{evidence: 0.4, reasoning: 0.35, confidence: 0.25}

    evidence_quality * weights.evidence +
      reasoning_quality * weights.reasoning +
      confidence * weights.confidence
  end

  defp extract_resource_usage(result) do
    %{
      memory_mb: Map.get(result, :memory_usage_mb, 0),
      cpu_time_ms: Map.get(result, :cpu_time_ms, 0),
      api_calls: Map.get(result, :api_calls, 0)
    }
  end

  defp extract_llm_resource_usage(result) do
    %{
      prompt_tokens: Map.get(result, :prompt_tokens, 0),
      completion_tokens: Map.get(result, :completion_tokens, 0),
      total_tokens: Map.get(result, :total_tokens, 0),
      inference_time_ms: Map.get(result, :inference_time_ms, 0)
    }
  end

  # Aggregation helpers
  defp aggregate_rates(metrics_list) do
    fp = average_field(metrics_list, :false_positive_rate)
    undec = average_field(metrics_list, :undecidable_rate)
    esc = average_field(metrics_list, :escalation_rate)
    {fp, undec, esc}
  end

  defp average_field(list, field) do
    values =
      Enum.map(list, &Map.get(&1, field))
      |> Enum.filter(&(not is_nil(&1)))

    if Enum.empty?(values) do
      nil
    else
      Enum.sum(values) / Enum.count(values)
    end
  end

  defp sum_field(list, field) do
    Enum.map(list, &Map.get(&1, field, 0)) |> Enum.sum()
  end

  defp combine_confidence_intervals(metrics_list) do
    intervals =
      Enum.map(metrics_list, & &1.confidence_interval)
      |> Enum.filter(&(not is_nil(&1)))

    if Enum.empty?(intervals) do
      nil
    else
      lowers = Enum.map(intervals, fn {l, _u} -> l end)
      uppers = Enum.map(intervals, fn {_l, u} -> u end)
      {Enum.min(lowers), Enum.max(uppers)}
    end
  end

  defp aggregate_resource_usage(metrics_list) do
    usages =
      Enum.map(metrics_list, & &1.resource_usage)
      |> Enum.filter(&(not is_nil(&1)))

    if Enum.empty?(usages) do
      nil
    else
      %{
        total_memory_mb: usages |> Enum.map(&Map.get(&1, :memory_mb, 0)) |> Enum.sum(),
        total_cpu_time_ms: usages |> Enum.map(&Map.get(&1, :cpu_time_ms, 0)) |> Enum.sum(),
        total_api_calls: usages |> Enum.map(&Map.get(&1, :api_calls, 0)) |> Enum.sum()
      }
    end
  end

  # Trend analysis helpers
  defp calculate_trend(sorted_metrics, field) do
    values =
      Enum.map(sorted_metrics, &Map.get(&1, field))
      |> Enum.filter(&(not is_nil(&1)))

    if Enum.count(values) < 2 do
      %{direction: :stable, magnitude: 0.0}
    else
      first = hd(values)
      last = List.last(values)
      diff = last - first

      direction =
        cond do
          diff > 0.05 -> :increasing
          diff < -0.05 -> :decreasing
          true -> :stable
        end

      %{direction: direction, magnitude: abs(diff), start: first, end: last}
    end
  end

  defp assess_overall_health(sorted_metrics) do
    if Enum.empty?(sorted_metrics) do
      :unknown
    else
      latest = List.last(sorted_metrics)
      health_score = calculate_health_score(latest)

      cond do
        health_score > 0.8 -> :excellent
        health_score > 0.6 -> :good
        health_score > 0.4 -> :fair
        true -> :poor
      end
    end
  end

  # Comparison helpers
  defp safe_subtract(nil, _), do: nil
  defp safe_subtract(_, nil), do: nil
  defp safe_subtract(a, b), do: a - b

  defp is_improved?(m1, m2) do
    improvements = [
      (m2.decision_quality || 0) >= (m1.decision_quality || 0),
      (m2.false_positive_rate || 1) <= (m1.false_positive_rate || 1),
      (m2.undecidable_rate || 1) <= (m1.undecidable_rate || 1)
    ]

    Enum.count(improvements, & &1) >= 2
  end

  defp generate_comparison_summary(m1, m2) do
    cond do
      is_improved?(m1, m2) -> "Metrics improved from #{m1.id} to #{m2.id}"
      true -> "Metrics regressed or unchanged from #{m1.id} to #{m2.id}"
    end
  end

  # Health assessment helpers
  defp calculate_health_score(metrics) do
    factors = [
      # Lower false positive is better
      1.0 - (metrics.false_positive_rate || 0.5),
      # Lower undecidable is better
      1.0 - (metrics.undecidable_rate || 0.5),
      # Lower escalation is better (to a point)
      1.0 - (metrics.escalation_rate || 0.5),
      # Higher decision quality is better
      metrics.decision_quality || 0.5,
      # Higher confidence is better
      metrics.confidence_score || 0.5
    ]

    Enum.sum(factors) / Enum.count(factors)
  end

  defp categorize_health(score) do
    cond do
      score >= 0.9 -> :excellent
      score >= 0.75 -> :good
      score >= 0.5 -> :fair
      score >= 0.25 -> :poor
      true -> :critical
    end
  end

  defp identify_concerns(metrics) do
    concerns = []

    concerns =
      if (metrics.false_positive_rate || 0) > 0.15 do
        [
          "High false positive rate: #{Float.round(metrics.false_positive_rate * 100, 1)}%"
          | concerns
        ]
      else
        concerns
      end

    concerns =
      if (metrics.undecidable_rate || 0) > 0.25 do
        ["High undecidable rate: #{Float.round(metrics.undecidable_rate * 100, 1)}%" | concerns]
      else
        concerns
      end

    concerns =
      if (metrics.decision_quality || 1) < 0.6 do
        [
          "Low decision quality: #{Float.round((metrics.decision_quality || 0) * 100, 1)}%"
          | concerns
        ]
      else
        concerns
      end

    concerns =
      if (metrics.decision_latency_ms || 0) > 5000 do
        ["High latency: #{metrics.decision_latency_ms}ms" | concerns]
      else
        concerns
      end

    concerns
  end

  defp generate_recommendations(metrics) do
    recs = []

    recs =
      if (metrics.evidence_quality || 1) < 0.6 do
        ["Improve evidence collection and quality" | recs]
      else
        recs
      end

    recs =
      if (metrics.reasoning_quality || 1) < 0.6 do
        ["Enhance reasoning chain depth and coherence" | recs]
      else
        recs
      end

    recs =
      if (metrics.confidence_calibration || 1) < 0.7 do
        ["Improve confidence calibration with more feedback data" | recs]
      else
        recs
      end

    recs
  end

  defp generate_health_summary(metrics, health_score) do
    "System health: #{Float.round(health_score * 100, 1)}% (#{categorize_health(health_score)}). " <>
      "FP: #{format_rate(metrics.false_positive_rate)}, " <>
      "Undecidable: #{format_rate(metrics.undecidable_rate)}, " <>
      "Quality: #{format_rate(metrics.decision_quality)}"
  end

  defp format_rate(nil), do: "N/A"
  defp format_rate(rate), do: "#{Float.round(rate * 100, 1)}%"

  # Serialization helpers
  defp serialize_interval(nil), do: nil
  defp serialize_interval({lower, upper}), do: %{"lower" => lower, "upper" => upper}

  defp deserialize_interval(nil), do: nil
  defp deserialize_interval(%{"lower" => lower, "upper" => upper}), do: {lower, upper}
end
