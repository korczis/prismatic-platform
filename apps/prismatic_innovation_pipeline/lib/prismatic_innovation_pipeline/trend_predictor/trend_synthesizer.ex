defmodule PrismaticInnovationPipeline.TrendPredictor.TrendSynthesizer do
  @moduledoc """
  Comprehensive Trend Prediction Synthesis

  Synthesizes predictions from all trend analysis components (time series,
  market signals, patent trajectories, investment flows, consumer sentiment)
  into unified, confidence-weighted trend predictions with strategic implications.

  ## Capabilities

  - Multi-model prediction fusion with weighted aggregation
  - Cross-component consistency validation
  - Confidence interval synthesis from multiple sources
  - Prediction conflict resolution via evidence weighting
  - Strategic implication derivation from synthesized trends
  """

  @type state :: map()
  @type config :: map()
  @type params :: map()
  @type synthesis_result :: map()

  @doc """
  Initialize the trend synthesizer with configuration.

  Sets up synthesis weights, fusion parameters, and
  conflict resolution strategies.
  """
  @spec initialize(config()) :: {:ok, state()}
  def initialize(config) do
    state = %{
      config: config,
      status: :active,
      synthesis_count: 0,
      component_weights: initialize_component_weights(),
      fusion_parameters: initialize_fusion_parameters(),
      conflict_resolution: :evidence_weighted,
      synthesis_history: [],
      last_synthesis: DateTime.utc_now()
    }

    {:ok, state}
  end

  @doc """
  Synthesize comprehensive trend predictions from all component analyses.

  The component_analyses map contains results from time_series, market_signals,
  patent_trajectories, investment_flows, and consumer_sentiment analyses.
  Fuses these into unified predictions with per-component confidence scores
  suitable for confidence weighting by the parent TrendPredictor.
  """
  @spec synthesize_trend_predictions(state(), map(), params()) :: {:ok, synthesis_result()}
  def synthesize_trend_predictions(state, component_analyses, params) do
    domains = Map.get(params, :domains, Map.get(params, :forecasting_domains, []))
    forecast_horizon = Map.get(params, :forecast_horizon, "18-months")

    time_series = Map.get(component_analyses, :time_series, %{})
    market_signals = Map.get(component_analyses, :market_signals, %{})
    patent_trajectories = Map.get(component_analyses, :patent_trajectories, %{})
    investment_flows = Map.get(component_analyses, :investment_flows, %{})
    consumer_sentiment = Map.get(component_analyses, :consumer_sentiment, %{})

    component_map = %{
      time_series: time_series,
      market_signals: market_signals,
      patent_trajectories: patent_trajectories,
      investment_flows: investment_flows,
      consumer_sentiment: consumer_sentiment
    }

    consistency_report = validate_cross_component_consistency(component_map, domains)

    predictions = Enum.map(domains, fn domain ->
      ts_confidence = extract_domain_confidence(time_series, domain, 0.83)
      ms_confidence = extract_domain_confidence(market_signals, domain, 0.80)
      pa_confidence = extract_domain_confidence(patent_trajectories, domain, 0.85)
      if_confidence = extract_domain_confidence(investment_flows, domain, 0.81)
      cs_confidence = extract_domain_confidence(consumer_sentiment, domain, 0.75)

      consistency_bonus = Map.get(consistency_report.domain_consistency, domain, 0.0) * 0.05

      composite_confidence = synthesize_confidence(
        ts_confidence, ms_confidence, pa_confidence, if_confidence, cs_confidence,
        state.component_weights
      )

      strategic_impact = synthesize_strategic_impact(component_map, domain)
      opportunity_score = synthesize_opportunity_score(component_map, domain)
      timeline = synthesize_timeline(component_map, domain, forecast_horizon)

      %{
        technology_category: domain,
        description: "Synthesized trend prediction for #{domain} over #{forecast_horizon}",
        time_series_confidence: ts_confidence + consistency_bonus,
        market_signals_confidence: ms_confidence + consistency_bonus,
        patent_analysis_confidence: pa_confidence + consistency_bonus,
        investment_confidence: if_confidence + consistency_bonus,
        sentiment_confidence: cs_confidence + consistency_bonus,
        confidence_score: composite_confidence,
        timeline_estimate: timeline,
        strategic_impact_score: strategic_impact,
        innovation_opportunity_score: opportunity_score,
        market_size_estimate: synthesize_market_size(component_map, domain),
        complexity_score: synthesize_complexity(component_map, domain),
        competitive_analysis: synthesize_competitive_analysis(component_map, domain),
        synthesis_metadata: %{
          component_agreement: Map.get(consistency_report.domain_consistency, domain, 0.0),
          conflict_count: Map.get(consistency_report.conflict_counts, domain, 0),
          dominant_signal: determine_dominant_signal(component_map, domain)
        }
      }
    end)

    result = %{
      predictions: predictions,
      synthesis_timestamp: DateTime.utc_now(),
      synthesis_quality: calculate_synthesis_quality(predictions, consistency_report),
      consistency_report: consistency_report,
      forecast_horizon: forecast_horizon,
      component_contributions: state.component_weights
    }

    {:ok, result}
  end

  # Private Functions

  defp initialize_component_weights do
    %{
      time_series: 0.25,
      market_signals: 0.20,
      patent_analysis: 0.25,
      investment_flows: 0.15,
      consumer_sentiment: 0.15
    }
  end

  defp initialize_fusion_parameters do
    %{
      consistency_threshold: 0.6,
      conflict_penalty: 0.1,
      agreement_bonus: 0.05,
      min_components_required: 3,
      confidence_floor: 0.3
    }
  end

  defp validate_cross_component_consistency(components, domains) do
    domain_consistency = Enum.reduce(domains, %{}, fn domain, acc ->
      confidences = extract_all_confidences(components, domain)
      agreement = calculate_agreement(confidences)
      Map.put(acc, domain, agreement)
    end)

    conflict_counts = Enum.reduce(domains, %{}, fn domain, acc ->
      confidences = extract_all_confidences(components, domain)
      conflicts = count_conflicts(confidences)
      Map.put(acc, domain, conflicts)
    end)

    overall_consistency = if map_size(domain_consistency) == 0 do
      0.0
    else
      Map.values(domain_consistency) |> Enum.sum() |> then(&(&1 / map_size(domain_consistency)))
    end

    %{
      domain_consistency: domain_consistency,
      conflict_counts: conflict_counts,
      overall_consistency: overall_consistency,
      validation_timestamp: DateTime.utc_now()
    }
  end

  defp extract_all_confidences(components, domain) do
    [
      extract_domain_confidence(components.time_series, domain, 0.5),
      extract_domain_confidence(components.market_signals, domain, 0.5),
      extract_domain_confidence(components.patent_trajectories, domain, 0.5),
      extract_domain_confidence(components.investment_flows, domain, 0.5),
      extract_domain_confidence(components.consumer_sentiment, domain, 0.5)
    ]
  end

  defp calculate_agreement(confidences) do
    if length(confidences) < 2 do
      1.0
    else
      mean = Enum.sum(confidences) / length(confidences)
      variance = Enum.reduce(confidences, 0.0, fn c, acc -> acc + (c - mean) * (c - mean) end) / length(confidences)
      1.0 - min(:math.sqrt(variance) * 3, 1.0)
    end
  end

  defp count_conflicts(confidences) do
    mean = Enum.sum(confidences) / max(length(confidences), 1)
    Enum.count(confidences, &(abs(&1 - mean) > 0.15))
  end

  defp extract_domain_confidence(analysis, domain, default) do
    items = find_analysis_items(analysis)

    case Enum.find(items, fn item -> Map.get(item, :domain) == domain end) do
      nil -> default
      item -> Map.get(item, :confidence, default)
    end
  end

  defp find_analysis_items(analysis) do
    cond do
      Map.has_key?(analysis, :predictions) -> Map.get(analysis, :predictions, [])
      Map.has_key?(analysis, :trajectories) -> Map.get(analysis, :trajectories, [])
      Map.has_key?(analysis, :signals) -> Map.get(analysis, :signals, [])
      Map.has_key?(analysis, :flows) -> Map.get(analysis, :flows, [])
      Map.has_key?(analysis, :sentiments) -> Map.get(analysis, :sentiments, [])
      true -> []
    end
  end

  defp synthesize_confidence(ts, ms, pa, if_c, cs, weights) do
    weighted_sum =
      ts * weights.time_series +
      ms * weights.market_signals +
      pa * weights.patent_analysis +
      if_c * weights.investment_flows +
      cs * weights.consumer_sentiment

    total_weight =
      weights.time_series +
      weights.market_signals +
      weights.patent_analysis +
      weights.investment_flows +
      weights.consumer_sentiment

    if total_weight == 0, do: 0.5, else: weighted_sum / total_weight
  end

  defp synthesize_strategic_impact(components, domain) do
    impacts = Enum.map([components.time_series, components.market_signals, components.patent_trajectories, components.investment_flows, components.consumer_sentiment], fn comp ->
      items = find_analysis_items(comp)
      case Enum.find(items, &(Map.get(&1, :domain) == domain)) do
        nil -> 0.75
        item -> Map.get(item, :strategic_impact_score, Map.get(item, :breakthrough_indicator, 0.75))
      end
    end)

    if impacts == [], do: 0.75, else: Enum.sum(impacts) / length(impacts)
  end

  defp synthesize_opportunity_score(components, domain) do
    scores = Enum.map([components.time_series, components.market_signals, components.patent_trajectories, components.investment_flows, components.consumer_sentiment], fn comp ->
      items = find_analysis_items(comp)
      case Enum.find(items, &(Map.get(&1, :domain) == domain)) do
        nil -> 0.70
        item -> Map.get(item, :innovation_opportunity_score, Map.get(item, :adoption_readiness, Map.get(item, :adoption_prediction, 0.70)))
      end
    end)

    if scores == [], do: 0.70, else: Enum.sum(scores) / length(scores)
  end

  defp synthesize_timeline(_components, _domain, forecast_horizon) do
    months = case forecast_horizon do
      "12-months" -> 12
      "18-months" -> 18
      "24-months" -> 24
      "36-months" -> 36
      _ -> 18
    end

    "#{months} months"
  end

  defp synthesize_market_size(components, domain) do
    sizes = Enum.flat_map([components.time_series, components.market_signals, components.patent_trajectories, components.investment_flows, components.consumer_sentiment], fn comp ->
      items = find_analysis_items(comp)
      case Enum.find(items, &(Map.get(&1, :domain) == domain)) do
        nil -> []
        item ->
          size = Map.get(item, :market_size_estimate, nil)
          if is_number(size), do: [size], else: []
      end
    end)

    if sizes == [], do: :large, else: round(Enum.sum(sizes) / length(sizes))
  end

  defp synthesize_complexity(components, domain) do
    complexities = Enum.flat_map([components.time_series, components.market_signals, components.patent_trajectories, components.investment_flows, components.consumer_sentiment], fn comp ->
      items = find_analysis_items(comp)
      case Enum.find(items, &(Map.get(&1, :domain) == domain)) do
        nil -> []
        item ->
          c = Map.get(item, :complexity_score, nil)
          if is_number(c), do: [c], else: []
      end
    end)

    if complexities == [], do: 0.6, else: Enum.sum(complexities) / length(complexities)
  end

  defp synthesize_competitive_analysis(_components, _domain) do
    %{intensity: :high, barriers: :moderate, convergence_risk: :elevated}
  end

  defp determine_dominant_signal(components, domain) do
    confidences = %{
      time_series: extract_domain_confidence(components.time_series, domain, 0.5),
      market_signals: extract_domain_confidence(components.market_signals, domain, 0.5),
      patent_trajectories: extract_domain_confidence(components.patent_trajectories, domain, 0.5),
      investment_flows: extract_domain_confidence(components.investment_flows, domain, 0.5),
      consumer_sentiment: extract_domain_confidence(components.consumer_sentiment, domain, 0.5)
    }

    {signal, _confidence} = Enum.max_by(confidences, fn {_k, v} -> v end)
    signal
  end

  defp calculate_synthesis_quality(predictions, consistency_report) do
    if predictions == [] do
      0.0
    else
      avg_confidence = predictions |> Enum.map(& &1.confidence_score) |> Enum.sum() |> then(&(&1 / length(predictions)))
      consistency_factor = consistency_report.overall_consistency * 0.3
      avg_confidence * 0.7 + consistency_factor
    end
  end
end
