defmodule SparklineWeb.UIMapper do
  @moduledoc """
  Maps analysis engine results to UI-friendly format.

  Handles the complex nested structure from CoreEngine and transforms
  it into simple, displayable data for templates.
  """

  @doc """
  Map analysis result to UI-friendly format.

  Handles both successful results and error cases gracefully.
  """
  def map_result(nil, _platform) do
    error_result("No analysis result available")
  end

  def map_result(%{error: true} = result, _platform) do
    %{
      success: false,
      error_message: Map.get(result, :message, "Analysis failed"),
      verdict: "Error",
      confidence: 0.0,
      viral_potential: 0.0,
      recommendations: []
    }
  end

  def map_result(result, platform) when is_map(result) do
    # Extract key metrics with safe defaults
    confidence = extract_confidence(result)
    viral_probability = extract_viral_probability(result)
    should_post = extract_should_post(result)

    # Get recommendations
    recommendations = extract_recommendations(result, platform)

    # Build UI result
    %{
      success: true,
      verdict: format_verdict(should_post, confidence),
      explanation: generate_explanation(result, platform),
      confidence: Float.round(confidence, 2),
      viral_potential: Float.round(viral_probability, 2),
      recommendations: recommendations,
      platform_scores: extract_platform_scores(result),
      top_counterfactuals: extract_counterfactuals(result),
      audience_archetype: extract_audience(result),
      weak_signals: extract_weak_signals(result),
      timestamp: DateTime.utc_now()
    }
  end

  def map_result(_result, _platform) do
    error_result("Invalid analysis result format")
  end

  # Private extraction helpers

  defp extract_confidence(result) do
    # Try multiple paths for confidence score
    cond do
      score = get_in(result, [:confidence_score]) -> score
      score = get_in(result, [:confidence_metrics, :overall_confidence]) -> score
      score = get_in(result, [:epistemic, :confidence]) -> score
      true -> 0.5
    end
  end

  defp extract_viral_probability(result) do
    # Extract viral probability from distribution simulation
    case get_in(result, [:distribution_simulation, :viral_probability]) do
      # Default
      nil -> 0.3
      prob when is_number(prob) -> prob
      _ -> 0.3
    end
  end

  defp extract_should_post(result) do
    # Check recommendations for posting decision
    case get_in(result, [:recommendations, :should_post]) do
      true -> true
      false -> false
      _ -> false
    end
  end

  defp format_verdict(true, confidence) when confidence >= 0.7 do
    "✅ Strong Post - High confidence"
  end

  defp format_verdict(true, confidence) when confidence >= 0.5 do
    "👍 Good to Post - Moderate confidence"
  end

  defp format_verdict(true, _confidence) do
    "🤔 Consider Posting - Low confidence"
  end

  defp format_verdict(false, confidence) when confidence < 0.3 do
    "❌ Do Not Post - Very low confidence"
  end

  defp format_verdict(false, _confidence) do
    "⚠️ Needs Improvement - Below threshold"
  end

  defp generate_explanation(result, platform) do
    # Build a human-readable explanation
    reasons = get_in(result, [:top_reasons]) || []
    weak_signals = get_in(result, [:weak_signals]) || []

    parts = []

    # Add top reasons if available
    parts =
      if Enum.any?(reasons) do
        parts ++ ["Key factors: " <> Enum.join(Enum.take(reasons, 2), "; ")]
      else
        parts
      end

    # Add platform fit
    platform_score = get_platform_score(result, platform)

    parts =
      if platform_score do
        parts ++ ["Platform fit for #{platform}: #{format_percentage(platform_score)}"]
      else
        parts
      end

    # Add warnings about weak signals
    parts =
      if Enum.any?(weak_signals) do
        parts ++ ["Note: #{Enum.count(weak_signals)} uncertainty factors detected"]
      else
        parts
      end

    Enum.join(parts, ". ")
  end

  defp extract_recommendations(result, platform) do
    recommendations = []

    # Get immediate actions
    immediate_actions = get_in(result, [:recommendations, :immediate_actions]) || []
    recommendations = recommendations ++ Enum.take(immediate_actions, 2)

    # Get platform-specific edits
    platform_edits = get_in(result, [:platform_gates, :platform_specific_edits, platform]) || []
    recommendations = recommendations ++ Enum.take(platform_edits, 2)

    # Get improvement opportunities
    improvements = get_in(result, [:recommendations, :improvement_opportunities]) || []
    recommendations = recommendations ++ Enum.take(improvements, 1)

    # Return top 5 unique recommendations
    recommendations
    |> Enum.uniq()
    |> Enum.take(5)
  end

  defp extract_platform_scores(result) do
    scores = get_in(result, [:platform_gates, :platform_scores]) || %{}

    # Convert to list of {platform, score} for display
    scores
    |> Enum.map(fn {platform, score} ->
      {String.capitalize(to_string(platform)), format_percentage(score)}
    end)
    |> Enum.sort_by(fn {_, score} -> score end, :desc)
    |> Enum.take(3)
    |> Map.new()
  end

  defp extract_counterfactuals(result) do
    scenarios = get_in(result, [:counterfactuals, :scenarios]) || []

    scenarios
    |> Enum.take(2)
    |> Enum.map(fn scenario ->
      %{
        change: Map.get(scenario, :description, "Unknown change"),
        improvement: format_percentage(Map.get(scenario, :predicted_improvement, 0))
      }
    end)
  end

  defp extract_audience(result) do
    case get_in(result, [:audience_resonance, :primary_archetype]) do
      nil -> "general"
      archetype -> to_string(archetype)
    end
  end

  defp extract_weak_signals(result) do
    signals = get_in(result, [:weak_signals]) || []

    signals
    |> Enum.take(3)
    |> Enum.map(fn signal ->
      Map.get(signal, :description, "Unknown signal")
    end)
  end

  defp get_platform_score(result, platform) do
    get_in(result, [:platform_gates, :platform_scores, platform])
  end

  defp format_percentage(value) when is_number(value) do
    "#{round(value * 100)}%"
  end

  defp format_percentage(_), do: "N/A"

  defp error_result(message) do
    %{
      success: false,
      error_message: message,
      verdict: "Error",
      confidence: 0.0,
      viral_potential: 0.0,
      recommendations: []
    }
  end
end
