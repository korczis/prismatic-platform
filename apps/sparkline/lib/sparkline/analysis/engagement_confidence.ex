defmodule Sparkline.Analysis.EngagementConfidence do
  @moduledoc """
  Engagement Confidence Framework for content analysis decisions.

  This module provides the engagement confidence logic that was previously
  embedded in the Decision module. It maps engagement confidence levels to
  canonical JWT contract decisions while preserving the nuanced confidence
  analysis from DecisionLayerV2.

  ## Engagement Confidence Levels

  - `"high_engagement_potential"` - Strong engagement indicators (65%+ viral potential)
  - `"safe_to_post"` - Baseline content meeting minimum standards
  - `"safe_but_weak_signal"` - Content with weak signals needing improvement

  ## Mapping to Canonical Decisions

  The engagement confidence framework maps to JWT canonical decisions:
  - high_engagement_potential → "post"
  - safe_to_post → "post"
  - safe_but_weak_signal → "revise_content"

  The framework ensures baseline content is never rejected, aligning with
  the principle of not discouraging normal posting behavior.
  """

  @type engagement_level :: String.t()
  @type canonical_decision :: String.t()

  # Engagement confidence levels
  @high_engagement "high_engagement_potential"
  @safe_to_post "safe_to_post"
  @safe_but_weak "safe_but_weak_signal"

  # Canonical JWT contract decisions
  @decision_post "post"
  @decision_revise "revise_content"
  @decision_do_not_post "do_not_post"

  @doc """
  Determines engagement confidence level based on analysis metrics.

  This is the core logic extracted from DecisionLayerV2 that analyzes
  viral potential, model confidence, and various indicators to determine
  the appropriate engagement confidence level.

  ## Parameters
  - viral_potential: Float 0.0-1.0 representing viral likelihood
  - model_confidence: Float 0.0-1.0 representing model's confidence
  - subscores: Map of subscore metrics
  - platform_intel: Map of platform-specific intelligence

  ## Returns
  One of the three engagement confidence levels.

  ## Examples

      iex> EngagementConfidence.determine_level(0.7, 0.8, %{}, %{})
      "high_engagement_potential"

      iex> EngagementConfidence.determine_level(0.5, 0.6, %{}, %{})
      "safe_to_post"

      iex> EngagementConfidence.determine_level(0.3, 0.3, %{}, %{})
      "safe_but_weak_signal"
  """
  @spec determine_level(float(), float(), map(), map()) :: engagement_level()
  def determine_level(viral_potential, model_confidence, subscores, platform_intel) do
    # Count engagement indicators
    strong_indicators = count_strong_indicators(viral_potential, subscores, platform_intel)
    weak_indicators = count_weak_indicators(subscores)

    cond do
      # HIGH ENGAGEMENT POTENTIAL: 65%+ with good subscores
      viral_potential >= 0.65 && strong_indicators >= 2 ->
        @high_engagement

      # SAFE BUT WEAK SIGNAL: Low confidence OR weak subscores
      model_confidence < 0.4 || weak_indicators >= 2 || viral_potential < 0.35 ->
        @safe_but_weak

      # BASELINE CONTENT: Everything else (includes ALL baseline 45-55% content)
      true ->
        @safe_to_post
    end
  end

  @doc """
  Maps engagement confidence level to canonical JWT decision.

  ## Examples

      iex> EngagementConfidence.to_canonical_decision("high_engagement_potential")
      "post"

      iex> EngagementConfidence.to_canonical_decision("safe_to_post")
      "post"

      iex> EngagementConfidence.to_canonical_decision("safe_but_weak_signal")
      "revise_content"

      iex> EngagementConfidence.to_canonical_decision("unknown")
      "revise_content"
  """
  @spec to_canonical_decision(engagement_level()) :: canonical_decision()
  def to_canonical_decision(@high_engagement), do: @decision_post
  def to_canonical_decision(@safe_to_post), do: @decision_post
  def to_canonical_decision(@safe_but_weak), do: @decision_revise
  # Default to revise for unknown levels (safer option)
  def to_canonical_decision(_), do: @decision_revise

  @doc """
  Maps canonical decision to engagement confidence level.

  This is the reverse mapping for backward compatibility when
  converting from canonical decisions to engagement framework.

  ## Examples

      iex> EngagementConfidence.from_canonical_decision("post")
      "safe_to_post"

      iex> EngagementConfidence.from_canonical_decision("revise_content")
      "safe_but_weak_signal"

      iex> EngagementConfidence.from_canonical_decision("do_not_post")
      "safe_but_weak_signal"
  """
  @spec from_canonical_decision(canonical_decision()) :: engagement_level()
  def from_canonical_decision(@decision_post), do: @safe_to_post
  def from_canonical_decision(@decision_revise), do: @safe_but_weak
  def from_canonical_decision(@decision_do_not_post), do: @safe_but_weak
  def from_canonical_decision(_), do: @safe_but_weak

  @doc """
  Returns human-readable label for engagement confidence level.

  ## Examples

      iex> EngagementConfidence.label("high_engagement_potential")
      "High engagement potential"

      iex> EngagementConfidence.label("safe_to_post")
      "Safe to post"

      iex> EngagementConfidence.label("safe_but_weak_signal")
      "Safe but weak signal"
  """
  @spec label(engagement_level()) :: String.t()
  def label(@high_engagement), do: "High engagement potential"
  def label(@safe_to_post), do: "Baseline engagement"
  def label(@safe_but_weak), do: "Weak signal detected"
  def label(_), do: "Unknown"

  @doc """
  Returns CSS class for engagement confidence level UI styling.

  ## Examples

      iex> EngagementConfidence.css_class("high_engagement_potential")
      "text-green-600 font-semibold"

      iex> EngagementConfidence.css_class("safe_to_post")
      "text-blue-600 font-semibold"

      iex> EngagementConfidence.css_class("safe_but_weak_signal")
      "text-yellow-600 font-semibold"
  """
  @spec css_class(engagement_level()) :: String.t()
  def css_class(@high_engagement), do: "text-green-600 font-semibold"
  def css_class(@safe_to_post), do: "text-blue-600 font-semibold"
  def css_class(@safe_but_weak), do: "text-yellow-600 font-semibold"
  def css_class(_), do: "text-gray-500"

  @doc """
  Builds explanation text for the engagement decision.

  Returns a human-readable explanation of why a particular engagement
  confidence level was determined.
  """
  @spec build_explanation(engagement_level(), float(), float(), integer(), integer()) ::
          String.t()
  def build_explanation(
        decision,
        viral_potential,
        model_confidence,
        strong_indicators,
        weak_indicators
      ) do
    viral_pct = Float.round(viral_potential * 100, 1)
    conf_pct = Float.round(model_confidence * 100, 1)

    case decision do
      @high_engagement ->
        "Content shows strong engagement potential (#{viral_pct}% viral potential) with #{strong_indicators} strong indicators. Model confidence: #{conf_pct}%."

      @safe_to_post ->
        "Content shows baseline engagement metrics (#{viral_pct}% viral potential). Model confidence: #{conf_pct}%."

      @safe_but_weak ->
        reason =
          cond do
            model_confidence < 0.4 -> "low model confidence (#{conf_pct}%)"
            weak_indicators >= 2 -> "#{weak_indicators} weak engagement indicators"
            viral_potential < 0.35 -> "limited viral potential (#{viral_pct}%)"
            true -> "overall weak signals"
          end

        "Content shows #{reason}. Consider enhancement for better engagement."

      _ ->
        "Unknown engagement confidence level."
    end
  end

  @doc """
  Returns all valid engagement confidence levels.

  ## Examples

      iex> EngagementConfidence.all_levels()
      ["high_engagement_potential", "safe_to_post", "safe_but_weak_signal"]
  """
  @spec all_levels() :: [engagement_level()]
  def all_levels, do: [@high_engagement, @safe_to_post, @safe_but_weak]

  @doc """
  Validates if a value is a valid engagement confidence level.

  ## Examples

      iex> EngagementConfidence.valid_level?("safe_to_post")
      true

      iex> EngagementConfidence.valid_level?("unknown")
      false
  """
  @spec valid_level?(any()) :: boolean()
  def valid_level?(value) when value in [@high_engagement, @safe_to_post, @safe_but_weak],
    do: true

  def valid_level?(_), do: false

  # Private helper functions

  defp count_strong_indicators(viral_potential, subscores, platform_intel) do
    count = 0

    # Check viral potential
    count = if viral_potential >= 0.6, do: count + 1, else: count

    # Check strong subscores
    strong_subscores =
      subscores
      |> Enum.filter(fn {_k, v} -> is_number(v) && v >= 0.7 end)
      |> Enum.count()

    count = if strong_subscores >= 2, do: count + 1, else: count

    # Check platform optimization
    platform_optimized =
      Map.get(platform_intel, "optimized", false) ||
        Map.get(platform_intel, :optimized, false)

    count = if platform_optimized, do: count + 1, else: count

    # Check for viral detection in platform gates
    viral_detected =
      get_in(platform_intel, ["decision_gates_summary", "viral_potential_detected"]) ||
        get_in(platform_intel, [:decision_gates_summary, :viral_potential_detected])

    count = if viral_detected, do: count + 1, else: count

    count
  end

  defp count_weak_indicators(subscores) do
    subscores
    |> Enum.filter(fn {_k, v} -> is_number(v) && v < 0.4 end)
    |> Enum.count()
  end
end
