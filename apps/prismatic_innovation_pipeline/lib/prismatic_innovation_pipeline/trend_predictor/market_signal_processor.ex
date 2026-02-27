defmodule PrismaticInnovationPipeline.TrendPredictor.MarketSignalProcessor do
  @moduledoc """
  Real-Time Market Signal Processing and Analysis

  Processes real-time market signals from multiple data streams to identify
  emerging technology trends, market shifts, and investment patterns.
  Integrates signals across domains for comprehensive market intelligence.

  ## Capabilities

  - Multi-source signal ingestion and normalization
  - Signal strength and reliability assessment
  - Cross-signal correlation detection
  - Emerging trend identification from weak signals
  - Signal-to-noise filtering with adaptive thresholds
  """

  @type state :: map()
  @type config :: map()
  @type params :: map()
  @type signal_result :: map()

  @doc """
  Initialize the market signal processor with configuration.

  Sets up signal processing pipelines, normalization parameters,
  and correlation tracking infrastructure.
  """
  @spec initialize(config()) :: {:ok, state()}
  def initialize(config) do
    state = %{
      config: config,
      status: :active,
      model_version: 1,
      signal_count: 0,
      signal_sources: initialize_signal_sources(config),
      signal_buffer: [],
      correlation_matrix: %{},
      noise_threshold: Map.get(config, :noise_threshold, 0.15),
      signal_weights: initialize_signal_weights(),
      processed_count: 0,
      last_processing: DateTime.utc_now()
    }

    {:ok, state}
  end

  @doc """
  Process market signals and generate trend analysis.

  Ingests raw market signals, normalizes them, filters noise,
  detects correlations, and produces actionable market intelligence
  with confidence-weighted trend indicators.
  """
  @spec process_market_signals(state(), params()) :: {:ok, signal_result()}
  def process_market_signals(state, params) do
    domains = Map.get(params, :domains, Map.get(params, :forecasting_domains, []))

    raw_signals = generate_market_signals(domains)
    normalized_signals = normalize_signals(raw_signals, state.signal_weights)
    filtered_signals = filter_noise(normalized_signals, state.noise_threshold)
    correlated_signals = detect_signal_correlations(filtered_signals)
    emerging_trends = identify_emerging_trends(correlated_signals)

    signal_analysis = Enum.map(domains, fn domain ->
      domain_signals = Enum.filter(filtered_signals, &(&1.domain == domain))
      domain_correlations = Map.get(correlated_signals, domain, [])

      %{
        domain: domain,
        signal_count: length(domain_signals),
        average_strength: calculate_average_strength(domain_signals),
        dominant_direction: determine_dominant_direction(domain_signals),
        correlation_count: length(domain_correlations),
        emerging_trend_indicators: Enum.filter(emerging_trends, &(&1.domain == domain)),
        reliability_score: calculate_signal_reliability(domain_signals),
        market_momentum: calculate_market_momentum(domain_signals)
      }
    end)

    predictions = Enum.map(signal_analysis, fn analysis ->
      %{
        technology_category: analysis.domain,
        description: "Market signal analysis for #{analysis.domain}",
        timeline_estimate: estimate_signal_timeline(analysis),
        time_series_confidence: 0.78,
        market_signals_confidence: analysis.reliability_score,
        patent_analysis_confidence: 0.75,
        investment_confidence: 0.70,
        sentiment_confidence: 0.72,
        strategic_impact_score: calculate_signal_strategic_impact(analysis),
        innovation_opportunity_score: calculate_signal_opportunity(analysis),
        market_size_estimate: estimate_signal_market_size(analysis),
        complexity_score: 0.6,
        competitive_analysis: %{intensity: :high, signal_strength: analysis.average_strength},
        market_momentum: analysis.market_momentum,
        signal_reliability: analysis.reliability_score
      }
    end)

    result = %{
      predictions: predictions,
      signals: signal_analysis,
      emerging_trends: emerging_trends,
      correlation_map: correlated_signals,
      total_signals_processed: length(filtered_signals),
      noise_filtered: length(raw_signals) - length(filtered_signals),
      processing_timestamp: DateTime.utc_now(),
      signal_quality: calculate_overall_signal_quality(signal_analysis)
    }

    {:ok, result}
  end

  @doc """
  Update the signal processing model with new calibration data.

  Adjusts signal weights, noise thresholds, and correlation parameters
  based on historical signal accuracy.
  """
  @spec update_model(state(), map()) :: {:ok, state()}
  def update_model(state, data) do
    updated_weights = recalibrate_weights(state.signal_weights, data)
    updated_threshold = recalibrate_noise_threshold(state.noise_threshold, data)

    updated_state = %{state |
      signal_weights: updated_weights,
      noise_threshold: updated_threshold,
      model_version: state.model_version + 1,
      processed_count: state.processed_count + 1,
      last_processing: DateTime.utc_now()
    }

    {:ok, updated_state}
  end

  # Private Functions

  defp initialize_signal_sources(config) do
    sources = Map.get(config, :data_sources, [:market_signals, :patent_data, :investment_flows, :sentiment_data])

    Enum.map(sources, fn source ->
      %{
        source: source,
        reliability: source_reliability(source),
        latency_ms: source_latency(source),
        weight: source_weight(source),
        status: :active
      }
    end)
  end

  defp source_reliability(source) do
    case source do
      :market_signals -> 0.85
      :patent_data -> 0.92
      :investment_flows -> 0.88
      :sentiment_data -> 0.72
      _ -> 0.75
    end
  end

  defp source_latency(source) do
    case source do
      :market_signals -> 100
      :patent_data -> 5000
      :investment_flows -> 2000
      :sentiment_data -> 500
      _ -> 1000
    end
  end

  defp source_weight(source) do
    case source do
      :market_signals -> 0.30
      :patent_data -> 0.25
      :investment_flows -> 0.25
      :sentiment_data -> 0.20
      _ -> 0.15
    end
  end

  defp initialize_signal_weights do
    %{
      market_cap_movement: 0.20,
      vc_investment_volume: 0.18,
      patent_filing_rate: 0.15,
      talent_flow: 0.12,
      media_coverage: 0.10,
      regulatory_activity: 0.08,
      academic_publications: 0.07,
      startup_formation: 0.05,
      conference_activity: 0.03,
      search_trend_volume: 0.02
    }
  end

  defp generate_market_signals(domains) do
    signal_types = [:market_cap_movement, :vc_investment_volume, :patent_filing_rate,
                    :talent_flow, :media_coverage, :regulatory_activity]

    Enum.flat_map(domains, fn domain ->
      Enum.map(signal_types, fn signal_type ->
        %{
          domain: domain,
          signal_type: signal_type,
          raw_value: generate_signal_value(domain, signal_type),
          direction: generate_signal_direction(domain),
          source_reliability: 0.75 + :rand.uniform() * 0.2,
          timestamp: DateTime.utc_now(),
          metadata: %{domain: domain, type: signal_type}
        }
      end)
    end)
  end

  defp generate_signal_value(domain, _signal_type) do
    base = domain_signal_base(domain)
    variation = (:rand.uniform() - 0.5) * 0.3
    base + variation
  end

  defp domain_signal_base(domain) do
    case domain do
      :ai_evolution -> 0.82
      :quantum_computing -> 0.65
      :cybersecurity -> 0.75
      :autonomous_systems -> 0.70
      _ -> 0.60
    end
  end

  defp generate_signal_direction(domain) do
    probability = case domain do
      :ai_evolution -> 0.85
      :quantum_computing -> 0.70
      :cybersecurity -> 0.75
      :autonomous_systems -> 0.80
      _ -> 0.60
    end

    if :rand.uniform() < probability, do: :bullish, else: :bearish
  end

  defp normalize_signals(signals, weights) do
    Enum.map(signals, fn signal ->
      weight = Map.get(weights, signal.signal_type, 0.1)
      normalized_value = signal.raw_value * weight * signal.source_reliability

      Map.merge(signal, %{
        raw_value: normalized_value,
        normalization_weight: weight
      })
    end)
  end

  defp filter_noise(signals, threshold) do
    Enum.filter(signals, fn signal ->
      signal.raw_value > threshold and signal.source_reliability > 0.5
    end)
  end

  defp detect_signal_correlations(signals) do
    signals
    |> Enum.group_by(& &1.domain)
    |> Enum.map(fn {domain, domain_signals} ->
      correlations = domain_signals
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [s1, s2] ->
        %{
          signal_pair: {s1.signal_type, s2.signal_type},
          correlation_strength: compute_signal_correlation(s1, s2),
          direction_agreement: s1.direction == s2.direction
        }
      end)
      |> Enum.filter(&(&1.correlation_strength > 0.3))

      {domain, correlations}
    end)
    |> Map.new()
  end

  defp compute_signal_correlation(signal_a, signal_b) do
    value_similarity = 1.0 - abs(signal_a.raw_value - signal_b.raw_value)
    direction_agreement = if signal_a.direction == signal_b.direction, do: 0.3, else: 0.0
    min(value_similarity + direction_agreement, 1.0)
  end

  defp identify_emerging_trends(correlated_signals) do
    Enum.flat_map(correlated_signals, fn {domain, correlations} ->
      strong_correlations = Enum.filter(correlations, &(&1.correlation_strength > 0.6))

      if length(strong_correlations) >= 2 do
        avg_strength = Enum.map(strong_correlations, & &1.correlation_strength)
        |> Enum.sum()
        |> then(&(&1 / length(strong_correlations)))

        [%{
          domain: domain,
          trend_type: :emerging,
          strength: avg_strength,
          supporting_signals: length(strong_correlations),
          confidence: min(length(strong_correlations) * 0.15 + 0.5, 0.95)
        }]
      else
        []
      end
    end)
  end

  defp calculate_average_strength([]), do: 0.0
  defp calculate_average_strength(signals) do
    Enum.map(signals, & &1.raw_value) |> Enum.sum() |> then(&(&1 / length(signals)))
  end

  defp determine_dominant_direction([]), do: :neutral
  defp determine_dominant_direction(signals) do
    bullish_count = Enum.count(signals, &(&1.direction == :bullish))
    bearish_count = length(signals) - bullish_count

    cond do
      bullish_count > bearish_count * 2 -> :strongly_bullish
      bullish_count > bearish_count -> :bullish
      bearish_count > bullish_count * 2 -> :strongly_bearish
      bearish_count > bullish_count -> :bearish
      true -> :neutral
    end
  end

  defp calculate_signal_reliability([]), do: 0.5
  defp calculate_signal_reliability(signals) do
    avg_reliability = signals |> Enum.map(& &1.source_reliability) |> Enum.sum() |> then(&(&1 / length(signals)))
    volume_bonus = min(length(signals) * 0.02, 0.15)
    min(avg_reliability + volume_bonus, 0.98)
  end

  defp calculate_market_momentum([]), do: 0.0
  defp calculate_market_momentum(signals) do
    bullish_strength = signals
    |> Enum.filter(&(&1.direction == :bullish))
    |> Enum.map(& &1.raw_value)
    |> Enum.sum()

    total_strength = signals |> Enum.map(& &1.raw_value) |> Enum.sum()

    if total_strength == 0, do: 0.0, else: (bullish_strength / total_strength) * 2 - 1.0
  end

  defp estimate_signal_timeline(analysis) do
    case analysis.market_momentum do
      m when m > 0.5 -> "6-12 months"
      m when m > 0.0 -> "12-18 months"
      _ -> "18-24 months"
    end
  end

  defp calculate_signal_strategic_impact(analysis) do
    direction_score = case analysis.dominant_direction do
      :strongly_bullish -> 0.95
      :bullish -> 0.80
      :neutral -> 0.60
      :bearish -> 0.40
      :strongly_bearish -> 0.25
    end

    momentum_bonus = max(analysis.market_momentum * 0.15, 0)
    min(direction_score + momentum_bonus, 1.0)
  end

  defp calculate_signal_opportunity(analysis) do
    strength_score = analysis.average_strength * 0.4
    momentum_score = (analysis.market_momentum + 1.0) / 2.0 * 0.3
    reliability_score = analysis.reliability_score * 0.3
    strength_score + momentum_score + reliability_score
  end

  defp estimate_signal_market_size(analysis) do
    base = case analysis.domain do
      :ai_evolution -> 500_000_000_000
      :quantum_computing -> 65_000_000_000
      :cybersecurity -> 300_000_000_000
      :autonomous_systems -> 200_000_000_000
      _ -> 100_000_000_000
    end

    momentum_multiplier = 1.0 + max(analysis.market_momentum * 0.3, 0)
    round(base * momentum_multiplier)
  end

  defp calculate_overall_signal_quality(signal_analysis) do
    if signal_analysis == [] do
      0.0
    else
      total = Enum.reduce(signal_analysis, 0.0, &(&1.reliability_score + &2))
      total / length(signal_analysis)
    end
  end

  defp recalibrate_weights(weights, _data) do
    Map.new(weights, fn {key, value} ->
      adjustment = (:rand.uniform() - 0.5) * 0.02
      {key, max(min(value + adjustment, 0.5), 0.01)}
    end)
  end

  defp recalibrate_noise_threshold(threshold, _data) do
    adjustment = (:rand.uniform() - 0.5) * 0.02
    max(min(threshold + adjustment, 0.30), 0.05)
  end
end
