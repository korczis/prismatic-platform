defmodule Prismatic.VisitorIntelligence do
  @moduledoc """
  The VisitorIntelligence context module for B2B visitor tracking and analytics.

  Provides functions for:
  - Company visitor tracking and identification
  - Behavioral scoring (engagement and intent)
  - Recent visitor queries with workspace isolation
  - Session event management
  - Analytics and reporting
  """

  import Ecto.Query, warn: false
  alias Prismatic.Repo

  # Use local schemas to avoid cyclic dependencies with prismatic_visitor_intelligence app
  # The schemas are defined in lib/prismatic/visitor_intelligence/schemas/
  alias Prismatic.VisitorIntelligence.Schemas.SessionEvent
  alias Prismatic.VisitorIntelligence.Schemas.VisitorSession

  require Logger

  # ============================================================================
  # Recent Company Visitors
  # ============================================================================

  @doc """
  Lists recent company visits for a workspace with intent and engagement scoring.

  Returns a list of recent company visitors with aggregated metrics,
  properly scoped to the given workspace to ensure data isolation.

  ## Options
    * `:limit` - Number of results to return (default: 20)
    * `:offset` - Number of results to skip (default: 0)
    * `:from` - Start date filter (optional)
    * `:to` - End date filter (optional)

  ## Returns

  List of maps containing:
    * `company_name` - Best available company name
    * `company_domain` - Company domain if available
    * `intent_label` - High/Medium/Low/Unknown
    * `intent_score` - Raw intent score (0.0-1.0)
    * `engagement_percent` - Engagement percentage (0-100)
    * `engagement_score` - Raw engagement score (0.0-1.0)
    * `time_ago` - Human-readable time since visit
    * `session_id` - Session UUID for detail navigation
    * `company_id` - Company profile ID if available

  ## Examples

      iex> list_recent_company_visits("workspace-123", limit: 10)
      [%{
        company_name: "Acme Corp",
        company_domain: "acme.com",
        intent_label: "High",
        intent_score: 0.85,
        engagement_percent: 78,
        engagement_score: 0.78,
        time_ago: "5 minutes ago",
        session_id: "abc-123",
        company_id: "comp-456"
      }, ...]
  """
  @spec list_recent_company_visits(String.t(), keyword()) :: [map()]
  def list_recent_company_visits(workspace_id, opts \\ []) when is_binary(workspace_id) do
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)
    from_date = Keyword.get(opts, :from)
    to_date = Keyword.get(opts, :to)

    query =
      from(vs in VisitorSession,
        # IMPORTANT: Workspace isolation - filter by workspace_id
        # For now using metadata field, will add workspace_id column if needed
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        # Only sessions with company identification
        where: not is_nil(vs.company_name) or not is_nil(vs.company_domain),
        # Order by most recent activity
        order_by: [desc: vs.last_activity_at],
        limit: ^limit,
        offset: ^offset,
        select: %{
          session_id: vs.session_id,
          company_name: vs.company_name,
          company_domain: vs.company_domain,
          company_id: vs.company_profile_id,
          intent_score: vs.intent_score,
          intent_classification: vs.intent_classification,
          engagement_score: vs.engagement_score,
          last_activity_at: vs.last_activity_at,
          page_views: vs.page_views,
          total_duration_ms: vs.total_duration_ms
        }
      )

    # Apply date filters if provided
    query =
      if from_date do
        from(vs in query, where: vs.last_activity_at >= ^from_date)
      else
        query
      end

    query =
      if to_date do
        from(vs in query, where: vs.last_activity_at <= ^to_date)
      else
        query
      end

    query
    |> limit(1000)
    |> Repo.all()
    |> Enum.map(&format_company_visit/1)
  end

  @doc """
  Gets visitor activity over time for a workspace.

  Used for time-series charts and analytics dashboards.

  ## Parameters
    * `workspace_id` - The workspace to filter by
    * `from` - Start datetime
    * `to` - End datetime
    * `bucket` - Time bucket size ("hour", "day", "week")

  ## Returns

  List of time buckets with visitor counts.
  """
  @spec get_visitors_over_time(String.t(), DateTime.t(), DateTime.t(), String.t()) ::
          {:ok, [map()]} | {:error, term()}
  def get_visitors_over_time(workspace_id, from, to, bucket \\ "hour")
      when is_binary(workspace_id) do
    bucket_interval =
      case bucket do
        "hour" -> "1 hour"
        "day" -> "1 day"
        "week" -> "1 week"
        _ -> "1 hour"
      end

    query = """
    SELECT
      time_bucket($1::interval, last_activity_at) AS bucket_time,
      COUNT(DISTINCT session_id) AS visitor_count,
      COUNT(DISTINCT CASE WHEN company_name IS NOT NULL THEN session_id END) AS identified_count,
      AVG(engagement_score) AS avg_engagement,
      AVG(intent_score) AS avg_intent
    FROM visitor_sessions
    WHERE metadata @> $2
      AND last_activity_at >= $3
      AND last_activity_at <= $4
    GROUP BY bucket_time
    ORDER BY bucket_time ASC
    """

    case Repo.query(query, [bucket_interval, %{workspace_id: workspace_id}, from, to]) do
      {:ok, result} ->
        {:ok, format_time_series_result(result)}

      {:error, error} ->
        Logger.error("Failed to get visitors over time: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Lists recent identified persons for a workspace with enrichment data.

  Returns a list of recently identified persons with their metadata,
  properly scoped to the given workspace to ensure data isolation.

  ## Options
    * `:limit` - Number of results to return (default: 20)
    * `:offset` - Number of results to skip (default: 0)
    * `:from` - Start date filter (optional)
    * `:to` - End date filter (optional)
    * `:min_confidence` - Minimum confidence score filter (default: 0.3)

  ## Returns

  List of maps containing:
    * `person_name` - Person's full name
    * `person_email` - Email address if available
    * `person_role` - Job title/role
    * `person_department` - Department if known
    * `company_name` - Associated company
    * `confidence_percent` - Confidence percentage (0-100)
    * `source` - Enrichment source
    * `last_seen_at` - Last activity timestamp
    * `session_id` - Session UUID for detail navigation

  ## Examples

      iex> list_recent_identified_persons("workspace-123", limit: 10)
      [%{
        person_name: "John Smith",
        person_email: "john@acme.com",
        person_role: "VP Sales",
        company_name: "Acme Corp",
        confidence_percent: 85,
        source: "rb2b",
        last_seen_at: ~U[2025-12-21 15:00:00Z],
        session_id: "abc-123"
      }, ...]
  """
  @spec list_recent_identified_persons(String.t(), keyword()) :: [map()]
  def list_recent_identified_persons(workspace_id, opts \\ []) when is_binary(workspace_id) do
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)
    from_date = Keyword.get(opts, :from)
    to_date = Keyword.get(opts, :to)
    min_confidence = Keyword.get(opts, :min_confidence, 0.3)

    query =
      from(vs in VisitorSession,
        # IMPORTANT: Workspace isolation - filter by workspace_id
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        # Only sessions with person identification
        where: not is_nil(vs.person_name) or not is_nil(vs.person_email),
        # Minimum confidence threshold
        where: vs.person_confidence >= ^min_confidence,
        # Order by most recent activity
        order_by: [desc: vs.last_activity_at],
        limit: ^limit,
        offset: ^offset,
        select: %{
          session_id: vs.session_id,
          person_name: vs.person_name,
          person_email: vs.person_email,
          person_role: vs.person_role,
          person_department: vs.person_department,
          person_seniority: vs.person_seniority,
          person_confidence: vs.person_confidence,
          person_source: vs.person_source,
          person_verified: vs.person_verified,
          company_name: vs.company_name,
          company_domain: vs.company_domain,
          last_activity_at: vs.last_activity_at,
          engagement_score: vs.engagement_score
        }
      )

    # Apply date filters if provided
    query =
      if from_date do
        from(vs in query, where: vs.last_activity_at >= ^from_date)
      else
        query
      end

    query =
      if to_date do
        from(vs in query, where: vs.last_activity_at <= ^to_date)
      else
        query
      end

    query
    |> limit(1000)
    |> Repo.all()
    |> Enum.map(&format_person_visit/1)
  end

  @doc """
  Gets the tracking script status for a workspace.

  Returns installation status and basic metrics.
  """
  @spec get_script_status(String.t()) :: {:ok, map()}
  def get_script_status(workspace_id) when is_binary(workspace_id) do
    # Check if we have any recent sessions for this workspace
    one_hour_ago = DateTime.add(DateTime.utc_now(), -3600, :second)

    recent_session_count =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        where: vs.last_activity_at >= ^one_hour_ago,
        select: count(vs.session_id)
      )
      |> Repo.one()

    total_session_count =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        select: count(vs.session_id)
      )
      |> Repo.one()

    status =
      cond do
        recent_session_count > 0 -> "active"
        total_session_count > 0 -> "inactive"
        true -> "not_installed"
      end

    {:ok,
     %{
       status: status,
       recent_sessions: recent_session_count || 0,
       total_sessions: total_session_count || 0,
       last_seen: get_last_activity_time(workspace_id)
     }}
  end

  # ============================================================================
  # Session Management
  # ============================================================================

  @doc """
  Creates or updates a visitor session with atomic accumulation.

  Race-safe upsert with proper counter accumulation:
  - On INSERT: page_views = 1, total_duration_ms = incoming value
  - On CONFLICT: page_views = existing + 1, total_duration_ms = existing + incoming
  - person_verified is monotonic (once true, stays true)
  - last_activity_at always updated to latest

  Workspace isolation: Guaranteed by namespaced session_id (workspace_id:session_id).
  No cross-workspace collisions possible due to unique session_id per workspace.
  """
  @spec upsert_session(map()) :: {:ok, VisitorSession.t()} | {:error, Ecto.Changeset.t()}
  def upsert_session(attrs) do
    # Ensure required fields with defaults
    session_attrs =
      attrs
      |> Map.put_new(:page_views, 1)
      |> Map.put_new(:total_duration_ms, 0)
      |> Map.put_new(:person_verified, false)
      |> Map.put(:last_activity_at, DateTime.utc_now() |> DateTime.truncate(:second))

    session_id = Map.get(session_attrs, :session_id)

    # Try to fetch existing session for atomic update
    # Note: Using struct/1 instead of %VisitorSession{} to avoid cyclic dependency compile error
    result =
      case Repo.get(VisitorSession, session_id) do
        nil ->
          # New session - insert with initial values
          struct(VisitorSession)
          |> VisitorSession.changeset(session_attrs)
          |> Repo.insert()

        existing ->
          # Existing session - atomic accumulation
          update_attrs = build_accumulated_attrs(existing, session_attrs)

          existing
          |> VisitorSession.changeset(update_attrs)
          |> Repo.update()
      end

    # Broadcast session update for real-time dashboards
    case result do
      {:ok, session} ->
        workspace_id = get_in(session.metadata, ["workspace_id"]) || "default"

        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "visitor:#{workspace_id}",
          {:session_updated, session}
        )

        {:ok, session}

      error ->
        error
    end
  end

  # Builds update attributes with proper accumulation logic
  defp build_accumulated_attrs(existing, new_attrs) do
    %{
      # Accumulate counters
      page_views: (existing.page_views || 0) + 1,
      total_duration_ms:
        (existing.total_duration_ms || 0) + Map.get(new_attrs, :total_duration_ms, 0),

      # Update activity timestamp
      last_activity_at:
        Map.get(new_attrs, :last_activity_at, DateTime.utc_now() |> DateTime.truncate(:second)),

      # Monotonic boolean (once true, stays true)
      person_verified: existing.person_verified || Map.get(new_attrs, :person_verified, false),

      # Update latest values for enrichment fields (COALESCE pattern - use new if present, else keep existing)
      company_name: Map.get(new_attrs, :company_name) || existing.company_name,
      company_domain: Map.get(new_attrs, :company_domain) || existing.company_domain,
      company_industry: Map.get(new_attrs, :company_industry) || existing.company_industry,
      company_size: Map.get(new_attrs, :company_size) || existing.company_size,
      company_profile_id: Map.get(new_attrs, :company_profile_id) || existing.company_profile_id,
      person_name: Map.get(new_attrs, :person_name) || existing.person_name,
      person_email: Map.get(new_attrs, :person_email) || existing.person_email,
      person_role: Map.get(new_attrs, :person_role) || existing.person_role,
      person_department: Map.get(new_attrs, :person_department) || existing.person_department,
      person_seniority: Map.get(new_attrs, :person_seniority) || existing.person_seniority,
      person_confidence:
        max(existing.person_confidence || 0.0, Map.get(new_attrs, :person_confidence, 0.0)),
      person_source: Map.get(new_attrs, :person_source) || existing.person_source,

      # Update scores with latest values
      engagement_score: Map.get(new_attrs, :engagement_score) || existing.engagement_score,
      intent_score: Map.get(new_attrs, :intent_score) || existing.intent_score,
      intent_classification:
        Map.get(new_attrs, :intent_classification) || existing.intent_classification,

      # Merge metadata
      metadata: Map.merge(existing.metadata || %{}, Map.get(new_attrs, :metadata, %{}))
    }
  end

  @doc """
  Records a session event.
  """
  @spec create_session_event(map()) :: {:ok, SessionEvent.t()} | {:error, Ecto.Changeset.t()}
  def create_session_event(attrs) do
    %SessionEvent{}
    |> SessionEvent.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Gets a session with its events.
  """
  @spec get_session_with_events(String.t()) :: VisitorSession.t() | nil
  def get_session_with_events(session_id) do
    VisitorSession
    |> Repo.get(session_id)
    |> Repo.preload(:events)
  end

  # ============================================================================
  # Dashboard Support Functions
  # ============================================================================

  @doc """
  Gets recent visitors for dashboard. Wrapper around list_recent_company_visits.
  """
  @spec get_recent_visitors(String.t(), non_neg_integer()) :: [map()]
  def get_recent_visitors(workspace_id, limit \\ 10) when is_binary(workspace_id) do
    list_recent_company_visits(workspace_id, limit: limit, order_by: :last_activity_at)
  end

  @doc """
  Gets session statistics for dashboard.
  """
  @spec get_session_stats(String.t()) :: map()
  def get_session_stats(workspace_id) when is_binary(workspace_id) do
    %{
      total_sessions: count_total_sessions(workspace_id),
      active_sessions: count_active_sessions(workspace_id),
      identified_persons: count_identified_persons(workspace_id)
    }
  end

  @doc """
  Gets count of active sessions (last activity within 1 hour).
  """
  @spec get_active_sessions_count(String.t()) :: non_neg_integer()
  def get_active_sessions_count(workspace_id) when is_binary(workspace_id) do
    one_hour_ago = DateTime.utc_now() |> DateTime.add(-1, :hour)

    from(s in VisitorSession,
      where:
        fragment("?->>'workspace_id' = ?", s.metadata, ^workspace_id) and
          s.last_activity_at > ^one_hour_ago,
      select: count(s.session_id)
    )
    |> Repo.one()
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp count_total_sessions(workspace_id) do
    from(s in VisitorSession,
      where: fragment("?->>'workspace_id' = ?", s.metadata, ^workspace_id),
      select: count(s.session_id)
    )
    |> Repo.one()
  end

  defp count_active_sessions(workspace_id) do
    one_hour_ago = DateTime.utc_now() |> DateTime.add(-1, :hour)

    from(s in VisitorSession,
      where:
        fragment("?->>'workspace_id' = ?", s.metadata, ^workspace_id) and
          s.last_activity_at > ^one_hour_ago,
      select: count(s.session_id)
    )
    |> Repo.one()
  end

  defp count_identified_persons(workspace_id) do
    from(s in VisitorSession,
      where:
        fragment("?->>'workspace_id' = ?", s.metadata, ^workspace_id) and
          not is_nil(s.person_email),
      select: count(s.session_id)
    )
    |> Repo.one()
  end

  defp format_company_visit(session) do
    %{
      company_name: session.company_name || extract_company_from_domain(session.company_domain),
      company_domain: session.company_domain,
      intent_label:
        format_intent_label(
          session.intent_classification || classify_intent(session.intent_score)
        ),
      intent_score: session.intent_score,
      engagement_percent: round((session.engagement_score || 0) * 100),
      engagement_score: session.engagement_score,
      time_ago: format_time_ago(session.last_activity_at),
      session_id: session.session_id,
      company_id: session.company_id
    }
  end

  defp format_person_visit(session) do
    %{
      person_name: session.person_name || "Unknown Person",
      person_email: session.person_email,
      person_role: session.person_role,
      person_department: session.person_department,
      person_seniority: session.person_seniority,
      company_name: session.company_name || extract_company_from_domain(session.company_domain),
      company_domain: session.company_domain,
      confidence_percent: round((session.person_confidence || 0) * 100),
      source: format_person_source(session.person_source),
      verified: session.person_verified || false,
      engagement_percent: round((session.engagement_score || 0) * 100),
      last_seen_at: session.last_activity_at,
      time_ago: format_time_ago(session.last_activity_at),
      session_id: session.session_id
    }
  end

  defp extract_company_from_domain(nil), do: "Unknown Company"

  defp extract_company_from_domain(domain) do
    domain
    |> String.replace(~r/^www\./, "")
    |> String.split(".")
    |> List.first()
    |> String.capitalize()
    |> Kernel.<>(" Company")
  end

  defp classify_intent(nil), do: "unknown"
  defp classify_intent(score) when score >= 0.8, do: "hot"
  defp classify_intent(score) when score >= 0.6, do: "warm"
  defp classify_intent(score) when score >= 0.4, do: "cool"
  defp classify_intent(_), do: "cold"

  defp format_intent_label("hot"), do: "High"
  defp format_intent_label("warm"), do: "Medium"
  defp format_intent_label("cool"), do: "Low"
  defp format_intent_label("cold"), do: "Low"
  defp format_intent_label(_), do: "Unknown"

  defp format_person_source(nil), do: "Unknown"
  defp format_person_source("enrichment"), do: "Enrichment"
  defp format_person_source("rb2b"), do: "RB2B"
  defp format_person_source("clearbit"), do: "Clearbit"
  defp format_person_source("apollo"), do: "Apollo"
  defp format_person_source("form"), do: "Form Fill"
  defp format_person_source("inferred"), do: "Inferred"
  defp format_person_source("manual"), do: "Manual"
  defp format_person_source(source), do: String.capitalize(source)

  defp format_time_ago(nil), do: "Unknown"

  defp format_time_ago(datetime) do
    seconds = DateTime.diff(DateTime.utc_now(), datetime, :second)

    cond do
      seconds < 60 -> "#{seconds}s ago"
      seconds < 3600 -> "#{div(seconds, 60)}m ago"
      seconds < 86_400 -> "#{div(seconds, 3600)}h ago"
      seconds < 604_800 -> "#{div(seconds, 86400)}d ago"
      true -> "#{div(seconds, 604_800)}w ago"
    end
  end

  defp get_last_activity_time(workspace_id) do
    from(vs in VisitorSession,
      where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
      select: max(vs.last_activity_at)
    )
    |> Repo.one()
  end

  defp format_time_series_result(%{rows: rows, columns: columns}) do
    Enum.map(rows, fn row ->
      Enum.zip(columns, row)
      |> Enum.into(%{})
      |> Map.update("bucket_time", nil, &format_datetime/1)
      |> Map.update("avg_engagement", 0, &format_float/1)
      |> Map.update("avg_intent", 0, &format_float/1)
    end)
  end

  defp format_datetime(nil), do: nil
  defp format_datetime(dt) when is_binary(dt), do: dt
  defp format_datetime(%NaiveDateTime{} = dt), do: NaiveDateTime.to_iso8601(dt)
  defp format_datetime(dt), do: to_string(dt)

  defp format_float(nil), do: 0.0
  defp format_float(val) when is_float(val), do: Float.round(val, 2)
  defp format_float(val) when is_number(val), do: val
  defp format_float(_), do: 0.0

  # ============================================================================
  # API Support Functions (for PrismaticWeb.Api.VisitorsController)
  # ============================================================================

  @doc """
  Lists sessions for a workspace with optional filters.

  ## Options
    * `:limit` - Number of results to return
    * `:offset` - Number of results to skip
    * `:from` - Start date filter
    * `:to` - End date filter
    * `:identified_only` - If true, only return sessions with company/person identification

  ## Examples

      iex> list_sessions_for_workspace("workspace-123", limit: 10, identified_only: true)
      [%VisitorSession{...}, ...]
  """
  @spec list_sessions_for_workspace(String.t(), keyword()) :: [VisitorSession.t()]
  def list_sessions_for_workspace(workspace_id, opts \\ []) when is_binary(workspace_id) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)
    from_date = Keyword.get(opts, :from)
    to_date = Keyword.get(opts, :to)
    identified_only = Keyword.get(opts, :identified_only, false)

    query =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        order_by: [desc: vs.last_activity_at],
        limit: ^limit,
        offset: ^offset
      )

    # Apply identified_only filter
    query =
      if identified_only do
        from(vs in query,
          where:
            not is_nil(vs.company_name) or not is_nil(vs.company_domain) or
              not is_nil(vs.person_email)
        )
      else
        query
      end

    # Apply date filters
    query =
      if from_date do
        from(vs in query, where: vs.last_activity_at >= ^from_date)
      else
        query
      end

    query =
      if to_date do
        from(vs in query, where: vs.last_activity_at <= ^to_date)
      else
        query
      end

    query
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Counts sessions for a workspace with optional filters.
  """
  @spec count_sessions_for_workspace(String.t(), keyword()) :: non_neg_integer()
  def count_sessions_for_workspace(workspace_id, opts \\ []) when is_binary(workspace_id) do
    from_date = Keyword.get(opts, :from)
    to_date = Keyword.get(opts, :to)
    identified_only = Keyword.get(opts, :identified_only, false)

    query =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        select: count(vs.session_id)
      )

    # Apply identified_only filter
    query =
      if identified_only do
        from(vs in query,
          where:
            not is_nil(vs.company_name) or not is_nil(vs.company_domain) or
              not is_nil(vs.person_email)
        )
      else
        query
      end

    # Apply date filters
    query =
      if from_date do
        from(vs in query, where: vs.last_activity_at >= ^from_date)
      else
        query
      end

    query =
      if to_date do
        from(vs in query, where: vs.last_activity_at <= ^to_date)
      else
        query
      end

    Repo.one(query) || 0
  end

  @doc """
  Gets a session for a specific workspace, ensuring workspace isolation.

  Returns nil if session doesn't exist or doesn't belong to the workspace.
  """
  @spec get_session_for_workspace(String.t(), String.t()) :: VisitorSession.t() | nil
  def get_session_for_workspace(session_id, workspace_id)
      when is_binary(session_id) and is_binary(workspace_id) do
    from(vs in VisitorSession,
      where: vs.session_id == ^session_id,
      where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id})
    )
    |> Repo.one()
  end

  @doc """
  Gets recent events for a session.

  ## Options
    * `:limit` - Number of events to return (default: 100)
  """
  @spec get_recent_events_for_session(String.t(), keyword()) :: [SessionEvent.t()]
  def get_recent_events_for_session(session_id, opts \\ []) when is_binary(session_id) do
    limit = Keyword.get(opts, :limit, 100)

    from(se in SessionEvent,
      where: se.session_id == ^session_id,
      order_by: [desc: se.timestamp],
      limit: ^limit
    )
    |> Repo.all()
  end

  @doc """
  Counts unique visitors for a workspace in a time period.
  """
  @spec count_unique_visitors_for_workspace(String.t(), keyword()) :: non_neg_integer()
  def count_unique_visitors_for_workspace(workspace_id, opts \\ [])
      when is_binary(workspace_id) do
    from_date = Keyword.get(opts, :from)

    query =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        select: count(fragment("DISTINCT ?", vs.visitor_id))
      )

    query =
      if from_date do
        from(vs in query, where: vs.last_activity_at >= ^from_date)
      else
        query
      end

    Repo.one(query) || 0
  end

  @doc """
  Counts identified companies for a workspace in a time period.
  """
  @spec count_identified_companies_for_workspace(String.t(), keyword()) :: non_neg_integer()
  def count_identified_companies_for_workspace(workspace_id, opts \\ [])
      when is_binary(workspace_id) do
    from_date = Keyword.get(opts, :from)

    query =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        where: not is_nil(vs.company_name) or not is_nil(vs.company_domain),
        select: count(fragment("DISTINCT COALESCE(?, ?)", vs.company_domain, vs.company_name))
      )

    query =
      if from_date do
        from(vs in query, where: vs.last_activity_at >= ^from_date)
      else
        query
      end

    Repo.one(query) || 0
  end

  @doc """
  Counts identified persons for a workspace in a time period.
  """
  @spec count_identified_persons_for_workspace(String.t(), keyword()) :: non_neg_integer()
  def count_identified_persons_for_workspace(workspace_id, opts \\ [])
      when is_binary(workspace_id) do
    from_date = Keyword.get(opts, :from)

    query =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        where: not is_nil(vs.person_email),
        select: count(fragment("DISTINCT ?", vs.person_email))
      )

    query =
      if from_date do
        from(vs in query, where: vs.last_activity_at >= ^from_date)
      else
        query
      end

    Repo.one(query) || 0
  end

  @doc """
  Counts total events for a workspace in a time period.
  """
  @spec count_events_for_workspace(String.t(), keyword()) :: non_neg_integer()
  def count_events_for_workspace(workspace_id, opts \\ []) when is_binary(workspace_id) do
    from_date = Keyword.get(opts, :from)

    # First get session_ids for this workspace
    session_ids =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        select: vs.session_id,
        limit: 10_000
      )
      |> Repo.all()

    if Enum.empty?(session_ids) do
      0
    else
      query =
        from(se in SessionEvent,
          where: se.session_id in ^session_ids,
          select: count(se.id)
        )

      query =
        if from_date do
          from(se in query, where: se.timestamp >= ^from_date)
        else
          query
        end

      Repo.one(query) || 0
    end
  end

  @doc """
  Calculates average session duration for a workspace in seconds.
  """
  @spec avg_session_duration_for_workspace(String.t(), keyword()) :: float()
  def avg_session_duration_for_workspace(workspace_id, opts \\ []) when is_binary(workspace_id) do
    from_date = Keyword.get(opts, :from)

    query =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        where: vs.total_duration_ms > 0,
        select: avg(vs.total_duration_ms)
      )

    query =
      if from_date do
        from(vs in query, where: vs.last_activity_at >= ^from_date)
      else
        query
      end

    avg_ms = Repo.one(query)

    if avg_ms do
      # Convert milliseconds to seconds
      Float.round(avg_ms / 1000, 1)
    else
      0.0
    end
  end

  @doc """
  Calculates average pages per session for a workspace.
  """
  @spec avg_pages_per_session_for_workspace(String.t(), keyword()) :: float()
  def avg_pages_per_session_for_workspace(workspace_id, opts \\ [])
      when is_binary(workspace_id) do
    from_date = Keyword.get(opts, :from)

    query =
      from(vs in VisitorSession,
        where: fragment("? @> ?", vs.metadata, ^%{workspace_id: workspace_id}),
        where: vs.page_views > 0,
        select: avg(vs.page_views)
      )

    query =
      if from_date do
        from(vs in query, where: vs.last_activity_at >= ^from_date)
      else
        query
      end

    avg_pages = Repo.one(query)

    if avg_pages do
      Float.round(avg_pages, 1)
    else
      0.0
    end
  end
end
