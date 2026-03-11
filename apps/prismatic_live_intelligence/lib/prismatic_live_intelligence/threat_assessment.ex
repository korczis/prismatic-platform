defmodule PrismaticLiveIntelligence.ThreatAssessment do
  @moduledoc """
  Real-time threat assessment and predictive analysis engine.

  Features:
  - Real-time risk scoring based on live intelligence events
  - Predictive threat modeling using historical patterns
  - Dynamic threat level adjustments
  - Multi-factor threat assessment
  - Integration with security streams and correlation patterns
  """

  use GenServer, restart: :permanent
  require Logger

  @assessment_cache_size 1000
  @prediction_window_hours 24
  @threat_decay_rate 0.05  # 5% decay per hour

  defstruct [
    :threat_models,
    :assessment_cache,
    :prediction_cache,
    :session_assessments,
    :start_time,
    :assessments_performed,
    :predictions_made
  ]

  ## Public API

  @doc """
  Start threat assessment engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initialize threat assessment for session.
  """
  @spec initialize_session(String.t(), map()) :: :ok
  def initialize_session(session_id, entity) do
    GenServer.cast(__MODULE__, {:initialize_session, session_id, entity})
  end

  @doc """
  Perform threat assessment for entity.
  """
  @spec assess(map()) :: {:ok, map()} | {:error, term()}
  def assess(entity) do
    GenServer.call(__MODULE__, {:assess_threat, entity})
  end

  @doc """
  Predict threats for session.
  """
  @spec predict(String.t()) :: {:ok, list(map())} | {:error, term()}
  def predict(session_id) do
    GenServer.call(__MODULE__, {:predict_threats, session_id})
  end

  @doc """
  Update threat assessment based on new event.
  """
  @spec update_assessment(String.t(), map()) :: :ok
  def update_assessment(session_id, event) do
    GenServer.cast(__MODULE__, {:update_assessment, session_id, event})
  end

  @doc """
  Cleanup session data.
  """
  @spec cleanup_session(String.t()) :: :ok
  def cleanup_session(session_id) do
    GenServer.cast(__MODULE__, {:cleanup_session, session_id})
  end

  @doc """
  Get threat assessment statistics.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics)
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Initialize threat assessment models
    threat_models = initialize_threat_models()

    Logger.info("Threat Assessment engine started with #{length(threat_models)} threat models")

    state = %__MODULE__{
      threat_models: threat_models,
      assessment_cache: %{},
      prediction_cache: %{},
      session_assessments: %{},
      start_time: System.system_time(:millisecond),
      assessments_performed: 0,
      predictions_made: 0
    }

    # Start periodic threat decay processing
    schedule_threat_decay()

    {:ok, state}
  end

  @impl true
  def handle_cast({:initialize_session, session_id, entity}, state) do
    # Perform initial threat assessment
    initial_assessment = perform_initial_assessment(entity, state.threat_models)

    # Store session assessment
    new_session_assessments = Map.put(
      state.session_assessments,
      session_id,
      %{
        entity: entity,
        current_assessment: initial_assessment,
        assessment_history: [initial_assessment],
        last_updated: System.system_time(:millisecond),
        prediction_cache: %{}
      }
    )

    Logger.info("Initialized threat assessment for session: #{session_id}, level: #{initial_assessment.threat_level}")

    {:noreply, %{
      state |
      session_assessments: new_session_assessments,
      assessments_performed: state.assessments_performed + 1
    }}
  end

  @impl true
  def handle_cast({:update_assessment, session_id, event}, state) do
    case Map.get(state.session_assessments, session_id) do
      nil ->
        Logger.warning("Attempt to update assessment for unknown session: #{session_id}")
        {:noreply, state}

      session_data ->
        # Update threat assessment based on event
        current_assessment = Map.get(session_data, :current_assessment, %{})
        updated_assessment = update_threat_assessment(current_assessment, event, state.threat_models)

        # Update session data
        updated_session_data = %{
          session_data |
          current_assessment: updated_assessment,
          assessment_history: [updated_assessment | Enum.take(Map.get(session_data, :assessment_history, []), 49)],
          last_updated: System.system_time(:millisecond)
        }

        new_session_assessments = Map.put(state.session_assessments, session_id, updated_session_data)

        # Check for threat level changes
        old_threat_level = Map.get(current_assessment, :threat_level, :very_low)
        new_threat_level = Map.get(updated_assessment, :threat_level, :very_low)
        if new_threat_level != old_threat_level do
          publish_threat_level_change(session_id, old_threat_level, new_threat_level)
          Logger.info("Threat level changed for session #{session_id}: #{old_threat_level} -> #{new_threat_level}")
        end

        {:noreply, %{
          state |
          session_assessments: new_session_assessments,
          assessments_performed: state.assessments_performed + 1
        }}
    end
  end

  @impl true
  def handle_cast({:cleanup_session, session_id}, state) do
    new_session_assessments = Map.delete(state.session_assessments, session_id)
    new_prediction_cache = Map.delete(state.prediction_cache, session_id)

    Logger.debug("Cleaned up threat assessment for session: #{session_id}")

    {:noreply, %{
      state |
      session_assessments: new_session_assessments,
      prediction_cache: new_prediction_cache
    }}
  end

  @impl true
  def handle_call({:assess_threat, entity}, _from, state) do
    # Perform immediate threat assessment
    assessment = perform_threat_assessment(entity, state.threat_models)

    # Cache assessment
    cache_key = generate_cache_key(entity)
    new_cache = Map.put(state.assessment_cache, cache_key, %{
      assessment: assessment,
      cached_at: System.system_time(:millisecond)
    })

    # Limit cache size
    limited_cache = if map_size(new_cache) > @assessment_cache_size do
      # Remove oldest entries
      sorted_entries = Enum.sort_by(Map.values(new_cache), & &1.cached_at)
      entries_to_keep = Enum.take(sorted_entries, -@assessment_cache_size)
      Map.new(entries_to_keep, fn entry -> {generate_cache_key(entry.assessment.entity), entry} end)
    else
      new_cache
    end

    {:reply, {:ok, assessment}, %{
      state |
      assessment_cache: limited_cache,
      assessments_performed: state.assessments_performed + 1
    }}
  end

  @impl true
  def handle_call({:predict_threats, session_id}, _from, state) do
    case Map.get(state.session_assessments, session_id) do
      nil ->
        {:reply, {:error, :session_not_found}, state}

      session_data ->
        # Check prediction cache first
        cached_prediction = get_cached_prediction(session_id, state.prediction_cache)

        if cached_prediction do
          {:reply, {:ok, cached_prediction}, state}
        else
          # Generate new predictions
          predictions = generate_threat_predictions(session_data, state.threat_models)

          # Cache predictions
          cache_entry = %{
            predictions: predictions,
            generated_at: System.system_time(:millisecond),
            expires_at: System.system_time(:millisecond) + (@prediction_window_hours * 60 * 60 * 1000)
          }

          new_prediction_cache = Map.put(state.prediction_cache, session_id, cache_entry)

          {:reply, {:ok, predictions}, %{
            state |
            prediction_cache: new_prediction_cache,
            predictions_made: state.predictions_made + 1
          }}
        end
    end
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    active_sessions = map_size(state.session_assessments)

    # Calculate threat level distribution
    threat_levels = state.session_assessments
    |> Map.values()
    |> Enum.map(fn session_data ->
        Map.get(Map.get(session_data, :current_assessment, %{}), :threat_level, :very_low)
      end)
    |> Enum.frequencies()

    # Calculate average confidence
    avg_confidence = if active_sessions > 0 do
      confidences = state.session_assessments
      |> Map.values()
      |> Enum.map(fn session_data ->
          Map.get(Map.get(session_data, :current_assessment, %{}), :confidence, 0.0)
        end)

      case length(confidences) do
        0 -> 0.0
        len -> Enum.sum(confidences) / len
      end
    else
      0.0
    end

    stats = %{
      assessments_performed: state.assessments_performed,
      predictions_made: state.predictions_made,
      active_sessions: active_sessions,
      threat_models: length(state.threat_models),
      threat_level_distribution: threat_levels,
      cache_size: map_size(state.assessment_cache),
      prediction_cache_size: map_size(state.prediction_cache),
      average_confidence: avg_confidence,
      uptime_ms: System.system_time(:millisecond) - state.start_time
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(:threat_decay, state) do
    # Apply threat decay to all active assessments
    updated_assessments = Map.new(state.session_assessments, fn {session_id, session_data} ->
      current_assessment = Map.get(session_data, :current_assessment, %{})
      decayed_assessment = apply_threat_decay(current_assessment)
      updated_session_data = %{session_data | current_assessment: decayed_assessment}
      {session_id, updated_session_data}
    end)

    # Clean expired prediction cache
    current_time = System.system_time(:millisecond)
    cleaned_prediction_cache = Map.filter(state.prediction_cache, fn {_, cache_entry} ->
      Map.get(cache_entry, :expires_at, 0) > current_time
    end)

    # Schedule next decay
    schedule_threat_decay()

    {:noreply, %{
      state |
      session_assessments: updated_assessments,
      prediction_cache: cleaned_prediction_cache
    }}
  end

  ## Private Functions

  defp initialize_threat_models do
    [
      %{
        name: "security_threat_model",
        description: "Assesses security-related threats",
        weight: 0.3,
        factors: [
          %{name: :malware_indicators, weight: 0.4, threshold: 0.7},
          %{name: :vulnerability_exposure, weight: 0.3, threshold: 0.6},
          %{name: :attack_surface, weight: 0.2, threshold: 0.5},
          %{name: :threat_actor_activity, weight: 0.1, threshold: 0.8}
        ]
      },

      %{
        name: "financial_risk_model",
        description: "Assesses financial and business risks",
        weight: 0.25,
        factors: [
          %{name: :market_volatility, weight: 0.3, threshold: 0.6},
          %{name: :competitive_threats, weight: 0.25, threshold: 0.7},
          %{name: :regulatory_risk, weight: 0.25, threshold: 0.5},
          %{name: :operational_risk, weight: 0.2, threshold: 0.6}
        ]
      },

      %{
        name: "reputational_risk_model",
        description: "Assesses reputational and brand risks",
        weight: 0.2,
        factors: [
          %{name: :negative_media_sentiment, weight: 0.4, threshold: 0.6},
          %{name: :social_media_mentions, weight: 0.3, threshold: 0.7},
          %{name: :regulatory_violations, weight: 0.2, threshold: 0.8},
          %{name: :customer_complaints, weight: 0.1, threshold: 0.5}
        ]
      },

      %{
        name: "compliance_risk_model",
        description: "Assesses regulatory and compliance risks",
        weight: 0.15,
        factors: [
          %{name: :sanctions_exposure, weight: 0.5, threshold: 0.9},
          %{name: :regulatory_changes, weight: 0.3, threshold: 0.6},
          %{name: :audit_findings, weight: 0.15, threshold: 0.7},
          %{name: :compliance_gaps, weight: 0.05, threshold: 0.5}
        ]
      },

      %{
        name: "operational_risk_model",
        description: "Assesses operational and infrastructure risks",
        weight: 0.1,
        factors: [
          %{name: :system_availability, weight: 0.4, threshold: 0.8},
          %{name: :data_integrity, weight: 0.3, threshold: 0.9},
          %{name: :business_continuity, weight: 0.2, threshold: 0.7},
          %{name: :vendor_dependencies, weight: 0.1, threshold: 0.6}
        ]
      }
    ]
  end

  defp perform_initial_assessment(entity, threat_models) do
    base_scores = calculate_base_threat_scores(entity, threat_models)
    overall_score = calculate_weighted_score(base_scores, threat_models)
    threat_level = score_to_threat_level(overall_score)

    %{
      entity: entity,
      threat_level: threat_level,
      overall_score: overall_score,
      model_scores: base_scores,
      confidence: calculate_assessment_confidence(base_scores),
      factors_assessed: extract_assessed_factors(base_scores, threat_models),
      assessed_at: System.system_time(:millisecond),
      assessment_type: :initial
    }
  end

  defp perform_threat_assessment(entity, threat_models) do
    # Similar to initial assessment but may use cached data
    cache_key = generate_cache_key(entity)

    base_scores = calculate_base_threat_scores(entity, threat_models)
    overall_score = calculate_weighted_score(base_scores, threat_models)
    threat_level = score_to_threat_level(overall_score)

    %{
      entity: entity,
      threat_level: threat_level,
      overall_score: overall_score,
      model_scores: base_scores,
      confidence: calculate_assessment_confidence(base_scores),
      factors_assessed: extract_assessed_factors(base_scores, threat_models),
      assessed_at: System.system_time(:millisecond),
      assessment_type: :standard,
      cache_key: cache_key
    }
  end

  defp update_threat_assessment(current_assessment, event, threat_models) do
    # Update assessment based on new event
    event_impact = calculate_event_impact(event)
    updated_scores = update_model_scores(current_assessment.model_scores, event, threat_models)

    new_overall_score = calculate_weighted_score(updated_scores, threat_models)
    new_threat_level = score_to_threat_level(new_overall_score)

    %{
      current_assessment |
      threat_level: new_threat_level,
      overall_score: new_overall_score,
      model_scores: updated_scores,
      confidence: calculate_assessment_confidence(updated_scores),
      assessed_at: System.system_time(:millisecond),
      assessment_type: :event_updated,
      last_event: event,
      event_impact: event_impact
    }
  end

  defp calculate_base_threat_scores(entity, threat_models) do
    Map.new(threat_models, fn model ->
      score = calculate_model_score(entity, model)
      {model.name, score}
    end)
  end

  defp calculate_model_score(entity, model) do
    # Calculate score based on entity characteristics and model factors
    entity_type = Map.get(entity, :type, :unknown)

    # Base score calculation (simplified)
    base_score = case entity_type do
      :company -> 0.4  # Companies have moderate base risk
      :person -> 0.3   # Persons have lower base risk
      :domain -> 0.5   # Domains have higher base risk
      :email -> 0.35   # Emails have moderate-low base risk
      _ -> 0.3         # Unknown entities have low base risk
    end

    # Adjust based on model-specific factors
    factor_adjustments = Enum.reduce(model.factors, 0.0, fn factor, acc ->
      factor_score = calculate_factor_score(entity, factor)
      acc + (factor_score * factor.weight)
    end)

    # Ensure score is between 0 and 1
    min(max(base_score + factor_adjustments, 0.0), 1.0)
  end

  defp calculate_factor_score(entity, factor) do
    # Calculate individual factor scores based on entity
    entity_id = entity[:identifier] || ""

    case factor.name do
      :malware_indicators ->
        # Check for malware-related indicators
        if String.contains?(String.downcase(entity_id), "malware") or
           String.contains?(String.downcase(entity_id), "virus"), do: 0.8, else: 0.2

      :vulnerability_exposure ->
        # Assess vulnerability exposure
        if Map.get(entity, :type) == :domain, do: 0.6, else: 0.3

      :sanctions_exposure ->
        # Check for sanctions indicators
        if String.contains?(String.downcase(entity_id), "sanction") or
           String.contains?(String.downcase(entity_id), "embargo"), do: 0.9, else: 0.1

      :negative_media_sentiment ->
        # Simulate media sentiment analysis
        :rand.uniform() * 0.6

      :market_volatility ->
        # Simulate market risk assessment
        if Map.get(entity, :type) == :company, do: :rand.uniform() * 0.7, else: 0.2

      _ ->
        # Default factor scoring
        :rand.uniform() * 0.5
    end
  end

  defp calculate_weighted_score(model_scores, threat_models) do
    total_weighted_score = Enum.reduce(threat_models, 0.0, fn model, acc ->
      model_score = Map.get(model_scores, model.name, 0.0)
      acc + (model_score * model.weight)
    end)

    total_weighted_score
  end

  defp score_to_threat_level(score) when score >= 0.9, do: :critical
  defp score_to_threat_level(score) when score >= 0.7, do: :high
  defp score_to_threat_level(score) when score >= 0.5, do: :medium
  defp score_to_threat_level(score) when score >= 0.3, do: :low
  defp score_to_threat_level(_score), do: :very_low

  defp calculate_assessment_confidence(model_scores) do
    if map_size(model_scores) > 0 do
      # Higher confidence when more models agree
      scores = Map.values(model_scores)
      variance = calculate_variance(scores)

      # Lower variance = higher confidence
      max(0.3, 1.0 - variance)
    else
      0.3  # Low confidence if no model scores
    end
  end

  defp calculate_variance(scores) do
    if length(scores) > 1 do
      mean = Enum.sum(scores) / length(scores)
      variance_sum = Enum.reduce(scores, 0.0, fn score, acc ->
        acc + :math.pow(score - mean, 2)
      end)
      variance_sum / length(scores)
    else
      0.0
    end
  end

  defp extract_assessed_factors(model_scores, threat_models) do
    Enum.flat_map(threat_models, fn model ->
      if Map.has_key?(model_scores, model.name) do
        Enum.map(model.factors, fn factor ->
          %{
            model: model.name,
            factor: factor.name,
            weight: factor.weight,
            threshold: factor.threshold
          }
        end)
      else
        []
      end
    end)
  end

  defp calculate_event_impact(event) do
    # Calculate how much this event should impact threat assessment
    base_impact = case Map.get(event, :stream_type) do
      :security -> 0.8
      :dd -> 0.6
      :market -> 0.4
      :osint -> 0.5
      _ -> 0.3
    end

    # Adjust based on event severity
    severity_multiplier = case event[:severity] || Map.get(event, :impact) do
      :critical -> 1.5
      :high -> 1.2
      :medium -> 1.0
      :low -> 0.8
      _ -> 1.0
    end

    min(base_impact * severity_multiplier, 1.0)
  end

  defp update_model_scores(current_scores, event, threat_models) do
    event_impact = calculate_event_impact(event)

    Map.new(current_scores, fn {model_name, current_score} ->
      # Find the model
      model = Enum.find(threat_models, &(&1.name == model_name))

      if model do
        # Calculate how this event affects this model
        model_impact = calculate_model_event_impact(event, model)

        # Update score (with dampening to prevent wild swings)
        score_delta = model_impact * event_impact * 0.3  # 30% max change per event
        new_score = min(max(current_score + score_delta, 0.0), 1.0)

        {model_name, new_score}
      else
        {model_name, current_score}
      end
    end)
  end

  defp calculate_model_event_impact(event, model) do
    # Determine how much this event should impact this specific model
    case {model.name, Map.get(event, :stream_type)} do
      {"security_threat_model", :security} -> 0.8
      {"financial_risk_model", :market} -> 0.7
      {"reputational_risk_model", :osint} -> 0.6
      {"compliance_risk_model", :dd} -> 0.7
      {"operational_risk_model", _} -> 0.4
      _ -> 0.2  # Minimal impact for unrelated events
    end
  end

  defp apply_threat_decay(assessment) do
    # Apply time-based decay to threat scores
    time_since_assessment = System.system_time(:millisecond) - assessment.assessed_at
    hours_elapsed = time_since_assessment / (60 * 60 * 1000)

    # Calculate decay factor
    decay_factor = :math.pow(1 - @threat_decay_rate, hours_elapsed)

    # Apply decay to model scores
    decayed_scores = Map.new(assessment.model_scores, fn {model_name, score} ->
      decayed_score = score * decay_factor
      {model_name, decayed_score}
    end)

    # Recalculate overall assessment
    # Note: We'd need threat_models here, so simplified approach
    new_overall_score = assessment.overall_score * decay_factor
    new_threat_level = score_to_threat_level(new_overall_score)

    %{
      assessment |
      model_scores: decayed_scores,
      overall_score: new_overall_score,
      threat_level: new_threat_level,
      assessment_type: :decay_updated,
      assessed_at: System.system_time(:millisecond)
    }
  end

  defp generate_threat_predictions(session_data, _threat_models) do
    # Generate predictions based on current assessment and trends
    current_assessment = session_data.current_assessment
    assessment_history = session_data.assessment_history

    # Trend analysis
    trend_direction = calculate_threat_trend(assessment_history)
    trend_magnitude = calculate_trend_magnitude(assessment_history)

    # Generate predictions for different time horizons
    predictions = [
      generate_short_term_prediction(current_assessment, trend_direction, trend_magnitude),
      generate_medium_term_prediction(current_assessment, trend_direction, trend_magnitude),
      generate_long_term_prediction(current_assessment, trend_direction, trend_magnitude)
    ]

    # Add prediction metadata
    Enum.map(predictions, fn prediction ->
      Map.merge(prediction, %{
        generated_at: System.system_time(:millisecond),
        based_on_assessments: length(assessment_history),
        confidence_level: calculate_prediction_confidence(assessment_history, trend_magnitude)
      })
    end)
  end

  defp calculate_threat_trend(assessment_history) do
    if length(assessment_history) >= 3 do
      recent_scores = assessment_history
      |> Enum.take(3)
      |> Enum.map(& &1.overall_score)
      |> Enum.reverse()  # Oldest to newest

      first_score = List.first(recent_scores)
      last_score = List.last(recent_scores)

      cond do
        last_score > first_score + 0.1 -> :increasing
        last_score < first_score - 0.1 -> :decreasing
        true -> :stable
      end
    else
      :stable
    end
  end

  defp calculate_trend_magnitude(assessment_history) do
    if length(assessment_history) >= 2 do
      scores = Enum.map(assessment_history, & &1.overall_score)
      variance = calculate_variance(scores)

      cond do
        variance > 0.05 -> :high
        variance > 0.02 -> :medium
        true -> :low
      end
    else
      :low
    end
  end

  defp generate_short_term_prediction(current_assessment, trend_direction, trend_magnitude) do
    # 1-hour prediction
    base_score = current_assessment.overall_score

    predicted_score = case trend_direction do
      :increasing -> min(base_score + get_trend_adjustment(trend_magnitude), 1.0)
      :decreasing -> max(base_score - get_trend_adjustment(trend_magnitude), 0.0)
      :stable -> base_score
    end

    %{
      time_horizon: "1h",
      predicted_threat_level: score_to_threat_level(predicted_score),
      predicted_score: predicted_score,
      trend_direction: trend_direction,
      confidence: 0.8,
      key_factors: ["recent_event_patterns", "short_term_trends"]
    }
  end

  defp generate_medium_term_prediction(current_assessment, trend_direction, trend_magnitude) do
    # 6-hour prediction
    base_score = current_assessment.overall_score

    # Medium-term predictions are less certain and include more decay
    adjustment = get_trend_adjustment(trend_magnitude) * 0.7

    predicted_score = case trend_direction do
      :increasing -> min(base_score + adjustment, 1.0)
      :decreasing -> max(base_score - adjustment, 0.0)
      :stable -> base_score * 0.95  # Slight decay for stable trends
    end

    %{
      time_horizon: "6h",
      predicted_threat_level: score_to_threat_level(predicted_score),
      predicted_score: predicted_score,
      trend_direction: trend_direction,
      confidence: 0.6,
      key_factors: ["trend_analysis", "threat_decay", "pattern_recognition"]
    }
  end

  defp generate_long_term_prediction(current_assessment, trend_direction, trend_magnitude) do
    # 24-hour prediction
    base_score = current_assessment.overall_score

    # Long-term predictions account for natural decay and uncertainty
    decay_factor = 0.8  # Assume 20% decay over 24 hours without new events
    adjustment = get_trend_adjustment(trend_magnitude) * 0.4

    predicted_score = case trend_direction do
      :increasing -> min((base_score + adjustment) * decay_factor, 1.0)
      :decreasing -> max((base_score - adjustment) * decay_factor, 0.0)
      :stable -> base_score * decay_factor
    end

    %{
      time_horizon: "24h",
      predicted_threat_level: score_to_threat_level(predicted_score),
      predicted_score: predicted_score,
      trend_direction: trend_direction,
      confidence: 0.4,
      key_factors: ["long_term_patterns", "threat_decay", "uncertainty_modeling"]
    }
  end

  defp get_trend_adjustment(magnitude) do
    case magnitude do
      :high -> 0.15
      :medium -> 0.08
      :low -> 0.03
    end
  end

  defp calculate_prediction_confidence(assessment_history, trend_magnitude) do
    base_confidence = case length(assessment_history) do
      n when n >= 10 -> 0.9
      n when n >= 5 -> 0.7
      n when n >= 3 -> 0.5
      _ -> 0.3
    end

    # Adjust for trend stability
    stability_bonus = case trend_magnitude do
      :low -> 0.1
      :medium -> 0.05
      :high -> -0.1
    end

    min(max(base_confidence + stability_bonus, 0.1), 0.95)
  end

  defp get_cached_prediction(session_id, prediction_cache) do
    case Map.get(prediction_cache, session_id) do
      nil -> nil
      cache_entry ->
        current_time = System.system_time(:millisecond)
        if cache_entry.expires_at > current_time do
          cache_entry.predictions
        else
          nil
        end
    end
  end

  defp generate_cache_key(entity) do
    entity_str = "#{entity[:type] || :unknown}_#{entity[:identifier] || "unknown"}"
    :crypto.hash(:md5, entity_str) |> Base.encode16(case: :lower)
  end

  defp schedule_threat_decay do
    # Schedule threat decay every hour
    Process.send_after(self(), :threat_decay, 60 * 60 * 1000)
  end

  defp publish_threat_level_change(session_id, old_level, new_level) do
    event_data = %{
      session_id: session_id,
      old_threat_level: old_level,
      new_threat_level: new_level,
      changed_at: System.system_time(:millisecond)
    }

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:session:#{session_id}",
      {:threat_level_changed, event_data}
    )

    Phoenix.PubSub.broadcast!(
      PrismaticWeb.PubSub,
      "live_intelligence:threat_changes",
      {:threat_level_changed, event_data}
    )

    # Critical threat levels get global broadcast
    if new_level == :critical do
      Phoenix.PubSub.broadcast!(
        PrismaticWeb.PubSub,
        "live_intelligence:critical_threats",
        {:critical_threat_detected, event_data}
      )
    end
  end
end