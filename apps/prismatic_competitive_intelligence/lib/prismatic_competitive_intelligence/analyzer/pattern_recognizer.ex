defmodule PrismaticCompetitiveIntelligence.Analyzer.PatternRecognizer do
  @moduledoc """
  Pattern recognition and behavioral analysis for competitive intelligence.

  Identifies behavioral patterns, strategic tendencies, and predictable
  responses in competitor actions and market movements.
  """

  @doc """
  Predict competitor behavior based on historical patterns and market signals.
  """
  def predict_behavior(vendor, historical_data, market_signals) do
    patterns = identify_behavioral_patterns(vendor, historical_data)
    responses = predict_market_responses(vendor, market_signals, patterns)

    %{
      behavioral_patterns: patterns,
      predicted_responses: responses,
      confidence_score: calculate_pattern_confidence(patterns)
    }
  end

  @doc """
  Identify weakness patterns across multiple competitors.
  """
  def identify_weakness_patterns(weakness_analyses) do
    %{
      common_weaknesses: identify_common_weaknesses(weakness_analyses),
      pattern_clusters: cluster_weakness_patterns(weakness_analyses),
      exploitation_difficulty: assess_exploitation_patterns(weakness_analyses)
    }
  end

  defp identify_behavioral_patterns(_vendor, _historical_data) do
    [
      %{
        pattern_type: :pricing_response,
        description: "Responds to competitor pricing within 30 days",
        frequency: 0.85,
        trigger_conditions: [:competitor_price_reduction, :market_pressure]
      },
      %{
        pattern_type: :product_launch_timing,
        description: "Major releases in Q1 and Q3",
        frequency: 0.90,
        trigger_conditions: [:quarterly_earnings, :competitive_pressure]
      },
      %{
        pattern_type: :acquisition_pattern,
        description: "Acquires complementary tech companies annually",
        frequency: 0.70,
        trigger_conditions: [:strategic_gaps, :available_funding]
      }
    ]
  end

  defp predict_market_responses(vendor, market_signals, patterns) do
    market_signals
    |> Enum.map(fn signal ->
      matching_patterns = find_matching_patterns(signal, patterns)
      generate_response_prediction(vendor, signal, matching_patterns)
    end)
    |> Enum.filter(& &1)
  end

  defp find_matching_patterns(signal, patterns) do
    Enum.filter(patterns, fn pattern ->
      Enum.any?(pattern.trigger_conditions, &signal_matches_condition(signal, &1))
    end)
  end

  defp signal_matches_condition(signal, condition) do
    # Simplified pattern matching logic
    case {signal, condition} do
      {:pricing_competition, :competitor_price_reduction} -> true
      {:feature_parity, :competitive_pressure} -> true
      {:market_consolidation, :strategic_gaps} -> true
      _ -> false
    end
  end

  defp generate_response_prediction(vendor, signal, matching_patterns) do
    if length(matching_patterns) > 0 do
      primary_pattern = hd(matching_patterns)

      %{
        vendor: vendor,
        trigger_signal: signal,
        predicted_response: primary_pattern.pattern_type,
        probability: primary_pattern.frequency,
        estimated_timeline: estimate_response_timeline(primary_pattern),
        confidence: primary_pattern.frequency
      }
    else
      nil
    end
  end

  defp estimate_response_timeline(pattern) do
    case pattern.pattern_type do
      :pricing_response -> "2-4 weeks"
      :product_launch_timing -> "3-6 months"
      :acquisition_pattern -> "6-12 months"
      _ -> "Unknown"
    end
  end

  defp calculate_pattern_confidence(patterns) do
    if length(patterns) > 0 do
      average_frequency =
        patterns |> Enum.map(& &1.frequency) |> Enum.sum() |> Kernel./(length(patterns))

      # Slight boost but cap at 1.0
      min(average_frequency * 1.1, 1.0)
    else
      0.0
    end
  end

  defp identify_common_weaknesses(weakness_analyses) do
    # Flatten all weaknesses and count occurrences
    all_weaknesses =
      weakness_analyses
      |> Enum.flat_map(fn analysis ->
        (analysis.strategic_weaknesses || []) ++
          (analysis.operational_weaknesses || []) ++
          (analysis.financial_weaknesses || [])
      end)
      |> Enum.group_by(& &1.category)
      |> Enum.map(fn {category, weaknesses} ->
        %{
          category: category,
          frequency: length(weaknesses),
          severity: calculate_average_severity(weaknesses)
        }
      end)
      # Only common weaknesses
      |> Enum.filter(&(&1.frequency > 1))
      |> Enum.sort_by(& &1.frequency, :desc)

    all_weaknesses
  end

  defp cluster_weakness_patterns(_weakness_analyses) do
    # Simplified clustering based on weakness categories
    %{
      product_related: [:product_gaps, :feature_limitations, :technology_debt],
      market_related: [:market_position, :customer_segment, :geographic_coverage],
      operational_related: [:talent_retention, :process_efficiency, :cost_structure],
      financial_related: [:burn_rate, :profitability, :funding_constraints]
    }
  end

  defp assess_exploitation_patterns(_weakness_analyses) do
    # Assess how difficult it would be to exploit common weakness patterns
    %{
      easy_targets: [:pricing_vulnerability, :feature_gaps],
      medium_targets: [:market_position_weakness, :customer_satisfaction],
      difficult_targets: [:technology_infrastructure, :organizational_culture]
    }
  end

  defp calculate_average_severity(weaknesses) do
    severity_scores =
      Enum.map(weaknesses, fn weakness ->
        case weakness.severity do
          :low -> 1
          :medium -> 2
          :high -> 3
          :critical -> 4
          _ -> 2
        end
      end)

    average_score = Enum.sum(severity_scores) / length(severity_scores)

    cond do
      average_score <= 1.5 -> :low
      average_score <= 2.5 -> :medium
      average_score <= 3.5 -> :high
      true -> :critical
    end
  end
end
