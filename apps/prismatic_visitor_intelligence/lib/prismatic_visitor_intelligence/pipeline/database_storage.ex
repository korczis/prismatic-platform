defmodule PrismaticVisitorIntelligence.Pipeline.DatabaseStorage do
  @moduledoc """
  Database storage module for the Broadway pipeline.
  Handles batch inserts and updates to visitor tables.

  HAWKEYE-4 Implementation: Database persistence integration

  ## Modes

  - **ETS Mode** (default): Uses in-memory ETS tables for fast access
  - **Database Mode**: Uses Ecto for PostgreSQL persistence (requires schema setup)

  ## Usage

      # Store batch of events
      {:ok, count} = DatabaseStorage.store_batch(events)

      # Get session data
      {:ok, session} = DatabaseStorage.get_session("sess_abc123")

  """

  require Logger

  alias PrismaticVisitorIntelligence.Cache

  @doc """
  Stores a batch of events and sessions.
  Currently operates in ETS-only mode for high performance.
  """
  @spec store_batch([map()]) :: {:ok, non_neg_integer()} | {:error, map()}
  def store_batch(events) when is_list(events) do
    events_by_session = Enum.group_by(events, &Map.get(&1, :session_id))

    results = Enum.map(events_by_session, fn {session_id, session_events} ->
      try do
        latest_event = List.last(session_events)
        session_data = build_session_data(session_id, session_events, latest_event)
        Cache.put(:visitor_sessions, session_id, session_data)
        {:ok, session_id}
      rescue
        e ->
          Logger.error("[DatabaseStorage] Failed to store session #{session_id}: #{inspect(e)}")
          {:error, e}
      end
    end)

    successful = Enum.count(results, fn {status, _} -> status == :ok end)
    failed = length(results) - successful

    Logger.debug("[DatabaseStorage] Stored #{successful}/#{length(events_by_session)} sessions")

    if failed > 0 do
      {:error, %{successful: successful, failed: failed, total: length(results)}}
    else
      {:ok, successful}
    end
  end

  @doc """
  Get a session by ID.
  """
  @spec get_session(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_session(session_id) do
    Cache.get(:visitor_sessions, session_id)
  end

  @doc """
  Delete a session by ID.
  """
  @spec delete_session(String.t()) :: :ok
  def delete_session(session_id) do
    Cache.delete(:visitor_sessions, session_id)
  end

  # Build session data from events
  defp build_session_data(session_id, events, latest_event) do
    first_event = List.first(events)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    first_timestamp = Map.get(first_event, :timestamp, now)
    latest_timestamp = Map.get(latest_event, :timestamp, now)

    duration_ms = if is_struct(first_timestamp, DateTime) and is_struct(latest_timestamp, DateTime) do
      DateTime.diff(latest_timestamp, first_timestamp, :millisecond)
    else
      0
    end

    %{
      session_id: session_id,
      fingerprint: Map.get(latest_event, :fingerprint, generate_fingerprint(latest_event)),
      ip_address: Map.get(latest_event, :ip_address),
      user_agent: Map.get(latest_event, :user_agent),
      device_type: get_in(latest_event, [:device, :type]) || "unknown",

      # Location
      country_code: get_in(latest_event, [:location, :country]),
      region: get_in(latest_event, [:location, :region]),
      city: get_in(latest_event, [:location, :city]),

      # Metrics
      page_views: length(events),
      total_duration_ms: duration_ms,
      engagement_score: Map.get(latest_event, :engagement_score, 0.0),
      intent_score: Map.get(latest_event, :intent_score, 0.0),

      # Company data
      company_name: get_in(latest_event, [:company, :name]),
      company_domain: get_in(latest_event, [:company, :domain]),

      # UTM parameters
      utm_source: Map.get(latest_event, :utm_source),
      utm_medium: Map.get(latest_event, :utm_medium),
      utm_campaign: Map.get(latest_event, :utm_campaign),

      # Traffic source
      referrer_url: Map.get(latest_event, :referrer),
      referrer_domain: extract_domain(Map.get(latest_event, :referrer)),
      traffic_source: classify_traffic_source(latest_event),

      # Events
      events: events,
      events_count: length(events),

      # Timestamps
      first_seen_at: first_timestamp,
      last_activity_at: latest_timestamp,
      is_active: true,
      updated_at: now
    }
  end

  defp generate_fingerprint(event) do
    data = "#{Map.get(event, :ip_address)}:#{Map.get(event, :user_agent)}"
    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower) |> binary_part(0, 16)
  end

  defp extract_domain(nil), do: nil
  defp extract_domain(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{host: host} when is_binary(host) -> host
      _ -> nil
    end
  end

  defp classify_traffic_source(%{referrer: nil, utm_source: nil}), do: "direct"
  defp classify_traffic_source(%{utm_source: source}) when is_binary(source), do: "campaign"
  defp classify_traffic_source(%{referrer: referrer}) when is_binary(referrer) do
    cond do
      String.contains?(referrer, ["google.", "bing.", "yahoo.", "duckduckgo."]) -> "organic"
      String.contains?(referrer, ["facebook.", "twitter.", "linkedin.", "instagram."]) -> "social"
      true -> "referral"
    end
  end
  defp classify_traffic_source(_), do: "unknown"
end
