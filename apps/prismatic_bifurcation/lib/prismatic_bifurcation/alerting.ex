defmodule PrismaticBifurcation.Alerting do
  @moduledoc """
  Alert management for bifurcation detection system.

  Provides risk assessment, early warning capabilities, and recommended
  interventions for detected bifurcations. This module is read-only and
  focuses on analysis and recommendations rather than taking action.

  ## Core Features

  - **Risk Levels**: Graduated risk assessment (low, medium, high, critical)
  - **Time to Bifurcation**: Estimation of time remaining before transition
  - **Intervention Recommendations**: Suggested actions to prevent/manage bifurcations
  - **Alert Prioritization**: Smart alert routing and escalation

  ## Philosophy

  This module provides information and recommendations but does not take
  autonomous action. All intervention decisions remain with human operators
  or explicit system configurations.

  ## Examples

      # Assess risk level
      risk = PrismaticBifurcation.Alerting.assess_risk(detection_result)

      # Get intervention recommendations
      recommendations = PrismaticBifurcation.Alerting.recommend_interventions(
        detection_result, system_context
      )

  """

  alias PrismaticBifurcation.{Detection, Types}

  @typedoc "Risk level assessment"
  @type risk_level :: :low | :medium | :high | :critical | :unknown

  @typedoc "Risk assessment result"
  @type risk_assessment :: %{
    level: risk_level(),
    score: float(),
    factors: [map()],
    confidence: float(),
    time_to_bifurcation: pos_integer() | :unknown,
    trend: :increasing | :decreasing | :stable | :volatile
  }

  @typedoc "Intervention recommendation"
  @type intervention :: %{
    type: atom(),
    priority: :immediate | :urgent | :normal | :optional,
    description: String.t(),
    rationale: String.t(),
    expected_effect: String.t(),
    implementation_complexity: :low | :medium | :high,
    time_window: pos_integer() | :immediate,
    success_probability: float()
  }

  @typedoc "Alert configuration"
  @type alert_config :: %{
    risk_thresholds: map(),
    escalation_rules: [map()],
    notification_channels: [atom()],
    suppression_rules: [map()],
    alert_cooldown: pos_integer()
  }

  @typedoc "Alert event"
  @type alert :: %{
    alert_id: String.t(),
    level: risk_level(),
    bifurcation_type: Types.bifurcation_type(),
    timestamp: DateTime.t(),
    source_detection: map(),
    risk_assessment: risk_assessment(),
    recommendations: [intervention()],
    alert_config: alert_config(),
    escalation_level: non_neg_integer()
  }

  # Risk assessment weights for different bifurcation types
  @bifurcation_risk_weights %{
    :none => 0.0,
    :unknown => 0.3,
    :saddle_node => 0.7,
    :pitchfork => 0.6,
    :hopf => 0.8,
    :period_doubling => 0.9,
    :crisis => 1.0,
    :boundary_crisis => 0.95,
    :interior_crisis => 0.85
  }

  # Default risk thresholds
  @default_risk_thresholds %{
    low: 0.2,
    medium: 0.4,
    high: 0.7,
    critical: 0.9
  }

  @doc """
  Assess risk level for a bifurcation detection result.

  Analyzes the detection result and system context to determine
  the overall risk level and provide detailed risk factors.

  ## Options

  - `:system_context` - Additional system context for risk assessment
  - `:risk_weights` - Custom risk weights for factors
  - `:time_horizon` - Time horizon for risk assessment (seconds)

  ## Examples

      detection = %{
        bifurcation_type: :hopf,
        confidence: 0.85,
        evidence: %{...}
      }

      risk = PrismaticBifurcation.Alerting.assess_risk(detection,
        system_context: %{criticality: :high, users_affected: 10000}
      )

  """
  @spec assess_risk(Detection.result(), keyword()) :: risk_assessment()
  @doc """
  Executes assess risk.

iex> PrismaticBifurcation.Alerting.assess_risk(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Alerting.assess_risk(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Alerting.assess_risk(arg_3, arg_3)
    result
  """
  def assess_risk(detection_result, opts \\ []) do
    system_context = Keyword.get(opts, :system_context, %{})
    _risk_weights = Keyword.get(opts, :risk_weights, %{})
    time_horizon = Keyword.get(opts, :time_horizon, 3600)

    # Calculate base risk score
    base_risk = calculate_base_risk(detection_result)

    # Apply context modifiers
    context_modifiers = calculate_context_modifiers(system_context)

    # Compute final risk score
    final_score = apply_risk_modifiers(base_risk, context_modifiers)

    # Determine risk level
    risk_level = determine_risk_level(final_score)

    # Estimate time to bifurcation
    time_to_bifurcation = estimate_time_to_bifurcation(detection_result, time_horizon)

    # Analyze risk trend
    trend = analyze_risk_trend(detection_result)

    # Extract risk factors
    factors = extract_risk_factors(detection_result, system_context, context_modifiers)

    %{
      level: risk_level,
      score: final_score,
      factors: factors,
      confidence: calculate_risk_confidence(detection_result, factors),
      time_to_bifurcation: time_to_bifurcation,
      trend: trend
    }
  end

  @doc """
  Recommend interventions for a detected bifurcation.

  Analyzes the bifurcation type, system context, and risk level to
  provide actionable intervention recommendations.

  ## Options

  - `:intervention_types` - Specific intervention types to consider
  - `:complexity_limit` - Maximum implementation complexity
  - `:time_constraint` - Available time for intervention

  ## Examples

      recommendations = PrismaticBifurcation.Alerting.recommend_interventions(
        detection_result, system_context,
        complexity_limit: :medium,
        time_constraint: 1800  # 30 minutes
      )

  """
  @spec recommend_interventions(Detection.result(), map(), keyword()) :: [intervention()]
  @doc """
  Executes recommend interventions.

iex> PrismaticBifurcation.Alerting.recommend_interventions(arg_1, arg_1, arg_1)
    result

iex> PrismaticBifurcation.Alerting.recommend_interventions(arg_2, arg_2, arg_2)
    result

iex> PrismaticBifurcation.Alerting.recommend_interventions(arg_3, arg_3, arg_3)
    result
  """
  def recommend_interventions(detection_result, system_context, opts \\ []) do
    intervention_types = Keyword.get(opts, :intervention_types, :all)
    complexity_limit = Keyword.get(opts, :complexity_limit, :high)
    time_constraint = Keyword.get(opts, :time_constraint, :unlimited)

    # Get base interventions for bifurcation type
    base_interventions = get_base_interventions(detection_result.bifurcation_type)

    # Filter by constraints
    filtered_interventions = base_interventions
                            |> filter_by_complexity(complexity_limit)
                            |> filter_by_time_constraint(time_constraint)
                            |> filter_by_intervention_types(intervention_types)

    # Customize for system context
    customized_interventions = customize_interventions(
      filtered_interventions,
      detection_result,
      system_context
    )

    # Prioritize interventions
    prioritize_interventions(customized_interventions, detection_result)
  end

  @doc """
  Estimate time until bifurcation occurs.

  Uses detection confidence, weak signals, and trend analysis to
  estimate how much time remains before the system transitions.

  ## Options

  - `:confidence_threshold` - Confidence threshold for estimation
  - `:signal_weight` - Weight given to weak signals

  ## Examples

      time_estimate = PrismaticBifurcation.Alerting.time_to_bifurcation(
        detection_result,
        confidence_threshold: 0.9
      )

  """
  @spec time_to_bifurcation(Detection.result(), keyword()) :: pos_integer() | :imminent | :unknown
  @doc """
  Executes time to bifurcation.

iex> PrismaticBifurcation.Alerting.time_to_bifurcation(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Alerting.time_to_bifurcation(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Alerting.time_to_bifurcation(arg_3, arg_3)
    result
  """
  def time_to_bifurcation(detection_result, opts \\ []) do
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.8)
    signal_weight = Keyword.get(opts, :signal_weight, 0.3)

    cond do
      detection_result.confidence >= confidence_threshold ->
        :imminent

      not Enum.empty?(detection_result.weak_signals) ->
        estimate_from_weak_signals(detection_result.weak_signals, signal_weight)

      detection_result.confidence > 0.5 ->
        estimate_from_confidence(detection_result.confidence)

      true ->
        :unknown
    end
  end

  @doc """
  Create an alert from detection result and risk assessment.

  Packages detection information into a structured alert suitable
  for notification and escalation systems.

  ## Examples

      alert = PrismaticBifurcation.Alerting.create_alert(
        detection_result, risk_assessment, alert_config
      )

  """
  @spec create_alert(Detection.result(), risk_assessment(), alert_config()) :: alert()
  @doc """
  Creates alert given detection result and given risk assessment and given alert config.

iex> PrismaticBifurcation.Alerting.create_alert(arg_1, arg_1, %{})
    {:ok, struct}

iex> PrismaticBifurcation.Alerting.create_alert(arg_2, arg_2, %{})
    {:ok, struct}

iex> PrismaticBifurcation.Alerting.create_alert(arg_3, arg_3, %{})
    {:ok, struct}
  """
  def create_alert(detection_result, risk_assessment, alert_config) do
    # Generate recommendations
    recommendations = recommend_interventions(detection_result, %{})

    %{
      alert_id: generate_alert_id(),
      level: risk_assessment.level,
      bifurcation_type: detection_result.bifurcation_type,
      timestamp: DateTime.utc_now(),
      source_detection: detection_result,
      risk_assessment: risk_assessment,
      recommendations: recommendations,
      alert_config: alert_config,
      escalation_level: 0
    }
  end

  @doc """
  Get default alert configuration.

  ## Examples

      config = PrismaticBifurcation.Alerting.default_alert_config()

  """
  @spec default_alert_config() :: alert_config()
  def default_alert_config do
    %{
      risk_thresholds: @default_risk_thresholds,
      escalation_rules: default_escalation_rules(),
      notification_channels: [:log, :blackboard],
      suppression_rules: [],
      alert_cooldown: 300  # 5 minutes
    }
  end

  @doc """
  Format alert for human consumption.

  Creates a readable summary of the alert for operators.

  ## Examples

      summary = PrismaticBifurcation.Alerting.format_alert_summary(alert)

  """
  @spec format_alert_summary(alert()) :: String.t()
  @doc """
  Executes format alert summary.

iex> PrismaticBifurcation.Alerting.format_alert_summary(arg_1)
    result

iex> PrismaticBifurcation.Alerting.format_alert_summary(arg_2)
    result

iex> PrismaticBifurcation.Alerting.format_alert_summary(arg_3)
    result
  """
  def format_alert_summary(alert) do
    time_str = DateTime.to_string(alert.timestamp)
    confidence = alert.source_detection.confidence

    base_summary = """
    BIFURCATION ALERT [#{String.upcase(to_string(alert.level))}]
    Time: #{time_str}
    Type: #{alert.bifurcation_type}
    Confidence: #{Float.round(confidence * 100, 1)}%
    Risk Score: #{Float.round(alert.risk_assessment.score, 3)}
    """

    # Add time to bifurcation if available
    time_addition = case alert.risk_assessment.time_to_bifurcation do
      :unknown -> ""
      :imminent -> "\nTime to Bifurcation: IMMINENT"
      seconds -> "\nTime to Bifurcation: ~#{format_time_duration(seconds)}"
    end

    # Add top recommendation
    recommendation_addition = case alert.recommendations do
      [] -> ""
      [top_rec | _] ->
        "\nRecommended Action: #{top_rec.description}"
    end

    base_summary <> time_addition <> recommendation_addition
  end

  # Private helper functions

  @spec calculate_base_risk(Detection.result()) :: float()
  defp calculate_base_risk(detection_result) do
    type_weight = Map.get(@bifurcation_risk_weights, detection_result.bifurcation_type, 0.5)
    confidence_factor = detection_result.confidence

    # Base risk is type weight scaled by confidence
    base_risk = type_weight * confidence_factor

    # Adjust for weak signals
    weak_signal_factor = calculate_weak_signal_factor(detection_result.weak_signals)

    min(base_risk + weak_signal_factor, 1.0)
  end

  @spec calculate_weak_signal_factor([Detection.weak_signal()]) :: float()
  defp calculate_weak_signal_factor([]), do: 0.0

  defp calculate_weak_signal_factor(weak_signals) do
    # Average strength of weak signals, scaled
    count = length(weak_signals)

    avg_strength =
      weak_signals
      |> Enum.map(& &1.strength)
      |> Enum.sum()
      |> Kernel./(count)

    avg_strength * 0.2  # Weak signals add up to 20% risk
  end

  @spec calculate_context_modifiers(map()) :: map()
  defp calculate_context_modifiers(system_context) do
    %{
      criticality: get_criticality_modifier(Map.get(system_context, :criticality, :normal)),
      users_affected: get_users_affected_modifier(Map.get(system_context, :users_affected, 0)),
      system_load: get_system_load_modifier(Map.get(system_context, :system_load, 0.5)),
      business_impact: get_business_impact_modifier(Map.get(system_context, :business_impact, :low))
    }
  end

  @spec get_criticality_modifier(atom()) :: float()
  defp get_criticality_modifier(:low), do: 0.8
  defp get_criticality_modifier(:normal), do: 1.0
  defp get_criticality_modifier(:high), do: 1.3
  defp get_criticality_modifier(:critical), do: 1.5
  defp get_criticality_modifier(_), do: 1.0

  @spec get_users_affected_modifier(non_neg_integer()) :: float()
  defp get_users_affected_modifier(users) when users < 100, do: 1.0
  defp get_users_affected_modifier(users) when users < 1000, do: 1.1
  defp get_users_affected_modifier(users) when users < 10000, do: 1.2
  defp get_users_affected_modifier(_), do: 1.3

  @spec get_system_load_modifier(float()) :: float()
  defp get_system_load_modifier(load) when load < 0.5, do: 1.0
  defp get_system_load_modifier(load) when load < 0.8, do: 1.1
  defp get_system_load_modifier(_), do: 1.2

  @spec get_business_impact_modifier(atom()) :: float()
  defp get_business_impact_modifier(:low), do: 1.0
  defp get_business_impact_modifier(:medium), do: 1.2
  defp get_business_impact_modifier(:high), do: 1.4
  defp get_business_impact_modifier(:critical), do: 1.6
  defp get_business_impact_modifier(_), do: 1.0

  @spec apply_risk_modifiers(float(), map()) :: float()
  defp apply_risk_modifiers(base_risk, modifiers) do
    # Multiply all modifiers
    total_modifier = modifiers
                    |> Map.values()
                    |> Enum.reduce(1.0, &(&1 * &2))

    min(base_risk * total_modifier, 1.0)
  end

  @spec determine_risk_level(float()) :: risk_level()
  defp determine_risk_level(score) when score >= 0.9, do: :critical
  defp determine_risk_level(score) when score >= 0.7, do: :high
  defp determine_risk_level(score) when score >= 0.4, do: :medium
  defp determine_risk_level(score) when score >= 0.2, do: :low
  defp determine_risk_level(_), do: :low

  @spec estimate_time_to_bifurcation(Detection.result(), pos_integer()) :: pos_integer() | :unknown
  defp estimate_time_to_bifurcation(detection_result, time_horizon) do
    confidence = detection_result.confidence

    cond do
      confidence > 0.9 -> div(time_horizon, 20)  # Very soon
      confidence > 0.7 -> div(time_horizon, 10)  # Soon
      confidence > 0.5 -> div(time_horizon, 5)   # Medium term
      confidence > 0.3 -> div(time_horizon, 2)   # Longer term
      true -> :unknown
    end
  end

  @spec analyze_risk_trend(Detection.result()) :: atom()
  defp analyze_risk_trend(%{weak_signals: []} = _detection_result), do: :stable

  defp analyze_risk_trend(detection_result) do
    # Analyze weak signals for trend information
    weak_signals = detection_result.weak_signals
    count = length(weak_signals)

    increasing_signals =
      Enum.count(weak_signals, fn signal ->
        signal.temporal_pattern == :increasing
      end)

    if increasing_signals > count / 2 do
      :increasing
    else
      :stable
    end
  end

  @spec extract_risk_factors(Detection.result(), map(), map()) :: [map()]
  defp extract_risk_factors(detection_result, system_context, modifiers) do
    base_factors = [
      %{
        factor: :bifurcation_confidence,
        value: detection_result.confidence,
        impact: :high,
        description: "Detection confidence level"
      },
      %{
        factor: :bifurcation_type,
        value: detection_result.bifurcation_type,
        impact: get_type_impact(detection_result.bifurcation_type),
        description: "Type of bifurcation detected"
      }
    ]

    weak_signal_factors = Enum.map(detection_result.weak_signals, fn signal ->
      %{
        factor: :weak_signal,
        value: signal.strength,
        impact: get_signal_impact(signal.signal_type),
        description: "#{signal.signal_type}: #{signal.description}"
      }
    end)

    context_factors = extract_context_factors(system_context, modifiers)

    base_factors ++ weak_signal_factors ++ context_factors
  end

  @spec get_type_impact(Types.bifurcation_type()) :: atom()
  defp get_type_impact(:crisis), do: :critical
  defp get_type_impact(:hopf), do: :high
  defp get_type_impact(:period_doubling), do: :high
  defp get_type_impact(_), do: :medium

  @spec get_signal_impact(atom()) :: atom()
  defp get_signal_impact(:critical_slowing_down), do: :high
  defp get_signal_impact(:increased_variance), do: :medium
  defp get_signal_impact(_), do: :low

  @spec extract_context_factors(map(), map()) :: [map()]
  defp extract_context_factors(system_context, modifiers) do
    Enum.map(modifiers, fn {factor, modifier} ->
      %{
        factor: factor,
        value: Map.get(system_context, factor, :unknown),
        impact: if(modifier > 1.2, do: :high, else: :medium),
        description: "System context: #{factor}"
      }
    end)
  end

  @spec calculate_risk_confidence(Detection.result(), [map()]) :: float()
  defp calculate_risk_confidence(detection_result, factors) do
    # Base confidence from detection
    base_confidence = detection_result.confidence * 0.6

    # Additional confidence from number of factors
    factor_confidence = min(length(factors) / 10.0, 0.4)

    base_confidence + factor_confidence
  end

  @spec get_base_interventions(Types.bifurcation_type()) :: [intervention()]
  defp get_base_interventions(:hopf) do
    [
      %{
        type: :parameter_adjustment,
        priority: :urgent,
        description: "Adjust control parameters to move away from Hopf point",
        rationale: "Prevent onset of oscillatory behavior",
        expected_effect: "Stabilize equilibrium, prevent limit cycles",
        implementation_complexity: :medium,
        time_window: 300,
        success_probability: 0.8
      },
      %{
        type: :damping_increase,
        priority: :normal,
        description: "Increase system damping to suppress oscillations",
        rationale: "Oscillatory behavior can be controlled with damping",
        expected_effect: "Reduce amplitude of any emerging oscillations",
        implementation_complexity: :low,
        time_window: 600,
        success_probability: 0.6
      }
    ]
  end

  defp get_base_interventions(:saddle_node) do
    [
      %{
        type: :parameter_adjustment,
        priority: :immediate,
        description: "Move control parameter away from critical value",
        rationale: "Prevent fixed point collision and system state loss",
        expected_effect: "Restore stable equilibrium",
        implementation_complexity: :low,
        time_window: 180,
        success_probability: 0.9
      }
    ]
  end

  defp get_base_interventions(:crisis) do
    [
      %{
        type: :state_space_constraint,
        priority: :immediate,
        description: "Implement bounds to prevent attractor destruction",
        rationale: "Crisis bifurcations can lead to system failure",
        expected_effect: "Maintain system within safe operating region",
        implementation_complexity: :high,
        time_window: 120,
        success_probability: 0.7
      }
    ]
  end

  defp get_base_interventions(_type) do
    [
      %{
        type: :monitoring_increase,
        priority: :normal,
        description: "Increase monitoring frequency and sensitivity",
        rationale: "Better tracking of system evolution",
        expected_effect: "Earlier detection of changes",
        implementation_complexity: :low,
        time_window: 1800,
        success_probability: 0.5
      }
    ]
  end

  @spec filter_by_complexity([intervention()], atom()) :: [intervention()]
  defp filter_by_complexity(interventions, :low) do
    Enum.filter(interventions, &(&1.implementation_complexity == :low))
  end
  defp filter_by_complexity(interventions, :medium) do
    Enum.filter(interventions, &(&1.implementation_complexity in [:low, :medium]))
  end
  defp filter_by_complexity(interventions, :high), do: interventions

  @spec filter_by_time_constraint([intervention()], pos_integer() | :unlimited) :: [intervention()]
  defp filter_by_time_constraint(interventions, :unlimited), do: interventions
  defp filter_by_time_constraint(interventions, time_available) do
    Enum.filter(interventions, fn intervention ->
      intervention.time_window == :immediate or intervention.time_window <= time_available
    end)
  end

  @spec filter_by_intervention_types([intervention()], [atom()] | :all) :: [intervention()]
  defp filter_by_intervention_types(interventions, :all), do: interventions
  defp filter_by_intervention_types(interventions, types) do
    Enum.filter(interventions, &(&1.type in types))
  end

  @spec customize_interventions([intervention()], Detection.result(), map()) :: [intervention()]
  defp customize_interventions(interventions, _detection_result, _system_context) do
    # Placeholder for intervention customization
    interventions
  end

  @spec prioritize_interventions([intervention()], Detection.result()) :: [intervention()]
  defp prioritize_interventions(interventions, detection_result) do
    # Sort by priority and success probability
    Enum.sort_by(interventions, fn intervention ->
      priority_score = case intervention.priority do
        :immediate -> 4
        :urgent -> 3
        :normal -> 2
        :optional -> 1
      end

      confidence_factor = detection_result.confidence

      # Higher score = higher priority
      priority_score + intervention.success_probability * confidence_factor
    end, :desc)
  end

  @spec estimate_from_weak_signals([Detection.weak_signal()], float()) :: pos_integer()
  defp estimate_from_weak_signals(weak_signals, weight) do
    avg_strength = weak_signals
                  |> Enum.map(& &1.strength)
                  |> Enum.sum()
                  |> Kernel./(length(weak_signals))

    # Higher strength = less time
    base_time = 3600  # 1 hour
    reduction_factor = avg_strength * weight
    round(base_time * (1.0 - reduction_factor))
  end

  @spec estimate_from_confidence(float()) :: pos_integer()
  defp estimate_from_confidence(confidence) do
    # Higher confidence = less time
    base_time = 7200  # 2 hours
    round(base_time * (1.0 - confidence))
  end

  @spec default_escalation_rules() :: [map()]
  defp default_escalation_rules do
    [
      %{
        condition: :no_response_in,
        time_minutes: 15,
        escalate_to: :supervisor
      },
      %{
        condition: :risk_level,
        threshold: :critical,
        escalate_to: :emergency_team
      }
    ]
  end

  @spec generate_alert_id() :: String.t()
  defp generate_alert_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "alert_#{timestamp}_#{random}"
  end

  @spec format_time_duration(pos_integer()) :: String.t()
  defp format_time_duration(seconds) when seconds < 60 do
    "#{seconds}s"
  end
  defp format_time_duration(seconds) when seconds < 3600 do
    minutes = div(seconds, 60)
    "#{minutes}m"
  end
  defp format_time_duration(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end
end