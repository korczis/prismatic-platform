defmodule PrismaticVisitorIntelligence.Pipeline.DatabaseStorage do
  @moduledoc """
  Database storage module for the Broadway pipeline.
  Handles batch inserts and updates to visitor tables.

  HAWKEYE-4 Implementation: Database persistence integration
  """

  require Logger
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Schemas.{VisitorEvent, VisitorSession}
  alias PrismaticVisitorIntelligence.Enrichment.{CompanyEnricher, PeopleDataFetcher}

  @doc """
  Stores a batch of events and sessions in the database.
  Updates existing sessions and creates new ones as needed.
  """
  def store_batch(events) when is_list(events) do
    # Group events by session ID
    events_by_session = Enum.group_by(events, &Map.get(&1, :session_id))

    # Process each session
    results = Enum.map(events_by_session, fn {session_id, session_events} ->
      with {:ok, session} <- upsert_session(session_id, session_events),
           {:ok, _events} <- insert_events(session, session_events),
           {:ok, _} <- maybe_trigger_enrichment(session) do
        {:ok, session}
      else
        error ->
          Logger.error("[DatabaseStorage] Failed to store session #{session_id}: #{inspect(error)}")
          error
      end
    end)

    successful = Enum.count(results, fn {status, _} -> status == :ok end)
    failed = length(results) - successful

    Logger.info("[DatabaseStorage] Stored #{successful}/#{length(events_by_session)} sessions")

    if failed > 0 do
      {:error, %{successful: successful, failed: failed, total: length(results)}}
    else
      {:ok, successful}
    end
  end

  # Upsert visitor session with aggregated data
  defp upsert_session(session_id, events) do
    # Get the latest event for session metadata
    latest_event = Enum.max_by(events, &Map.get(&1, :timestamp), DateTime, fn -> List.first(events) end)
    first_event = Enum.min_by(events, &Map.get(&1, :timestamp), DateTime, fn -> List.first(events) end)

    # Calculate session metrics
    page_views = length(events)
    first_timestamp = Map.get(first_event, :timestamp)
    latest_timestamp = Map.get(latest_event, :timestamp)

    duration_ms = if first_timestamp && latest_timestamp do
      DateTime.diff(latest_timestamp, first_timestamp, :millisecond)
    else
      0
    end

    # Build session attributes
    attrs = build_session_attrs(session_id, latest_event, %{
      page_views: page_views,
      total_duration_ms: duration_ms,
      first_event: first_event,
      events_count: length(events)
    })

    # Try to update existing session first
    case Repo.get(VisitorSession, session_id) do
      nil ->
        # Create new session
        %VisitorSession{}
        |> Ecto.Changeset.change(attrs)
        |> Repo.insert()

      existing ->
        # Update existing session
        updated_attrs = merge_session_attrs(existing, attrs)
        existing
        |> Ecto.Changeset.change(updated_attrs)
        |> Repo.update()
    end
  end

  # Build session attributes from event data
  defp build_session_attrs(session_id, event, metrics) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      session_id: session_id,
      fingerprint: Map.get(event, :fingerprint, generate_fingerprint(event)),
      ip_address: parse_ip_address(Map.get(event, :ip_address, nil)),
      user_agent: Map.get(event, :user_agent, nil),

      # Location data from IP enrichment
      country_code: get_in(event, [:location, :country]),
      region: get_in(event, [:location, :region]),
      city: get_in(event, [:location, :city]),
      timezone: get_in(event, [:location, :timezone]),
      latitude: get_in(event, [:location, :latitude]),
      longitude: get_in(event, [:location, :longitude]),

      # Device info
      device_type: get_in(event, [:device, :type]),
      os: get_in(event, [:device, :os]),
      browser: get_in(event, [:device, :browser]),
      screen_resolution: get_in(event, [:screen_resolution]),

      # Metrics
      page_views: Map.get(metrics, :page_views, nil),
      total_duration_ms: Map.get(metrics, :total_duration_ms, nil),
      engagement_score: Map.get(event, :engagement_score, 0.0),
      intent_score: Map.get(event, :intent_score, 0.0),
      intent_classification: Map.get(event, :intent_category, nil),

      # Company data (if available from IP enrichment)
      company_name: get_in(event, [:company, :name]),
      company_domain: get_in(event, [:company, :domain]),
      company_data: Map.get(event, :company, nil),

      # UTM parameters
      utm_source: Map.get(event, :utm_source, nil),
      utm_medium: Map.get(event, :utm_medium, nil),
      utm_campaign: Map.get(event, :utm_campaign, nil),
      utm_term: Map.get(event, :utm_term, nil),
      utm_content: Map.get(event, :utm_content, nil),

      # Traffic source
      referrer_url: Map.get(event, :referrer, nil),
      referrer_domain: extract_domain(Map.get(event, :referrer, nil)),
      traffic_source: classify_traffic_source(event),

      # Consent and compliance
      consent_given: Map.get(event, :consent_given, false),
      consent_timestamp: Map.get(event, :consent_timestamp, nil),

      # Status
      enrichment_status: "pending",
      metadata: Map.get(event, :metadata, %{}),
      tags: Map.get(event, :tags, []),

      # Timestamps
      first_seen_at: get_in(metrics, [:first_event, :timestamp]) || now,
      last_activity_at: Map.get(event, :timestamp, now),
      is_active: true,
      inserted_at: now,
      updated_at: now
    }
  end

  # Merge attributes for existing session update
  defp merge_session_attrs(existing, new_attrs) do
    %{
      # Update metrics (accumulate)
      page_views: existing.page_views + (Map.get(new_attrs, :page_views, 0)),
      total_duration_ms: existing.total_duration_ms + (Map.get(new_attrs, :total_duration_ms, 0)),

      # Update scores (take latest)
      engagement_score: Map.get(new_attrs, :engagement_score, existing.engagement_score),
      intent_score: Map.get(new_attrs, :intent_score, existing.intent_score),
      intent_classification: Map.get(new_attrs, :intent_classification, existing.intent_classification),

      # Update activity timestamp
      last_activity_at: Map.get(new_attrs, :last_activity_at, existing.last_activity_at),

      # Merge metadata
      metadata: Map.merge(existing.metadata || %{}, Map.get(new_attrs, :metadata, %{})),

      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # Insert individual events
  defp insert_events(%VisitorSession{} = session, events) do
    event_records = Enum.map(events, fn event ->
      %{
        id: Ecto.UUID.generate(),
        session_id: session.session_id,
        event_id: Map.get(event, :event_id, generate_event_id()),
        event_type: Map.get(event, :type, "pageview"),
        page_url: Map.get(event, :url, Map.get(event, :page_url, nil)),
        page_path: extract_path(Map.get(event, :url, Map.get(event, :page_url, nil))),
        page_title: Map.get(event, :page_title, nil),
        referrer: Map.get(event, :referrer, nil),
        referrer_domain: extract_domain(Map.get(event, :referrer, nil)),
        timestamp: Map.get(event, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second)),
        time_on_page_seconds: Map.get(event, :time_on_page, nil),
        scroll_depth_percent: Map.get(event, :scroll_depth, nil),
        click_target: Map.get(event, :click_target, nil),
        form_id: Map.get(event, :form_id, nil),
        utm_source: Map.get(event, :utm_source, nil),
        utm_medium: Map.get(event, :utm_medium, nil),
        utm_campaign: Map.get(event, :utm_campaign, nil),
        utm_term: Map.get(event, :utm_term, nil),
        utm_content: Map.get(event, :utm_content, nil),
        screen_width: Map.get(event, :screen_width, nil),
        screen_height: Map.get(event, :screen_height, nil),
        user_agent: Map.get(event, :user_agent, nil),
        metadata: Map.get(event, :metadata, %{}),
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)

    # Batch insert events
    case Repo.insert_all(VisitorEvent, event_records, on_conflict: :nothing) do
      {count, _} ->
        Logger.debug("[DatabaseStorage] Inserted #{count} events for session #{session.session_id}")
        {:ok, count}
    end
  end

  # Trigger enrichment for high-value sessions
  defp maybe_trigger_enrichment(%VisitorSession{} = session) do
    should_enrich = session.enrichment_status == "pending" &&
                    session.page_views >= 3 &&
                    session.engagement_score > 0.5

    if should_enrich do
      # Spawn async task to enrich (don't block the pipeline)
      Task.start(fn ->
        Logger.info("[DatabaseStorage] Triggering enrichment for session #{session.session_id}")

        # Company enrichment
        CompanyEnricher.enrich_session(session.session_id)

        # People data enrichment (only if company data found)
        PeopleDataFetcher.fetch_people_for_session(session.session_id)
      end)
    end

    {:ok, :checked}
  end

  # Helper functions

  defp generate_fingerprint(event) do
    data = "#{Map.get(event, :ip_address, nil)}:#{Map.get(event, :user_agent, nil)}:#{Map.get(event, :screen_resolution, nil)}"
    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower) |> binary_part(0, 16)
  end

  defp generate_event_id do
    Ecto.UUID.generate()
  end

  defp parse_ip_address(nil), do: nil
  defp parse_ip_address(ip) when is_binary(ip) do
    case :inet.parse_address(String.to_charlist(ip)) do
      {:ok, parsed} -> parsed
      _ -> nil
    end
  end
  defp parse_ip_address(ip), do: ip

  defp extract_domain(nil), do: nil
  defp extract_domain(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{host: host} when is_binary(host) -> host
      _ -> nil
    end
  end

  defp extract_path(nil), do: nil
  defp extract_path(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{path: path} when is_binary(path) -> path
      _ -> "/"
    end
  end

  @doc """
  Gets a session by ID.
  """
  @spec get_session(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_session(session_id) when is_binary(session_id) do
    case Repo.get(VisitorSession, session_id) do
      nil -> {:error, :not_found}
      session -> {:ok, session}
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
