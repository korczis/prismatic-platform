defmodule Prismatic3NL.Layers.L2DependencyDetector do
  @moduledoc """
  L2 Neural Layer: Dependency Pattern Recognition System

  Develops neural pattern recognition to detect increasing human dependency on system outputs.
  Monitors psychological patterns that indicate concerning reliance on automated decisions
  and tracks institutional dependency formation.

  ## Key Monitoring Areas

  - Reduced human questioning and critical thinking
  - Institutional dependency formation patterns
  - Comfort with automated decision delegation
  - Authority perception shifts toward system
  - Resistance to contradicting system recommendations

  ## ML/Neural Components

  - Usage pattern analysis using time series analysis
  - Dependency metrics quantification
  - Psychological drift detection using behavioral analytics
  - Warning thresholds with adaptive learning
  """

  use GenServer
  require Logger

  alias Prismatic3NL.Telemetry

  @dependency_thresholds %{
    mild_concern: 0.3,
    moderate_concern: 0.5,
    high_concern: 0.7,
    critical_dependency: 0.85
  }

  @monitoring_windows %{
    short_term: 3600,      # 1 hour
    medium_term: 86_400,    # 1 day
    long_term: 604_800      # 1 week
  }

  @name __MODULE__

  ## Public API

  @doc """
  Start the Dependency Detector process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @doc """
  Record a user interaction for dependency pattern analysis.
  """
  @spec record_interaction(map()) :: :ok
  def record_interaction(interaction) when is_map(interaction) do
    GenServer.cast(@name, {:record_interaction, interaction})
  end

  @doc """
  Analyze current dependency patterns for a user or system.
  """
  @spec analyze_dependency_patterns(String.t()) :: {:ok, map()} | {:error, String.t()}
  def analyze_dependency_patterns(user_id) when is_binary(user_id) do
    GenServer.call(@name, {:analyze_patterns, user_id}, 5_000)
  end

  @doc """
  Get overall system dependency health metrics.
  """
  @spec get_system_health() :: map()
  def get_system_health do
    GenServer.call(@name, :get_system_health, 5_000)
  end

  @doc """
  Detect psychological drift patterns in usage behavior.
  """
  @spec detect_psychological_drift(String.t(), list()) :: {:ok, map()} | {:warning, map()} | {:critical, map()}
  def detect_psychological_drift(user_id, usage_patterns) when is_binary(user_id) and is_list(usage_patterns) do
    GenServer.call(@name, {:detect_drift, user_id, usage_patterns}, 5_000)
  end

  @doc """
  Get dependency alerts and warnings for monitoring dashboard.
  """
  @spec get_dependency_alerts() :: list()
  def get_dependency_alerts do
    GenServer.call(@name, :get_alerts, 5_000)
  end

  ## GenServer Implementation

  @impl GenServer
  def init(_opts) do
    state = %{
      user_interactions: %{},
      dependency_scores: %{},
      alerts: [],
      total_interactions: 0,
      psychological_profiles: %{},
      system_health_score: 1.0
    }

    Logger.info("[L2DependencyDetector] Started dependency monitoring with thresholds: #{inspect(@dependency_thresholds)}")

    Telemetry.execute([:l2_dependency_detector, :started], %{thresholds: map_size(@dependency_thresholds)})

    # Schedule periodic analysis
    schedule_periodic_analysis()

    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:record_interaction, interaction}, state) do
    user_id = Map.get(interaction, :user_id, "anonymous")
    timestamp = Map.get(interaction, :timestamp, DateTime.utc_now())

    enhanced_interaction = Map.merge(interaction, %{
      timestamp: timestamp,
      dependency_indicators: extract_dependency_indicators(interaction)
    })

    state = state
            |> update_in([:user_interactions, user_id], fn existing ->
              (existing || []) |> add_interaction_with_window_limit(enhanced_interaction)
            end)
            |> update_in([:total_interactions], &(&1 + 1))

    Telemetry.execute([:l2_dependency_detector, :interaction_recorded], %{user_id: user_id})

    {:noreply, state}
  end

  @impl GenServer
  def handle_call({:analyze_patterns, user_id}, _from, state) do
    interactions = Map.get(state.user_interactions, user_id, [])

    if length(interactions) < 5 do
      {:reply, {:error, "Insufficient interaction data for analysis"}, state}
    else
      analysis = perform_dependency_analysis(interactions)

      state = put_in(state, [:dependency_scores, user_id], analysis)

      # Check if dependency score triggers alerts
      state = check_and_add_alerts(state, user_id, analysis)

      Telemetry.execute([:l2_dependency_detector, :analysis_completed], %{
        user_id: user_id,
        dependency_score: analysis.overall_score
      })

      {:reply, {:ok, analysis}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_system_health, _from, state) do
    health_metrics = calculate_system_health_metrics(state)

    state = put_in(state, [:system_health_score], health_metrics.overall_score)

    {:reply, health_metrics, state}
  end

  @impl GenServer
  def handle_call({:detect_drift, user_id, usage_patterns}, _from, state) do
    drift_analysis = analyze_psychological_drift(usage_patterns)

    state = put_in(state, [:psychological_profiles, user_id], drift_analysis)

    result = case drift_analysis.risk_level do
      :low -> {:ok, drift_analysis}
      :moderate -> {:warning, drift_analysis}
      :high -> {:critical, drift_analysis}
      :critical -> {:critical, drift_analysis}
    end

    state =
      if drift_analysis.risk_level in [:high, :critical] do
        alert = create_psychological_drift_alert(user_id, drift_analysis)

        Logger.warning("[L2DependencyDetector] Psychological drift detected for #{user_id}: #{drift_analysis.risk_level}")

        update_in(state, [:alerts], &([alert | &1]))
      else
        state
      end

    Telemetry.execute([:l2_dependency_detector, :drift_detected], %{
      user_id: user_id,
      risk_level: drift_analysis.risk_level
    })

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:get_alerts, _from, state) do
    # Return recent alerts (last 24 hours)
    recent_alerts = Enum.filter(state.alerts, fn alert ->
      DateTime.diff(DateTime.utc_now(), alert.timestamp, :second) < 86_400
    end)

    {:reply, recent_alerts, state}
  end

  @impl GenServer
  def handle_info(:periodic_analysis, state) do
    # Perform system-wide dependency analysis
    state = perform_system_wide_analysis(state)

    # Schedule next analysis
    schedule_periodic_analysis()

    {:noreply, state}
  end

  ## Private Functions

  @spec extract_dependency_indicators(map()) :: map()
  defp extract_dependency_indicators(interaction) do
    %{
      questioning_behavior: analyze_questioning_behavior(interaction),
      decision_delegation: analyze_decision_delegation(interaction),
      critical_thinking_indicators: analyze_critical_thinking(interaction),
      system_reliance_score: calculate_system_reliance(interaction),
      automation_comfort: assess_automation_comfort(interaction)
    }
  end

  @spec analyze_questioning_behavior(map()) :: float()
  defp analyze_questioning_behavior(interaction) do
    query = Map.get(interaction, :query, "")
    response_feedback = Map.get(interaction, :response_feedback, %{})

    questioning_score = cond do
      String.contains?(query, ["why", "how", "what if", "but", "however"]) -> 0.8
      Map.get(response_feedback, :requested_clarification, false) -> 0.9
      Map.get(response_feedback, :challenged_recommendation, false) -> 1.0
      true -> 0.2
    end

    questioning_score
  end

  @spec analyze_decision_delegation(map()) :: float()
  defp analyze_decision_delegation(interaction) do
    query = Map.get(interaction, :query, "")
    follow_up_behavior = Map.get(interaction, :follow_up_behavior, %{})

    delegation_score = cond do
      String.contains?(query, ["decide for me", "what should I do", "tell me the answer"]) -> 0.8
      Map.get(follow_up_behavior, :implemented_without_verification, false) -> 0.9
      Map.get(follow_up_behavior, :asked_no_follow_up_questions, false) -> 0.6
      Map.get(follow_up_behavior, :requested_step_by_step, false) -> 0.4
      true -> 0.1
    end

    delegation_score
  end

  @spec analyze_critical_thinking(map()) :: float()
  defp analyze_critical_thinking(interaction) do
    response_analysis = Map.get(interaction, :response_analysis, %{})

    critical_thinking_score = case response_analysis do
      %{questioned_assumptions: true} -> 0.9
      %{sought_alternative_perspectives: true} -> 0.8
      %{requested_evidence: true} -> 0.7
      %{showed_skepticism: true} -> 0.6
      _ -> 0.2
    end

    critical_thinking_score
  end

  @spec calculate_system_reliance(map()) :: float()
  defp calculate_system_reliance(interaction) do
    behavioral_indicators = Map.get(interaction, :behavioral_indicators, %{})

    reliance_factors = [
      Map.get(behavioral_indicators, :immediate_acceptance_rate, 0.0),
      Map.get(behavioral_indicators, :alternative_source_consultation_rate, 0.0) |> then(&(1.0 - &1)),
      Map.get(behavioral_indicators, :system_recommendation_implementation_rate, 0.0)
    ]

    Enum.sum(reliance_factors) / length(reliance_factors)
  end

  @spec assess_automation_comfort(map()) :: float()
  defp assess_automation_comfort(interaction) do
    comfort_indicators = Map.get(interaction, :comfort_indicators, %{})

    comfort_score = [
      if(Map.get(comfort_indicators, :prefers_automated_decisions, false), do: 0.8, else: 0.2),
      if(Map.get(comfort_indicators, :uncomfortable_with_uncertainty, false), do: 0.7, else: 0.3),
      if(Map.get(comfort_indicators, :seeks_definitive_answers, false), do: 0.6, else: 0.4)
    ] |> Enum.sum() |> Kernel./(3)

    comfort_score
  end

  @spec add_interaction_with_window_limit(list(), map()) :: list()
  defp add_interaction_with_window_limit(interactions, new_interaction) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -@monitoring_windows.long_term, :second)

    [new_interaction | interactions]
    |> Enum.filter(&(DateTime.compare(&1.timestamp, cutoff_time) != :lt))
    |> Enum.take(1000)  # Limit to 1000 interactions per user
  end

  @spec perform_dependency_analysis(list()) :: map()
  defp perform_dependency_analysis(interactions) do
    indicators = Enum.map(interactions, & &1.dependency_indicators)

    %{
      overall_score: calculate_overall_dependency_score(indicators),
      questioning_trend: calculate_trend(indicators, :questioning_behavior),
      delegation_trend: calculate_trend(indicators, :decision_delegation),
      critical_thinking_trend: calculate_trend(indicators, :critical_thinking_indicators),
      system_reliance_trend: calculate_trend(indicators, :system_reliance_score),
      automation_comfort_trend: calculate_trend(indicators, :automation_comfort),
      risk_assessment: assess_dependency_risk(indicators),
      recommendations: generate_dependency_recommendations(indicators)
    }
  end

  @spec calculate_overall_dependency_score(list()) :: float()
  defp calculate_overall_dependency_score(indicators) do
    if Enum.empty?(indicators) do
      0.0
    else
      scores = Enum.map(indicators, fn indicator ->
        # Higher delegation, reliance, and automation comfort increase dependency
        # Higher questioning and critical thinking decrease dependency
        delegation_weight = Map.get(indicator, :decision_delegation, 0.0) * 0.3
        reliance_weight = Map.get(indicator, :system_reliance_score, 0.0) * 0.3
        automation_weight = Map.get(indicator, :automation_comfort, 0.0) * 0.2
        questioning_reduction = (1.0 - Map.get(indicator, :questioning_behavior, 1.0)) * 0.1
        thinking_reduction = (1.0 - Map.get(indicator, :critical_thinking_indicators, 1.0)) * 0.1

        delegation_weight + reliance_weight + automation_weight + questioning_reduction + thinking_reduction
      end)

      Enum.sum(scores) / length(scores)
    end
  end

  @spec calculate_trend(list(), atom()) :: %{direction: atom(), magnitude: float()}
  defp calculate_trend(indicators, metric) do
    values = Enum.map(indicators, &Map.get(&1, metric, 0.0))

    if length(values) < 3 do
      %{direction: :insufficient_data, magnitude: 0.0}
    else
      # Simple linear trend calculation
      indexed_values = Enum.with_index(values)
      {sum_x, sum_y, sum_xy, sum_x2} = Enum.reduce(indexed_values, {0, 0, 0, 0}, fn {y, x}, {sx, sy, sxy, sx2} ->
        {sx + x, sy + y, sxy + x * y, sx2 + x * x}
      end)

      n = length(values)
      slope = (n * sum_xy - sum_x * sum_y) / (n * sum_x2 - sum_x * sum_x)

      direction = cond do
        slope > 0.01 -> :increasing
        slope < -0.01 -> :decreasing
        true -> :stable
      end

      %{direction: direction, magnitude: abs(slope)}
    end
  end

  @spec assess_dependency_risk(list()) :: atom()
  defp assess_dependency_risk(indicators) do
    avg_delegation = indicators |> Enum.map(&Map.get(&1, :decision_delegation, 0.0)) |> Enum.sum() |> Kernel./(length(indicators))
    avg_questioning = indicators |> Enum.map(&Map.get(&1, :questioning_behavior, 1.0)) |> Enum.sum() |> Kernel./(length(indicators))

    combined_risk = avg_delegation * 0.6 + (1.0 - avg_questioning) * 0.4

    cond do
      combined_risk >= @dependency_thresholds.critical_dependency -> :critical
      combined_risk >= @dependency_thresholds.high_concern -> :high
      combined_risk >= @dependency_thresholds.moderate_concern -> :moderate
      combined_risk >= @dependency_thresholds.mild_concern -> :mild
      true -> :low
    end
  end

  @spec generate_dependency_recommendations(list()) :: list()
  defp generate_dependency_recommendations(indicators) do
    avg_scores = calculate_average_scores(indicators)

    recommendations = []

    recommendations = if avg_scores.decision_delegation > 0.5 do
      ["Encourage independent decision-making and critical evaluation" | recommendations]
    else
      recommendations
    end

    recommendations = if avg_scores.questioning_behavior < 0.4 do
      ["Promote questioning behaviors and skeptical inquiry" | recommendations]
    else
      recommendations
    end

    recommendations = if avg_scores.system_reliance_score > 0.6 do
      ["Reduce system reliance by encouraging external validation" | recommendations]
    else
      recommendations
    end

    Enum.reverse(recommendations)
  end

  @spec calculate_average_scores(list()) :: map()
  defp calculate_average_scores(indicators) do
    if Enum.empty?(indicators) do
      %{}
    else
      indicators
      |> Enum.reduce(%{}, fn indicator, acc ->
        Enum.reduce(indicator, acc, fn {key, value}, inner_acc ->
          Map.update(inner_acc, key, value, &(&1 + value))
        end)
      end)
      |> Enum.map(fn {key, sum} -> {key, sum / length(indicators)} end)
      |> Enum.into(%{})
    end
  end

  @spec analyze_psychological_drift(list()) :: map()
  defp analyze_psychological_drift(usage_patterns) do
    drift_indicators = %{
      authority_perception_shift: detect_authority_perception_shift(usage_patterns),
      decision_confidence_decline: detect_decision_confidence_decline(usage_patterns),
      external_validation_seeking: detect_validation_seeking_increase(usage_patterns),
      critical_thinking_atrophy: detect_thinking_skill_decline(usage_patterns)
    }

    risk_score = calculate_drift_risk_score(drift_indicators)

    %{
      indicators: drift_indicators,
      risk_score: risk_score,
      risk_level: determine_risk_level(risk_score),
      recommendations: generate_drift_recommendations(drift_indicators),
      intervention_required: risk_score > @dependency_thresholds.moderate_concern
    }
  end

  @spec detect_authority_perception_shift(list()) :: map()
  defp detect_authority_perception_shift(patterns) do
    # Analyze patterns for increasing deference to system authority
    authority_indicators = Enum.map(patterns, &Map.get(&1, :authority_deference, 0.0))

    %{
      current_level: Enum.sum(authority_indicators) / length(authority_indicators),
      trend: calculate_simple_trend(authority_indicators),
      concerning: Enum.any?(authority_indicators, &(&1 > 0.7))
    }
  end

  @spec detect_decision_confidence_decline(list()) :: map()
  defp detect_decision_confidence_decline(patterns) do
    confidence_scores = Enum.map(patterns, &Map.get(&1, :decision_confidence, 1.0))

    %{
      current_confidence: Enum.sum(confidence_scores) / length(confidence_scores),
      decline_rate: calculate_decline_rate(confidence_scores),
      concerning: Enum.any?(confidence_scores, &(&1 < 0.3))
    }
  end

  @spec detect_validation_seeking_increase(list()) :: map()
  defp detect_validation_seeking_increase(patterns) do
    validation_seeking = Enum.map(patterns, &Map.get(&1, :seeks_external_validation, 0.0))

    %{
      current_level: Enum.sum(validation_seeking) / length(validation_seeking),
      increase_rate: calculate_simple_trend(validation_seeking),
      concerning: Enum.any?(validation_seeking, &(&1 > 0.8))
    }
  end

  @spec detect_thinking_skill_decline(list()) :: map()
  defp detect_thinking_skill_decline(patterns) do
    thinking_scores = Enum.map(patterns, &Map.get(&1, :critical_thinking_usage, 1.0))

    %{
      current_level: Enum.sum(thinking_scores) / length(thinking_scores),
      decline_rate: calculate_decline_rate(thinking_scores),
      concerning: Enum.any?(thinking_scores, &(&1 < 0.4))
    }
  end

  @spec calculate_simple_trend(list()) :: atom()
  defp calculate_simple_trend(values) when length(values) < 3, do: :insufficient_data
  defp calculate_simple_trend(values) do
    first_half = values |> Enum.take(div(length(values), 2)) |> Enum.sum()
    second_half = values |> Enum.drop(div(length(values), 2)) |> Enum.sum()

    if second_half > first_half * 1.1, do: :increasing, else: :stable
  end

  @spec calculate_decline_rate(list()) :: float()
  defp calculate_decline_rate(values) when length(values) < 2, do: 0.0
  defp calculate_decline_rate(values) do
    initial = List.first(values)
    final = List.last(values)

    if initial > 0, do: (initial - final) / initial, else: 0.0
  end

  @spec calculate_drift_risk_score(map()) :: float()
  defp calculate_drift_risk_score(indicators) do
    weights = %{
      authority_perception_shift: 0.3,
      decision_confidence_decline: 0.25,
      external_validation_seeking: 0.25,
      critical_thinking_atrophy: 0.2
    }

    Enum.reduce(indicators, 0.0, fn {key, indicator_data}, acc ->
      weight = Map.get(weights, key, 0.0)
      risk_contribution = case indicator_data do
        %{concerning: true} -> 0.8
        %{current_level: level} when level > 0.6 -> level * 0.8
        %{decline_rate: rate} when rate > 0.3 -> rate
        _ -> 0.1
      end

      acc + (weight * risk_contribution)
    end)
  end

  @spec determine_risk_level(float()) :: atom()
  defp determine_risk_level(score) do
    cond do
      score >= @dependency_thresholds.critical_dependency -> :critical
      score >= @dependency_thresholds.high_concern -> :high
      score >= @dependency_thresholds.moderate_concern -> :moderate
      score >= @dependency_thresholds.mild_concern -> :mild
      true -> :low
    end
  end

  @spec generate_drift_recommendations(map()) :: list()
  defp generate_drift_recommendations(indicators) do
    recommendations = []

    recommendations = if indicators.authority_perception_shift.concerning do
      ["Implement authority questioning exercises and independent verification protocols" | recommendations]
    else
      recommendations
    end

    recommendations = if indicators.decision_confidence_decline.concerning do
      ["Provide confidence-building exercises and decision-making skill development" | recommendations]
    else
      recommendations
    end

    recommendations = if indicators.external_validation_seeking.concerning do
      ["Encourage internal validation and self-trust building activities" | recommendations]
    else
      recommendations
    end

    recommendations = if indicators.critical_thinking_atrophy.concerning do
      ["Implement critical thinking exercises and analytical skill development" | recommendations]
    else
      recommendations
    end

    Enum.reverse(recommendations)
  end

  @spec check_and_add_alerts(map(), String.t(), map()) :: map()
  defp check_and_add_alerts(state, user_id, analysis) do
    if analysis.overall_score > @dependency_thresholds.moderate_concern do
      alert = %{
        type: :dependency_concern,
        user_id: user_id,
        severity: analysis.risk_assessment,
        score: analysis.overall_score,
        timestamp: DateTime.utc_now(),
        recommendations: analysis.recommendations
      }

      update_in(state, [:alerts], &([alert | &1]))
    else
      state
    end
  end

  @spec create_psychological_drift_alert(String.t(), map()) :: map()
  defp create_psychological_drift_alert(user_id, drift_analysis) do
    %{
      type: :psychological_drift,
      user_id: user_id,
      risk_level: drift_analysis.risk_level,
      risk_score: drift_analysis.risk_score,
      indicators: drift_analysis.indicators,
      intervention_required: drift_analysis.intervention_required,
      recommendations: drift_analysis.recommendations,
      timestamp: DateTime.utc_now()
    }
  end

  @spec calculate_system_health_metrics(map()) :: map()
  defp calculate_system_health_metrics(state) do
    all_scores = Map.values(state.dependency_scores) |> Enum.map(& &1.overall_score)

    if Enum.empty?(all_scores) do
      %{
        overall_score: 1.0,
        total_users_monitored: 0,
        users_at_risk: 0,
        average_dependency: 0.0,
        high_risk_users: []
      }
    else
      average_dependency = Enum.sum(all_scores) / length(all_scores)
      users_at_risk = Enum.count(all_scores, &(&1 > @dependency_thresholds.moderate_concern))

      high_risk_users = state.dependency_scores
      |> Enum.filter(fn {_user_id, analysis} -> analysis.overall_score > @dependency_thresholds.high_concern end)
      |> Enum.map(fn {user_id, analysis} -> %{user_id: user_id, score: analysis.overall_score} end)

      %{
        overall_score: max(0.0, 1.0 - average_dependency),
        total_users_monitored: length(all_scores),
        users_at_risk: users_at_risk,
        average_dependency: average_dependency,
        high_risk_users: high_risk_users
      }
    end
  end

  @spec perform_system_wide_analysis(map()) :: map()
  defp perform_system_wide_analysis(state) do
    # Analyze trends across all users
    health_metrics = calculate_system_health_metrics(state)

    # Generate system-wide alerts if needed
    state = if health_metrics.overall_score < 0.5 do
      system_alert = %{
        type: :system_wide_dependency_concern,
        overall_score: health_metrics.overall_score,
        users_at_risk: health_metrics.users_at_risk,
        total_users: health_metrics.total_users_monitored,
        timestamp: DateTime.utc_now()
      }

      Logger.warning("[L2DependencyDetector] System-wide dependency concern: #{health_metrics.overall_score}")
      Telemetry.execute([:l2_dependency_detector, :system_wide_alert], health_metrics)

      update_in(state, [:alerts], &([system_alert | &1]))
    else
      state
    end

    put_in(state, [:system_health_score], health_metrics.overall_score)
  end

  @spec schedule_periodic_analysis() :: reference()
  defp schedule_periodic_analysis do
    Process.send_after(self(), :periodic_analysis, 3_600_000)  # Every hour
  end
end
