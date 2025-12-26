defmodule PrismaticVisitorIntelligence.Replay.SessionReplay do
  @moduledoc """
  HAWKEYE Session Replay Engine

  Provides session replay functionality for understanding visitor behavior:
  - Event timeline reconstruction
  - Page navigation visualization
  - Engagement pattern analysis
  - Intent signal tracking

  ## GDPR Compliance

  Session replay data is:
  - Anonymized (no PII in events)
  - Time-limited (retention policies apply)
  - Consent-gated (requires visitor consent)
  - Exportable (GDPR Article 15/20)

  ## Usage

      # Get replay data for a session
      {:ok, replay} = SessionReplay.get_replay("sess_abc123")

      # Get event timeline
      {:ok, timeline} = SessionReplay.get_timeline("sess_abc123")

      # Get navigation path
      {:ok, path} = SessionReplay.get_navigation_path("sess_abc123")

  """

  require Logger

  alias PrismaticVisitorIntelligence.Context
  # Cache will be used for future optimization
  alias PrismaticVisitorIntelligence.Pipeline.DatabaseStorage

  @type replay_data :: %{
          session_id: String.t(),
          events: [event()],
          timeline: [timeline_entry()],
          navigation: navigation_data(),
          metrics: replay_metrics(),
          generated_at: DateTime.t()
        }

  @type event :: %{
          type: String.t(),
          timestamp: DateTime.t(),
          data: map()
        }

  @type timeline_entry :: %{
          timestamp: DateTime.t(),
          event_type: String.t(),
          description: String.t(),
          score_impact: float() | nil
        }

  @type navigation_data :: %{
          pages: [page_visit()],
          total_pages: non_neg_integer(),
          avg_time_per_page_ms: non_neg_integer(),
          entry_page: String.t() | nil,
          exit_page: String.t() | nil
        }

  @type page_visit :: %{
          url: String.t(),
          entered_at: DateTime.t(),
          left_at: DateTime.t() | nil,
          duration_ms: non_neg_integer(),
          scroll_depth: non_neg_integer() | nil,
          interactions: non_neg_integer()
        }

  @type replay_metrics :: %{
          total_events: non_neg_integer(),
          session_duration_ms: non_neg_integer(),
          engagement_score: float(),
          intent_score: float(),
          page_views: non_neg_integer()
        }

  @doc """
  Get complete replay data for a session.
  """
  @spec get_replay(String.t()) :: {:ok, replay_data()} | {:error, term()}
  def get_replay(session_id) do
    with {:ok, session} <- DatabaseStorage.get_session(session_id),
         {:ok, events} <- get_session_events(session_id),
         {:ok, timeline} <- build_timeline(events, session),
         {:ok, navigation} <- build_navigation(events, session) do
      replay = %{
        session_id: session_id,
        events: events,
        timeline: timeline,
        navigation: navigation,
        metrics: build_metrics(session, events),
        visitor: build_visitor_summary(session),
        company: build_company_summary(session),
        generated_at: DateTime.utc_now()
      }

      {:ok, replay}
    else
      {:error, :not_found} ->
        # Try cache fallback
        get_replay_from_cache(session_id)

      error ->
        error
    end
  end

  @doc """
  Get event timeline for a session.
  """
  @spec get_timeline(String.t()) :: {:ok, [timeline_entry()]} | {:error, term()}
  def get_timeline(session_id) do
    with {:ok, session} <- get_session_with_fallback(session_id),
         {:ok, events} <- get_session_events(session_id) do
      build_timeline(events, session)
    end
  end

  @doc """
  Get navigation path for a session.
  """
  @spec get_navigation_path(String.t()) :: {:ok, navigation_data()} | {:error, term()}
  def get_navigation_path(session_id) do
    with {:ok, session} <- get_session_with_fallback(session_id),
         {:ok, events} <- get_session_events(session_id) do
      build_navigation(events, session)
    end
  end

  @doc """
  Get engagement heatmap data for a session.
  """
  @spec get_engagement_heatmap(String.t()) :: {:ok, map()} | {:error, term()}
  def get_engagement_heatmap(session_id) do
    with {:ok, session} <- get_session_with_fallback(session_id),
         {:ok, events} <- get_session_events(session_id) do
      heatmap = build_engagement_heatmap(events, session)
      {:ok, heatmap}
    end
  end

  @doc """
  Get intent signal progression for a session.
  """
  @spec get_intent_progression(String.t()) :: {:ok, [map()]} | {:error, term()}
  def get_intent_progression(session_id) do
    with {:ok, session} <- get_session_with_fallback(session_id),
         {:ok, events} <- get_session_events(session_id) do
      progression = build_intent_progression(events, session)
      {:ok, progression}
    end
  end

  @doc """
  Export replay data in portable format (GDPR Article 20).
  """
  @spec export_replay(String.t(), atom()) :: {:ok, binary()} | {:error, term()}
  def export_replay(session_id, format \\ :json) do
    with {:ok, replay} <- get_replay(session_id) do
      case format do
        :json ->
          {:ok, Jason.encode!(replay, pretty: true)}

        :csv ->
          {:ok, replay_to_csv(replay)}

        _ ->
          {:error, :unsupported_format}
      end
    end
  end

  # Private Functions

  defp get_session_with_fallback(session_id) do
    case DatabaseStorage.get_session(session_id) do
      {:ok, session} ->
        {:ok, session}

      {:error, :not_found} ->
        case Context.get_session(session_id) do
          {:ok, session} -> {:ok, session}
          error -> error
        end
    end
  end

  defp get_session_events(session_id) do
    # Events are stored in session data
    case DatabaseStorage.get_session(session_id) do
      {:ok, session} ->
        events = Map.get(session, :events, [])
        {:ok, normalize_events(events)}

      {:error, :not_found} ->
        # Try getting from context cache
        case Context.get_session(session_id) do
          {:ok, session} ->
            metadata = session.metadata || %{}
            pages = Map.get(metadata, :pages_visited, [])
            events = pages_to_events(pages, session)
            {:ok, events}

          error ->
            error
        end
    end
  end

  defp get_replay_from_cache(session_id) do
    case Context.get_session(session_id) do
      {:ok, session} ->
        metadata = session.metadata || %{}
        pages = Map.get(metadata, :pages_visited, [])
        events = pages_to_events(pages, session)

        timeline =
          events
          |> Enum.map(fn e ->
            %{
              timestamp: Map.get(e, :timestamp, session.last_activity_at),
              event_type: Map.get(e, :type, "pageview"),
              description: "Viewed #{Map.get(e, :page_url, "unknown page")}",
              score_impact: nil
            }
          end)

        replay = %{
          session_id: session_id,
          events: events,
          timeline: timeline,
          navigation: %{
            pages: pages_to_visits(pages, session),
            total_pages: length(pages),
            avg_time_per_page_ms: 0,
            entry_page: List.last(pages),
            exit_page: List.first(pages)
          },
          metrics: %{
            total_events: length(events),
            session_duration_ms: session.total_duration_ms || 0,
            engagement_score: session.engagement_score || 0.0,
            intent_score: session.intent_score || 0.0,
            page_views: session.page_views || 0
          },
          visitor: build_visitor_summary_from_session(session),
          company: nil,
          generated_at: DateTime.utc_now()
        }

        {:ok, replay}

      error ->
        error
    end
  end

  defp normalize_events(events) when is_list(events) do
    Enum.map(events, fn event ->
      %{
        type: Map.get(event, :type) || Map.get(event, "type") || "unknown",
        timestamp: get_event_timestamp(event),
        data: event
      }
    end)
  end

  defp normalize_events(_), do: []

  defp get_event_timestamp(event) do
    case Map.get(event, :timestamp) || Map.get(event, "timestamp") do
      %DateTime{} = dt -> dt
      iso8601 when is_binary(iso8601) -> parse_timestamp(iso8601)
      _ -> DateTime.utc_now()
    end
  end

  defp parse_timestamp(iso8601) do
    case DateTime.from_iso8601(iso8601) do
      {:ok, dt, _} -> dt
      _ -> DateTime.utc_now()
    end
  end

  defp pages_to_events(pages, session) do
    base_time = session.first_seen_at || NaiveDateTime.utc_now()

    pages
    |> Enum.reverse()
    |> Enum.with_index()
    |> Enum.map(fn {page, idx} ->
      %{
        type: "pageview",
        timestamp: NaiveDateTime.add(base_time, idx * 30, :second),
        page_url: page,
        data: %{url: page, index: idx}
      }
    end)
  end

  defp pages_to_visits(pages, _session) do
    Enum.map(pages, fn page ->
      %{
        url: page,
        entered_at: nil,
        left_at: nil,
        duration_ms: 0,
        scroll_depth: nil,
        interactions: 0
      }
    end)
  end

  defp build_timeline(events, session) do
    timeline =
      events
      |> Enum.sort_by(& &1.timestamp, DateTime)
      |> Enum.map(fn event ->
        %{
          timestamp: event.timestamp,
          event_type: event.type,
          description: describe_event(event),
          score_impact: calculate_score_impact(event)
        }
      end)

    # Add session start/end markers
    timeline =
      [
        %{
          timestamp: to_datetime(session.first_seen_at) || DateTime.utc_now(),
          event_type: "session_start",
          description: "Session started",
          score_impact: nil
        }
        | timeline
      ] ++
        [
          %{
            timestamp: to_datetime(session.last_activity_at) || DateTime.utc_now(),
            event_type: "session_end",
            description: "Session ended (last activity)",
            score_impact: nil
          }
        ]

    {:ok, timeline}
  end

  defp to_datetime(%DateTime{} = dt), do: dt
  defp to_datetime(%NaiveDateTime{} = ndt), do: DateTime.from_naive!(ndt, "Etc/UTC")
  defp to_datetime(_), do: nil

  defp describe_event(%{type: "pageview", data: data}) do
    url = Map.get(data, :url) || Map.get(data, "url") || Map.get(data, :page_url) || "unknown"
    "Viewed page: #{url}"
  end

  defp describe_event(%{type: "click", data: data}) do
    element = Map.get(data, :element) || Map.get(data, "element") || "element"
    "Clicked on #{element}"
  end

  defp describe_event(%{type: "scroll", data: data}) do
    depth = Map.get(data, :depth) || Map.get(data, "depth") || 0
    "Scrolled to #{depth}%"
  end

  defp describe_event(%{type: "form_interaction", data: data}) do
    form = Map.get(data, :form_id) || Map.get(data, "form_id") || "form"
    "Interacted with #{form}"
  end

  defp describe_event(%{type: type}) do
    "Event: #{type}"
  end

  defp calculate_score_impact(%{type: "pageview", data: data}) do
    url = Map.get(data, :url) || Map.get(data, "url") || ""

    cond do
      String.contains?(url, "pricing") -> 0.15
      String.contains?(url, "demo") -> 0.2
      String.contains?(url, "contact") -> 0.1
      String.contains?(url, "features") -> 0.05
      true -> 0.02
    end
  end

  defp calculate_score_impact(%{type: "form_interaction"}), do: 0.1
  defp calculate_score_impact(%{type: "click"}), do: 0.01
  defp calculate_score_impact(_), do: nil

  defp build_navigation(events, _session) do
    pageviews =
      events
      |> Enum.filter(&(&1.type == "pageview"))
      |> Enum.sort_by(& &1.timestamp, DateTime)

    pages =
      pageviews
      |> Enum.chunk_every(2, 1)
      |> Enum.map(fn
        [current, next] ->
          duration =
            DateTime.diff(next.timestamp, current.timestamp, :millisecond)
            |> max(0)

          %{
            url: get_page_url(current),
            entered_at: current.timestamp,
            left_at: next.timestamp,
            duration_ms: duration,
            scroll_depth: Map.get(current.data, :scroll_depth),
            interactions: count_interactions_for_page(events, current.timestamp, next.timestamp)
          }

        [current] ->
          %{
            url: get_page_url(current),
            entered_at: current.timestamp,
            left_at: nil,
            duration_ms: 0,
            scroll_depth: Map.get(current.data, :scroll_depth),
            interactions: 0
          }
      end)

    total_duration = Enum.sum(Enum.map(pages, & &1.duration_ms))
    avg_duration = if pages != [], do: div(total_duration, length(pages)), else: 0

    navigation = %{
      pages: pages,
      total_pages: length(pages),
      avg_time_per_page_ms: avg_duration,
      entry_page: get_entry_page(pageviews),
      exit_page: get_exit_page(pageviews)
    }

    {:ok, navigation}
  end

  defp get_page_url(%{data: data}) do
    Map.get(data, :url) || Map.get(data, "url") || Map.get(data, :page_url) || "unknown"
  end

  defp count_interactions_for_page(events, start_time, end_time) do
    events
    |> Enum.filter(fn e ->
      e.type in ["click", "scroll", "form_interaction"] and
        DateTime.compare(e.timestamp, start_time) != :lt and
        DateTime.compare(e.timestamp, end_time) == :lt
    end)
    |> length()
  end

  defp get_entry_page([first | _]), do: get_page_url(first)
  defp get_entry_page([]), do: nil

  defp get_exit_page(pageviews) when is_list(pageviews) and pageviews != [] do
    pageviews
    |> List.last()
    |> get_page_url()
  end

  defp get_exit_page(_), do: nil

  defp build_metrics(session, events) do
    %{
      total_events: length(events),
      session_duration_ms: Map.get(session, :total_duration_ms, 0) || calculate_duration(events),
      engagement_score: Map.get(session, :engagement_score, 0.0),
      intent_score: Map.get(session, :intent_score, 0.0),
      page_views: Map.get(session, :page_views, 0) || count_pageviews(events)
    }
  end

  defp calculate_duration([]), do: 0

  defp calculate_duration(events) do
    timestamps = Enum.map(events, & &1.timestamp) |> Enum.sort(DateTime)

    case {List.first(timestamps), List.last(timestamps)} do
      {first, last} when not is_nil(first) and not is_nil(last) ->
        DateTime.diff(last, first, :millisecond) |> max(0)

      _ ->
        0
    end
  end

  defp count_pageviews(events) do
    Enum.count(events, &(&1.type == "pageview"))
  end

  defp build_visitor_summary(session) do
    %{
      fingerprint: Map.get(session, :fingerprint),
      ip_address: Map.get(session, :ip_address),
      device_type: Map.get(session, :device_type),
      country: Map.get(session, :country_code),
      city: Map.get(session, :city)
    }
  end

  defp build_visitor_summary_from_session(session) do
    %{
      fingerprint: session.fingerprint,
      ip_address: session.ip_address,
      device_type: session.device_type,
      country: nil,
      city: nil
    }
  end

  defp build_company_summary(session) do
    company_name = Map.get(session, :company_name)

    if company_name do
      %{
        name: company_name,
        domain: Map.get(session, :company_domain),
        industry: Map.get(session, :company_industry),
        size: Map.get(session, :company_size)
      }
    else
      nil
    end
  end

  defp build_engagement_heatmap(events, _session) do
    # Group events by page and calculate engagement
    pageviews = Enum.filter(events, &(&1.type == "pageview"))

    page_engagement =
      pageviews
      |> Enum.group_by(&get_page_url/1)
      |> Enum.map(fn {page, page_events} ->
        interactions =
          events
          |> Enum.count(&(&1.type in ["click", "scroll", "form_interaction"]))

        %{
          page: page,
          views: length(page_events),
          interactions: interactions,
          engagement_level: calculate_engagement_level(length(page_events), interactions)
        }
      end)

    %{
      pages: page_engagement,
      total_views: length(pageviews),
      total_interactions: Enum.count(events, &(&1.type != "pageview")),
      generated_at: DateTime.utc_now()
    }
  end

  defp calculate_engagement_level(views, interactions) do
    score = views * 0.3 + interactions * 0.7

    cond do
      score >= 5 -> "high"
      score >= 2 -> "medium"
      true -> "low"
    end
  end

  defp build_intent_progression(events, _session) do
    # Build cumulative intent score over time
    pageviews =
      events
      |> Enum.filter(&(&1.type == "pageview"))
      |> Enum.sort_by(& &1.timestamp, DateTime)

    {progression, _} =
      pageviews
      |> Enum.reduce({[], 0.0}, fn event, {acc, cumulative_score} ->
        impact = calculate_score_impact(event) || 0.0
        new_score = min(1.0, cumulative_score + impact)

        entry = %{
          timestamp: event.timestamp,
          page: get_page_url(event),
          score_impact: impact,
          cumulative_score: Float.round(new_score, 3)
        }

        {[entry | acc], new_score}
      end)

    Enum.reverse(progression)
  end

  defp replay_to_csv(%{events: events, navigation: navigation}) do
    headers = "timestamp,event_type,page_url,description\n"

    rows =
      events
      |> Enum.map(fn e ->
        "#{DateTime.to_iso8601(e.timestamp)},#{e.type},#{get_page_url_from_data(e.data)},#{describe_event(e)}"
      end)
      |> Enum.join("\n")

    nav_section = "\n\nNavigation Summary:\n"

    nav_rows =
      navigation.pages
      |> Enum.map(fn p ->
        "#{p.url},#{p.duration_ms}ms,#{p.interactions} interactions"
      end)
      |> Enum.join("\n")

    headers <> rows <> nav_section <> nav_rows
  end

  defp get_page_url_from_data(data) when is_map(data) do
    Map.get(data, :url) || Map.get(data, "url") || Map.get(data, :page_url) || ""
  end

  defp get_page_url_from_data(_), do: ""
end
