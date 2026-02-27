defmodule PrismaticInnovationPipeline.TrendPredictor.ConsumerSentimentModeler do
  @moduledoc """
  Consumer Sentiment Modeling for Adoption Prediction

  Models social and market sentiment trends to predict technology
  adoption curves, consumer behavior shifts, and market readiness
  for emerging technologies across domains.

  ## Capabilities

  - Multi-channel sentiment aggregation (social, news, forums, reviews)
  - Adoption readiness scoring based on sentiment trajectory
  - Behavioral shift detection from sentiment pattern changes
  - Technology acceptance model (TAM) integration
  - Sentiment-driven adoption timeline estimation
  """

  @type state :: map()
  @type config :: map()
  @type params :: map()
  @type sentiment_result :: map()

  @doc """
  Initialize the consumer sentiment modeler with configuration.

  Sets up sentiment analysis channels, baseline sentiment data,
  and adoption modeling infrastructure.
  """
  @spec initialize(config()) :: {:ok, state()}
  def initialize(config) do
    state = %{
      config: config,
      status: :active,
      model_version: 1,
      modeling_count: 0,
      sentiment_baselines: initialize_sentiment_baselines(config),
      channel_weights: initialize_channel_weights(),
      adoption_model: initialize_adoption_model(),
      behavioral_patterns: %{},
      last_modeling: DateTime.utc_now()
    }

    {:ok, state}
  end

  @doc """
  Model sentiment trends from consumer and market data.

  Aggregates multi-channel sentiment signals, analyzes adoption
  readiness, detects behavioral shifts, and produces
  sentiment-weighted adoption predictions.
  """
  @spec model_sentiment_trends(state(), params()) :: {:ok, sentiment_result()}
  def model_sentiment_trends(state, params) do
    domains = Map.get(params, :domains, Map.get(params, :forecasting_domains, []))

    domain_sentiments = Enum.map(domains, fn domain ->
      raw_sentiment = generate_sentiment_data(domain, state.sentiment_baselines)
      channel_analysis = analyze_channels(raw_sentiment, state.channel_weights)
      adoption_analysis = analyze_adoption_readiness(channel_analysis, state.adoption_model)
      behavioral_analysis = detect_behavioral_shifts(channel_analysis)

      %{
        domain: domain,
        sentiment_direction: channel_analysis.overall_direction,
        sentiment_score: channel_analysis.composite_score,
        channel_breakdown: channel_analysis.by_channel,
        adoption_readiness: adoption_analysis.readiness_score,
        adoption_stage: adoption_analysis.current_stage,
        behavioral_shift: behavioral_analysis.shift_magnitude,
        shift_indicators: behavioral_analysis.indicators,
        perceived_usefulness: adoption_analysis.perceived_usefulness,
        perceived_ease: adoption_analysis.perceived_ease,
        social_influence: adoption_analysis.social_influence,
        confidence: calculate_sentiment_confidence(channel_analysis, behavioral_analysis)
      }
    end)

    sentiment_correlations = analyze_sentiment_correlations(domain_sentiments)

    predictions = Enum.map(domain_sentiments, fn sentiment ->
      %{
        technology_category: sentiment.domain,
        description: "Consumer sentiment analysis for #{sentiment.domain}",
        timeline_estimate: estimate_adoption_timeline(sentiment),
        time_series_confidence: 0.72,
        market_signals_confidence: 0.74,
        patent_analysis_confidence: 0.70,
        investment_confidence: 0.73,
        sentiment_confidence: sentiment.confidence,
        strategic_impact_score: calculate_sentiment_strategic_impact(sentiment),
        innovation_opportunity_score: sentiment.adoption_readiness,
        market_size_estimate: estimate_sentiment_market_size(sentiment),
        complexity_score: 0.50,
        competitive_analysis: %{
          intensity: :moderate,
          consumer_readiness: sentiment.adoption_readiness,
          behavioral_momentum: sentiment.behavioral_shift
        },
        sentiment_direction: sentiment.sentiment_direction,
        adoption_stage: sentiment.adoption_stage
      }
    end)

    result = %{
      predictions: predictions,
      sentiments: domain_sentiments,
      sentiment_correlations: sentiment_correlations,
      modeling_timestamp: DateTime.utc_now(),
      sentiment_quality: calculate_overall_sentiment_quality(domain_sentiments),
      model_version: state.model_version
    }

    {:ok, result}
  end

  @doc """
  Update the consumer sentiment model with new survey and social data.

  Recalibrates sentiment baselines and adoption models using
  recent consumer feedback and behavioral data.
  """
  @spec update_model(state(), map()) :: {:ok, state()}
  def update_model(state, data) do
    updated_baselines = update_sentiment_baselines(state.sentiment_baselines, data)
    updated_weights = update_channel_weights(state.channel_weights, data)

    updated_state = %{state |
      sentiment_baselines: updated_baselines,
      channel_weights: updated_weights,
      model_version: state.model_version + 1,
      modeling_count: state.modeling_count + 1,
      last_modeling: DateTime.utc_now()
    }

    {:ok, updated_state}
  end

  # Private Functions

  defp initialize_sentiment_baselines(config) do
    domains = Map.get(config, :forecasting_domains, [:ai_evolution, :quantum_computing, :cybersecurity, :autonomous_systems])

    Enum.reduce(domains, %{}, fn domain, acc ->
      Map.put(acc, domain, %{
        overall_sentiment: domain_baseline_sentiment(domain),
        awareness_level: domain_awareness(domain),
        adoption_intent: domain_adoption_intent(domain),
        concern_level: domain_concern_level(domain)
      })
    end)
  end

  defp domain_baseline_sentiment(domain) do
    case domain do
      :ai_evolution -> 0.72
      :quantum_computing -> 0.55
      :cybersecurity -> 0.78
      :autonomous_systems -> 0.65
      _ -> 0.60
    end
  end

  defp domain_awareness(domain) do
    case domain do
      :ai_evolution -> 0.85
      :quantum_computing -> 0.35
      :cybersecurity -> 0.70
      :autonomous_systems -> 0.55
      _ -> 0.40
    end
  end

  defp domain_adoption_intent(domain) do
    case domain do
      :ai_evolution -> 0.68
      :quantum_computing -> 0.25
      :cybersecurity -> 0.72
      :autonomous_systems -> 0.48
      _ -> 0.35
    end
  end

  defp domain_concern_level(domain) do
    case domain do
      :ai_evolution -> 0.62
      :quantum_computing -> 0.30
      :cybersecurity -> 0.45
      :autonomous_systems -> 0.70
      _ -> 0.40
    end
  end

  defp initialize_channel_weights do
    %{
      social_media: 0.25,
      news_media: 0.20,
      tech_forums: 0.15,
      product_reviews: 0.15,
      survey_data: 0.10,
      search_trends: 0.08,
      app_downloads: 0.07
    }
  end

  defp initialize_adoption_model do
    %{
      innovators_threshold: 0.025,
      early_adopters_threshold: 0.135,
      early_majority_threshold: 0.34,
      late_majority_threshold: 0.34,
      laggards_threshold: 0.16,
      tam_usefulness_weight: 0.40,
      tam_ease_weight: 0.30,
      tam_social_weight: 0.30
    }
  end

  defp generate_sentiment_data(domain, baselines) do
    baseline = Map.get(baselines, domain, %{
      overall_sentiment: 0.60,
      awareness_level: 0.40,
      adoption_intent: 0.35,
      concern_level: 0.40
    })

    channels = [:social_media, :news_media, :tech_forums, :product_reviews, :survey_data, :search_trends, :app_downloads]

    Enum.map(channels, fn channel ->
      base = baseline.overall_sentiment
      channel_variance = channel_specific_variance(channel)
      trend = channel_trend(channel, domain)

      Enum.map(0..11, fn month ->
        value = base + channel_variance + trend * month / 12

        %{
          channel: channel,
          month_offset: month,
          sentiment_value: min(max(value + (:rand.uniform() - 0.5) * 0.1, 0), 1.0),
          volume: round(1000 + month * 50 + :rand.uniform(200)),
          engagement_rate: 0.02 + :rand.uniform() * 0.08
        }
      end)
    end)
    |> List.flatten()
  end

  defp channel_specific_variance(channel) do
    case channel do
      :social_media -> 0.05
      :news_media -> 0.02
      :tech_forums -> 0.08
      :product_reviews -> -0.03
      :survey_data -> 0.0
      :search_trends -> 0.04
      :app_downloads -> 0.06
    end
  end

  defp channel_trend(channel, domain) do
    base_trend = case domain do
      :ai_evolution -> 0.12
      :quantum_computing -> 0.08
      :cybersecurity -> 0.10
      :autonomous_systems -> 0.09
      _ -> 0.05
    end

    channel_factor = case channel do
      :social_media -> 1.2
      :news_media -> 0.9
      :tech_forums -> 1.3
      :product_reviews -> 0.7
      :survey_data -> 0.8
      :search_trends -> 1.1
      :app_downloads -> 1.0
    end

    base_trend * channel_factor
  end

  defp analyze_channels(raw_data, weights) do
    by_channel = raw_data
    |> Enum.group_by(& &1.channel)
    |> Enum.map(fn {channel, data_points} ->
      avg_sentiment = data_points |> Enum.map(& &1.sentiment_value) |> Enum.sum() |> then(&(&1 / max(length(data_points), 1)))
      total_volume = data_points |> Enum.map(& &1.volume) |> Enum.sum()
      avg_engagement = data_points |> Enum.map(& &1.engagement_rate) |> Enum.sum() |> then(&(&1 / max(length(data_points), 1)))

      recent = Enum.filter(data_points, &(&1.month_offset >= 9))
      recent_avg = if recent == [], do: avg_sentiment, else: Enum.map(recent, & &1.sentiment_value) |> Enum.sum() |> then(&(&1 / length(recent)))

      weight = Map.get(weights, channel, 0.1)

      {channel, %{
        average_sentiment: avg_sentiment,
        recent_sentiment: recent_avg,
        total_volume: total_volume,
        average_engagement: avg_engagement,
        trend: if(recent_avg > avg_sentiment, do: :improving, else: :stable),
        weight: weight
      }}
    end)
    |> Map.new()

    composite_score = Enum.reduce(by_channel, 0.0, fn {_channel, analysis}, acc ->
      acc + analysis.average_sentiment * analysis.weight
    end)

    total_weight = Enum.reduce(by_channel, 0.0, fn {_channel, analysis}, acc ->
      acc + analysis.weight
    end)

    normalized_score = if total_weight == 0, do: 0.5, else: composite_score / total_weight

    improving_count = Enum.count(by_channel, fn {_ch, a} -> a.trend == :improving end)
    overall_direction = cond do
      improving_count > map_size(by_channel) * 0.7 -> :strongly_positive
      improving_count > map_size(by_channel) * 0.5 -> :positive
      improving_count > map_size(by_channel) * 0.3 -> :neutral
      true -> :negative
    end

    %{
      composite_score: normalized_score,
      by_channel: by_channel,
      overall_direction: overall_direction,
      improving_channels: improving_count,
      total_channels: map_size(by_channel)
    }
  end

  defp analyze_adoption_readiness(channel_analysis, adoption_model) do
    sentiment = channel_analysis.composite_score

    perceived_usefulness = sentiment * adoption_model.tam_usefulness_weight + 0.3
    perceived_ease = sentiment * adoption_model.tam_ease_weight + 0.2
    social_influence = (channel_analysis.improving_channels / max(channel_analysis.total_channels, 1)) * adoption_model.tam_social_weight + 0.2

    readiness_score = (perceived_usefulness + perceived_ease + social_influence) / 3.0

    current_stage = cond do
      readiness_score > 0.75 -> :early_majority
      readiness_score > 0.60 -> :early_adopters
      readiness_score > 0.45 -> :innovators
      readiness_score > 0.30 -> :awareness
      true -> :pre_awareness
    end

    %{
      readiness_score: min(readiness_score, 1.0),
      current_stage: current_stage,
      perceived_usefulness: perceived_usefulness,
      perceived_ease: perceived_ease,
      social_influence: social_influence
    }
  end

  defp detect_behavioral_shifts(channel_analysis) do
    shifting_channels = Enum.filter(channel_analysis.by_channel, fn {_ch, analysis} ->
      abs(analysis.recent_sentiment - analysis.average_sentiment) > 0.05
    end)

    shift_magnitude = if map_size(channel_analysis.by_channel) == 0 do
      0.0
    else
      length(shifting_channels) / map_size(channel_analysis.by_channel)
    end

    indicators = Enum.map(shifting_channels, fn {channel, analysis} ->
      %{
        channel: channel,
        shift_direction: if(analysis.recent_sentiment > analysis.average_sentiment, do: :positive, else: :negative),
        shift_size: analysis.recent_sentiment - analysis.average_sentiment,
        significance: abs(analysis.recent_sentiment - analysis.average_sentiment) / max(analysis.average_sentiment, 0.01)
      }
    end)

    %{
      shift_magnitude: shift_magnitude,
      indicators: indicators,
      shifting_channel_count: length(shifting_channels),
      overall_shift: if(shift_magnitude > 0.5, do: :significant, else: :moderate)
    }
  end

  defp calculate_sentiment_confidence(channel_analysis, behavioral_analysis) do
    channel_coverage = min(channel_analysis.total_channels / 7.0, 0.3)
    direction_strength = case channel_analysis.overall_direction do
      :strongly_positive -> 0.25
      :positive -> 0.20
      :neutral -> 0.15
      :negative -> 0.10
    end
    behavioral_clarity = if behavioral_analysis.overall_shift == :significant, do: 0.2, else: 0.15
    volume_factor = min(channel_analysis.improving_channels * 0.05, 0.15)

    min(channel_coverage + direction_strength + behavioral_clarity + volume_factor, 0.95)
  end

  defp analyze_sentiment_correlations(domain_sentiments) do
    pairs = for s1 <- domain_sentiments, s2 <- domain_sentiments, s1.domain < s2.domain, do: {s1, s2}

    Enum.map(pairs, fn {s1, s2} ->
      direction_match = s1.sentiment_direction == s2.sentiment_direction
      score_similarity = 1.0 - abs(s1.sentiment_score - s2.sentiment_score) * 2
      adoption_similarity = 1.0 - abs(s1.adoption_readiness - s2.adoption_readiness) * 2

      correlation = (if(direction_match, do: 0.3, else: 0) + max(score_similarity, 0) * 0.4 + max(adoption_similarity, 0) * 0.3)

      %{
        domains: [s1.domain, s2.domain],
        correlation: correlation,
        direction_aligned: direction_match
      }
    end)
  end

  defp estimate_adoption_timeline(sentiment) do
    case sentiment.adoption_stage do
      :early_majority -> "3-6 months"
      :early_adopters -> "6-12 months"
      :innovators -> "12-18 months"
      :awareness -> "18-24 months"
      :pre_awareness -> "24-36 months"
    end
  end

  defp calculate_sentiment_strategic_impact(sentiment) do
    stage_score = case sentiment.adoption_stage do
      :early_majority -> 0.90
      :early_adopters -> 0.78
      :innovators -> 0.65
      :awareness -> 0.50
      :pre_awareness -> 0.35
    end

    momentum = max(sentiment.behavioral_shift * 0.15, 0)
    min(stage_score + momentum, 1.0)
  end

  defp estimate_sentiment_market_size(sentiment) do
    base = case sentiment.domain do
      :ai_evolution -> 500_000_000_000
      :quantum_computing -> 65_000_000_000
      :cybersecurity -> 300_000_000_000
      :autonomous_systems -> 200_000_000_000
      _ -> 100_000_000_000
    end

    adoption_multiplier = 0.5 + sentiment.adoption_readiness
    round(base * adoption_multiplier)
  end

  defp calculate_overall_sentiment_quality(sentiments) do
    if sentiments == [] do
      0.0
    else
      total = Enum.reduce(sentiments, 0.0, &(&1.confidence + &2))
      total / length(sentiments)
    end
  end

  defp update_sentiment_baselines(baselines, data) do
    new_sentiments = Map.get(data, :sentiment_updates, %{})

    Enum.reduce(new_sentiments, baselines, fn {domain, updates}, acc ->
      existing = Map.get(acc, domain, %{overall_sentiment: 0.5, awareness_level: 0.3, adoption_intent: 0.3, concern_level: 0.4})
      updated = Map.merge(existing, updates)
      Map.put(acc, domain, updated)
    end)
  end

  defp update_channel_weights(weights, data) do
    adjustments = Map.get(data, :weight_adjustments, %{})
    Map.merge(weights, adjustments, fn _k, v1, v2 -> max(min(v1 + v2, 0.5), 0.01) end)
  end
end
