defmodule Sparkline.Analysis.EngagementLabels do
  @moduledoc """
  Unified engagement label mapping for consistent labeling across the platform.

  Single source of truth for engagement level thresholds and labels.

  ## Thresholds (Engagement-based, not virality-based)
  - < 0.35: MINIMAL
  - 0.35-0.45: LOW
  - 0.45-0.55: BASELINE
  - 0.55-0.65: MODERATE
  - >= 0.65: HIGH
  """

  @doc """
  Map engagement score to standardized label.

  Uses engagement-focused terminology (not viral potential).
  """
  @spec engagement_label(float()) :: String.t()
  def engagement_label(score) when is_number(score) do
    cond do
      score >= 0.65 -> "HIGH"
      score >= 0.55 -> "MODERATE"
      score >= 0.45 -> "BASELINE"
      score >= 0.35 -> "LOW"
      true -> "MINIMAL"
    end
  end

  @doc """
  Map engagement score to descriptive text.
  """
  @spec engagement_description(float()) :: String.t()
  def engagement_description(score) when is_number(score) do
    label = engagement_label(score)
    percentage = round(score * 100)

    case label do
      "HIGH" -> "Strong engagement potential (#{percentage}%)"
      "MODERATE" -> "Good engagement indicators (#{percentage}%)"
      "BASELINE" -> "Baseline engagement range (#{percentage}%)"
      "LOW" -> "Below baseline engagement (#{percentage}%)"
      "MINIMAL" -> "Minimal engagement signals (#{percentage}%)"
      _ -> "Engagement score: #{percentage}%"
    end
  end

  @doc """
  Determine if score is above baseline.
  """
  @spec above_baseline?(float()) :: boolean()
  def above_baseline?(score) when is_number(score) do
    score >= 0.45
  end

  @doc """
  Get threshold value for a given label.
  """
  @spec threshold_for(String.t() | atom()) :: float()
  def threshold_for(label) when is_binary(label) or is_atom(label) do
    label_str = to_string(label) |> String.upcase()

    case label_str do
      "HIGH" -> 0.65
      "MODERATE" -> 0.55
      "BASELINE" -> 0.45
      "LOW" -> 0.35
      "MINIMAL" -> 0.0
      # Default to baseline
      _ -> 0.45
    end
  end

  @doc """
  Get all thresholds as a map for documentation/testing.
  """
  @spec thresholds() :: map()
  def thresholds do
    %{
      minimal: {0.0, 0.35},
      low: {0.35, 0.45},
      baseline: {0.45, 0.55},
      moderate: {0.55, 0.65},
      high: {0.65, 1.0}
    }
  end
end
