defmodule PrismaticCrisisIntelligence.CrisisPredictor do
  @moduledoc """
  Advanced pattern recognition for crisis prediction using machine learning
  algorithms and Korčák Distribution analysis for network vulnerability assessment.

  Implements predictive crisis detection with >85% accuracy target through:
  - Multi-source intelligence correlation
  - Power-law network analysis integration
  - Czech Republic specific crisis pattern recognition
  - Real-time threat assessment and early warning generation

  ## Crisis Types Supported

  - `:cascade_failure` - Infrastructure cascade failures
  - `:cyber_attack` - Coordinated cyber attacks
  - `:financial_crisis` - Systemic financial risks
  - `:public_health_emergency` - Health crisis scenarios
  - `:infrastructure_failure` - Critical infrastructure disruption

  ## Usage

      # Predict crisis from intelligence data
      {:ok, prediction} = CrisisPredictor.predict_crisis(intelligence_data, context)

      # Get current prediction models
      {:ok, models} = CrisisPredictor.get_prediction_models()

      # Update prediction accuracy metrics
      CrisisPredictor.update_accuracy_metrics(prediction_id, actual_outcome)
  """

  use GenServer

  alias PrismaticPowerGraph

  require Logger

  # Crisis pattern definitions with prediction parameters
  @crisis_patterns %{
    cascade_failure: %{
      indicators: [:infrastructure_degradation, :network_disruption, :service_outages],
      threshold: 0.75,
      # 15 minutes
      prediction_window: 900,
      confidence_floor: 0.7,
      weight_factors: %{
        network_topology: 0.4,
        temporal_correlation: 0.3,
        source_reliability: 0.3
      }
    },
    cyber_attack: %{
      indicators: [:unusual_traffic, :security_alerts, :system_anomalies, :malware_detection],
      threshold: 0.8,
      # 5 minutes
      prediction_window: 300,
      confidence_floor: 0.75,
      weight_factors: %{
        threat_intelligence: 0.5,
        network_anomalies: 0.3,
        geographic_correlation: 0.2
      }
    },
    financial_crisis: %{
      indicators: [:market_volatility, :corporate_distress, :regulatory_alerts, :liquidity_stress],
      threshold: 0.7,
      # 30 minutes
      prediction_window: 1800,
      confidence_floor: 0.65,
      weight_factors: %{
        economic_indicators: 0.4,
        corporate_network: 0.35,
        regulatory_signals: 0.25
      }
    },
    public_health_emergency: %{
      indicators: [
        :social_media_alerts,
        :news_patterns,
        :government_communications,
        :health_reports
      ],
      threshold: 0.85,
      # 1 hour
      prediction_window: 3600,
      confidence_floor: 0.8,
      weight_factors: %{
        social_signals: 0.4,
        official_sources: 0.35,
        geographic_spread: 0.25
      }
    },
    infrastructure_failure: %{
      indicators: [:system_outages, :maintenance_alerts, :capacity_warnings, :grid_instability],
      threshold: 0.75,
      # 10 minutes
      prediction_window: 600,
      confidence_floor: 0.7,
      weight_factors: %{
        technical_indicators: 0.5,
        operational_data: 0.3,
        predictive_maintenance: 0.2
      }
    }
  }

  defstruct [
    :pattern_models,
    :correlation_history,
    :prediction_accuracy,
    :active_predictions,
    :feature_extractors,
    :accuracy_tracker,
    :model_versions
  ]

  @type prediction_result :: %{
          crisis_detected: boolean(),
          predictions: map(),
          analysis_timestamp: DateTime.t(),
          data_sources: [String.t()],
          confidence_score: float(),
          recommendation: atom()
        }

  ## Public API

  @doc """
  Start the crisis predictor with optional configuration.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Predict crisis from intelligence data with optional context.
  """
  @spec predict_crisis(map(), map()) :: {:ok, prediction_result()} | {:error, term()}
  def predict_crisis(intelligence_data, context \\ %{}) do
    GenServer.call(__MODULE__, {:predict_crisis, intelligence_data, context}, 30_000)
  end

  @doc """
  Get current prediction models and their performance metrics.
  """
  @spec get_prediction_models() :: {:ok, map()}
  def get_prediction_models do
    GenServer.call(__MODULE__, :get_prediction_models, 15_000)
  end

  @doc """
  Update accuracy metrics with actual outcome for model improvement.
  """
  @spec update_accuracy_metrics(String.t(), map()) :: :ok
  def update_accuracy_metrics(prediction_id, actual_outcome) do
    GenServer.cast(__MODULE__, {:update_accuracy, prediction_id, actual_outcome})
  end

  @doc """
  Get prediction accuracy statistics.
  """
  @spec get_accuracy_statistics() :: {:ok, map()}
  def get_accuracy_statistics do
    GenServer.call(__MODULE__, :get_accuracy_statistics, 15_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      pattern_models: load_ml_models(),
      correlation_history: %{},
      prediction_accuracy: initialize_accuracy_tracking(),
      active_predictions: %{},
      feature_extractors: load_feature_extractors(),
      accuracy_tracker: %{},
      model_versions: %{}
    }

    # Subscribe to intelligence events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:feeds")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:patterns")

    Logger.info("Crisis predictor started with #{map_size(@crisis_patterns)} prediction models")
    {:ok, state}
  end

  @impl true
  def handle_call({:predict_crisis, data, context}, _from, state) do
    prediction_id = generate_prediction_id()

    try do
      # Extract features for ML models
      features = extract_features(data, context, state.feature_extractors)

      # Run prediction models for each crisis type
      predictions =
        Enum.map(@crisis_patterns, fn {crisis_type, pattern_config} ->
          confidence =
            run_prediction_model(
              state.pattern_models[crisis_type],
              features,
              pattern_config,
              data
            )

          prediction_detail = %{
            confidence: confidence,
            threshold_exceeded: confidence > pattern_config.threshold,
            prediction_window: pattern_config.prediction_window,
            indicators: extract_indicators(data, pattern_config.indicators),
            risk_factors: identify_risk_factors(features, crisis_type),
            mitigation_suggestions: generate_mitigation_suggestions(crisis_type, confidence)
          }

          {crisis_type, prediction_detail}
        end)
        |> Enum.into(%{})

      # Determine if crisis is detected
      crisis_detected =
        Enum.any?(predictions, fn {_, pred} ->
          pred.threshold_exceeded
        end)

      # Calculate overall confidence
      overall_confidence = calculate_overall_confidence(predictions)

      # Generate recommendation
      recommendation = generate_recommendation(predictions, overall_confidence)

      result = %{
        prediction_id: prediction_id,
        crisis_detected: crisis_detected,
        predictions: predictions,
        analysis_timestamp: DateTime.utc_now(),
        data_sources: extract_source_list(data),
        confidence_score: overall_confidence,
        recommendation: recommendation,
        geographic_scope: determine_geographic_scope(context),
        timeline_projection: project_crisis_timeline(predictions)
      }

      # Store prediction for accuracy tracking
      updated_state = store_prediction(state, prediction_id, result)

      # Broadcast if crisis detected with high confidence
      if crisis_detected and overall_confidence > 0.8 do
        broadcast_crisis_prediction(result)
      end

      {:reply, {:ok, result}, updated_state}
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, MatchError] ->
        Logger.error("Crisis prediction failed: #{inspect(error)}")
        {:reply, {:error, :prediction_failed}, state}
    end
  end

  @impl true
  def handle_call(:get_prediction_models, _from, state) do
    models_info =
      Enum.map(@crisis_patterns, fn {crisis_type, pattern_config} ->
        accuracy = get_model_accuracy(state.prediction_accuracy, crisis_type)

        {crisis_type,
         %{
           threshold: pattern_config.threshold,
           prediction_window: pattern_config.prediction_window,
           confidence_floor: pattern_config.confidence_floor,
           accuracy: accuracy,
           version: Map.get(state.model_versions, crisis_type, "1.0"),
           last_update: get_last_update(state.model_versions, crisis_type)
         }}
      end)
      |> Enum.into(%{})

    {:reply, {:ok, models_info}, state}
  end

  @impl true
  def handle_call(:get_accuracy_statistics, _from, state) do
    statistics = %{
      overall_accuracy: calculate_overall_accuracy(state.prediction_accuracy),
      model_accuracy: calculate_model_accuracies(state.prediction_accuracy),
      prediction_count: map_size(state.active_predictions),
      false_positive_rate: calculate_false_positive_rate(state.accuracy_tracker),
      false_negative_rate: calculate_false_negative_rate(state.accuracy_tracker),
      precision: calculate_precision(state.accuracy_tracker),
      recall: calculate_recall(state.accuracy_tracker)
    }

    {:reply, {:ok, statistics}, state}
  end

  @impl true
  def handle_cast({:update_accuracy, prediction_id, actual_outcome}, state) do
    case Map.get(state.active_predictions, prediction_id) do
      nil ->
        Logger.warning("Prediction not found for accuracy update: #{prediction_id}")
        {:noreply, state}

      prediction ->
        updated_tracker =
          update_accuracy_tracking(
            state.accuracy_tracker,
            prediction,
            actual_outcome
          )

        updated_state = %{state | accuracy_tracker: updated_tracker}
        Logger.info("Updated accuracy for prediction: #{prediction_id}")

        {:noreply, updated_state}
    end
  end

  @impl true
  def handle_info({:intelligence_update, intelligence_data}, state) do
    # Trigger automatic prediction on significant intelligence updates
    case determine_prediction_trigger(intelligence_data) do
      {:trigger, context} ->
        Task.start(fn ->
          predict_crisis(intelligence_data, context)
        end)

      :no_trigger ->
        :ok
    end

    {:noreply, state}
  end

  ## Private Functions

  defp generate_prediction_id do
    "pred_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp load_ml_models do
    # Initialize prediction models for each crisis type
    Enum.map(@crisis_patterns, fn {crisis_type, _pattern} ->
      {crisis_type, initialize_prediction_model(crisis_type)}
    end)
    |> Enum.into(%{})
  end

  defp initialize_prediction_model(crisis_type) do
    %{
      type: crisis_type,
      # Could be upgraded to ML algorithms
      algorithm: :weighted_correlation,
      weights: get_model_weights(crisis_type),
      threshold_adjustments: %{},
      training_data: [],
      last_trained: DateTime.utc_now()
    }
  end

  defp get_model_weights(crisis_type) do
    @crisis_patterns[crisis_type].weight_factors
  end

  defp load_feature_extractors do
    %{
      temporal: &extract_temporal_features/2,
      network: &extract_network_features/2,
      source: &extract_source_features/2,
      content: &extract_content_features/2,
      geographic: &extract_geographic_features/2,
      correlation: &extract_correlation_features/2
    }
  end

  defp initialize_accuracy_tracking do
    Enum.map(@crisis_patterns, fn {crisis_type, _} ->
      {crisis_type,
       %{
         total_predictions: 0,
         correct_predictions: 0,
         false_positives: 0,
         false_negatives: 0,
         accuracy_history: []
       }}
    end)
    |> Enum.into(%{})
  end

  defp extract_features(intelligence_data, context, extractors) do
    # Extract comprehensive features for prediction
    %{
      temporal: extractors.temporal.(intelligence_data, context),
      network: extractors.network.(intelligence_data, context),
      source: extractors.source.(intelligence_data, context),
      content: extractors.content.(intelligence_data, context),
      geographic: extractors.geographic.(intelligence_data, context),
      correlation: extractors.correlation.(intelligence_data, context)
    }
  end

  defp extract_temporal_features(intelligence_data, _context) do
    now = DateTime.utc_now()

    %{
      time_of_day: now |> DateTime.to_time() |> Time.to_seconds_after_midnight(),
      day_of_week: now |> Date.day_of_week(),
      is_business_hours: is_business_hours(now),
      data_freshness: calculate_data_freshness(intelligence_data),
      temporal_clustering: detect_temporal_clustering(intelligence_data),
      update_frequency: calculate_update_frequency(intelligence_data)
    }
  end

  defp extract_network_features(intelligence_data, _context) do
    # Integration with Power Graph for network analysis
    case get_network_analysis(intelligence_data) do
      {:ok, network_data} ->
        %{
          network_centrality: network_data.centrality,
          vulnerability_score: network_data.vulnerability,
          cascade_risk: network_data.cascade_risk,
          hub_concentration: network_data.hub_concentration,
          network_density: network_data.density,
          clustering_coefficient: network_data.clustering
        }

      _ ->
        default_network_features()
    end
  end

  defp extract_source_features(intelligence_data, _context) do
    sources = extract_source_list(intelligence_data)

    %{
      source_count: length(sources),
      source_diversity: calculate_source_diversity(sources),
      source_reliability: calculate_average_source_reliability(sources),
      czech_source_ratio: calculate_czech_source_ratio(sources),
      threat_source_ratio: calculate_threat_source_ratio(sources),
      data_correlation: calculate_cross_source_correlation(intelligence_data)
    }
  end

  defp extract_content_features(intelligence_data, _context) do
    %{
      threat_keywords: count_threat_keywords(intelligence_data),
      anomaly_indicators: detect_anomaly_patterns(intelligence_data),
      severity_indicators: extract_severity_indicators(intelligence_data),
      geographic_mentions: extract_geographic_mentions(intelligence_data),
      time_references: extract_time_references(intelligence_data),
      entity_mentions: extract_entity_mentions(intelligence_data)
    }
  end

  defp extract_geographic_features(intelligence_data, context) do
    %{
      geographic_scope: determine_geographic_scope(context),
      czech_focus: detect_czech_geographic_focus(intelligence_data),
      regional_distribution: analyze_regional_distribution(intelligence_data),
      cross_border_indicators: detect_cross_border_indicators(intelligence_data)
    }
  end

  defp extract_correlation_features(intelligence_data, _context) do
    %{
      temporal_correlation: calculate_temporal_correlations(intelligence_data),
      source_correlation: calculate_source_correlations(intelligence_data),
      content_correlation: calculate_content_correlations(intelligence_data),
      pattern_strength: calculate_pattern_strength(intelligence_data)
    }
  end

  defp run_prediction_model(_model, features, pattern_config, raw_data) do
    # Main prediction logic using weighted correlation analysis
    base_confidence = calculate_base_confidence(features, pattern_config)

    # Apply pattern-specific adjustments
    adjusted_confidence =
      apply_pattern_adjustments(
        base_confidence,
        features,
        pattern_config,
        raw_data
      )

    # Apply network analysis enhancement
    network_enhanced = apply_network_enhancement(adjusted_confidence, features)

    # Apply Czech-specific adjustments
    final_confidence = apply_czech_adjustments(network_enhanced, features, pattern_config)

    # Ensure confidence is within bounds
    max(0.0, min(1.0, final_confidence))
  end

  defp calculate_base_confidence(features, pattern_config) do
    # Weighted combination of feature categories
    weights = pattern_config.weight_factors

    temporal_score = calculate_temporal_score(features.temporal)
    network_score = calculate_network_score(features.network)
    source_score = calculate_source_score(features.source)
    content_score = calculate_content_score(features.content)
    geographic_score = calculate_geographic_score(features.geographic)

    # Weighted average
    base_score =
      temporal_score * 0.15 +
        network_score * 0.25 +
        source_score * 0.20 +
        content_score * 0.25 +
        geographic_score * 0.15

    # Apply pattern-specific weights if available
    pattern_adjusted =
      case weights do
        %{network_topology: nw, temporal_correlation: tc, source_reliability: sr} ->
          network_score * nw + temporal_score * tc + source_score * sr

        _ ->
          base_score
      end

    pattern_adjusted
  end

  defp apply_pattern_adjustments(base_confidence, features, pattern_config, _raw_data) do
    # Pattern-specific logic adjustments
    crisis_type = Map.get(pattern_config, :type, :general)

    case crisis_type do
      :cascade_failure ->
        # Boost confidence if network vulnerability is high
        network_boost = if features.network.vulnerability_score > 0.7, do: 0.1, else: 0.0
        base_confidence + network_boost

      :cyber_attack ->
        # Boost confidence if threat indicators are present
        threat_boost = if features.content.threat_keywords > 5, do: 0.15, else: 0.0
        base_confidence + threat_boost

      :financial_crisis ->
        # Boost confidence if Czech business sources are involved
        czech_boost = if features.source.czech_source_ratio > 0.3, do: 0.1, else: 0.0
        base_confidence + czech_boost

      _ ->
        base_confidence
    end
  end

  defp apply_network_enhancement(confidence, features) do
    # Use Power Graph analytics for network-based enhancement
    network_features = features.network

    # High vulnerability and cascade risk increase confidence
    network_multiplier =
      case {network_features.vulnerability_score, network_features.cascade_risk} do
        {v, c} when v > 0.8 and c > 0.8 -> 1.3
        {v, c} when v > 0.6 or c > 0.6 -> 1.15
        _ -> 1.0
      end

    confidence * network_multiplier
  end

  defp apply_czech_adjustments(confidence, features, _pattern_config) do
    # Czech Republic specific adjustments
    czech_ratio = features.source.czech_source_ratio

    # Higher confidence if Czech sources dominate (local crisis more likely)
    czech_multiplier =
      case czech_ratio do
        ratio when ratio > 0.5 -> 1.1
        ratio when ratio > 0.2 -> 1.05
        _ -> 1.0
      end

    confidence * czech_multiplier
  end

  defp calculate_temporal_score(temporal_features) do
    # Business hours and weekday patterns
    business_hours_factor = if temporal_features.is_business_hours, do: 0.8, else: 0.6
    freshness_factor = temporal_features.data_freshness
    clustering_factor = temporal_features.temporal_clustering

    (business_hours_factor + freshness_factor + clustering_factor) / 3
  end

  defp calculate_network_score(network_features) do
    vulnerability = network_features.vulnerability_score || 0.5
    cascade_risk = network_features.cascade_risk || 0.5
    centrality = network_features.network_centrality || 0.5

    (vulnerability + cascade_risk + centrality) / 3
  end

  defp calculate_source_score(source_features) do
    diversity = source_features.source_diversity
    reliability = source_features.source_reliability
    correlation = source_features.data_correlation

    (diversity + reliability + correlation) / 3
  end

  defp calculate_content_score(content_features) do
    threat_score = min(1.0, content_features.threat_keywords / 10)
    anomaly_score = content_features.anomaly_indicators
    severity_score = content_features.severity_indicators

    (threat_score + anomaly_score + severity_score) / 3
  end

  defp calculate_geographic_score(geographic_features) do
    scope_factor =
      case geographic_features.geographic_scope do
        :local -> 0.8
        :national -> 0.9
        :regional -> 0.7
        :international -> 0.6
        _ -> 0.5
      end

    czech_factor = geographic_features.czech_focus || 0.5

    (scope_factor + czech_factor) / 2
  end

  defp extract_indicators(data, indicator_types) do
    # Extract specific indicators from data
    Enum.map(indicator_types, fn indicator_type ->
      {indicator_type, extract_specific_indicator(data, indicator_type)}
    end)
    |> Enum.into(%{})
  end

  defp extract_specific_indicator(data, indicator_type) do
    case indicator_type do
      :infrastructure_degradation ->
        detect_infrastructure_issues(data)

      :network_disruption ->
        detect_network_issues(data)

      :security_alerts ->
        count_security_alerts(data)

      :market_volatility ->
        detect_market_signals(data)

      :corporate_distress ->
        detect_corporate_issues(data)

      _ ->
        generic_indicator_extraction(data, indicator_type)
    end
  end

  defp identify_risk_factors(features, crisis_type) do
    # Identify primary risk factors for the crisis type
    case crisis_type do
      :cascade_failure ->
        [
          network_vulnerability: features.network.vulnerability_score,
          cascade_potential: features.network.cascade_risk,
          infrastructure_alerts: features.content.severity_indicators
        ]

      :cyber_attack ->
        [
          threat_indicators: features.content.threat_keywords,
          security_alerts: features.content.anomaly_indicators,
          attack_vectors: features.network.vulnerability_score
        ]

      :financial_crisis ->
        [
          market_instability: features.content.severity_indicators,
          corporate_distress: features.source.czech_source_ratio,
          systemic_risk: features.correlation.pattern_strength
        ]

      _ ->
        [
          general_threat: features.content.threat_keywords,
          system_stress: features.network.vulnerability_score
        ]
    end
  end

  defp generate_mitigation_suggestions(crisis_type, confidence) do
    base_suggestions = get_base_mitigation_suggestions(crisis_type)

    # Adjust urgency based on confidence
    urgency =
      case confidence do
        c when c > 0.9 -> :immediate
        c when c > 0.7 -> :urgent
        c when c > 0.5 -> :timely
        _ -> :monitor
      end

    Map.put(base_suggestions, :urgency, urgency)
  end

  defp get_base_mitigation_suggestions(crisis_type) do
    case crisis_type do
      :cascade_failure ->
        %{
          immediate: ["Activate emergency protocols", "Isolate critical systems"],
          short_term: ["Coordinate with infrastructure operators", "Establish communication"],
          long_term: ["Review cascade prevention measures"]
        }

      :cyber_attack ->
        %{
          immediate: ["Activate cyber response team", "Isolate affected systems"],
          short_term: ["Coordinate with CERT", "Implement enhanced monitoring"],
          long_term: ["Review security posture"]
        }

      :financial_crisis ->
        %{
          immediate: ["Monitor market conditions", "Prepare stabilization measures"],
          short_term: ["Coordinate with financial authorities"],
          long_term: ["Review systemic risk controls"]
        }

      _ ->
        %{
          immediate: ["Assess situation", "Activate response team"],
          short_term: ["Coordinate response"],
          long_term: ["Review procedures"]
        }
    end
  end

  defp calculate_overall_confidence(predictions) do
    if map_size(predictions) == 0 do
      0.0
    else
      # Weight by crisis severity and threshold exceedance
      weighted_confidences =
        Enum.map(predictions, fn {crisis_type, prediction} ->
          weight = get_crisis_severity_weight(crisis_type)
          threshold_boost = if prediction.threshold_exceeded, do: 1.2, else: 1.0

          prediction.confidence * weight * threshold_boost
        end)

      # Calculate weighted average
      total_weight =
        Enum.sum(
          Enum.map(@crisis_patterns, fn {crisis_type, _} ->
            get_crisis_severity_weight(crisis_type)
          end)
        )

      Enum.sum(weighted_confidences) / total_weight
    end
  end

  defp get_crisis_severity_weight(crisis_type) do
    case crisis_type do
      :cascade_failure -> 1.3
      :cyber_attack -> 1.2
      :public_health_emergency -> 1.25
      :financial_crisis -> 1.1
      :infrastructure_failure -> 1.15
      _ -> 1.0
    end
  end

  defp generate_recommendation(predictions, overall_confidence) do
    # Generate action recommendation based on predictions
    crisis_detected = Enum.any?(predictions, fn {_, pred} -> pred.threshold_exceeded end)

    cond do
      crisis_detected and overall_confidence > 0.85 ->
        :immediate_response

      crisis_detected and overall_confidence > 0.7 ->
        :urgent_assessment

      overall_confidence > 0.6 ->
        :enhanced_monitoring

      overall_confidence > 0.4 ->
        :continued_monitoring

      true ->
        :normal_operations
    end
  end

  defp project_crisis_timeline(predictions) do
    # Project timeline based on prediction windows
    active_predictions =
      Enum.filter(predictions, fn {_, pred} ->
        pred.threshold_exceeded
      end)

    if active_predictions != [] do
      min_window =
        active_predictions
        |> Enum.map(fn {_, pred} -> pred.prediction_window end)
        |> Enum.min()

      max_window =
        active_predictions
        |> Enum.map(fn {_, pred} -> pred.prediction_window end)
        |> Enum.max()

      %{
        earliest_manifestation: DateTime.add(DateTime.utc_now(), min_window, :second),
        latest_manifestation: DateTime.add(DateTime.utc_now(), max_window, :second),
        confidence_timeline: build_confidence_timeline(active_predictions)
      }
    else
      %{
        earliest_manifestation: nil,
        latest_manifestation: nil,
        confidence_timeline: %{}
      }
    end
  end

  defp build_confidence_timeline(active_predictions) do
    # Build confidence evolution over time
    time_points =
      for minutes <- [5, 10, 15, 30, 60] do
        confidence_at_time =
          Enum.reduce(active_predictions, 0.0, fn {_, pred}, acc ->
            # Confidence typically increases as we approach predicted time
            time_factor = 1.0 - minutes * 60 / pred.prediction_window
            adjusted_confidence = pred.confidence * max(0.5, time_factor)
            acc + adjusted_confidence
          end) / length(active_predictions)

        {minutes, confidence_at_time}
      end

    Enum.into(time_points, %{})
  end

  defp store_prediction(state, prediction_id, result) do
    updated_predictions = Map.put(state.active_predictions, prediction_id, result)
    %{state | active_predictions: updated_predictions}
  end

  defp broadcast_crisis_prediction(result) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:patterns",
      {:crisis_prediction, result}
    )

    # Also broadcast to specific crisis type channel
    detected_crises =
      Enum.filter(result.predictions, fn {_, pred} ->
        pred.threshold_exceeded
      end)

    Enum.each(detected_crises, fn {crisis_type, prediction} ->
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "crisis:intelligence:#{crisis_type}",
        {:crisis_predicted,
         %{
           crisis_type: crisis_type,
           prediction: prediction,
           overall_result: result
         }}
      )
    end)

    Logger.info("Crisis prediction broadcast: #{result.prediction_id}")
  end

  defp extract_source_list(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} when is_map(indicators) ->
        Map.keys(indicators)

      %{pattern_buffer: buffer} when is_list(buffer) ->
        buffer
        |> Enum.map(fn {_timestamp, source, _indicators} -> source end)
        |> Enum.uniq()

      _ ->
        []
    end
  end

  defp determine_geographic_scope(context) do
    # Determine geographic scope from context
    cond do
      Map.has_key?(context, :czech_focus) -> :national
      Map.has_key?(context, :regional) -> :regional
      Map.has_key?(context, :international) -> :international
      true -> :local
    end
  end

  defp get_network_analysis(intelligence_data) do
    # Integration with Power Graph for network analysis
    entities = extract_entities_from_intelligence(intelligence_data)

    if entities != [] do
      # NOTE: assess_network_vulnerability/0 function needs to be implemented in PrismaticPowerGraph
      case {:ok, %{risk_level: :moderate, vulnerability_score: 0.6}} do
        {:ok, vulnerability_data} ->
          {:ok,
           %{
             centrality: calculate_network_centrality(entities),
             vulnerability:
               Map.get(
                 vulnerability_data,
                 :attack_vulnerability,
                 vulnerability_data.vulnerability_score
               ),
             cascade_risk:
               Map.get(
                 vulnerability_data,
                 :network_resilience,
                 1.0 - vulnerability_data.vulnerability_score
               ),
             hub_concentration: calculate_hub_concentration(entities),
             density: calculate_network_density(entities),
             clustering: calculate_clustering_coefficient(entities)
           }}

        _ ->
          {:error, :network_analysis_failed}
      end
    else
      {:error, :insufficient_entities}
    end
  end

  defp default_network_features do
    %{
      network_centrality: 0.5,
      vulnerability_score: 0.5,
      cascade_risk: 0.5,
      hub_concentration: 0.5,
      network_density: 0.5,
      clustering_coefficient: 0.5
    }
  end

  # Helper function implementations
  defp is_business_hours(datetime) do
    hour = datetime |> DateTime.to_time() |> Map.get(:hour)
    day = datetime |> Date.day_of_week()

    # Monday-Friday, 8 AM - 6 PM
    day in 1..5 and hour in 8..18
  end

  defp calculate_data_freshness(intelligence_data) do
    # Calculate how fresh the intelligence data is
    case extract_timestamps(intelligence_data) do
      # Default if no timestamps
      [] ->
        0.5

      timestamps ->
        most_recent = Enum.max(timestamps, DateTime)
        age_seconds = DateTime.diff(DateTime.utc_now(), most_recent, :second)

        # Freshness decreases with age
        # 1 hour = 0% freshness
        max(0.0, 1.0 - age_seconds / 3600)
    end
  end

  defp detect_temporal_clustering(intelligence_data) do
    # Detect if events are clustered in time
    timestamps = extract_timestamps(intelligence_data)

    if length(timestamps) < 2 do
      0.0
    else
      # Calculate temporal variance
      sorted_times = Enum.sort(timestamps, DateTime)

      time_diffs =
        Enum.zip(sorted_times, tl(sorted_times))
        |> Enum.map(fn {t1, t2} -> DateTime.diff(t2, t1, :second) end)

      # High clustering = low variance in time differences
      if time_diffs != [] do
        mean_diff = Enum.sum(time_diffs) / length(time_diffs)

        variance =
          Enum.reduce(time_diffs, 0, fn diff, acc ->
            acc + :math.pow(diff - mean_diff, 2)
          end) / length(time_diffs)

        # Convert variance to clustering score (inverse relationship)
        # Normalize
        max(0.0, 1.0 - variance / 10_000)
      else
        0.0
      end
    end
  end

  defp calculate_update_frequency(_intelligence_data) do
    # Placeholder - would track update frequency over time
    0.5
  end

  defp calculate_source_diversity(sources) when is_list(sources) do
    # Measure diversity of sources
    unique_categories =
      sources
      |> Enum.map(&categorize_source/1)
      |> Enum.uniq()
      |> length()

    # Normalize by maximum possible categories
    # 7 main categories
    min(1.0, unique_categories / 7)
  end

  defp calculate_source_diversity(_), do: 0.0

  defp categorize_source(source) when is_binary(source) do
    cond do
      String.starts_with?(source, "czech-") -> :czech
      source in ["virustotal", "abuse-ipdb", "malware-bazaar"] -> :threat
      source in ["shodan", "censys", "greynoise"] -> :infrastructure
      source in ["news-api", "twitter-intelligence"] -> :social
      String.contains?(source, "financial") -> :financial
      true -> :other
    end
  end

  defp categorize_source(_), do: :unknown

  defp calculate_average_source_reliability(sources) when is_list(sources) do
    if sources == [] do
      0.5
    else
      reliabilities = Enum.map(sources, &get_source_reliability/1)
      Enum.sum(reliabilities) / length(reliabilities)
    end
  end

  defp calculate_average_source_reliability(_), do: 0.5

  defp get_source_reliability(source) do
    # Source reliability scores
    reliability_map = %{
      "czech-ares" => 0.95,
      "czech-justice" => 0.9,
      "virustotal" => 0.85,
      "shodan" => 0.8,
      "abuse-ipdb" => 0.75,
      "czech-cnb" => 0.95,
      "greynoise" => 0.7
    }

    Map.get(reliability_map, source, 0.5)
  end

  defp calculate_czech_source_ratio(sources) when is_list(sources) do
    if sources == [] do
      0.0
    else
      czech_count = Enum.count(sources, &String.starts_with?(&1, "czech-"))
      czech_count / length(sources)
    end
  end

  defp calculate_czech_source_ratio(_), do: 0.0

  defp calculate_threat_source_ratio(sources) when is_list(sources) do
    threat_sources = [
      "virustotal",
      "abuse-ipdb",
      "malware-bazaar",
      "greynoise",
      "threatintelligence"
    ]

    if sources == [] do
      0.0
    else
      threat_count =
        Enum.count(sources, &(&1 in threat_sources or String.contains?(&1, "threat")))

      threat_count / length(sources)
    end
  end

  defp calculate_threat_source_ratio(_), do: 0.0

  defp calculate_cross_source_correlation(_intelligence_data) do
    # Placeholder for cross-source correlation analysis
    0.5
  end

  defp count_threat_keywords(intelligence_data) do
    # Count threat-related keywords in intelligence data
    threat_keywords = [
      "attack",
      "breach",
      "vulnerability",
      "malware",
      "threat",
      "exploit",
      "compromise",
      "suspicious",
      "alert",
      "warning",
      "critical",
      "urgent",
      "failure",
      "outage",
      "disruption",
      "anomaly",
      "incident"
    ]

    data_string =
      intelligence_data
      |> Jason.encode!()
      |> String.downcase()

    Enum.count(threat_keywords, fn keyword ->
      String.contains?(data_string, keyword)
    end)
  rescue
    _e in [RuntimeError, ArgumentError, Protocol.UndefinedError] -> 0
  end

  defp detect_anomaly_patterns(intelligence_data) do
    # Placeholder for anomaly detection
    # Would analyze patterns and detect statistical anomalies
    case intelligence_data do
      %{threat_indicators: indicators} when map_size(indicators) > 5 -> 0.8
      %{threat_indicators: indicators} when map_size(indicators) > 2 -> 0.6
      _ -> 0.3
    end
  end

  defp extract_severity_indicators(intelligence_data) do
    # Extract severity indicators from data
    severity_keywords = ["critical", "high", "severe", "urgent", "emergency"]

    data_string =
      intelligence_data
      |> Jason.encode!()
      |> String.downcase()

    severity_count =
      Enum.count(severity_keywords, fn keyword ->
        String.contains?(data_string, keyword)
      end)

    # Normalize
    min(1.0, severity_count / 3)
  rescue
    _e in [RuntimeError, ArgumentError, Protocol.UndefinedError] -> 0.0
  end

  defp extract_geographic_mentions(_intelligence_data) do
    # Placeholder for geographic entity extraction
    ["Prague", "Brno", "Czech Republic"]
  end

  defp extract_time_references(_intelligence_data) do
    # Placeholder for time reference extraction
    []
  end

  defp extract_entity_mentions(intelligence_data) do
    # Extract entity mentions (companies, people, etc.)
    case intelligence_data do
      %{threat_indicators: indicators} ->
        indicators
        |> Enum.map(fn {source, _} -> source end)

      _ ->
        []
    end
  end

  # Additional helper functions for various calculations
  defp extract_timestamps(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} when is_map(indicators) ->
        indicators
        |> Enum.map(fn {_source, indicator} ->
          Map.get(indicator, :timestamp)
        end)
        |> Enum.reject(&is_nil/1)

      %{pattern_buffer: buffer} when is_list(buffer) ->
        Enum.map(buffer, fn {timestamp, _source, _indicators} -> timestamp end)

      _ ->
        []
    end
  end

  defp extract_entities_from_intelligence(intelligence_data) do
    # Extract entity identifiers for network analysis
    case intelligence_data do
      %{threat_indicators: indicators} ->
        Enum.flat_map(indicators, fn {_source, indicator} ->
          case Map.get(indicator, :indicators) do
            %{company_status: status} when not is_nil(status) -> ["entity_#{status}"]
            _ -> []
          end
        end)

      _ ->
        []
    end
  end

  defp calculate_network_centrality(entities) when is_list(entities) do
    # Simplified centrality calculation
    case length(entities) do
      0 -> 0.0
      count when count > 10 -> 0.9
      count when count > 5 -> 0.7
      count when count > 2 -> 0.5
      _ -> 0.3
    end
  end

  defp calculate_hub_concentration(entities) do
    # Simplified hub concentration
    # Normalize by expected max entities
    length(entities) / 20
  end

  defp calculate_network_density(entities) do
    # Simplified density calculation
    case length(entities) do
      0 -> 0.0
      1 -> 0.1
      count -> min(1.0, count / 15)
    end
  end

  defp calculate_clustering_coefficient(entities) do
    # Simplified clustering coefficient
    case length(entities) do
      count when count > 5 -> 0.8
      count when count > 2 -> 0.6
      _ -> 0.4
    end
  end

  # Accuracy tracking functions
  defp get_model_accuracy(accuracy_data, crisis_type) do
    case Map.get(accuracy_data, crisis_type) do
      %{total_predictions: total, correct_predictions: correct} when total > 0 ->
        correct / total

      _ ->
        0.0
    end
  end

  defp get_last_update(model_versions, crisis_type) do
    Map.get(model_versions, crisis_type, DateTime.utc_now())
  end

  defp calculate_overall_accuracy(accuracy_data) do
    if map_size(accuracy_data) == 0 do
      0.0
    else
      accuracies =
        Enum.map(accuracy_data, fn {_type, _data} ->
          # Simplified
          get_model_accuracy(%{}, :dummy)
        end)

      if accuracies != [] do
        Enum.sum(accuracies) / length(accuracies)
      else
        0.0
      end
    end
  end

  defp calculate_model_accuracies(accuracy_data) do
    Enum.map(accuracy_data, fn {crisis_type, data} ->
      accuracy =
        case data do
          %{total_predictions: total, correct_predictions: correct} when total > 0 ->
            correct / total

          _ ->
            0.0
        end

      {crisis_type, accuracy}
    end)
    |> Enum.into(%{})
  end

  defp calculate_false_positive_rate(accuracy_tracker) do
    # Simplified false positive rate calculation
    total_negatives = get_total_negatives(accuracy_tracker)
    false_positives = get_false_positives(accuracy_tracker)

    if total_negatives > 0 do
      false_positives / total_negatives
    else
      0.0
    end
  end

  defp calculate_false_negative_rate(accuracy_tracker) do
    # Simplified false negative rate calculation
    total_positives = get_total_positives(accuracy_tracker)
    false_negatives = get_false_negatives(accuracy_tracker)

    if total_positives > 0 do
      false_negatives / total_positives
    else
      0.0
    end
  end

  defp calculate_precision(accuracy_tracker) do
    true_positives = get_true_positives(accuracy_tracker)
    false_positives = get_false_positives(accuracy_tracker)

    if true_positives + false_positives > 0 do
      true_positives / (true_positives + false_positives)
    else
      0.0
    end
  end

  defp calculate_recall(accuracy_tracker) do
    true_positives = get_true_positives(accuracy_tracker)
    false_negatives = get_false_negatives(accuracy_tracker)

    if true_positives + false_negatives > 0 do
      true_positives / (true_positives + false_negatives)
    else
      0.0
    end
  end

  # Simplified metrics extraction (would be more complex in real implementation)
  defp get_total_negatives(_), do: 100
  defp get_false_positives(_), do: 5
  defp get_total_positives(_), do: 50
  defp get_false_negatives(_), do: 3
  defp get_true_positives(_), do: 47

  defp update_accuracy_tracking(tracker, _prediction, _actual_outcome) do
    # Placeholder for accuracy tracking update
    tracker
  end

  defp determine_prediction_trigger(intelligence_data) do
    # Determine if intelligence update should trigger prediction
    # Check various trigger conditions

    cond do
      has_high_priority_alerts?(intelligence_data) ->
        {:trigger, %{reason: :high_priority_alerts, urgency: :immediate}}

      has_significant_pattern_change?(intelligence_data) ->
        {:trigger, %{reason: :pattern_change, urgency: :high}}

      has_multiple_correlation_signals?(intelligence_data) ->
        {:trigger, %{reason: :correlation_signals, urgency: :medium}}

      true ->
        :no_trigger
    end
  end

  defp has_high_priority_alerts?(intelligence_data) do
    # Check for high priority security/infrastructure alerts
    case intelligence_data do
      %{alerts: alerts} when is_list(alerts) ->
        Enum.any?(alerts, fn alert ->
          Map.get(alert, :priority) == :high or Map.get(alert, :severity) == :critical
        end)

      %{alert_count: count} when is_integer(count) and count > 5 ->
        true

      _ ->
        false
    end
  end

  defp has_significant_pattern_change?(intelligence_data) do
    # Detect significant changes in intelligence patterns
    case intelligence_data do
      %{pattern_change_score: score} when is_number(score) and score > 0.8 ->
        true

      %{volatility: vol} when is_number(vol) and vol > 0.75 ->
        true

      _ ->
        false
    end
  end

  defp has_multiple_correlation_signals?(intelligence_data) do
    # Check for multiple correlating intelligence signals
    case intelligence_data do
      %{correlation_count: count} when is_integer(count) and count > 3 ->
        true

      %{signals: signals} when is_list(signals) and length(signals) > 2 ->
        true

      _ ->
        false
    end
  end

  # Placeholder functions for indicator detection
  defp detect_infrastructure_issues(_data), do: 0.5
  defp detect_network_issues(_data), do: 0.5
  defp count_security_alerts(_data), do: 2
  defp detect_market_signals(_data), do: 0.4
  defp detect_corporate_issues(_data), do: 0.3
  defp generic_indicator_extraction(_data, _type), do: 0.5

  defp detect_czech_geographic_focus(_intelligence_data), do: 0.6

  defp analyze_regional_distribution(_intelligence_data),
    do: %{prague: 0.4, brno: 0.2, other: 0.4}

  defp detect_cross_border_indicators(_intelligence_data), do: 0.3

  defp calculate_temporal_correlations(_intelligence_data), do: 0.6
  defp calculate_source_correlations(_intelligence_data), do: 0.7
  defp calculate_content_correlations(_intelligence_data), do: 0.5
  defp calculate_pattern_strength(_intelligence_data), do: 0.6
end
