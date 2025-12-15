defmodule PrismaticVisitorIntelligence.Scoring.EngagementScorer do
  @moduledoc """
  Calculates visitor engagement scores based on behavior signals.

  ## Scoring Factors

  - Page views (more pages = higher engagement)
  - Time on site (longer = higher engagement)
  - Page depth (scroll depth)
  - Interaction events (clicks, form starts)
  - Return visits
  - High-value pages viewed (pricing, contact, demo)

  ## Score Range

  0.0 - 1.0 where:
  - 0.0-0.2: Very low engagement (bounced)
  - 0.2-0.4: Low engagement (browsed briefly)
  - 0.4-0.6: Medium engagement (exploring)
  - 0.6-0.8: High engagement (interested)
  - 0.8-1.0: Very high engagement (highly interested)
  """

  use GenServer

  require Logger

  @high_value_pages ["/pricing", "/demo", "/contact", "/signup", "/trial", "/quote", "/schedule"]
  @high_value_referrers ["google.com", "linkedin.com", "capterra.com", "g2.com"]

  defstruct [:metrics]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Calculate engagement score for an event.

  ## Examples

      score = EngagementScorer.calculate(%{
        page_views: 5,
        time_on_site_seconds: 300,
        scroll_depth_percent: 80
      })
      # => 0.65

  """
  @spec calculate(map()) :: float()
  def calculate(event) when is_map(event) do
    # Calculate individual component scores
    page_view_score = score_page_views(event)
    time_score = score_time_on_site(event)
    depth_score = score_scroll_depth(event)
    interaction_score = score_interactions(event)
    return_score = score_return_visits(event)
    high_value_score = score_high_value_pages(event)
    referrer_score = score_referrer(event)

    # Weighted average
    weights = %{
      page_views: 0.15,
      time: 0.20,
      depth: 0.10,
      interactions: 0.15,
      return_visits: 0.15,
      high_value: 0.15,
      referrer: 0.10
    }

    total =
      page_view_score * weights.page_views +
        time_score * weights.time +
        depth_score * weights.depth +
        interaction_score * weights.interactions +
        return_score * weights.return_visits +
        high_value_score * weights.high_value +
        referrer_score * weights.referrer

    Float.round(total, 2)
  end

  def calculate(_), do: 0.0

  @doc """
  Calculate session-level engagement score.
  """
  @spec calculate_session_score(map()) :: float()
  def calculate_session_score(session) do
    events = Map.get(session, :events, [])
    page_views = Map.get(session, :page_views) || length(events)
    total_time = Map.get(session, :total_time_seconds, 0)
    unique_pages = Map.get(session, :unique_pages) || page_views

    base_score = calculate(%{
      page_views: page_views,
      time_on_site_seconds: total_time,
      unique_pages: unique_pages,
      is_returning: Map.get(session, :is_returning),
      pages_visited: Enum.map(events, &Map.get(&1, :page_url))
    })

    # Bonus for multi-page sessions
    multi_page_bonus = if unique_pages > 1, do: min(0.1, unique_pages * 0.02), else: 0

    Float.round(min(1.0, base_score + multi_page_bonus), 2)
  end

  @impl true
  def init(_opts) do
    Logger.info("[EngagementScorer] Starting...")
    {:ok, %__MODULE__{metrics: %{scores_calculated: 0}}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.metrics, state}
  end

  # Private scoring functions

  defp score_page_views(event) do
    page_views = Map.get(event, :page_views, 1)

    cond do
      page_views >= 10 -> 1.0
      page_views >= 5 -> 0.8
      page_views >= 3 -> 0.6
      page_views >= 2 -> 0.4
      true -> 0.2
    end
  end

  defp score_time_on_site(event) do
    seconds = Map.get(event, :time_on_site_seconds) || Map.get(event, :total_time_seconds, 0)

    cond do
      seconds >= 600 -> 1.0    # 10+ minutes
      seconds >= 300 -> 0.8    # 5+ minutes
      seconds >= 120 -> 0.6    # 2+ minutes
      seconds >= 60 -> 0.4     # 1+ minute
      seconds >= 30 -> 0.2     # 30+ seconds
      true -> 0.1
    end
  end

  defp score_scroll_depth(event) do
    depth = Map.get(event, :scroll_depth_percent, 0)

    cond do
      depth >= 90 -> 1.0
      depth >= 75 -> 0.8
      depth >= 50 -> 0.6
      depth >= 25 -> 0.4
      true -> 0.2
    end
  end

  defp score_interactions(event) do
    clicks = Map.get(event, :click_count, 0)
    forms = Map.get(event, :form_interactions, 0)
    downloads = Map.get(event, :downloads, 0)

    total_interactions = clicks + (forms * 3) + (downloads * 5)

    cond do
      total_interactions >= 10 -> 1.0
      total_interactions >= 5 -> 0.8
      total_interactions >= 3 -> 0.6
      total_interactions >= 1 -> 0.4
      true -> 0.1
    end
  end

  defp score_return_visits(event) do
    if Map.get(event, :is_returning) == true do
      visit_count = Map.get(event, :visit_count, 2)

      cond do
        visit_count >= 5 -> 1.0
        visit_count >= 3 -> 0.8
        visit_count >= 2 -> 0.6
        true -> 0.5
      end
    else
      0.2
    end
  end

  defp score_high_value_pages(event) do
    pages = event[:pages_visited] || [Map.get(event, :page_url)]
    pages = List.wrap(pages)

    high_value_count =
      pages
      |> Enum.count(fn page ->
        page_path = extract_path(page)
        Enum.any?(@high_value_pages, &String.contains?(page_path, &1))
      end)

    cond do
      high_value_count >= 3 -> 1.0
      high_value_count >= 2 -> 0.8
      high_value_count >= 1 -> 0.6
      true -> 0.2
    end
  end

  defp score_referrer(event) do
    referrer = event[:referrer] || Map.get(event, :referrer_domain)

    if is_binary(referrer) do
      domain = extract_domain(referrer)

      if Enum.any?(@high_value_referrers, &String.contains?(domain, &1)) do
        0.8
      else
        if String.contains?(domain, ["search", "google", "bing", "duckduckgo"]) do
          0.6
        else
          0.4
        end
      end
    else
      0.3
    end
  end

  defp extract_path(nil), do: "/"
  defp extract_path(url) when is_binary(url) do
    URI.parse(url).path || "/"
  end

  defp extract_domain(nil), do: ""
  defp extract_domain(url) when is_binary(url) do
    URI.parse(url).host || url
  end
end
