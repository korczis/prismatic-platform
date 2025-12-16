defmodule PrismaticVisitorIntelligence.Pipeline.DatabaseStorage do
  @moduledoc """
  Database storage module for the Broadway pipeline.
  Handles batch inserts and updates to visitor tables.

  HAWKEYE-4 Implementation: Database persistence integration
  """

  require Logger
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, VisitorEvent}
  alias PrismaticVisitorIntelligence.Enrichment.{CompanyEnricher, PeopleDataFetcher}
  import Ecto.Query

  @doc """
  Stores a batch of events and sessions in the database.
  Updates existing sessions and creates new ones as needed.
  """
  def store_batch(events) when is_list(events) do
    # Group events by session ID
    events_by_session = Enum.group_by(events, & &1[:session_id])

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
    Logger.info("[DatabaseStorage] Stored #{successful}/#{length(events_by_session)} sessions")

    {:ok, successful}
  end

  # Upsert visitor session with aggregated data
  defp upsert_session(session_id, events) do
    # Get the latest event for session metadata
    latest_event = Enum.max_by(events, & &1[:timestamp], DateTime, fn -> List.first(events) end)
    first_event = Enum.min_by(events, & &1[:timestamp], DateTime, fn -> List.first(events) end)

    # Calculate session metrics
    page_views = length(events)
    duration_ms = if first_event[:timestamp] && latest_event[:timestamp] do
      DateTime.diff(latest_event[:timestamp], first_event[:timestamp], :millisecond)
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
      fingerprint: event[:fingerprint] || generate_fingerprint(event),
      ip_address: parse_ip_address(event[:ip_address]),
      user_agent: event[:user_agent],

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
      page_views: metrics[:page_views],
      total_duration_ms: metrics[:total_duration_ms],
      engagement_score: event[:engagement_score] || 0.0,
      intent_score: event[:intent_score] || 0.0,
      intent_classification: event[:intent_category],

      # Company data (if available from IP enrichment)
      company_name: get_in(event, [:company, :name]),
      company_domain: get_in(event, [:company, :domain]),
      company_data: event[:company],

      # UTM parameters
      utm_source: event[:utm_source],
      utm_medium: event[:utm_medium],
      utm_campaign: event[:utm_campaign],
      utm_term: event[:utm_term],
      utm_content: event[:utm_content],

      # Traffic source
      referrer_url: event[:referrer],
      referrer_domain: extract_domain(event[:referrer]),
      traffic_source: classify_traffic_source(event),

      # Consent and compliance
      consent_given: event[:consent_given] || false,
      consent_timestamp: event[:consent_timestamp],

      # Status
      enrichment_status: "pending",
      metadata: event[:metadata] || %{},
      tags: event[:tags] || [],

      # Timestamps
      first_seen_at: metrics[:first_event][:timestamp] || now,
      last_activity_at: event[:timestamp] || now,
      is_active: true,
      inserted_at: now,
      updated_at: now
    }
  end

  # Merge attributes for existing session update
  defp merge_session_attrs(existing, new_attrs) do
    %{
      # Update metrics (accumulate)
      page_views: existing.page_views + (new_attrs[:page_views] || 0),
      total_duration_ms: existing.total_duration_ms + (new_attrs[:total_duration_ms] || 0),

      # Update scores (take latest)
      engagement_score: new_attrs[:engagement_score] || existing.engagement_score,
      intent_score: new_attrs[:intent_score] || existing.intent_score,
      intent_classification: new_attrs[:intent_classification] || existing.intent_classification,

      # Update activity timestamp
      last_activity_at: new_attrs[:last_activity_at] || existing.last_activity_at,

      # Merge metadata
      metadata: Map.merge(existing.metadata || %{}, new_attrs[:metadata] || %{}),

      updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # Insert individual events
  defp insert_events(%VisitorSession{} = session, events) do
    event_records = Enum.map(events, fn event ->
      %{
        id: Ecto.UUID.generate(),
        session_id: session.session_id,
        event_id: event[:event_id] || generate_event_id(),
        event_type: event[:type] || "pageview",
        page_url: event[:url] || event[:page_url],
        page_path: extract_path(event[:url] || event[:page_url]),
        page_title: event[:page_title],
        referrer: event[:referrer],
        referrer_domain: extract_domain(event[:referrer]),
        timestamp: event[:timestamp] || DateTime.utc_now() |> DateTime.truncate(:second),
        time_on_page_seconds: event[:time_on_page],
        scroll_depth_percent: event[:scroll_depth],
        click_target: event[:click_target],
        form_id: event[:form_id],
        utm_source: event[:utm_source],
        utm_medium: event[:utm_medium],
        utm_campaign: event[:utm_campaign],
        utm_term: event[:utm_term],
        utm_content: event[:utm_content],
        screen_width: event[:screen_width],
        screen_height: event[:screen_height],
        user_agent: event[:user_agent],
        metadata: event[:metadata] || %{},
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
    data = "#{event[:ip_address]}:#{event[:user_agent]}:#{event[:screen_resolution]}"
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