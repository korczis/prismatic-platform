defmodule Sparkline.Core.CounterfactualEngine do
  @moduledoc """
  Counterfactual Engine for "What If" Analysis - Top 2 Scenarios Only

  Implements focused counterfactual analysis for the two most impactful
  content changes: headline optimization and timing optimization.

  Features:
  - Identifies top 2 highest-impact deltas
  - Research-backed improvement multipliers
  - Deterministic delta calculations
  - P50/P75/P90 distribution comparison
  - Pure functions with no side effects

  Performance target: < 150ms per analysis
  """

  require Logger

  @performance_budget_ms 150

  # Research-backed improvement multipliers
  @headline_impact %{
    # Based on Copyblogger & ConversionXL studies
    "question_hook" => 1.23,      # 23% improvement with questions
    "number_hook" => 1.19,        # 19% improvement with numbers
    "power_words" => 1.27,         # 27% improvement with power words
    "urgency" => 1.15,             # 15% improvement with urgency
    "personalization" => 1.21,     # 21% improvement with "you/your"
    "clarity" => 1.18              # 18% improvement with clear value prop
  }

  @timing_impact %{
    # Based on Sprout Social & Buffer studies
    "instagram" => %{
      peak_hours: [11, 14, 17],    # 11am, 2pm, 5pm
      multiplier: 1.25              # 25% better at peak times
    },
    "x" => %{
      peak_hours: [9, 12, 17, 18],  # 9am, noon, 5pm, 6pm
      multiplier: 1.20               # 20% better at peak times
    },
    "twitter" => %{
      peak_hours: [9, 12, 17, 18],  # Same as X
      multiplier: 1.20
    },
    "linkedin" => %{
      peak_hours: [7, 12, 17],      # 7am, noon, 5pm
      multiplier: 1.18               # 18% better at peak times
    },
    "tiktok" => %{
      peak_hours: [6, 14, 19, 20],  # 6am, 2pm, 7pm, 8pm
      multiplier: 1.30               # 30% better at peak times
    },
    "threads" => %{
      peak_hours: [12, 17, 19],     # noon, 5pm, 7pm
      multiplier: 1.15               # 15% better at peak times
    },
    "facebook" => %{
      peak_hours: [13, 15, 16],     # 1pm, 3pm, 4pm
      multiplier: 1.10               # 10% better at peak times
    }
  }

  # Additional high-impact scenarios for future expansion
  @format_impact %{
    "video" => 1.50,               # 50% better than text-only
    "carousel" => 1.35,            # 35% better than single image
    "story" => 1.20,               # 20% better for ephemeral content
    "reel" => 1.45                 # 45% better for short-form video
  }

  @platform_selection_impact %{
    "optimal_platform" => 1.40     # 40% better on right platform
  }

  @doc """
  Analyze top 2 counterfactual scenarios for content improvement.

  ## Parameters
  - base_distribution: Current engagement distribution from CORE
  - content_features: Analyzed content features
  - platform: Target platform
  - current_time: Current posting time (hour 0-23)

  ## Returns
  Map with base scenario and top 2 counterfactual scenarios with P50/P75/P90.
  """
  @spec analyze(map(), map(), String.t(), integer()) :: map()
  def analyze(base_distribution, content_features, platform, current_time \\ nil) do
    start_time = System.monotonic_time(:millisecond)

    # Generate top 2 counterfactual scenarios
    scenarios = [
      generate_headline_scenario(base_distribution, content_features),
      generate_timing_scenario(base_distribution, platform, current_time)
    ]
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.impact_multiplier, :desc)
    |> Enum.take(2)

    # Compare distributions
    comparison = compare_distributions(base_distribution, scenarios)

    # Calculate combined scenario (both optimizations)
    combined = calculate_combined_scenario(base_distribution, scenarios)

    # Build actionable insights
    insights = generate_actionable_insights(scenarios, combined)

    # Check performance
    processing_time = System.monotonic_time(:millisecond) - start_time

    if processing_time > @performance_budget_ms do
      Logger.warning("Counterfactual analysis exceeded budget: #{processing_time}ms")
    end

    %{
      processing_time_ms: processing_time,
      base_scenario: format_base_scenario(base_distribution),
      counterfactual_scenarios: scenarios,
      combined_scenario: combined,
      distribution_comparison: comparison,
      actionable_insights: insights,
      implementation_difficulty: assess_difficulty(scenarios)
    }
  end

  @doc """
  Generate headline optimization scenario.
  """
  def generate_headline_scenario(base_distribution, content_features) do
    # Analyze current headline quality
    headline_analysis = analyze_headline(content_features)

    # Identify best improvement opportunity
    best_improvement = identify_best_headline_improvement(headline_analysis)

    if best_improvement do
      # Calculate new distribution with headline optimization
      impact_multiplier = Map.get(@headline_impact, best_improvement.type, 1.15)

      new_distribution = apply_multiplier_to_distribution(
        base_distribution.engagement_distribution,
        impact_multiplier
      )

      %{
        scenario_type: "headline_optimization",
        description: "Optimize headline with #{best_improvement.type}",
        specific_changes: best_improvement.changes,
        impact_multiplier: impact_multiplier,
        expected_improvement_pct: (impact_multiplier - 1) * 100,
        new_distribution: new_distribution,
        implementation_effort: "low",
        time_to_implement_minutes: 5,
        confidence: calculate_confidence(headline_analysis, best_improvement)
      }
    end
  end

  @doc """
  Generate timing optimization scenario.
  """
  def generate_timing_scenario(base_distribution, platform, current_time) do
    platform_timing = Map.get(@timing_impact, platform)

    if platform_timing do
      # Determine if current time is peak
      is_peak = current_time && current_time in platform_timing.peak_hours

      if not is_peak do
        # Calculate new distribution with timing optimization
        new_distribution = apply_multiplier_to_distribution(
          base_distribution.engagement_distribution,
          platform_timing.multiplier
        )

        # Find best peak hour
        best_hour = find_best_peak_hour(platform_timing.peak_hours, current_time)

        %{
          scenario_type: "timing_optimization",
          description: "Post at peak time (#{format_hour(best_hour)})",
          specific_changes: [
            "Schedule post for #{format_hour(best_hour)}",
            "Peak hours for #{platform}: #{format_hours(platform_timing.peak_hours)}"
          ],
          impact_multiplier: platform_timing.multiplier,
          expected_improvement_pct: (platform_timing.multiplier - 1) * 100,
          new_distribution: new_distribution,
          implementation_effort: "trivial",
          time_to_implement_minutes: 1,
          confidence: 0.85  # High confidence - timing data is well-researched
        }
      end
    end
  end

  # Private helper functions

  defp analyze_headline(content_features) do
    content = content_features[:content] || ""
    first_line = content |> String.split("\n") |> List.first() || ""

    %{
      has_question: String.contains?(first_line, "?"),
      has_numbers: Regex.match?(~r/\d+/, first_line),
      has_power_words: check_power_words(first_line),
      has_urgency: check_urgency_words(first_line),
      has_personalization: String.match?(first_line, ~r/\b(you|your)\b/i),
      length: String.length(first_line),
      clarity_score: assess_clarity(first_line)
    }
  end

  defp identify_best_headline_improvement(analysis) do
    improvements = []

    improvements = if not analysis.has_question do
      improvements ++ [%{
        type: "question_hook",
        changes: [
          "Start with a compelling question",
          "Example: 'Want to 10x your engagement?'"
        ]
      }]
    else
      improvements
    end

    improvements = if not analysis.has_power_words do
      improvements ++ [%{
        type: "power_words",
        changes: [
          "Add emotional power words",
          "Use: amazing, breakthrough, essential, proven"
        ]
      }]
    else
      improvements
    end

    improvements = if not analysis.has_numbers do
      improvements ++ [%{
        type: "number_hook",
        changes: [
          "Include specific numbers",
          "Example: '5 Ways to...' or '73% improvement'"
        ]
      }]
    else
      improvements
    end

    improvements = if not analysis.has_personalization do
      improvements ++ [%{
        type: "personalization",
        changes: [
          "Address reader directly with 'you/your'",
          "Make it personal and relevant"
        ]
      }]
    else
      improvements
    end

    # Return the improvement with highest impact potential
    improvements
    |> Enum.max_by(fn imp -> Map.get(@headline_impact, imp.type, 1.0) end, fn -> nil end)
  end

  defp check_power_words(text) do
    power_words = ~w(amazing breakthrough essential proven revolutionary ultimate
                     secret exclusive instant guaranteed transform powerful)

    text_lower = String.downcase(text)
    Enum.any?(power_words, &String.contains?(text_lower, &1))
  end

  defp check_urgency_words(text) do
    urgency_words = ~w(now today limited urgent deadline expires soon immediately
                       last chance final only)

    text_lower = String.downcase(text)
    Enum.any?(urgency_words, &String.contains?(text_lower, &1))
  end

  defp assess_clarity(text) do
    # Simple clarity assessment based on length and structure
    cond do
      String.length(text) > 100 -> 0.3  # Too long
      String.length(text) < 20 -> 0.4   # Too short
      String.length(text) in 40..70 -> 1.0  # Optimal
      true -> 0.7
    end
  end

  defp apply_multiplier_to_distribution(distribution, multiplier) do
    %{
      p10: Map.get(distribution, :p10, 0) * multiplier,
      p25: Map.get(distribution, :p25, 0) * multiplier,
      p50: Map.get(distribution, :p50, 0) * multiplier,
      p75: Map.get(distribution, :p75, 0) * multiplier,
      p90: Map.get(distribution, :p90, 0) * multiplier
    }
  end

  defp find_best_peak_hour(peak_hours, current_time) do
    current_time = current_time || 12  # Default to noon if not specified

    # Find the next peak hour after current time
    next_peak = Enum.find(peak_hours, fn hour -> hour > current_time end)

    # If no peak hours left today, use first peak hour tomorrow
    next_peak || List.first(peak_hours)
  end

  defp format_hour(hour) do
    cond do
      hour == 0 -> "12am"
      hour < 12 -> "#{hour}am"
      hour == 12 -> "12pm"
      true -> "#{hour - 12}pm"
    end
  end

  defp format_hours(hours) do
    hours
    |> Enum.map(&format_hour/1)
    |> Enum.join(", ")
  end

  defp calculate_confidence(analysis, improvement) do
    # Base confidence on quality of analysis and strength of improvement
    base_confidence = 0.7

    # Adjust based on clarity of improvement opportunity
    clarity_adjustment = case improvement.type do
      "power_words" when not analysis.has_power_words -> 0.15
      "question_hook" when not analysis.has_question -> 0.15
      "number_hook" when not analysis.has_numbers -> 0.10
      _ -> 0.05
    end

    min(base_confidence + clarity_adjustment, 0.95)
  end

  defp compare_distributions(base_distribution, scenarios) do
    base_dist = base_distribution.engagement_distribution

    comparisons = Enum.map(scenarios, fn scenario ->
      %{
        scenario_type: scenario.scenario_type,
        improvements: %{
          p50_increase_pct: calculate_increase(Map.get(base_dist, :p50), scenario.new_distribution.p50),
          p75_increase_pct: calculate_increase(Map.get(base_dist, :p75), scenario.new_distribution.p75),
          p90_increase_pct: calculate_increase(Map.get(base_dist, :p90), scenario.new_distribution.p90)
        },
        absolute_gains: %{
          p50_gain: scenario.new_distribution.p50 - Map.get(base_dist, :p50, 0),
          p75_gain: scenario.new_distribution.p75 - Map.get(base_dist, :p75, 0),
          p90_gain: scenario.new_distribution.p90 - Map.get(base_dist, :p90, 0)
        }
      }
    end)

    %{
      individual_scenarios: comparisons,
      best_single_scenario: Enum.max_by(comparisons, fn c ->
        c.improvements.p50_increase_pct
      end, fn -> nil end)
    }
  end

  defp calculate_increase(base, new) when is_number(base) and is_number(new) and base > 0 do
    Float.round((new - base) / base * 100, 1)
  end
  defp calculate_increase(_, _), do: 0.0

  defp calculate_combined_scenario(base_distribution, scenarios) do
    if length(scenarios) == 2 do
      # Multiply both improvements (compounding effect)
      combined_multiplier = scenarios
        |> Enum.map(& &1.impact_multiplier)
        |> Enum.reduce(1.0, &*/2)

      # Apply combined multiplier
      new_distribution = apply_multiplier_to_distribution(
        base_distribution.engagement_distribution,
        combined_multiplier
      )

      %{
        description: "Combined optimization (both improvements)",
        scenarios_combined: Enum.map(scenarios, & &1.scenario_type),
        combined_multiplier: combined_multiplier,
        expected_improvement_pct: (combined_multiplier - 1) * 100,
        new_distribution: new_distribution,
        implementation_effort: "low",
        total_time_minutes: Enum.sum(Enum.map(scenarios, & &1.time_to_implement_minutes))
      }
    end
  end

  defp format_base_scenario(base_distribution) do
    %{
      description: "Current baseline (no changes)",
      distribution: base_distribution.engagement_distribution,
      viral_probability: base_distribution.viral_probability,
      peak_window: base_distribution.peak_performance_window
    }
  end

  defp generate_actionable_insights(scenarios, combined) do
    insights = []

    # Add specific insights for each scenario
    insights = Enum.reduce(scenarios, insights, fn scenario, acc ->
      case scenario.scenario_type do
        "headline_optimization" ->
          acc ++ ["Headline optimization alone could increase engagement by #{round(scenario.expected_improvement_pct)}%"]

        "timing_optimization" ->
          acc ++ ["Posting at peak time could boost reach by #{round(scenario.expected_improvement_pct)}%"]

        _ -> acc
      end
    end)

    # Add combined insight if applicable
    insights = if combined do
      insights ++ ["Implementing both changes could yield #{round(combined.expected_improvement_pct)}% improvement"]
    else
      insights
    end

    # Add quick win recommendation
    easiest = Enum.min_by(scenarios, & &1.time_to_implement_minutes, fn -> nil end)
    insights = if easiest do
      insights ++ ["Quick win: #{easiest.description} (#{easiest.time_to_implement_minutes} min to implement)"]
    else
      insights
    end

    insights
  end

  defp assess_difficulty(scenarios) do
    total_time = scenarios
      |> Enum.map(& &1.time_to_implement_minutes)
      |> Enum.sum()

    cond do
      total_time <= 5 -> "trivial"
      total_time <= 15 -> "easy"
      total_time <= 30 -> "moderate"
      true -> "complex"
    end
  end

  @doc """
  Validate counterfactual analysis inputs.
  """
  def validate_inputs(base_distribution, content_features, platform) do
    with :ok <- validate_distribution(base_distribution),
         :ok <- validate_features(content_features),
         :ok <- validate_platform(platform) do
      :ok
    end
  end

  defp validate_distribution(%{engagement_distribution: dist}) when is_map(dist) do
    required_keys = [:p50, :p75, :p90]
    if Enum.all?(required_keys, &Map.has_key?(dist, &1)) do
      :ok
    else
      {:error, "Distribution missing required percentiles"}
    end
  end
  defp validate_distribution(_), do: {:error, "Invalid base distribution"}

  defp validate_features(features) when is_map(features), do: :ok
  defp validate_features(_), do: {:error, "Invalid content features"}

  defp validate_platform(platform) when platform in ["x", "twitter", "linkedin", "instagram", "tiktok", "threads", "facebook"], do: :ok
  defp validate_platform(_), do: {:error, "Invalid platform"}
end