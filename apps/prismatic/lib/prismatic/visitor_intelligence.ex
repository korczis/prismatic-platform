defmodule Prismatic.VisitorIntelligence do
  @moduledoc """
  Context module for Visitor Intelligence with B2B tracking.

  Provides high-level API for managing visitor sessions and events,
  including company identification, behavioral scoring, and analytics.

  ## Features
  - Real-time visitor session tracking
  - B2B company identification and enrichment
  - Behavioral event capture and analysis
  - Intent and engagement scoring
  - TimescaleDB-powered analytics queries
  """

  import Ecto.Query, warn: false
  alias Prismatic.Repo
  alias Prismatic.VisitorIntelligence.{VisitorSession, SessionEvent}

  # Session Management

  @doc """
  Creates or updates a visitor session.

  ## Examples

      iex> create_or_update_session(%{
      ...>   fingerprint: "fp_abc123",
      ...>   ip_address: "192.168.1.1",
      ...>   user_agent: "Mozilla/5.0..."
      ...> })
      {:ok, %VisitorSession{}}
  """
  def create_or_update_session(attrs) do
    fingerprint = Map.get(attrs, :fingerprint) || Map.get(attrs, "fingerprint")

    case get_active_session_by_fingerprint(fingerprint) do
      nil ->
        create_session(attrs)

      session ->
        update_session(session, attrs)
    end
  end

  @doc """
  Creates a new visitor session.
  """
  def create_session(attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    attrs =
      attrs
      |> Map.put(:first_seen_at, now)
      |> Map.put(:last_activity_at, now)
      |> Map.put(:is_active, true)

    %VisitorSession{}
    |> VisitorSession.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an existing visitor session.
  """
  def update_session(%VisitorSession{} = session, attrs) do
    attrs = Map.put(attrs, :last_activity_at, DateTime.utc_now() |> DateTime.truncate(:second))

    session
    |> VisitorSession.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Updates session metrics (page views, duration, scores).
  """
  def update_session_metrics(%VisitorSession{} = session, metrics) do
    session
    |> VisitorSession.update_metrics(metrics)
    |> Repo.update()
  end

  @doc """
  Enriches session with company data.
  """
  def enrich_session_with_company(%VisitorSession{} = session, company_data) do
    session
    |> VisitorSession.update_company_data(company_data)
    |> Repo.update()
  end

  @doc """
  Ends a visitor session.
  """
  def end_session(%VisitorSession{} = session) do
    session
    |> VisitorSession.end_session()
    |> Repo.update()
  end

  @doc """
  Gets a session by ID.
  """
  def get_session(session_id) do
    Repo.get(VisitorSession, session_id)
  end

  @doc """
  Gets a session with all its events.
  """
  def get_session_with_events(session_id) do
    VisitorSession
    |> where([s], s.session_id == ^session_id)
    |> preload(:events)
    |> Repo.one()
  end

  @doc """
  Gets an active session by fingerprint.
  """
  def get_active_session_by_fingerprint(fingerprint) do
    # Session timeout: 30 minutes of inactivity
    timeout = DateTime.utc_now() |> DateTime.add(-30 * 60, :second) |> DateTime.truncate(:second)

    VisitorSession
    |> where([s], s.fingerprint == ^fingerprint)
    |> where([s], s.is_active == true)
    |> where([s], s.last_activity_at > ^timeout)
    |> order_by([s], desc: s.last_activity_at)
    |> limit(1)
    |> Repo.one()
  end

  @doc """
  Lists active visitor sessions.
  """
  def list_active_sessions(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    min_engagement = Keyword.get(opts, :min_engagement, 0.0)

    # Active = activity within last 5 minutes
    active_threshold =
      DateTime.utc_now() |> DateTime.add(-5 * 60, :second) |> DateTime.truncate(:second)

    VisitorSession
    |> where([s], s.is_active == true)
    |> where([s], s.last_activity_at > ^active_threshold)
    |> where([s], s.engagement_score >= ^min_engagement)
    |> order_by([s], desc: s.last_activity_at)
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  Lists sessions by company domain.
  """
  def list_sessions_by_company(company_domain, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)

    VisitorSession
    |> where([s], s.company_domain == ^company_domain)
    |> order_by([s], desc: s.first_seen_at)
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  Lists high-intent visitors.
  """
  def list_high_intent_visitors(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    min_intent = Keyword.get(opts, :min_intent, 0.7)

    VisitorSession
    |> where([s], s.intent_score >= ^min_intent)
    |> where([s], s.is_active == true)
    |> order_by([s], desc: s.intent_score)
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  Lists sessions by visitor fingerprint.
  """
  def list_sessions_by_fingerprint(fingerprint) do
    VisitorSession
    |> where([s], s.fingerprint == ^fingerprint)
    |> order_by([s], desc: s.first_seen_at)
    |> Repo.all()
  end

  @doc """
  Gets real-time analytics data.
  """
  def get_realtime_analytics do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    five_minutes_ago = DateTime.add(now, -300, :second)
    thirty_minutes_ago = DateTime.add(now, -1800, :second)

    # Get active sessions count
    active_sessions =
      VisitorSession
      |> where([s], s.last_activity_at > ^five_minutes_ago)
      |> where([s], s.is_active == true)
      |> Repo.aggregate(:count, :id)

    # Get recent high-intent visitors
    high_intent_visitors =
      VisitorSession
      |> where([s], s.last_activity_at > ^thirty_minutes_ago)
      |> where([s], s.intent_score >= 0.7)
      |> select([s], %{
        fingerprint: s.fingerprint,
        company_domain: s.company_domain,
        intent_score: s.intent_score,
        last_activity: s.last_activity_at
      })
      |> limit(10)
      |> Repo.all()

    # Get company activity
    company_activity =
      VisitorSession
      |> where([s], s.last_activity_at > ^thirty_minutes_ago)
      |> where([s], not is_nil(s.company_domain))
      |> group_by([s], s.company_domain)
      |> select([s], %{
        domain: s.company_domain,
        visitor_count: count(s.id),
        avg_intent_score: avg(s.intent_score),
        total_page_views: sum(s.page_views)
      })
      |> order_by([s], desc: count(s.id))
      |> limit(10)
      |> Repo.all()

    # Calculate engagement metrics
    engagement_stats =
      VisitorSession
      |> where([s], s.last_activity_at > ^thirty_minutes_ago)
      |> select([s], %{
        avg_engagement: avg(s.engagement_score),
        avg_intent: avg(s.intent_score),
        total_sessions: count(s.id),
        total_page_views: sum(s.page_views),
        avg_session_duration: avg(s.session_duration_seconds)
      })
      |> Repo.one()

    %{
      timestamp: now,
      active_sessions: active_sessions,
      high_intent_visitors: high_intent_visitors,
      company_activity: company_activity,
      engagement_stats: engagement_stats || %{},
      period_minutes: 30
    }
  end

  # Event Management

  @doc """
  Records a session event.

  ## Examples

      iex> record_event(%{
      ...>   session_id: "abc-123",
      ...>   event_type: "pageview",
      ...>   page_path: "/pricing",
      ...>   timestamp: DateTime.utc_now()
      ...> })
      {:ok, %SessionEvent{}}
  """
  def record_event(attrs) do
    attrs = Map.put_new(attrs, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    %SessionEvent{}
    |> SessionEvent.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, event} = result ->
        # Update session metrics after event
        update_session_after_event(event)
        result

      error ->
        error
    end
  end

  @doc """
  Records a pageview event.
  """
  def record_pageview(session_id, page_attrs) do
    attrs =
      page_attrs
      |> Map.put(:session_id, session_id)
      |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    SessionEvent.pageview_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Records a click event.
  """
  def record_click(session_id, click_attrs) do
    attrs =
      click_attrs
      |> Map.put(:session_id, session_id)
      |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    SessionEvent.click_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Records a conversion event.
  """
  def record_conversion(session_id, conversion_attrs) do
    attrs =
      conversion_attrs
      |> Map.put(:session_id, session_id)
      |> Map.put(:timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    SessionEvent.conversion_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Lists events for a session.
  """
  def list_session_events(session_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 1000)
    event_type = Keyword.get(opts, :event_type)

    query =
      SessionEvent
      |> where([e], e.session_id == ^session_id)
      |> order_by([e], asc: e.timestamp)
      |> limit(^limit)

    query =
      if event_type do
        where(query, [e], e.event_type == ^event_type)
      else
        query
      end

    Repo.all(query)
  end

  # Analytics Queries

  # NOTE: Commented out duplicate function - using the one at line 194 instead
  # @doc """
  # Gets real-time visitor analytics.
  # """
  #   # def get_realtime_analytics do
  #   #   now = DateTime.utc_now() |> DateTime.truncate(:second)
  #   #   five_minutes_ago = DateTime.add(now, -5 * 60, :second)
  #   #   one_hour_ago = DateTime.add(now, -60 * 60, :second)
  # 
  #     active_visitors =
  #       VisitorSession
  #       |> where([s], s.last_activity_at > ^five_minutes_ago)
  #       |> where([s], s.is_active == true)
  #       |> Repo.aggregate(:count, :session_id)
  # 
  #     total_sessions_today =
  #       VisitorSession
  #       |> where([s], s.first_seen_at > ^one_hour_ago)
  #       |> Repo.aggregate(:count, :session_id)
  # 
  #     avg_engagement =
  #       VisitorSession
  #       |> where([s], s.last_activity_at > ^one_hour_ago)
  #       |> where([s], not is_nil(s.engagement_score))
  #       |> Repo.aggregate(:avg, :engagement_score) || 0.0
  # 
  #     avg_intent =
  #       VisitorSession
  #       |> where([s], s.last_activity_at > ^one_hour_ago)
  #       |> where([s], not is_nil(s.intent_score))
  #       |> Repo.aggregate(:avg, :intent_score) || 0.0
  # 
  #     high_intent_count =
  #       VisitorSession
  #       |> where([s], s.last_activity_at > ^five_minutes_ago)
  #       |> where([s], s.intent_score >= 0.7)
  #       |> Repo.aggregate(:count, :session_id)
  # 
  #     companies_identified =
  #       VisitorSession
  #       |> where([s], s.last_activity_at > ^one_hour_ago)
  #       |> where([s], not is_nil(s.company_domain))
  #       |> select([s], s.company_domain)
  #       |> distinct(true)
  #       |> Repo.aggregate(:count)
  # 
  #     {:ok, %{
  #       active_visitors: active_visitors,
  #       total_sessions: total_sessions_today,
  #       avg_engagement_score: Float.round(avg_engagement, 2),
  #       avg_intent_score: Float.round(avg_intent, 2),
  #       high_intent_visitors: high_intent_count,
  #       companies_identified: companies_identified,
  #       top_pages: get_top_pages(one_hour_ago),
  #       traffic_sources: get_traffic_distribution(),
  #       device_breakdown: get_device_breakdown(),
  #       intent_distribution: get_intent_distribution()
  #     }}
  #   end

  @doc """
  Gets visitor intelligence for a specific session.
  """
  def get_visitor_intelligence(session_id) do
    with %VisitorSession{} = session <- get_session_with_events(session_id) do
      recommended_actions = recommend_actions(session)

      {:ok,
       %{
         session_id: session.session_id,
         visitor: %{
           fingerprint: session.fingerprint,
           ip_address: to_string(session.ip_address),
           page_views: session.page_views,
           total_duration_ms: session.total_duration_ms
         },
         scores: %{
           engagement_score: session.engagement_score,
           intent_score: session.intent_score,
           intent_classification: session.intent_classification
         },
         company: build_company_info(session),
         geo: build_geo_info(session),
         enrichment: %{
           device_type: session.device_type,
           os: session.os,
           browser: session.browser,
           traffic_source: session.traffic_source
         },
         recommended_actions: recommended_actions
       }}
    else
      nil -> {:error, :not_found}
    end
  end

  @doc """
  Searches visitors by query.
  """
  def search_visitors(query_string, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)

    search_query = "%#{query_string}%"

    sessions =
      VisitorSession
      |> where([s], ilike(s.fingerprint, ^search_query))
      |> or_where([s], ilike(s.company_name, ^search_query))
      |> or_where([s], ilike(s.company_domain, ^search_query))
      |> or_where([s], fragment("?::text ILIKE ?", s.ip_address, ^search_query))
      |> order_by([s], desc: s.last_activity_at)
      |> limit(^limit)
      |> Repo.all()

    {:ok, sessions}
  end

  @doc """
  Calculates engagement score based on events.
  """
  def calculate_engagement_score(session_id) do
    events = list_session_events(session_id)

    if Enum.empty?(events) do
      0.0
    else
      # Factors for engagement scoring
      page_views = Enum.count(events, &(&1.event_type == "pageview"))
      interactions = Enum.count(events, &(&1.event_type in ~w(click scroll download)))
      forms = Enum.count(events, &(&1.event_type == "form_submit"))

      avg_time_on_page =
        events
        |> Enum.filter(& &1.time_on_page_ms)
        |> Enum.map(& &1.time_on_page_ms)
        |> case do
          [] -> 0
          times -> Enum.sum(times) / length(times)
        end

      avg_scroll_depth =
        events
        |> Enum.filter(& &1.scroll_depth_percentage)
        |> Enum.map(& &1.scroll_depth_percentage)
        |> case do
          [] -> 0
          depths -> Enum.sum(depths) / length(depths)
        end

      # Weighted scoring
      score =
        min(page_views / 10, 1.0) * 0.2 +
          min(interactions / 20, 1.0) * 0.2 +
          min(forms, 1.0) * 0.3 +
          min(avg_time_on_page / 60_000, 1.0) * 0.15 +
          avg_scroll_depth / 100 * 0.15

      Float.round(score, 2)
    end
  end

  @doc """
  Calculates intent score based on behavior patterns.
  """
  def calculate_intent_score(session_id) do
    session = get_session_with_events(session_id)

    if is_nil(session) do
      0.0
    else
      events = session.events

      # High-value page indicators
      pricing_views = Enum.count(events, &String.contains?(&1.page_path || "", "pricing"))
      demo_views = Enum.count(events, &String.contains?(&1.page_path || "", ["demo", "trial"]))

      contact_views =
        Enum.count(events, &String.contains?(&1.page_path || "", ["contact", "sales"]))

      # Form engagement
      form_starts = Enum.count(events, &(&1.event_type == "form_start"))
      form_submits = Enum.count(events, &(&1.event_type == "form_submit"))

      # Content consumption
      downloads = Enum.count(events, &(&1.event_type == "download"))
      video_completes = Enum.count(events, &(&1.event_type == "video_complete"))

      # Calculate score
      score =
        min(pricing_views, 3) / 3 * 0.25 +
          min(demo_views, 2) / 2 * 0.2 +
          min(contact_views, 2) / 2 * 0.15 +
          min(form_starts, 3) / 3 * 0.1 +
          min(form_submits, 1) * 0.15 +
          min(downloads, 2) / 2 * 0.1 +
          min(video_completes, 1) * 0.05

      # Boost for identified companies
      if session.company_domain do
        Float.round(min(score * 1.2, 1.0), 2)
      else
        Float.round(score, 2)
      end
    end
  end

  # Private functions

  defp update_session_after_event(%SessionEvent{session_id: session_id}) do
    if session = get_session(session_id) do
      # Increment page views for pageview events
      new_page_views = if session.page_views, do: session.page_views + 1, else: 1

      # Recalculate scores
      engagement_score = calculate_engagement_score(session_id)
      intent_score = calculate_intent_score(session_id)

      update_session_metrics(session, %{
        page_views: new_page_views,
        engagement_score: engagement_score,
        intent_score: intent_score
      })
    end
  end

  #   defp get_top_pages(since) do
  #     SessionEvent
  #     |> where([e], e.timestamp > ^since)
  #     |> where([e], e.event_type == "pageview")
  #     |> group_by([e], e.page_path)
  #     |> select([e], {e.page_path, count(e.event_id)})
  #     |> order_by([e], desc: count(e.event_id))
  #     |> limit(10)
  #     |> Repo.all()
  #     |> Map.new()
  #   end
  # 
  #   defp get_traffic_distribution do
  #     VisitorSession
  #     |> where([s], not is_nil(s.traffic_source))
  #     |> group_by([s], s.traffic_source)
  #     |> select([s], {s.traffic_source, count(s.session_id)})
  #     |> Repo.all()
  #     |> Map.new()
  #   end
  # 
  #   defp get_device_breakdown do
  #     VisitorSession
  #     |> where([s], not is_nil(s.device_type))
  #     |> group_by([s], s.device_type)
  #     |> select([s], {s.device_type, count(s.session_id)})
  #     |> Repo.all()
  #     |> Map.new()
  #   end
  # 
  #   defp get_intent_distribution do
  #     VisitorSession
  #     |> where([s], not is_nil(s.intent_classification))
  #     |> group_by([s], s.intent_classification)
  #     |> select([s], {s.intent_classification, count(s.session_id)})
  #     |> Repo.all()
  #     |> Map.new()
  #   end
  # 
  defp build_company_info(session) do
    if session.company_name || session.company_domain do
      %{
        name: session.company_name,
        domain: session.company_domain,
        industry: session.company_industry,
        size: session.company_size,
        revenue_range: session.company_revenue_range,
        confidence: session.company_confidence
      }
    else
      nil
    end
  end

  defp build_geo_info(session) do
    if session.country_code || session.city do
      %{
        country: session.country_code,
        region: session.region,
        city: session.city,
        timezone: session.timezone,
        coordinates: build_coordinates(session)
      }
    else
      nil
    end
  end

  defp build_coordinates(%{latitude: lat, longitude: lng})
       when not is_nil(lat) and not is_nil(lng) do
    %{latitude: lat, longitude: lng}
  end

  defp build_coordinates(_), do: nil

  defp recommend_actions(session) do
    actions = []

    actions =
      if session.intent_score >= 0.8 do
        ["Immediate sales outreach recommended" | actions]
      else
        actions
      end

    actions =
      if session.company_domain && session.engagement_score >= 0.6 do
        ["Send personalized follow-up email" | actions]
      else
        actions
      end

    actions =
      if session.page_views >= 5 && is_nil(session.company_domain) do
        ["Offer content upgrade to capture contact info" | actions]
      else
        actions
      end

    actions =
      if Enum.any?(session.events, &(&1.event_type == "form_abandon")) do
        ["Retarget with simplified form or offer" | actions]
      else
        actions
      end

    Enum.reverse(actions)
  end
end
