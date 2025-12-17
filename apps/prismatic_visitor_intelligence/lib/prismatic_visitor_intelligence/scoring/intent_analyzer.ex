defmodule PrismaticVisitorIntelligence.Scoring.IntentAnalyzer do
  @moduledoc """
  Analyzes visitor intent and purchase readiness.

  ## Intent Signals

  - Pricing page visits
  - Demo/trial requests
  - Contact form interactions
  - Feature comparison pages
  - Case study views
  - Time spent on high-intent pages
  - Return visits to key pages

  ## Score Range

  0.0 - 1.0 where:
  - 0.0-0.2: Research phase
  - 0.2-0.4: Awareness phase
  - 0.4-0.6: Consideration phase
  - 0.6-0.8: Decision phase
  - 0.8-1.0: Ready to buy
  """

  require Logger

  @intent_signals %{
    pricing: {"/pricing", 0.25},
    demo: {"/demo", 0.30},
    trial: {"/trial", 0.30},
    contact: {"/contact", 0.25},
    signup: {"/signup", 0.35},
    quote: {"/quote", 0.30},
    schedule: {"/schedule", 0.30},
    comparison: {"/compare", 0.20},
    case_study: {"/case-stud", 0.15},
    features: {"/features", 0.10},
    integrations: {"/integrations", 0.10},
    enterprise: {"/enterprise", 0.20}
  }

  @doc """
  Calculate intent score for an event or session.

  ## Examples

      score = IntentAnalyzer.calculate(%{
        page_url: "/pricing",
        pages_visited: ["/features", "/pricing", "/demo"]
      })
      # => 0.75

  """
  @spec calculate(map()) :: float()
  def calculate(event) when is_map(event) do
    # Get all visited pages
    pages = get_all_pages(event)

    # Calculate intent signal scores
    signal_score = calculate_signal_score(pages)

    # Calculate behavioral modifiers
    recency_modifier = calculate_recency_modifier(event)
    frequency_modifier = calculate_frequency_modifier(event)
    depth_modifier = calculate_depth_modifier(event)

    # Combine scores
    base_score = signal_score * 0.6 +
                 recency_modifier * 0.15 +
                 frequency_modifier * 0.15 +
                 depth_modifier * 0.10

    Float.round(min(1.0, base_score), 2)
  end

  def calculate(_), do: 0.0

  @doc """
  Classify intent level.

  ## Examples

      "decision" = IntentAnalyzer.classify_intent(0.72)

  """
  @spec classify_intent(float()) :: String.t()
  def classify_intent(score) when is_float(score) do
    cond do
      score >= 0.8 -> "ready_to_buy"
      score >= 0.6 -> "decision"
      score >= 0.4 -> "consideration"
      score >= 0.2 -> "awareness"
      true -> "research"
    end
  end

  @doc """
  Get recommended actions based on intent.

  ## Examples

      actions = IntentAnalyzer.recommended_actions(0.72)
      # => ["Schedule demo call", "Send pricing follow-up", "Connect with sales"]

  """
  @spec recommended_actions(float()) :: [String.t()]
  def recommended_actions(score) when is_float(score) do
    cond do
      score >= 0.8 -> [
        "Immediate sales outreach",
        "Send personalized quote",
        "Schedule discovery call",
        "High priority lead"
      ]

      score >= 0.6 -> [
        "Schedule demo call",
        "Send pricing follow-up",
        "Share case studies",
        "Connect with sales"
      ]

      score >= 0.4 -> [
        "Send product overview",
        "Share comparison guides",
        "Invite to webinar",
        "Add to nurture sequence"
      ]

      score >= 0.2 -> [
        "Send educational content",
        "Add to newsletter",
        "Share blog posts",
        "Monitor for engagement increase"
      ]

      true -> [
        "Add to awareness campaign",
        "Send top-of-funnel content",
        "Track for future engagement"
      ]
    end
  end

  # Private functions

  defp get_all_pages(event) do
    current_page = Map.get(event, :page_url)
    visited_pages = Map.get(event, :pages_visited, [])

    pages = if current_page, do: [current_page | List.wrap(visited_pages)], else: List.wrap(visited_pages)
    Enum.uniq(pages)
  end

  defp calculate_signal_score(pages) do
    # Calculate score based on intent signals present
    signals_found =
      @intent_signals
      |> Enum.map(fn {_name, {pattern, weight}} ->
        if page_matches?(pages, pattern), do: weight, else: 0.0
      end)
      |> Enum.sum()

    # Normalize to 0-1 range (max possible is sum of all weights)
    max_score = @intent_signals |> Enum.map(fn {_, {_, w}} -> w end) |> Enum.sum()
    min(1.0, signals_found / (max_score * 0.5))  # Require ~50% of signals for max score
  end

  defp page_matches?(pages, pattern) do
    Enum.any?(pages, fn page ->
      page_path = extract_path(page)
      String.contains?(String.downcase(page_path), String.downcase(pattern))
    end)
  end

  defp calculate_recency_modifier(event) do
    # Higher score for recent high-intent activity
    last_seen = Map.get(event, :last_seen_at) || Map.get(event, :timestamp)

    if is_struct(last_seen, DateTime) do
      hours_ago = DateTime.diff(DateTime.utc_now(), last_seen, :hour)

      cond do
        hours_ago < 1 -> 1.0      # Within last hour
        hours_ago < 24 -> 0.8    # Within last day
        hours_ago < 168 -> 0.6   # Within last week
        hours_ago < 720 -> 0.4   # Within last month
        true -> 0.2
      end
    else
      0.5
    end
  end

  defp calculate_frequency_modifier(event) do
    # Higher score for frequent visitors
    visit_count = Map.get(event, :visit_count, 1)

    cond do
      visit_count >= 5 -> 1.0
      visit_count >= 3 -> 0.8
      visit_count >= 2 -> 0.6
      true -> 0.4
    end
  end

  defp calculate_depth_modifier(event) do
    # Higher score for deep engagement
    page_views = Map.get(event, :page_views, 1)
    time_seconds = Map.get(event, :time_on_site_seconds, 0)

    page_score = min(1.0, page_views / 5)
    time_score = min(1.0, time_seconds / 300)

    (page_score + time_score) / 2
  end

  defp extract_path(nil), do: "/"
  defp extract_path(url) when is_binary(url) do
    URI.parse(url).path || "/"
  end
end
