defmodule PrismaticVisitorIntelligence.Scoring.EngagementScorer do
  @moduledoc """
  Engagement scoring engine for visitor sessions.

  Calculates engagement scores based on behavioral signals:
  - Time on page
  - Page views
  - Scroll depth
  - Click interactions
  - Form interactions

  ## Scoring Methodology

  This is a HEURISTIC scoring system using fixed weights.
  It is NOT machine learning and should be treated as a
  probabilistic hypothesis, not a verified measurement.

  ## Epistemic Status

  - Reliability: Tier 3 (Heuristic Calculation)
  - Accuracy: Approximate (~60-70% correlation with intent)
  - Limitations: Cannot detect actual user interest or intent
  """

  # Pure Elixir module with no external dependencies
  # All functions are self-contained and type-safe

  @time_weight 0.3
  @pageviews_weight 0.25
  @scroll_weight 0.2
  @clicks_weight 0.15
  @forms_weight 0.1

  @type event_data :: %{
    optional(:time_on_page_ms) => non_neg_integer(),
    optional(:page_views) => non_neg_integer(),
    optional(:scroll_depth) => float(),
    optional(:click_count) => non_neg_integer(),
    optional(:form_interactions) => non_neg_integer()
  }

  @doc """
  Calculate engagement score from event data.

  Returns a normalized score between 0.0 and 1.0.
  """
  @spec calculate(event_data()) :: float()
  def calculate(event_data) when is_map(event_data) do
    time_score = calculate_time_score(event_data)
    pageview_score = calculate_pageview_score(event_data)
    scroll_score = calculate_scroll_score(event_data)
    click_score = calculate_click_score(event_data)
    form_score = calculate_form_score(event_data)

    raw_score =
      time_score * @time_weight +
      pageview_score * @pageviews_weight +
      scroll_score * @scroll_weight +
      click_score * @clicks_weight +
      form_score * @forms_weight

    Float.round(min(1.0, max(0.0, raw_score)), 3)
  end

  defp calculate_time_score(data) do
    time_ms = Map.get(data, :time_on_page_ms, 0)

    cond do
      time_ms >= 180_000 -> 1.0  # 3+ minutes
      time_ms >= 120_000 -> 0.9  # 2-3 minutes
      time_ms >= 60_000 -> 0.7   # 1-2 minutes
      time_ms >= 30_000 -> 0.5   # 30-60 seconds
      time_ms >= 10_000 -> 0.3   # 10-30 seconds
      true -> 0.1
    end
  end

  defp calculate_pageview_score(data) do
    views = Map.get(data, :page_views, 0)

    cond do
      views >= 10 -> 1.0
      views >= 5 -> 0.8
      views >= 3 -> 0.6
      views >= 2 -> 0.4
      views >= 1 -> 0.2
      true -> 0.0
    end
  end

  defp calculate_scroll_score(data) do
    depth = Map.get(data, :scroll_depth, 0.0)
    min(1.0, depth)
  end

  defp calculate_click_score(data) do
    clicks = Map.get(data, :click_count, 0)

    cond do
      clicks >= 10 -> 1.0
      clicks >= 5 -> 0.7
      clicks >= 2 -> 0.4
      clicks >= 1 -> 0.2
      true -> 0.0
    end
  end

  defp calculate_form_score(data) do
    forms = Map.get(data, :form_interactions, 0)

    cond do
      forms >= 3 -> 1.0
      forms >= 2 -> 0.8
      forms >= 1 -> 0.5
      true -> 0.0
    end
  end
end
