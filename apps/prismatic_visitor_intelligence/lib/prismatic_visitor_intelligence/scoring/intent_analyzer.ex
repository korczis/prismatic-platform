defmodule PrismaticVisitorIntelligence.Scoring.IntentAnalyzer do
  @moduledoc """
  Intent analysis engine for visitor sessions.

  Analyzes behavioral signals to infer purchase or conversion intent.

  ## Signal Analysis

  - Page patterns (pricing, features, contact pages)
  - Time spent on high-intent pages
  - Comparison behavior
  - Return visit patterns

  ## Epistemic Status

  - Reliability: Tier 3 (Heuristic Calculation)
  - Method: Fixed-weight behavioral pattern matching
  - Limitations: Cannot determine actual purchase intent
  - Warning: This is a HYPOTHESIS, not verified intent
  """

  @high_intent_pages ["pricing", "plans", "demo", "contact", "trial", "quote", "buy"]
  @medium_intent_pages ["features", "solutions", "case-studies", "integrations", "compare"]
  @low_intent_pages ["blog", "about", "careers", "press", "docs"]

  @type event_data :: %{
    optional(:page_url) => String.t(),
    optional(:time_on_page_ms) => non_neg_integer(),
    optional(:page_views) => non_neg_integer(),
    optional(:pages_visited) => [String.t()]
  }

  @doc """
  Calculate intent score from event data.

  Returns a normalized score between 0.0 and 1.0.
  """
  @spec calculate(event_data()) :: float()
  def calculate(event_data) when is_map(event_data) do
    page_score = calculate_page_intent(event_data)
    time_score = calculate_time_intent(event_data)
    pattern_score = calculate_pattern_score(event_data)

    raw_score = page_score * 0.4 + time_score * 0.3 + pattern_score * 0.3

    Float.round(min(1.0, max(0.0, raw_score)), 3)
  end

  @doc """
  Classify intent level based on score.
  """
  @spec classify_intent(float()) :: atom()
  def classify_intent(score) when is_number(score) do
    cond do
      score >= 0.8 -> :very_high
      score >= 0.6 -> :high
      score >= 0.4 -> :medium
      score >= 0.2 -> :low
      true -> :very_low
    end
  end

  @doc """
  Get recommended actions based on intent score.
  """
  @spec recommended_actions(float()) :: [String.t()]
  def recommended_actions(score) when is_number(score) do
    case classify_intent(score) do
      :very_high ->
        [
          "Immediate sales outreach recommended",
          "Prepare personalized demo",
          "Alert sales team"
        ]

      :high ->
        [
          "Schedule follow-up within 24 hours",
          "Send targeted content",
          "Consider retargeting campaign"
        ]

      :medium ->
        [
          "Add to nurture campaign",
          "Send educational content",
          "Monitor for intent signals"
        ]

      :low ->
        [
          "Continue awareness campaigns",
          "Provide helpful resources"
        ]

      :very_low ->
        [
          "Monitor for future engagement"
        ]
    end
  end

  defp calculate_page_intent(data) do
    page_url = Map.get(data, :page_url, "") |> String.downcase()

    cond do
      matches_any?(page_url, @high_intent_pages) -> 1.0
      matches_any?(page_url, @medium_intent_pages) -> 0.6
      matches_any?(page_url, @low_intent_pages) -> 0.3
      true -> 0.2
    end
  end

  defp calculate_time_intent(data) do
    time_ms = Map.get(data, :time_on_page_ms, 0)
    page_url = Map.get(data, :page_url, "") |> String.downcase()

    is_high_intent = matches_any?(page_url, @high_intent_pages)

    cond do
      is_high_intent and time_ms >= 60_000 -> 1.0
      is_high_intent and time_ms >= 30_000 -> 0.8
      time_ms >= 120_000 -> 0.7
      time_ms >= 60_000 -> 0.5
      time_ms >= 30_000 -> 0.3
      true -> 0.1
    end
  end

  defp calculate_pattern_score(data) do
    pages = Map.get(data, :pages_visited, [])

    high_intent_count = Enum.count(pages, &matches_any?(&1, @high_intent_pages))
    total_pages = length(pages)

    if total_pages > 0 do
      # Multiple high-intent pages indicate strong intent
      ratio = high_intent_count / total_pages
      base_score = min(1.0, ratio * 2)

      # Bonus for visiting both pricing and demo/contact
      has_pricing = Enum.any?(pages, &String.contains?(String.downcase(&1), "pricing"))
      has_contact = Enum.any?(pages, &String.contains?(String.downcase(&1), ["demo", "contact", "trial"]))

      if has_pricing and has_contact do
        min(1.0, base_score + 0.3)
      else
        base_score
      end
    else
      0.0
    end
  end

  defp matches_any?(text, patterns) do
    Enum.any?(patterns, &String.contains?(text, &1))
  end
end
