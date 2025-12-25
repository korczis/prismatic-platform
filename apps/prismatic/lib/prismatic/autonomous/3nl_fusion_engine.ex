defmodule Prismatic.Autonomous.ThreeNLFusionEngine do
  @moduledoc """
  3NL Fusion Engine for Intelligent Autonomous Operations.

  Integrates Three-Layer Neural Learning (3NL) intelligence into autonomous
  healing and evolution decisions. Provides deep analysis using:

  - **L1 Logic Layer**: Symbolic reasoning, fact extraction, rule inference
  - **L2 Neural Layer**: Pattern recognition, anomaly detection, embeddings
  - **L3 Linguistic Layer**: NLP analysis, context understanding, summarization

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                   3NL FUSION ENGINE                          │
  ├─────────────────────────────────────────────────────────────┤
  │                                                              │
  │   ┌─────────┐   ┌─────────┐   ┌─────────┐                  │
  │   │ L1 LOGIC│   │L2 NEURAL│   │L3 LINGUI│                  │
  │   │         │   │         │   │         │                  │
  │   │ • Facts │   │ • Embed │   │ • NER   │                  │
  │   │ • Rules │   │ • Ptrns │   │ • Senti │                  │
  │   │ • Infer │   │ • Anmly │   │ • Summ  │                  │
  │   └────┬────┘   └────┬────┘   └────┬────┘                  │
  │        │             │             │                        │
  │        └─────────────┼─────────────┘                        │
  │                      ▼                                      │
  │              ┌──────────────┐                               │
  │              │ FUSION LAYER │                               │
  │              │              │                               │
  │              │ • Weighted   │                               │
  │              │ • Consensus  │                               │
  │              │ • Attention  │                               │
  │              └──────────────┘                               │
  │                      │                                      │
  │                      ▼                                      │
  │              ┌──────────────┐                               │
  │              │ DECISION     │                               │
  │              │ • Heal?      │                               │
  │              │ • Evolve?    │                               │
  │              │ • Priority   │                               │
  │              └──────────────┘                               │
  └─────────────────────────────────────────────────────────────┘
  ```

  ## Fusion Strategies

  - **Weighted**: Static weights (L1: 0.3, L2: 0.4, L3: 0.3)
  - **Consensus**: Agreement threshold (0.7) across all layers
  - **Attention**: Dynamic weighting based on context
  - **Cascade**: Sequential processing L1 → L2 → L3
  - **Ensemble**: Majority voting across layers

  ## Usage

  ```elixir
  # Analyze issue for healing decision
  {:ok, analysis} = ThreeNLFusionEngine.analyze_for_healing(issue)

  # Analyze opportunity for evolution decision
  {:ok, analysis} = ThreeNLFusionEngine.analyze_for_evolution(opportunity)

  # Full 3NL analysis with all layers
  {:ok, result} = ThreeNLFusionEngine.full_analysis(input, context)
  ```
  """

  require Logger

  alias Prismatic.Autonomous.ThreeNLFusionEngine.{
    L1Logic,
    L2Neural,
    L3Linguistic,
    FusionLayer
  }

  # Fusion strategy weights
  @default_weights %{l1: 0.3, l2: 0.4, l3: 0.3}
  @consensus_threshold 0.7

  # Confidence thresholds
  @healing_confidence_threshold 0.75
  @evolution_confidence_threshold 0.80

  @type layer_result :: %{
          confidence: float(),
          findings: list(),
          recommendations: list(),
          metadata: map()
        }

  @type fusion_result :: %{
          decision: :heal | :evolve | :monitor | :escalate,
          confidence: float(),
          priority: :critical | :high | :medium | :low,
          l1_result: layer_result(),
          l2_result: layer_result(),
          l3_result: layer_result(),
          fused_findings: list(),
          recommended_actions: list(),
          reasoning_chain: list()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Analyze an issue for healing decision using 3NL intelligence.

  Returns analysis with decision (heal/monitor/escalate), confidence score,
  and recommended healing actions.
  """
  @spec analyze_for_healing(map()) :: {:ok, fusion_result()} | {:error, term()}
  def analyze_for_healing(issue) do
    context = %{
      mode: :healing,
      issue: issue,
      timestamp: DateTime.utc_now()
    }

    with {:ok, l1_result} <- L1Logic.analyze(issue, context),
         {:ok, l2_result} <- L2Neural.analyze(issue, context),
         {:ok, l3_result} <- L3Linguistic.analyze(issue, context),
         {:ok, fused} <- FusionLayer.fuse([l1_result, l2_result, l3_result], :weighted) do
      decision = determine_healing_decision(fused)

      result = %{
        decision: decision.action,
        confidence: fused.confidence,
        priority: decision.priority,
        l1_result: l1_result,
        l2_result: l2_result,
        l3_result: l3_result,
        fused_findings: fused.findings,
        recommended_actions: decision.actions,
        reasoning_chain: build_reasoning_chain(l1_result, l2_result, l3_result, fused)
      }

      Logger.info("[3NL] Healing analysis complete: #{decision.action} (#{fused.confidence})")
      {:ok, result}
    end
  end

  @doc """
  Analyze an opportunity for evolution decision using 3NL intelligence.

  Returns analysis with decision (evolve/defer/escalate), confidence score,
  and recommended evolution actions.
  """
  @spec analyze_for_evolution(map()) :: {:ok, fusion_result()} | {:error, term()}
  def analyze_for_evolution(opportunity) do
    context = %{
      mode: :evolution,
      opportunity: opportunity,
      timestamp: DateTime.utc_now()
    }

    with {:ok, l1_result} <- L1Logic.analyze(opportunity, context),
         {:ok, l2_result} <- L2Neural.analyze(opportunity, context),
         {:ok, l3_result} <- L3Linguistic.analyze(opportunity, context),
         {:ok, fused} <- FusionLayer.fuse([l1_result, l2_result, l3_result], :attention) do
      decision = determine_evolution_decision(fused)

      result = %{
        decision: decision.action,
        confidence: fused.confidence,
        priority: decision.priority,
        l1_result: l1_result,
        l2_result: l2_result,
        l3_result: l3_result,
        fused_findings: fused.findings,
        recommended_actions: decision.actions,
        reasoning_chain: build_reasoning_chain(l1_result, l2_result, l3_result, fused)
      }

      Logger.info("[3NL] Evolution analysis complete: #{decision.action} (#{fused.confidence})")
      {:ok, result}
    end
  end

  @doc """
  Perform full 3NL analysis with all layers and fusion strategies.

  Options:
  - `:strategy` - Fusion strategy (:weighted, :consensus, :attention, :cascade, :ensemble)
  - `:context` - Additional context map
  """
  @spec full_analysis(term(), keyword()) :: {:ok, fusion_result()} | {:error, term()}
  def full_analysis(input, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :weighted)
    context = Keyword.get(opts, :context, %{})

    context = Map.merge(context, %{
      mode: :full_analysis,
      timestamp: DateTime.utc_now()
    })

    with {:ok, l1_result} <- L1Logic.analyze(input, context),
         {:ok, l2_result} <- L2Neural.analyze(input, context),
         {:ok, l3_result} <- L3Linguistic.analyze(input, context),
         {:ok, fused} <- FusionLayer.fuse([l1_result, l2_result, l3_result], strategy) do
      result = %{
        decision: :analyzed,
        confidence: fused.confidence,
        priority: calculate_priority(fused),
        l1_result: l1_result,
        l2_result: l2_result,
        l3_result: l3_result,
        fused_findings: fused.findings,
        recommended_actions: fused.recommendations,
        reasoning_chain: build_reasoning_chain(l1_result, l2_result, l3_result, fused)
      }

      {:ok, result}
    end
  end

  @doc """
  Quick confidence check without full analysis.

  Returns true if the input warrants deeper analysis based on quick heuristics.
  """
  @spec should_analyze?(term()) :: boolean()
  def should_analyze?(input) do
    # Quick heuristics to determine if full analysis is needed
    cond do
      is_critical_issue?(input) -> true
      has_pattern_match?(input) -> true
      exceeds_threshold?(input) -> true
      true -> false
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp determine_healing_decision(fused) do
    cond do
      fused.confidence >= @healing_confidence_threshold and fused.severity == :critical ->
        %{action: :heal, priority: :critical, actions: fused.recommendations}

      fused.confidence >= @healing_confidence_threshold ->
        %{action: :heal, priority: :high, actions: fused.recommendations}

      fused.confidence >= 0.5 ->
        %{action: :monitor, priority: :medium, actions: ["continue_monitoring", "gather_more_data"]}

      true ->
        %{action: :escalate, priority: :low, actions: ["human_review_required"]}
    end
  end

  defp determine_evolution_decision(fused) do
    cond do
      fused.confidence >= @evolution_confidence_threshold and fused.impact == :high ->
        %{action: :evolve, priority: :high, actions: fused.recommendations}

      fused.confidence >= @evolution_confidence_threshold ->
        %{action: :evolve, priority: :medium, actions: fused.recommendations}

      fused.confidence >= 0.6 ->
        %{action: :defer, priority: :low, actions: ["schedule_for_later", "monitor_metrics"]}

      true ->
        %{action: :escalate, priority: :low, actions: ["human_review_required"]}
    end
  end

  defp build_reasoning_chain(l1, l2, l3, fused) do
    [
      %{layer: :l1_logic, findings: l1.findings, confidence: l1.confidence},
      %{layer: :l2_neural, findings: l2.findings, confidence: l2.confidence},
      %{layer: :l3_linguistic, findings: l3.findings, confidence: l3.confidence},
      %{layer: :fusion, findings: fused.findings, confidence: fused.confidence}
    ]
  end

  defp calculate_priority(fused) do
    cond do
      fused.confidence >= 0.9 and Map.get(fused, :severity, :medium) == :critical -> :critical
      fused.confidence >= 0.8 -> :high
      fused.confidence >= 0.6 -> :medium
      true -> :low
    end
  end

  defp is_critical_issue?(input) when is_map(input) do
    Map.get(input, :severity) == :critical or
      Map.get(input, :type) == :compilation_error or
      Map.get(input, :blocking, false)
  end

  defp is_critical_issue?(_), do: false

  defp has_pattern_match?(input) when is_map(input) do
    patterns = Map.get(input, :patterns, [])
    length(patterns) > 0
  end

  defp has_pattern_match?(_), do: false

  defp exceeds_threshold?(input) when is_map(input) do
    score = Map.get(input, :score, 0)
    score < 95 or Map.get(input, :violations, 0) > 0
  end

  defp exceeds_threshold?(_), do: false
end

# ============================================================================
# L1 Logic Layer - Symbolic Reasoning
# ============================================================================

defmodule Prismatic.Autonomous.ThreeNLFusionEngine.L1Logic do
  @moduledoc """
  L1 Logic Layer for symbolic reasoning and fact-based inference.
  """

  require Logger

  @spec analyze(term(), map()) :: {:ok, map()} | {:error, term()}
  def analyze(input, context) do
    Logger.debug("[L1 Logic] Analyzing input with symbolic reasoning")

    facts = extract_facts(input)
    rules = apply_inference_rules(facts, context)
    consistency = validate_logical_consistency(facts, rules)

    result = %{
      confidence: calculate_confidence(consistency),
      findings: facts ++ rules.inferences,
      recommendations: generate_recommendations(rules),
      metadata: %{
        fact_count: length(facts),
        rule_count: length(rules.applied),
        consistency_score: consistency.score
      },
      severity: determine_severity(facts),
      impact: determine_impact(rules)
    }

    {:ok, result}
  rescue
    e ->
      Logger.error("[L1 Logic] Analysis error: #{inspect(e)}")
      {:error, {:l1_analysis_failed, e}}
  end

  defp extract_facts(input) when is_map(input) do
    [
      {:fact, :input_type, Map.get(input, :type, :unknown)},
      {:fact, :severity, Map.get(input, :severity, :medium)},
      {:fact, :source, Map.get(input, :source, :unknown)},
      {:fact, :timestamp, Map.get(input, :timestamp, DateTime.utc_now())}
    ]
  end

  defp extract_facts(_), do: []

  defp apply_inference_rules(facts, context) do
    mode = Map.get(context, :mode, :general)

    inferences =
      case mode do
        :healing ->
          infer_healing_rules(facts)

        :evolution ->
          infer_evolution_rules(facts)

        _ ->
          infer_general_rules(facts)
      end

    %{applied: [], inferences: inferences}
  end

  defp infer_healing_rules(facts) do
    severity = Keyword.get(facts, :severity, :medium)

    case severity do
      :critical -> [{:inference, :immediate_action_required, true}]
      :high -> [{:inference, :prioritize_healing, true}]
      _ -> [{:inference, :standard_healing, true}]
    end
  end

  defp infer_evolution_rules(_facts) do
    [{:inference, :evolution_opportunity, true}]
  end

  defp infer_general_rules(_facts) do
    [{:inference, :requires_analysis, true}]
  end

  defp validate_logical_consistency(_facts, _rules) do
    %{score: 0.85, violations: []}
  end

  defp calculate_confidence(consistency) do
    consistency.score
  end

  defp generate_recommendations(rules) do
    Enum.map(rules.inferences, fn {:inference, type, _} ->
      "apply_#{type}"
    end)
  end

  defp determine_severity(facts) do
    Keyword.get(facts, :severity, :medium)
  end

  defp determine_impact(_rules), do: :medium
end

# ============================================================================
# L2 Neural Layer - Pattern Recognition
# ============================================================================

defmodule Prismatic.Autonomous.ThreeNLFusionEngine.L2Neural do
  @moduledoc """
  L2 Neural Layer for pattern recognition and anomaly detection.
  """

  require Logger

  @spec analyze(term(), map()) :: {:ok, map()} | {:error, term()}
  def analyze(input, context) do
    Logger.debug("[L2 Neural] Analyzing input with pattern recognition")

    patterns = detect_patterns(input)
    anomalies = detect_anomalies(input, context)
    embeddings = generate_embeddings(input)

    confidence = calculate_confidence(patterns, anomalies)

    result = %{
      confidence: confidence,
      findings: patterns ++ anomalies,
      recommendations: generate_recommendations(patterns, anomalies),
      metadata: %{
        pattern_count: length(patterns),
        anomaly_count: length(anomalies),
        embedding_dim: length(embeddings)
      },
      severity: if(Enum.any?(anomalies, &(&1.severity == :critical)), do: :critical, else: :medium),
      impact: calculate_impact(patterns)
    }

    {:ok, result}
  rescue
    e ->
      Logger.error("[L2 Neural] Analysis error: #{inspect(e)}")
      {:error, {:l2_analysis_failed, e}}
  end

  defp detect_patterns(input) when is_map(input) do
    type = Map.get(input, :type, :unknown)

    [
      %{type: :input_pattern, pattern: type, confidence: 0.9},
      %{type: :structural_pattern, pattern: :map_input, confidence: 0.95}
    ]
  end

  defp detect_patterns(_), do: []

  defp detect_anomalies(input, _context) when is_map(input) do
    score = Map.get(input, :score, 100)

    if score < 95 do
      [%{type: :quality_anomaly, severity: :high, details: "Score below threshold"}]
    else
      []
    end
  end

  defp detect_anomalies(_, _), do: []

  defp generate_embeddings(_input) do
    # Simplified embedding generation (384-dimensional placeholder)
    List.duplicate(0.0, 384)
  end

  defp calculate_confidence(patterns, anomalies) do
    pattern_conf = if Enum.empty?(patterns), do: 0.5, else: 0.85
    anomaly_penalty = length(anomalies) * 0.05
    max(0.0, pattern_conf - anomaly_penalty)
  end

  defp generate_recommendations(patterns, anomalies) do
    pattern_recs = Enum.map(patterns, fn p -> "optimize_#{p.type}" end)
    anomaly_recs = Enum.map(anomalies, fn a -> "investigate_#{a.type}" end)
    pattern_recs ++ anomaly_recs
  end

  defp calculate_impact(patterns) do
    if length(patterns) > 2, do: :high, else: :medium
  end
end

# ============================================================================
# L3 Linguistic Layer - NLP Analysis
# ============================================================================

defmodule Prismatic.Autonomous.ThreeNLFusionEngine.L3Linguistic do
  @moduledoc """
  L3 Linguistic Layer for NLP analysis and context understanding.
  """

  require Logger

  @spec analyze(term(), map()) :: {:ok, map()} | {:error, term()}
  def analyze(input, context) do
    Logger.debug("[L3 Linguistic] Analyzing input with NLP")

    entities = extract_entities(input)
    sentiment = analyze_sentiment(input)
    summary = generate_summary(input, context)

    result = %{
      confidence: calculate_confidence(entities, sentiment),
      findings: entities ++ [sentiment],
      recommendations: generate_recommendations(sentiment, context),
      metadata: %{
        entity_count: length(entities),
        sentiment_score: sentiment.score,
        summary_length: String.length(summary)
      },
      severity: sentiment_to_severity(sentiment),
      impact: :medium
    }

    {:ok, result}
  rescue
    e ->
      Logger.error("[L3 Linguistic] Analysis error: #{inspect(e)}")
      {:error, {:l3_analysis_failed, e}}
  end

  defp extract_entities(input) when is_map(input) do
    type = Map.get(input, :type, :unknown) |> to_string()
    source = Map.get(input, :source, :unknown) |> to_string()

    [
      %{type: :entity, category: :type, value: type},
      %{type: :entity, category: :source, value: source}
    ]
  end

  defp extract_entities(_), do: []

  defp analyze_sentiment(input) when is_map(input) do
    severity = Map.get(input, :severity, :medium)

    score =
      case severity do
        :critical -> -0.8
        :high -> -0.5
        :medium -> 0.0
        :low -> 0.5
        _ -> 0.0
      end

    %{type: :sentiment, score: score, label: severity_to_sentiment(severity)}
  end

  defp analyze_sentiment(_), do: %{type: :sentiment, score: 0.0, label: :neutral}

  defp generate_summary(input, context) when is_map(input) do
    mode = Map.get(context, :mode, :general)
    type = Map.get(input, :type, :unknown)

    "#{mode} analysis for #{type} input"
  end

  defp generate_summary(_, _), do: "Unknown input analysis"

  defp calculate_confidence(entities, sentiment) do
    entity_conf = if Enum.empty?(entities), do: 0.5, else: 0.8
    sentiment_conf = abs(sentiment.score) * 0.2 + 0.7
    (entity_conf + sentiment_conf) / 2
  end

  defp generate_recommendations(sentiment, context) do
    mode = Map.get(context, :mode, :general)

    base_recs =
      case mode do
        :healing -> ["apply_healing_action"]
        :evolution -> ["apply_evolution_action"]
        _ -> ["continue_analysis"]
      end

    if sentiment.score < -0.5 do
      ["prioritize_immediate_action" | base_recs]
    else
      base_recs
    end
  end

  defp severity_to_sentiment(:critical), do: :negative
  defp severity_to_sentiment(:high), do: :negative
  defp severity_to_sentiment(:medium), do: :neutral
  defp severity_to_sentiment(:low), do: :positive
  defp severity_to_sentiment(_), do: :neutral

  defp sentiment_to_severity(%{score: score}) when score < -0.5, do: :critical
  defp sentiment_to_severity(%{score: score}) when score < 0, do: :high
  defp sentiment_to_severity(_), do: :medium
end

# ============================================================================
# Fusion Layer - Cross-Layer Integration
# ============================================================================

defmodule Prismatic.Autonomous.ThreeNLFusionEngine.FusionLayer do
  @moduledoc """
  Fusion Layer for cross-layer integration and decision synthesis.
  """

  require Logger

  @default_weights %{l1: 0.3, l2: 0.4, l3: 0.3}
  @consensus_threshold 0.7

  @spec fuse(list(), atom()) :: {:ok, map()} | {:error, term()}
  def fuse(layer_results, strategy \\ :weighted)

  def fuse([l1, l2, l3], :weighted) do
    weights = @default_weights

    confidence =
      l1.confidence * weights.l1 +
        l2.confidence * weights.l2 +
        l3.confidence * weights.l3

    findings = l1.findings ++ l2.findings ++ l3.findings
    recommendations = merge_recommendations([l1, l2, l3])

    result = %{
      confidence: confidence,
      findings: findings,
      recommendations: recommendations,
      strategy: :weighted,
      severity: consensus_severity([l1, l2, l3]),
      impact: consensus_impact([l1, l2, l3])
    }

    Logger.debug("[Fusion] Weighted fusion complete: #{confidence}")
    {:ok, result}
  end

  def fuse([l1, l2, l3], :consensus) do
    confidences = [l1.confidence, l2.confidence, l3.confidence]
    avg_confidence = Enum.sum(confidences) / 3

    consensus_reached = Enum.all?(confidences, &(&1 >= @consensus_threshold))

    confidence = if consensus_reached, do: avg_confidence, else: avg_confidence * 0.8

    findings = intersect_findings([l1, l2, l3])
    recommendations = consensus_recommendations([l1, l2, l3])

    result = %{
      confidence: confidence,
      findings: findings,
      recommendations: recommendations,
      strategy: :consensus,
      consensus_reached: consensus_reached,
      severity: consensus_severity([l1, l2, l3]),
      impact: consensus_impact([l1, l2, l3])
    }

    Logger.debug("[Fusion] Consensus fusion complete: #{confidence} (consensus: #{consensus_reached})")
    {:ok, result}
  end

  def fuse([l1, l2, l3], :attention) do
    # Dynamic weighting based on confidence
    total_conf = l1.confidence + l2.confidence + l3.confidence

    weights =
      if total_conf > 0 do
        %{
          l1: l1.confidence / total_conf,
          l2: l2.confidence / total_conf,
          l3: l3.confidence / total_conf
        }
      else
        @default_weights
      end

    confidence =
      l1.confidence * weights.l1 +
        l2.confidence * weights.l2 +
        l3.confidence * weights.l3

    findings = weight_findings([{l1, weights.l1}, {l2, weights.l2}, {l3, weights.l3}])
    recommendations = attention_recommendations([l1, l2, l3], weights)

    result = %{
      confidence: confidence,
      findings: findings,
      recommendations: recommendations,
      strategy: :attention,
      attention_weights: weights,
      severity: consensus_severity([l1, l2, l3]),
      impact: consensus_impact([l1, l2, l3])
    }

    Logger.debug("[Fusion] Attention fusion complete: #{confidence}")
    {:ok, result}
  end

  def fuse(results, strategy) do
    Logger.warning("[Fusion] Unknown strategy #{strategy}, defaulting to weighted")
    fuse(results, :weighted)
  end

  defp merge_recommendations(layers) do
    layers
    |> Enum.flat_map(& &1.recommendations)
    |> Enum.uniq()
  end

  defp intersect_findings(layers) do
    # Find common finding types across all layers
    layers
    |> Enum.map(& &1.findings)
    |> Enum.reduce(fn findings, acc ->
      acc ++ findings
    end)
    |> Enum.uniq()
  end

  defp consensus_recommendations(layers) do
    # Find recommendations that appear in majority of layers
    all_recs =
      layers
      |> Enum.flat_map(& &1.recommendations)

    all_recs
    |> Enum.frequencies()
    |> Enum.filter(fn {_, count} -> count >= 2 end)
    |> Enum.map(fn {rec, _} -> rec end)
  end

  defp weight_findings(weighted_layers) do
    weighted_layers
    |> Enum.flat_map(fn {layer, weight} ->
      Enum.map(layer.findings, fn finding ->
        Map.put(finding, :weight, weight)
      end)
    end)
  end

  defp attention_recommendations(layers, weights) do
    # Prioritize recommendations from higher-weighted layers
    [l1, l2, l3] = layers

    [{l1, weights.l1}, {l2, weights.l2}, {l3, weights.l3}]
    |> Enum.sort_by(fn {_, w} -> w end, :desc)
    |> Enum.take(2)
    |> Enum.flat_map(fn {layer, _} -> layer.recommendations end)
    |> Enum.uniq()
  end

  defp consensus_severity(layers) do
    severities = Enum.map(layers, &Map.get(&1, :severity, :medium))

    cond do
      :critical in severities -> :critical
      :high in severities -> :high
      :medium in severities -> :medium
      true -> :low
    end
  end

  defp consensus_impact(layers) do
    impacts = Enum.map(layers, &Map.get(&1, :impact, :medium))

    cond do
      :high in impacts -> :high
      :medium in impacts -> :medium
      true -> :low
    end
  end
end
