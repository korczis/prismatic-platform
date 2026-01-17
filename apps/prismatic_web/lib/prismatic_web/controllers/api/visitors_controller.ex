defmodule PrismaticWeb.API.VisitorsController do
  @moduledoc """
  Authenticated REST API for retrieving visitor intelligence data.

  Provides workspace-isolated access to visitor sessions, events, and analytics.
  All data is automatically scoped to the authenticated user's workspace_id.

  ## Endpoints

  - GET /api/visitors/sessions - List recent sessions
  - GET /api/visitors/sessions/:session_id - Get session details with events
  - GET /api/visitors/summary - Get workspace analytics summary

  ## Authentication

  Requires Bearer token authentication via APIAuth plug.

  ## Workspace Isolation

  All queries are automatically filtered by the current user's workspace_id
  to ensure complete data isolation between workspaces.
  """

  use PrismaticWeb, :controller

  alias Prismatic.VisitorIntelligence

  require Logger

  action_fallback PrismaticWeb.FallbackController

  @doc """
  Lists recent visitor sessions for the workspace.

  ## Query Parameters

  - `limit` - Number of results to return (default: 50, max: 100)
  - `offset` - Number of results to skip for pagination (default: 0)
  - `from` - ISO8601 datetime to filter sessions after
  - `to` - ISO8601 datetime to filter sessions before
  - `identified_only` - If "true", only return sessions with company/person identification

  ## Response

  Returns paginated list of sessions with basic visitor information.
  """
  def sessions(conn, params) do
    workspace_id = get_workspace_id(conn)

    with {:ok, limit} <- parse_limit(params),
         {:ok, offset} <- parse_offset(params),
         {:ok, from_date} <- parse_datetime(params["from"]),
         {:ok, to_date} <- parse_datetime(params["to"]) do
      opts = [
        limit: limit,
        offset: offset,
        from: from_date,
        to: to_date,
        identified_only: params["identified_only"] == "true"
      ]

      sessions = VisitorIntelligence.list_sessions_for_workspace(workspace_id, opts)
      total = VisitorIntelligence.count_sessions_for_workspace(workspace_id, opts)

      json(conn, %{
        sessions: Enum.map(sessions, &format_session/1),
        pagination: %{
          limit: limit,
          offset: offset,
          total: total,
          has_more: offset + limit < total
        }
      })
    else
      {:error, :invalid_limit} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid limit parameter"})

      {:error, :invalid_offset} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid offset parameter"})

      {:error, :invalid_datetime} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid datetime format. Use ISO8601"})
    end
  end

  @doc """
  Gets detailed session information including recent events.

  ## Path Parameters

  - `session_id` - UUID of the session to retrieve

  ## Response

  Returns session details with recent events and enrichment data.
  Returns 404 if session not found or not owned by workspace.
  """
  def session_detail(conn, %{"session_id" => session_id}) do
    workspace_id = get_workspace_id(conn)

    case VisitorIntelligence.get_session_for_workspace(session_id, workspace_id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Session not found"})

      session ->
        events = VisitorIntelligence.get_recent_events_for_session(session_id, limit: 100)

        json(conn, %{
          session: format_session_detail(session),
          events: Enum.map(events, &format_event/1),
          metadata: %{
            retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          }
        })
    end
  end

  @doc """
  Gets summary statistics for the workspace.

  ## Query Parameters

  - `period` - Time period for stats: "1h", "24h" (default), "7d", "30d"

  ## Response

  Returns aggregated statistics for the specified time period.
  """
  def summary(conn, params) do
    workspace_id = get_workspace_id(conn)
    period = params["period"] || "24h"

    case parse_period(period) do
      {:ok, period_seconds} ->
        from_date =
          DateTime.utc_now()
          |> DateTime.add(-period_seconds, :second)
          |> DateTime.truncate(:second)

        opts = [from: from_date]

        stats = %{
          total_sessions: VisitorIntelligence.count_sessions_for_workspace(workspace_id, opts),
          unique_visitors: VisitorIntelligence.count_unique_visitors_for_workspace(workspace_id, opts),
          identified_companies: VisitorIntelligence.count_identified_companies_for_workspace(workspace_id, opts),
          identified_persons: VisitorIntelligence.count_identified_persons_for_workspace(workspace_id, opts),
          total_events: VisitorIntelligence.count_events_for_workspace(workspace_id, opts),
          avg_session_duration_seconds: VisitorIntelligence.avg_session_duration_for_workspace(workspace_id, opts),
          avg_pages_per_session: VisitorIntelligence.avg_pages_per_session_for_workspace(workspace_id, opts)
        }

        json(conn, %{
          workspace_id: workspace_id,
          period: period,
          stats: stats,
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
        })

      {:error, :invalid_period} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: "Invalid period. Use: 1h, 24h, 7d, or 30d"})
    end
  end

  # Legacy endpoints for backward compatibility
  # These will be deprecated in favor of the new endpoints above

  @doc """
  GET /api/v1/visitors - Legacy endpoint

  Returns last 50 visitors for authenticated customer.
  Includes pagination via limit and offset query params.
  """
  def index(conn, params) do
    # Redirect to new sessions endpoint
    sessions(conn, params)
  end

  @doc """
  GET /api/v1/visitors/:session_id - Legacy endpoint

  Returns detailed visitor profile with epistemic metadata.
  """
  def show(conn, %{"session_id" => session_id} = params) do
    # Redirect to new session_detail endpoint
    session_detail(conn, Map.put(params, "session_id", session_id))
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_workspace_id(conn) do
    # APIAuth plug ensures current_user exists
    # For backward compatibility, also check customer_id
    cond do
      Map.has_key?(conn.assigns, :current_user) ->
        Map.get(conn.assigns.current_user, :workspace_id, "default")

      Map.has_key?(conn.assigns, :customer_id) ->
        conn.assigns.customer_id

      true ->
        "default"
    end
  end

  defp parse_limit(params) do
    limit = params["limit"] || "50"

    case Integer.parse(limit) do
      {num, ""} when num > 0 and num <= 100 -> {:ok, num}
      # Cap at 100
      {num, ""} when num > 100 -> {:ok, 100}
      _ -> {:error, :invalid_limit}
    end
  end

  defp parse_offset(params) do
    offset = params["offset"] || "0"

    case Integer.parse(offset) do
      {num, ""} when num >= 0 -> {:ok, num}
      _ -> {:error, :invalid_offset}
    end
  end

  defp parse_datetime(nil), do: {:ok, nil}
  defp parse_datetime(""), do: {:ok, nil}

  defp parse_datetime(datetime_str) do
    case DateTime.from_iso8601(datetime_str) do
      {:ok, datetime, _offset} -> {:ok, datetime}
      _ -> {:error, :invalid_datetime}
    end
  end

  defp parse_period("1h"), do: {:ok, 3600}
  defp parse_period("24h"), do: {:ok, 86_400}
  defp parse_period("7d"), do: {:ok, 604_800}
  defp parse_period("30d"), do: {:ok, 2_592_000}
  defp parse_period(_), do: {:error, :invalid_period}

  defp format_session(session) do
    %{
      session_id: session.session_id,
      visitor_id: session.visitor_id,
      first_seen_at: format_datetime(session.first_seen_at),
      last_activity_at: format_datetime(session.last_activity_at),
      page_views: session.page_views || 0,
      total_duration_seconds: div(session.total_duration_ms || 0, 1000),
      ip_address: mask_ip_address(session.ip_address),
      user_agent: session.user_agent,
      referrer: session.referrer,
      company: format_company_info(session),
      person: format_person_info(session),
      scores: %{
        engagement: Float.round(session.engagement_score || 0.0, 2),
        intent: Float.round(session.intent_score || 0.0, 2),
        intent_classification: session.intent_classification
      }
    }
  end

  defp format_session_detail(session) do
    base = format_session(session)

    Map.merge(base, %{
      location: format_location_info(session),
      technology: format_technology_info(session),
      behavior: format_behavior_info(session),
      metadata: session.metadata || %{}
    })
  end

  defp format_event(event) do
    %{
      event_id: event.id,
      event_type: event.event_type,
      page_url: event.page_url,
      page_title: event.page_title,
      timestamp: format_datetime(event.timestamp),
      duration_ms: event.duration_ms,
      metadata: event.metadata || %{}
    }
  end

  defp format_company_info(session) do
    if session.company_name || session.company_domain do
      %{
        name: session.company_name,
        domain: session.company_domain,
        industry: session.company_industry,
        size: session.company_size,
        profile_id: session.company_profile_id
      }
      |> Enum.reject(fn {_, v} -> is_nil(v) end)
      |> Map.new()
    end
  end

  defp format_person_info(session) do
    if session.person_name || session.person_email do
      %{
        name: session.person_name,
        email: mask_email(session.person_email),
        role: session.person_role,
        department: session.person_department,
        seniority: session.person_seniority,
        confidence: Float.round(session.person_confidence || 0.0, 2),
        source: session.person_source,
        verified: session.person_verified || false
      }
      |> Enum.reject(fn {_, v} -> is_nil(v) end)
      |> Map.new()
    end
  end

  defp format_location_info(session) do
    %{
      ip: mask_ip_address(session.ip_address),
      city: session.city,
      region: session.region,
      country: session.country,
      country_code: session.country_code,
      timezone: session.timezone
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp format_technology_info(session) do
    %{
      browser: session.browser,
      browser_version: session.browser_version,
      os: session.os,
      os_version: session.os_version,
      device_type: session.device_type,
      screen_resolution: session.screen_resolution
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp format_behavior_info(session) do
    %{
      entry_page: session.entry_page,
      exit_page: session.exit_page,
      page_views: session.page_views || 0,
      total_duration_seconds: div(session.total_duration_ms || 0, 1000),
      avg_time_per_page_seconds: calculate_avg_time_per_page(session),
      bounce: session.page_views == 1,
      return_visitor: Map.get(session.metadata || %{}, "return_visitor", false)
    }
    |> Enum.reject(fn {_, v} -> is_nil(v) end)
    |> Map.new()
  end

  defp calculate_avg_time_per_page(session) do
    if session.page_views && session.page_views > 0 && session.total_duration_ms do
      div(session.total_duration_ms, session.page_views * 1000)
    else
      0
    end
  end

  defp mask_ip_address(nil), do: nil

  defp mask_ip_address(ip) do
    # Mask last octet for privacy
    case String.split(ip, ".") do
      [a, b, c, _d] -> "#{a}.#{b}.#{c}.xxx"
      _ -> "xxx.xxx.xxx.xxx"
    end
  end

  defp mask_email(nil), do: nil

  defp mask_email(email) do
    case String.split(email, "@") do
      [local, domain] ->
        masked_local = String.slice(local, 0..2) <> "***"
        "#{masked_local}@#{domain}"

      _ ->
        "***@***.***"
    end
  end

  defp format_datetime(nil), do: nil
  defp format_datetime(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp format_datetime(%NaiveDateTime{} = dt), do: NaiveDateTime.to_iso8601(dt)
  defp format_datetime(dt) when is_binary(dt), do: dt
end
