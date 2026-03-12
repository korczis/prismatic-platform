defmodule PrismaticWeb.API.EvolutionView do
  @moduledoc """
  JSON views for Evolution & Fitness Score API responses
  """

  use PrismaticWeb, :view

  def render("fitness.json", %{data: data}) do
    %{
      status: "success",
      data: %{
        score: data.score,
        generation: data.generation,
        classification: data.classification,
        classification_details: enhance_classification(data.classification, data.score),
        components: enhance_fitness_components(data.components),
        thresholds: data.thresholds,
        last_calculation: data.last_calculation,
        trend: data.trend,
        quality_gates_status: data.quality_gates_status,
        insights: generate_fitness_insights(data),
        recommendations: generate_fitness_recommendations(data)
      }
    }
  end

  def render("history.json", %{data: data}) do
    %{
      status: "success",
      data: %{
        generations: enhance_generation_data(data.generations),
        statistics: data.statistics,
        progression_analysis: data.progression_analysis,
        timestamp: data.timestamp,
        evolutionary_patterns: analyze_evolutionary_patterns(data.generations),
        milestones: identify_evolution_milestones(data.generations)
      }
    }
  end

  def render("components.json", %{data: data}) do
    %{
      status: "success",
      data: %{
        components: enhance_component_breakdown(data.components),
        weights: data.weights,
        scoring_methodology: data.scoring_methodology,
        last_updated: data.last_updated,
        component_health: assess_overall_component_health(data.components),
        optimization_opportunities: identify_optimization_opportunities(data.components)
      }
    }
  end

  def render("seadf.json", %{data: data}) do
    %{
      status: "success",
      data: %{
        overall_health: data.overall_health,
        health_grade: grade_seadf_health(data.overall_health),
        subsystems: enhance_seadf_subsystems(data.subsystems),
        active_processes: data.active_processes,
        last_evolution_cycle: data.last_evolution_cycle,
        next_scheduled_cycle: data.next_scheduled_cycle,
        statistics: data.statistics,
        timestamp: data.timestamp,
        framework_efficiency: calculate_framework_efficiency(data),
        evolution_readiness: assess_evolution_readiness(data)
      }
    }
  end

  def render("trends.json", %{data: data}) do
    %{
      status: "success",
      data: %{
        timeframe: data.timeframe,
        data_points: data.data_points,
        trend_analysis: enhance_trend_analysis(data.trend_analysis),
        statistical_indicators: data.statistical_indicators,
        forecast: Map.get(data, :forecast, %{}),
        timestamp: data.timestamp,
        trend_strength: assess_trend_strength(data.trend_analysis),
        evolutionary_velocity: calculate_evolutionary_velocity(data),
        pattern_recognition: identify_evolution_patterns(data)
      }
    }
  end

  # Private helper functions for data enhancement

  defp enhance_classification(classification, score) do
    %{
      level: classification,
      description: get_classification_description(classification),
      score_range: get_classification_range(classification),
      current_score: score,
      distance_to_next: calculate_distance_to_next_level(classification, score),
      achievements: get_classification_achievements(classification)
    }
  end

  defp get_classification_description("apex"), do: "Peak evolutionary performance - all systems optimized"
  defp get_classification_description("healthy"), do: "Strong performance with minor optimization opportunities"
  defp get_classification_description("warning"), do: "Performance concerns requiring attention"
  defp get_classification_description("critical"), do: "Critical issues requiring immediate intervention"

  defp get_classification_range("apex"), do: %{min: 0.99, max: 1.0}
  defp get_classification_range("healthy"), do: %{min: 0.95, max: 0.99}
  defp get_classification_range("warning"), do: %{min: 0.90, max: 0.95}
  defp get_classification_range("critical"), do: %{min: 0.0, max: 0.90}

  defp calculate_distance_to_next_level("critical", score), do: Float.round(0.90 - score, 4)
  defp calculate_distance_to_next_level("warning", score), do: Float.round(0.95 - score, 4)
  defp calculate_distance_to_next_level("healthy", score), do: Float.round(0.99 - score, 4)
  defp calculate_distance_to_next_level("apex", _score), do: 0.0

  defp get_classification_achievements("apex") do
    ["Perfect Quality Score", "Zero Quality Debt", "Apex Fitness Achieved", "Evolution Leader"]
  end

  defp get_classification_achievements("healthy") do
    ["Quality Standards Met", "Stable Evolution", "Performance Optimized"]
  end

  defp get_classification_achievements("warning") do
    ["Basic Quality Maintained", "Evolution in Progress"]
  end

  defp get_classification_achievements("critical"), do: []

  defp enhance_fitness_components(components) do
    Map.new(components, fn {component_name, component_data} ->
      {component_name,
       Map.merge(component_data, %{
         performance_grade: grade_component_performance(component_data.score),
         improvement_potential: calculate_improvement_potential(component_data),
         priority_level: determine_component_priority(component_data),
         health_indicator: assess_component_health_indicator(component_data)
       })}
    end)
  end

  defp grade_component_performance(score) when score >= 98, do: "A+"
  defp grade_component_performance(score) when score >= 95, do: "A"
  defp grade_component_performance(score) when score >= 90, do: "B"
  defp grade_component_performance(score) when score >= 85, do: "C"
  defp grade_component_performance(_), do: "D"

  defp calculate_improvement_potential(component_data) do
    current_score = component_data.score
    max_possible = 100.0
    potential = max_possible - current_score

    cond do
      potential <= 2 -> "minimal"
      potential <= 5 -> "low"
      potential <= 10 -> "moderate"
      potential <= 20 -> "high"
      true -> "significant"
    end
  end

  defp determine_component_priority(component_data) do
    score = component_data.score
    trend = Map.get(component_data, :trend, "stable")

    case {score, trend} do
      {s, "declining"} when s < 90 -> "critical"
      {s, _} when s < 85 -> "high"
      {s, "declining"} when s < 95 -> "medium"
      {s, _} when s < 90 -> "medium"
      _ -> "low"
    end
  end

  defp assess_component_health_indicator(component_data) do
    score = component_data.score
    trend = Map.get(component_data, :trend, "stable")

    case {score, trend} do
      {s, "improving"} when s >= 95 -> "🟢"
      {s, "stable"} when s >= 95 -> "🟢"
      {s, "improving"} when s >= 90 -> "🟡"
      {s, "stable"} when s >= 90 -> "🟡"
      {s, "declining"} when s >= 95 -> "🟡"
      {_, "declining"} -> "🔴"
      _ -> "🔴"
    end
  end

  defp enhance_generation_data(generations) do
    Enum.map(generations, fn generation ->
      Map.merge(generation, %{
        performance_grade: grade_generation_performance(generation.fitness_score),
        evolution_impact: assess_evolution_impact(generation),
        milestone_achieved: check_milestone_achievement(generation),
        quality_delta: calculate_quality_delta(generation)
      })
    end)
  end

  defp grade_generation_performance(score) when score >= 0.995, do: "Exceptional"
  defp grade_generation_performance(score) when score >= 0.99, do: "Excellent"
  defp grade_generation_performance(score) when score >= 0.95, do: "Good"
  defp grade_generation_performance(score) when score >= 0.90, do: "Satisfactory"
  defp grade_generation_performance(_), do: "Needs Improvement"

  defp assess_evolution_impact(generation) do
    improvements = Map.get(generation, :improvements, [])
    duration = Map.get(generation, :duration_seconds, 0)

    # Improvements per hour
    impact_score = length(improvements) / max(1, duration / 3600)

    cond do
      impact_score > 10 -> "transformational"
      impact_score > 5 -> "significant"
      impact_score > 2 -> "moderate"
      impact_score > 0 -> "incremental"
      true -> "maintenance"
    end
  end

  defp check_milestone_achievement(generation) do
    score = generation.fitness_score

    cond do
      score >= 0.9995 -> "apex_achievement"
      score >= 0.995 -> "excellence_threshold"
      score >= 0.99 -> "quality_pinnacle"
      score >= 0.95 -> "stability_milestone"
      true -> nil
    end
  end

  defp calculate_quality_delta(_generation) do
    # This would calculate change from previous generation in real implementation
    # For now, return a simulated delta
    %{
      fitness_change: 0.0001,
      component_improvements: 3,
      quality_debt_reduction: 0.2
    }
  end

  defp enhance_component_breakdown(components) do
    Map.new(components, fn {component_name, component_data} ->
      enhanced_data =
        Map.merge(component_data, %{
          contribution_percentage: calculate_component_contribution(component_data, components),
          optimization_score: assess_optimization_score(component_data),
          dependency_health: assess_dependency_health(component_name),
          improvement_roadmap: generate_improvement_roadmap(component_data)
        })

      {component_name, enhanced_data}
    end)
  end

  defp calculate_component_contribution(component_data, all_components) do
    weight = Map.get(component_data, :weight, 1.0)
    score = Map.get(component_data, :score, 0.0)

    total_weighted_score =
      Enum.sum(
        Enum.map(all_components, fn {_name, data} ->
          Map.get(data, :weight, 1.0) * Map.get(data, :score, 0.0)
        end)
      )

    if total_weighted_score > 0 do
      Float.round(weight * score / total_weighted_score * 100, 2)
    else
      0.0
    end
  end

  defp assess_optimization_score(component_data) do
    score = Map.get(component_data, :score, 0.0)
    trend = Map.get(component_data, :trend, "stable")

    # Room for improvement
    base_optimization = (100 - score) / 100

    trend_multiplier =
      case trend do
        "improving" -> 0.8
        "stable" -> 1.0
        "declining" -> 1.5
        _ -> 1.0
      end

    Float.round(base_optimization * trend_multiplier, 3)
  end

  defp assess_dependency_health(component_name) do
    # Simplified dependency health assessment
    case component_name do
      :quality_gates -> "excellent"
      :test_coverage -> "good"
      :documentation -> "good"
      :security_compliance -> "excellent"
      :architectural_integrity -> "good"
      :agent_compliance -> "good"
      :performance_metrics -> "fair"
      _ -> "unknown"
    end
  end

  defp generate_improvement_roadmap(component_data) do
    score = Map.get(component_data, :score, 0.0)

    cond do
      score >= 98 -> ["Maintain current excellence", "Monitor for regressions"]
      score >= 95 -> ["Fine-tune optimization", "Implement advanced monitoring"]
      score >= 90 -> ["Address performance gaps", "Enhance automation"]
      score >= 85 -> ["Implement quality improvements", "Increase test coverage"]
      true -> ["Critical remediation required", "Immediate attention needed"]
    end
  end

  defp enhance_seadf_subsystems(subsystems) do
    Map.new(subsystems, fn {subsystem_name, subsystem_data} ->
      enhanced_data =
        Map.merge(subsystem_data, %{
          performance_grade: grade_subsystem_performance(subsystem_data),
          efficiency_rating: calculate_efficiency_rating(subsystem_data),
          stability_indicator: assess_stability_indicator(subsystem_data),
          evolution_readiness: assess_subsystem_evolution_readiness(subsystem_data)
        })

      {subsystem_name, enhanced_data}
    end)
  end

  defp grade_subsystem_performance(subsystem_data) do
    health_score = Map.get(subsystem_data, :health_score, 0.0)
    status = Map.get(subsystem_data, :status, "unknown")

    case {status, health_score} do
      {"active", score} when score >= 95 -> "A+"
      {"active", score} when score >= 90 -> "A"
      {"active", score} when score >= 85 -> "B"
      {"active", score} when score >= 80 -> "C"
      {"degraded", _} -> "D"
      {"error", _} -> "F"
      _ -> "Unknown"
    end
  end

  defp calculate_efficiency_rating(subsystem_data) do
    health_score = Map.get(subsystem_data, :health_score, 0.0)
    error_count = Map.get(subsystem_data, :error_count, 0)

    efficiency = health_score / 100.0 * (1.0 - min(error_count / 10.0, 0.5))
    Float.round(efficiency, 3)
  end

  defp assess_stability_indicator(subsystem_data) do
    error_count = Map.get(subsystem_data, :error_count, 0)
    status = Map.get(subsystem_data, :status, "unknown")

    case {status, error_count} do
      {"active", 0} -> "🟢 Stable"
      {"active", n} when n <= 2 -> "🟡 Minor Issues"
      {"active", _} -> "🟠 Unstable"
      {"degraded", _} -> "🔴 Critical"
      {"error", _} -> "💀 Failed"
      _ -> "❓ Unknown"
    end
  end

  defp assess_subsystem_evolution_readiness(subsystem_data) do
    health_score = Map.get(subsystem_data, :health_score, 0.0)
    active_tasks = length(Map.get(subsystem_data, :active_tasks, []))

    cond do
      health_score >= 95 and active_tasks == 0 -> "ready"
      health_score >= 90 and active_tasks <= 1 -> "mostly_ready"
      health_score >= 85 -> "preparation_needed"
      true -> "not_ready"
    end
  end

  defp enhance_trend_analysis(trend_analysis) do
    Map.merge(trend_analysis, %{
      direction_strength: assess_direction_strength(trend_analysis),
      predictability: assess_trend_predictability(trend_analysis),
      sustainability: assess_trend_sustainability(trend_analysis),
      intervention_recommendations: generate_trend_interventions(trend_analysis)
    })
  end

  defp assess_direction_strength(trend_analysis) do
    direction = Map.get(trend_analysis, :overall_direction, "stable")
    correlation = Map.get(trend_analysis, :correlation_strength, 0.0)

    case {direction, correlation} do
      {_, corr} when corr >= 0.8 -> "very_strong"
      {_, corr} when corr >= 0.6 -> "strong"
      {_, corr} when corr >= 0.4 -> "moderate"
      {_, corr} when corr >= 0.2 -> "weak"
      _ -> "negligible"
    end
  end

  defp assess_trend_predictability(trend_analysis) do
    volatility = Map.get(trend_analysis, :volatility, 0.0)
    stability_index = Map.get(trend_analysis, :stability_index, 0.0)

    predictability_score = stability_index * (1.0 - min(volatility, 1.0))

    cond do
      predictability_score >= 0.8 -> "highly_predictable"
      predictability_score >= 0.6 -> "predictable"
      predictability_score >= 0.4 -> "moderately_predictable"
      true -> "unpredictable"
    end
  end

  defp assess_trend_sustainability(trend_analysis) do
    direction = Map.get(trend_analysis, :overall_direction, "stable")
    growth_rate = Map.get(trend_analysis, :growth_rate, 0.0)

    case {direction, abs(growth_rate)} do
      {"consistently_improving", rate} when rate > 0 and rate < 5 -> "sustainable"
      {"consistently_improving", rate} when rate >= 5 -> "unsustainable_pace"
      {"improving_then_stable", _} -> "transitioning"
      {"stable", _} -> "sustainable"
      {"declining", _} -> "requires_intervention"
      _ -> "uncertain"
    end
  end

  defp generate_trend_interventions(trend_analysis) do
    direction = Map.get(trend_analysis, :overall_direction, "stable")
    volatility = Map.get(trend_analysis, :volatility, 0.0)

    base_interventions = []

    interventions =
      case direction do
        "declining" ->
          ["Implement immediate quality recovery measures", "Identify root causes of decline"] ++ base_interventions

        "consistently_improving" when volatility > 0.5 ->
          ["Stabilize improvement processes", "Reduce process variability"] ++ base_interventions

        "stable" ->
          ["Maintain current performance", "Identify optimization opportunities"] ++ base_interventions

        _ ->
          ["Continue monitoring trends", "Adjust strategies as needed"] ++ base_interventions
      end

    interventions
  end

  # Additional analysis functions

  defp generate_fitness_insights(data) do
    score = data.score
    classification = data.classification
    trend = data.trend

    %{
      primary_insight: generate_primary_insight(score, classification, trend),
      strengths: identify_fitness_strengths(data.components),
      opportunities: identify_fitness_opportunities(data.components),
      risk_factors: assess_fitness_risks(data)
    }
  end

  defp generate_primary_insight(_score, "apex", "improving") do
    "Platform achieving exceptional evolutionary performance with continued improvement trajectory"
  end

  defp generate_primary_insight(score, "apex", trend) when trend != "declining" do
    "Platform maintains apex fitness level (#{score}) - monitoring for sustained excellence"
  end

  defp generate_primary_insight(_score, "healthy", "improving") do
    "Strong evolutionary performance with positive momentum toward apex achievement"
  end

  defp generate_primary_insight(score, classification, trend) do
    "Current fitness: #{score} (#{classification}) with #{trend} trend - optimization opportunities identified"
  end

  defp identify_fitness_strengths(components) do
    components
    |> Enum.filter(fn {_name, data} -> Map.get(data, :score, 0) >= 95 end)
    |> Enum.map(fn {name, data} ->
      "#{name}: #{Map.get(data, :score, 0)}% (#{Map.get(data, :status, "unknown")})"
    end)
    |> Enum.take(3)
  end

  defp identify_fitness_opportunities(components) do
    components
    |> Enum.filter(fn {_name, data} -> Map.get(data, :score, 0) < 95 end)
    |> Enum.sort_by(fn {_name, data} -> Map.get(data, :score, 0) end)
    |> Enum.map(fn {name, data} ->
      "#{name}: #{Map.get(data, :score, 0)}% - #{calculate_improvement_potential(data)} improvement potential"
    end)
    |> Enum.take(2)
  end

  defp assess_fitness_risks(data) do
    risks = []

    # Check for declining trend
    risks =
      if data.trend == "declining" do
        ["Declining fitness trend detected - requires immediate attention"] ++ risks
      else
        risks
      end

    # Check quality gates
    risks =
      if data.quality_gates_status == "failing" do
        ["Quality gates failing - blocking evolution progress"] ++ risks
      else
        risks
      end

    # Check for low component scores
    low_scores =
      Enum.count(data.components, fn {_name, comp_data} ->
        Map.get(comp_data, :score, 100) < 90
      end)

    risks =
      if low_scores > 2 do
        ["Multiple components below 90% threshold"] ++ risks
      else
        risks
      end

    if length(risks) == 0, do: ["No significant risks identified"], else: risks
  end

  defp generate_fitness_recommendations(data) do
    recommendations = []

    # Based on classification
    recommendations =
      case data.classification do
        "apex" -> ["Maintain excellence through continuous monitoring"] ++ recommendations
        "healthy" -> ["Focus on achieving apex status", "Optimize lowest-performing components"] ++ recommendations
        "warning" -> ["Immediate attention to quality gates", "Implement recovery plan"] ++ recommendations
        "critical" -> ["Emergency intervention required", "Halt non-essential evolution"] ++ recommendations
        _ -> recommendations
      end

    # Based on trend
    recommendations =
      case data.trend do
        "declining" -> ["Investigate root causes of decline", "Implement corrective measures"] ++ recommendations
        "stable" -> ["Identify improvement opportunities", "Plan next evolution cycle"] ++ recommendations
        "improving" -> ["Continue current optimization strategies"] ++ recommendations
        _ -> recommendations
      end

    Enum.take(recommendations, 3)
  end

  # Helper functions for various assessments

  defp assess_overall_component_health(components) do
    scores = Enum.map(components, fn {_name, data} -> Map.get(data, :score, 0) end)

    if length(scores) > 0 do
      avg_score = Enum.sum(scores) / length(scores)

      %{
        average_score: Float.round(avg_score, 2),
        components_above_95: Enum.count(scores, &(&1 >= 95)),
        components_below_90: Enum.count(scores, &(&1 < 90)),
        overall_grade: grade_component_performance(avg_score),
        balance_score: calculate_component_balance_score(scores)
      }
    else
      %{average_score: 0, components_above_95: 0, components_below_90: 0, overall_grade: "F", balance_score: 0}
    end
  end

  defp calculate_component_balance_score(scores) when length(scores) > 1 do
    mean = Enum.sum(scores) / length(scores)
    variance = Enum.sum(Enum.map(scores, fn score -> :math.pow(score - mean, 2) end)) / length(scores)
    # Lower variance = better balance
    Float.round(max(0.0, 1.0 - variance / 100), 3)
  end

  defp calculate_component_balance_score(_), do: 1.0

  defp identify_optimization_opportunities(components) do
    components
    |> Enum.filter(fn {_name, data} -> Map.get(data, :score, 0) < 95 end)
    |> Enum.sort_by(fn {_name, data} -> Map.get(data, :score, 0) end)
    |> Enum.map(fn {name, data} ->
      %{
        component: name,
        current_score: Map.get(data, :score, 0),
        potential_improvement: 95 - Map.get(data, :score, 0),
        priority: determine_component_priority(data),
        estimated_effort: estimate_optimization_effort(data)
      }
    end)
    |> Enum.take(5)
  end

  defp estimate_optimization_effort(component_data) do
    score = Map.get(component_data, :score, 0)
    trend = Map.get(component_data, :trend, "stable")

    base_effort =
      case score do
        s when s >= 90 -> "low"
        s when s >= 85 -> "medium"
        s when s >= 80 -> "high"
        _ -> "very_high"
      end

    case {base_effort, trend} do
      {"low", "improving"} -> "minimal"
      {"medium", "declining"} -> "high"
      {"high", "declining"} -> "very_high"
      {effort, _} -> effort
    end
  end

  defp grade_seadf_health("healthy"), do: "A"
  defp grade_seadf_health("degraded"), do: "C"
  defp grade_seadf_health("error"), do: "F"
  defp grade_seadf_health(_), do: "B"

  defp calculate_framework_efficiency(data) do
    subsystems = Map.get(data, :subsystems, %{})

    if map_size(subsystems) > 0 do
      health_scores =
        Enum.map(subsystems, fn {_name, sys_data} ->
          Map.get(sys_data, :health_score, 0.0)
        end)

      avg_health = Enum.sum(health_scores) / length(health_scores)

      active_subsystems =
        Enum.count(subsystems, fn {_name, sys_data} ->
          Map.get(sys_data, :status) == "active"
        end)

      %{
        average_health: Float.round(avg_health, 2),
        active_percentage: Float.round(active_subsystems / map_size(subsystems) * 100, 1),
        overall_efficiency: Float.round(avg_health * active_subsystems / map_size(subsystems) / 100, 3)
      }
    else
      %{average_health: 0, active_percentage: 0, overall_efficiency: 0}
    end
  end

  defp assess_evolution_readiness(data) do
    subsystem_readiness =
      data.subsystems
      |> Enum.map(fn {_name, sys_data} -> assess_subsystem_evolution_readiness(sys_data) end)
      |> Enum.frequencies()

    ready_count = Map.get(subsystem_readiness, "ready", 0)
    total_count = map_size(data.subsystems)

    readiness_percentage =
      if total_count > 0 do
        Float.round(ready_count / total_count * 100, 1)
      else
        0.0
      end

    %{
      readiness_percentage: readiness_percentage,
      ready_subsystems: ready_count,
      total_subsystems: total_count,
      readiness_status: classify_readiness_status(readiness_percentage),
      blocking_issues: identify_readiness_blockers(data.subsystems)
    }
  end

  defp classify_readiness_status(percentage) when percentage >= 90, do: "fully_ready"
  defp classify_readiness_status(percentage) when percentage >= 75, do: "mostly_ready"
  defp classify_readiness_status(percentage) when percentage >= 50, do: "partially_ready"
  defp classify_readiness_status(_), do: "not_ready"

  defp identify_readiness_blockers(subsystems) do
    subsystems
    |> Enum.filter(fn {_name, sys_data} ->
      assess_subsystem_evolution_readiness(sys_data) == "not_ready"
    end)
    |> Enum.map(fn {name, sys_data} ->
      %{
        subsystem: name,
        status: Map.get(sys_data, :status),
        health_score: Map.get(sys_data, :health_score, 0),
        error_count: Map.get(sys_data, :error_count, 0)
      }
    end)
  end

  defp assess_trend_strength(trend_analysis) do
    direction = Map.get(trend_analysis, :overall_direction, "stable")
    correlation = Map.get(trend_analysis, :correlation_strength, 0.0)
    volatility = Map.get(trend_analysis, :volatility, 0.0)

    strength_score = correlation * (1.0 - min(volatility, 1.0))

    %{
      direction: direction,
      strength_score: Float.round(strength_score, 3),
      strength_classification: assess_direction_strength(trend_analysis),
      confidence_level: calculate_trend_confidence(correlation, volatility)
    }
  end

  defp calculate_trend_confidence(correlation, volatility) when correlation >= 0.8 and volatility <= 0.2, do: "high"
  defp calculate_trend_confidence(correlation, volatility) when correlation >= 0.6 and volatility <= 0.4, do: "medium"
  defp calculate_trend_confidence(correlation, _volatility) when correlation >= 0.4, do: "low"
  defp calculate_trend_confidence(_, _), do: "very_low"

  defp calculate_evolutionary_velocity(data) do
    data_points = Map.get(data, :data_points, 0)
    timeframe = Map.get(data, :timeframe, "30d")

    # Extract days from timeframe
    days =
      case timeframe do
        "7d" -> 7
        "30d" -> 30
        "90d" -> 90
        "1y" -> 365
        _ -> 30
      end

    %{
      data_density: Float.round(data_points / days, 2),
      evolution_frequency: calculate_evolution_frequency(data_points, days),
      velocity_classification: classify_evolution_velocity(data_points, days)
    }
  end

  defp calculate_evolution_frequency(data_points, days) when data_points > 0 do
    # Days per evolution event
    Float.round(days / data_points, 2)
  end

  defp calculate_evolution_frequency(_, _), do: 0.0

  defp classify_evolution_velocity(data_points, days) do
    frequency = if data_points > 0, do: days / data_points, else: Float.max_finite()

    cond do
      frequency <= 1 -> "very_high"
      frequency <= 3 -> "high"
      frequency <= 7 -> "moderate"
      frequency <= 14 -> "low"
      true -> "very_low"
    end
  end

  defp identify_evolution_patterns(data) do
    trend_analysis = Map.get(data, :trend_analysis, %{})

    %{
      dominant_pattern: Map.get(trend_analysis, :overall_direction, "stable"),
      pattern_strength: Map.get(trend_analysis, :correlation_strength, 0.0),
      volatility_level: classify_volatility_level(Map.get(trend_analysis, :volatility, 0.0)),
      cyclical_behavior: detect_cyclical_behavior(data),
      anomaly_detection: detect_anomalies(data)
    }
  end

  defp classify_volatility_level(volatility) when volatility <= 0.1, do: "very_low"
  defp classify_volatility_level(volatility) when volatility <= 0.2, do: "low"
  defp classify_volatility_level(volatility) when volatility <= 0.4, do: "moderate"
  defp classify_volatility_level(volatility) when volatility <= 0.6, do: "high"
  defp classify_volatility_level(_), do: "very_high"

  defp detect_cyclical_behavior(_data) do
    # Simplified cyclical detection - in real implementation would analyze time series
    %{
      cyclical_pattern_detected: false,
      cycle_length_days: nil,
      confidence: 0.0
    }
  end

  defp detect_anomalies(_data) do
    # Simplified anomaly detection
    %{
      anomalies_detected: 0,
      last_anomaly: nil,
      anomaly_types: []
    }
  end

  defp analyze_evolutionary_patterns(generations) when length(generations) >= 3 do
    scores = Enum.map(generations, &Map.get(&1, :fitness_score, 0.0))

    %{
      improvement_consistency: calculate_improvement_consistency(scores),
      acceleration_phases: identify_acceleration_phases(scores),
      plateau_periods: identify_plateau_periods(scores),
      breakthrough_moments: identify_breakthrough_moments(generations)
    }
  end

  defp analyze_evolutionary_patterns(_), do: %{insufficient_data: true}

  defp calculate_improvement_consistency(scores) when length(scores) >= 2 do
    improvements =
      scores
      |> Enum.drop(1)
      |> Enum.zip(scores)
      |> Enum.map(fn {curr, prev} -> curr - prev end)

    positive_improvements = Enum.count(improvements, &(&1 > 0))
    consistency = positive_improvements / length(improvements)

    Float.round(consistency, 3)
  end

  defp calculate_improvement_consistency(_), do: 0.0

  defp identify_acceleration_phases(scores) when length(scores) >= 3 do
    # Identify periods of increasing improvement rate
    accelerations = []
    # Simplified implementation
    if length(scores) >= 3 do
      recent_improvement = List.last(scores) - Enum.at(scores, -2)
      previous_improvement = Enum.at(scores, -2) - Enum.at(scores, -3)

      if recent_improvement > previous_improvement * 1.5 do
        [%{period: "recent", magnitude: recent_improvement - previous_improvement}] ++ accelerations
      else
        accelerations
      end
    else
      accelerations
    end
  end

  defp identify_acceleration_phases(_), do: []

  defp identify_plateau_periods(scores) when length(scores) >= 3 do
    # Identify periods of minimal change
    plateaus = []
    # Simplified implementation - look for consecutive small changes
    changes =
      scores
      |> Enum.drop(1)
      |> Enum.zip(scores)
      |> Enum.map(fn {curr, prev} -> abs(curr - prev) end)

    small_changes = Enum.count(changes, &(&1 < 0.001))

    if small_changes >= 2 do
      [%{duration: small_changes, stability: "high"}] ++ plateaus
    else
      plateaus
    end
  end

  defp identify_plateau_periods(_), do: []

  defp identify_breakthrough_moments(generations) when length(generations) >= 2 do
    # Identify significant jumps in fitness score
    _breakthroughs = []

    scores = Enum.map(generations, &Map.get(&1, :fitness_score, 0.0))

    improvements =
      scores
      |> Enum.drop(1)
      |> Enum.zip(scores)
      |> Enum.map(fn {curr, prev} -> curr - prev end)

    # > 0.5% improvement
    significant_improvements = Enum.filter(improvements, &(&1 > 0.005))

    Enum.map(significant_improvements, fn improvement ->
      %{
        magnitude: improvement,
        significance: classify_breakthrough_significance(improvement),
        impact: "major"
      }
    end)
  end

  defp identify_breakthrough_moments(_), do: []

  defp classify_breakthrough_significance(improvement) when improvement > 0.01, do: "transformational"
  defp classify_breakthrough_significance(improvement) when improvement > 0.005, do: "significant"
  defp classify_breakthrough_significance(_), do: "moderate"

  defp identify_evolution_milestones(generations) do
    milestones = []

    # Check for apex achievement
    milestones =
      if Enum.any?(generations, fn gen -> Map.get(gen, :fitness_score, 0.0) >= 0.99 end) do
        [%{type: "apex_achievement", description: "Reached apex fitness level"}] ++ milestones
      else
        milestones
      end

    # Check for generation milestones
    max_generation =
      case generations do
        [] -> 0
        _ -> Enum.max(Enum.map(generations, &Map.get(&1, :generation, 0)))
      end

    milestones =
      cond do
        max_generation >= 20 -> [%{type: "generation_milestone", description: "20+ generations achieved"}] ++ milestones
        max_generation >= 10 -> [%{type: "generation_milestone", description: "10+ generations achieved"}] ++ milestones
        true -> milestones
      end

    milestones
  end
end
