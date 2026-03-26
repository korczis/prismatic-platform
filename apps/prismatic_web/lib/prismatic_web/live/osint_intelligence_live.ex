defmodule PrismaticWeb.OSINTIntelligenceLive do
  @moduledoc """
  Real-time OSINT Intelligence Dashboard with comprehensive analytics.

  Features:
  - Live investigation progress tracking
  - Real-time entity discovery visualization
  - OSINT source performance analytics
  - Interactive Chart.js visualizations
  - Mobile-responsive Flowbite design
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.OSINTComponents

  alias PrismaticWeb.Contexts.OsintPersistent

  require Logger

  # 5 seconds for real-time updates
  @update_interval 5_000
  # Keep charts performant
  @max_chart_points 20

  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket = assign_defaults(socket)

    if connected?(socket) do
      # Subscribe to real-time intelligence streams
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "intelligence:osint")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "intelligence:investigations")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "intelligence:sources")

      # Set up periodic updates
      :timer.send_interval(@update_interval, self(), :refresh_metrics)

      # Initial data load
      _socket = load_initial_data(socket)
    end

    {:ok, socket}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # Real-time event handlers
  def handle_info({:intelligence_update, "osint", data}, socket) do
    socket =
      socket
      |> update_investigation_metrics(data)
      |> push_chart_update("investigation_activity", data)

    {:noreply, socket}
  end

  def handle_info({:intelligence_update, "sources", data}, socket) do
    socket =
      socket
      |> update_sources_performance(data)
      |> push_chart_update("sources_performance", data)

    {:noreply, socket}
  end

  def handle_info(:refresh_metrics, socket) do
    socket = refresh_all_metrics(socket)
    {:noreply, socket}
  end

  def handle_info(msg, socket) do
    Logger.debug("OSINTIntelligenceLive received unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  # Event handlers
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_dashboard", _params, socket) do
    socket =
      socket
      |> put_flash(:info, "Dashboard refreshed")
      |> refresh_all_metrics()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_auto_refresh", %{"enabled" => enabled}, socket) do
    auto_refresh = enabled == "true"

    socket =
      socket
      |> assign(:auto_refresh_enabled, auto_refresh)
      |> put_flash(:info, if(auto_refresh, do: "Auto-refresh enabled", else: "Auto-refresh disabled"))

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_metrics", _params, socket) do
    metrics_data = prepare_export_data(socket.assigns)

    push_event(socket, "download_csv", %{
      filename: "osint_metrics_#{Date.utc_today()}.csv",
      data: metrics_data
    })

    {:noreply, put_flash(socket, :info, "Metrics exported successfully")}
  end

  # Private functions
  defp assign_defaults(socket) do
    socket
    |> assign(:page_title, "OSINT Intelligence Center")
    |> assign(:auto_refresh_enabled, true)
    |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
    |> assign(:loading, true)
    |> assign(:active_investigations, 0)
    |> assign(:entities_discovered_today, 0)
    |> assign(:sources_queried_per_minute, 0)
    |> assign(:verification_rate, 0.0)
    |> assign(:top_sources, [])
    |> assign(:recent_discoveries, [])
    |> assign(:investigation_activity_data, [])
    |> assign(:sources_performance_data, [])
    |> assign(:entity_distribution_data, [])
    |> assign(:system_health, %{status: :unknown, score: 0})
  end

  defp load_initial_data(socket) do
    # Load real data from OSINT system
    case get_osint_metrics() do
      {:ok, metrics} ->
        socket
        |> assign(:loading, false)
        |> assign(:active_investigations, metrics.active_investigations)
        |> assign(:entities_discovered_today, metrics.entities_discovered_today)
        |> assign(:sources_queried_per_minute, metrics.sources_queried_per_minute)
        |> assign(:verification_rate, metrics.verification_rate)
        |> assign(:top_sources, metrics.top_sources)
        |> assign(:recent_discoveries, metrics.recent_discoveries)
        |> assign(:investigation_activity_data, metrics.activity_data)
        |> assign(:sources_performance_data, metrics.performance_data)
        |> assign(:entity_distribution_data, metrics.distribution_data)
        |> assign(:system_health, metrics.system_health)
        |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

      {:error, reason} ->
        Logger.error("Failed to load OSINT metrics: #{inspect(reason)}")

        socket
        |> assign(:loading, false)
        |> put_flash(:error, "Failed to load dashboard data")
    end
  end

  defp refresh_all_metrics(socket) do
    if socket.assigns.auto_refresh_enabled do
      load_initial_data(socket)
    else
      socket
    end
  end

  defp update_investigation_metrics(socket, data) do
    socket
    |> assign(:active_investigations, Map.get(data, :active_investigations) || socket.assigns.active_investigations)
    |> assign(
      :entities_discovered_today,
      Map.get(data, :entities_discovered) || socket.assigns.entities_discovered_today
    )
    |> update(:investigation_activity_data, fn activity_data ->
      new_point = %{
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        investigations: Map.get(data, :active_investigations, 0),
        discoveries: Map.get(data, :entities_discovered, 0)
      }

      Enum.take([new_point | activity_data], @max_chart_points)
    end)
  end

  defp update_sources_performance(socket, data) do
    socket
    |> assign(
      :sources_queried_per_minute,
      Map.get(data, :sources_per_minute) || socket.assigns.sources_queried_per_minute
    )
    |> assign(:top_sources, Map.get(data, :top_sources) || socket.assigns.top_sources)
    |> update(:sources_performance_data, fn performance_data ->
      if Map.get(data, :performance_data) do
        Map.get(data, :performance_data)
      else
        performance_data
      end
    end)
  end

  defp push_chart_update(socket, chart_id, data) do
    push_event(socket, "update_chart", %{
      chart_id: chart_id,
      data: data,
      timestamp: System.system_time(:millisecond)
    })

    socket
  end

  defp get_osint_metrics do
    # Get metrics from various OSINT sources
    active_investigations = count_active_investigations()
    entities_today = count_entities_discovered_today()
    sources_per_minute = calculate_sources_queried_per_minute()
    verification_rate = calculate_verification_rate()
    top_sources = get_top_performing_sources(5)
    recent_discoveries = get_recent_entity_discoveries(10)

    # Generate sample chart data for now
    activity_data = generate_activity_chart_data()
    performance_data = generate_performance_chart_data()
    distribution_data = generate_distribution_chart_data()

    system_health = get_system_health_from_telemetry()

    {:ok,
     %{
       active_investigations: active_investigations,
       entities_discovered_today: entities_today,
       sources_queried_per_minute: sources_per_minute,
       verification_rate: verification_rate,
       top_sources: top_sources,
       recent_discoveries: recent_discoveries,
       activity_data: activity_data,
       performance_data: performance_data,
       distribution_data: distribution_data,
       system_health: system_health
     }}
  rescue
    e in [ArgumentError, MatchError, ErlangError, RuntimeError, KeyError] ->
      Logger.error("Error getting OSINT metrics: #{inspect(e)}")
      {:error, e}
  end

  defp get_system_health_from_telemetry do
    case :ets.lookup(:osint_metrics, :system_health) do
      [{:system_health, health}] when is_map(health) ->
        %{
          status: Map.get(health, :status, :unknown),
          score: Map.get(health, :score, 0)
        }

      _ ->
        %{status: :unknown, score: 0}
    end
  rescue
    _e in [ArgumentError] ->
      %{status: :unknown, score: 0}
  end

  # Data integration functions - query real OSINT data
  # Query actual investigations database using OsintPersistent context
  defp count_active_investigations do
    case OsintPersistent.get_investigation_metrics() do
      %{active_investigations: count} when is_integer(count) ->
        count

      %{total_investigations: total} when is_integer(total) ->
        # Fallback to total if active not available
        total

      _ ->
        # Fallback: Count investigations with status :in_progress or :active
        count_active_investigations_from_list()
    end
  rescue
    e in [ArgumentError, MatchError, FunctionClauseError, ErlangError, RuntimeError] ->
      Logger.warning("Failed to query investigations database: #{inspect(e)}")
      count_active_investigations_from_list()
  end

  defp count_active_investigations_from_list do
    # Fallback: Query investigations list and count active ones
    case OsintPersistent.list_investigations(page_size: 1000) do
      {:ok, %{investigations: investigations}} ->
        investigations
        |> Enum.filter(&(&1.status in [:in_progress, :active]))
        |> length()

      _ ->
        # No active investigations data available
        0
    end
  rescue
    e in [ArgumentError, MatchError, ErlangError] ->
      Logger.warning("Failed to count active investigations from list: #{inspect(e)}")
      0
  end

  # Query entities discovered since midnight from investigations and reports
  # Get midnight today in UTC
  defp count_entities_discovered_today do
    today_midnight =
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_date() |> DateTime.new!(~T[00:00:00])

    # Option 1: Query from investigations created today
    investigation_entities = count_entities_from_investigations_since(today_midnight)

    # Option 2: Query from OSINT reports created today
    report_entities = count_entities_from_reports_since(today_midnight)

    # Total unique entities discovered
    investigation_entities + report_entities
  rescue
    e in [ArgumentError, MatchError, FunctionClauseError, RuntimeError] ->
      Logger.warning("Failed to count entities discovered today: #{inspect(e)}")
      count_entities_from_telemetry()
  end

  defp count_entities_from_investigations_since(since_datetime) do
    # Query investigations created since specified datetime
    case OsintPersistent.list_investigations(page_size: 10_000) do
      {:ok, %{investigations: investigations}} ->
        investigations
        |> Enum.filter(&DateTime.after?(&1.created_at, since_datetime))
        |> Enum.flat_map(fn inv ->
          # Extract entities from findings, results, and metadata
          findings_entities = inv |> Map.get(:findings, []) |> extract_entities_from_findings()
          results_entities = inv |> Map.get(:results, %{}) |> extract_entities_from_results()
          metadata_entities = inv |> Map.get(:metadata, %{}) |> extract_entities_from_metadata()

          findings_entities ++ results_entities ++ metadata_entities
        end)
        |> Enum.uniq()
        |> length()

      _ ->
        0
    end
  rescue
    e in [ArgumentError, MatchError, FunctionClauseError, KeyError] ->
      Logger.warning("Failed to count entities from investigations: #{inspect(e)}")
      0
  end

  defp count_entities_from_reports_since(since_datetime) do
    # Query OSINT reports created since midnight
    case OsintPersistent.get_recent_reports(1000) do
      reports when is_list(reports) ->
        reports
        |> Enum.filter(&DateTime.after?(&1.created_at, since_datetime))
        |> Enum.flat_map(fn report ->
          # Extract entities from report findings
          report
          |> Map.get(:findings, [])
          |> Enum.flat_map(& &1.related_entities)
        end)
        |> Enum.uniq()
        |> length()

      _ ->
        0
    end
  rescue
    e in [ArgumentError, MatchError, FunctionClauseError, KeyError] ->
      Logger.warning("Failed to count entities from reports: #{inspect(e)}")
      0
  end

  defp extract_entities_from_findings(findings) when is_list(findings) do
    Enum.flat_map(findings, fn finding ->
      case finding do
        %{related_entities: entities} when is_list(entities) -> entities
        _ -> []
      end
    end)
  end

  defp extract_entities_from_findings(_), do: []

  defp extract_entities_from_results(results) when is_map(results) do
    # Extract entities from various result structures
    Map.get(results, :entities, []) ++
      Map.get(results, :discovered_entities, []) ++
      Map.get(results, :related_entities, [])
  end

  defp extract_entities_from_results(_), do: []

  defp extract_entities_from_metadata(metadata) when is_map(metadata) do
    # Extract entities from metadata
    Map.get(metadata, :entities, []) ++
      Map.get(metadata, :target_entities, [])
  end

  defp extract_entities_from_metadata(_), do: []

  defp count_entities_from_telemetry do
    # Fallback: Get entity count from telemetry/ETS
    case :ets.lookup(:osint_metrics, :entities_discovered_today) do
      [{:entities_discovered_today, count}] when is_integer(count) ->
        count

      _ ->
        # No telemetry data for entity count
        0
    end
  end

  defp calculate_sources_queried_per_minute do
    # Calculate real query rate based on telemetry data
    case :ets.lookup(:osint_metrics, :query_rate) do
      [{:query_rate, rate}] ->
        rate

      [] ->
        # Fallback: calculate from recent query timestamps
        calculate_query_rate_from_timestamps()
    end
  end

  defp calculate_query_rate_from_timestamps do
    # Get query timestamps from last minute
    now = System.system_time(:millisecond)
    one_minute_ago = now - 60_000

    case :ets.lookup(:osint_metrics, :recent_queries) do
      [{:recent_queries, timestamps}] ->
        recent_count =
          timestamps
          |> Enum.filter(&(&1 >= one_minute_ago))
          |> length()

        recent_count

      [] ->
        # No query rate data available
        0
    end
  end

  defp calculate_verification_rate do
    # Calculate verification rate based on successful verifications vs total verifications
    case :ets.lookup(:osint_metrics, :verification_data) do
      [{:verification_data, data}] ->
        total_verifications = Map.get(data, :total, 0)
        successful_verifications = Map.get(data, :successful, 0)

        if total_verifications > 0 do
          Float.round(successful_verifications / total_verifications, 3)
        else
          0.0
        end

      [] ->
        # Fallback to conservative estimate based on system health
        calculate_fallback_verification_rate()
    end
  end

  defp calculate_fallback_verification_rate do
    # No verification data available - return zero until real data arrives
    0.0
  end

  defp get_top_performing_sources(limit) do
    # Get real source performance data from telemetry
    case :ets.lookup(:osint_metrics, :source_performance) do
      [{:source_performance, sources}] when is_list(sources) ->
        sources
        |> Enum.sort_by(& &1.success_rate, :desc)
        |> Enum.take(limit)

      [] ->
        # Fallback: Try to get from OSINT source registry
        get_sources_from_registry(limit)
    end
  end

  defp get_sources_from_registry(limit) do
    # Attempt to query registered OSINT sources
    case :ets.lookup(:osint_metrics, :registered_sources) do
      [{:registered_sources, sources}] ->
        sources
        |> Enum.map(&calculate_source_performance/1)
        |> Enum.sort_by(& &1.success_rate, :desc)
        |> Enum.take(limit)

      [] ->
        # Final fallback: Return baseline performance data
        get_baseline_source_performance(limit)
    end
  end

  defp calculate_source_performance(source) do
    queries = Map.get(source, :query_count, 0)
    successful = Map.get(source, :successful_queries, 0)

    success_rate =
      if queries > 0 do
        Float.round(successful / queries, 2)
      else
        0.0
      end

    %{
      name: Map.get(source, :name, "Unknown Source"),
      queries: queries,
      success_rate: success_rate
    }
  end

  defp get_baseline_source_performance(_limit) do
    # No source performance data available - populates from OSINT source telemetry
    []
  end

  # Get real recent entity discoveries from investigations and reports
  # Query recent investigations and extract discovered entities
  defp get_recent_entity_discoveries(limit) do
    investigation_discoveries = get_discoveries_from_investigations(limit * 2)

    # Query recent OSINT reports and extract entities
    report_discoveries = get_discoveries_from_reports(limit * 2)

    # Combine, sort by discovery time, and take the most recent
    (investigation_discoveries ++ report_discoveries)
    |> Enum.sort_by(& &1.discovered_at, {:desc, DateTime})
    |> Enum.take(limit)
  rescue
    e in [ArgumentError, MatchError, FunctionClauseError, KeyError, RuntimeError] ->
      Logger.warning("Failed to get recent entity discoveries: #{inspect(e)}")
      get_discoveries_from_telemetry(limit)
  end

  defp get_discoveries_from_investigations(limit) do
    # Query recent investigations and extract discovered entities
    case OsintPersistent.list_investigations(page_size: 100) do
      {:ok, %{investigations: investigations}} ->
        investigations
        |> Enum.take(limit)
        |> Enum.flat_map(fn investigation ->
          # Extract entities from investigation results and findings
          entities_from_investigation(investigation)
        end)
        |> Enum.take(limit)

      _ ->
        []
    end
  rescue
    e in [ArgumentError, MatchError, FunctionClauseError, KeyError] ->
      Logger.warning("Failed to get discoveries from investigations: #{inspect(e)}")
      []
  end

  defp entities_from_investigation(investigation) do
    # Extract entities from investigation structure
    findings = Map.get(investigation, :findings, [])
    results = Map.get(investigation, :results, %{})

    created_at =
      Map.get(
        investigation,
        :created_at,
        DateTime.truncate(DateTime.utc_now(), :second)
      )

    verification_status = Map.get(investigation, :verification_status, :unverified)
    verified = verification_status in [:verified, :triple_verified]

    # Extract from findings
    findings_entities =
      Enum.flat_map(findings, fn finding ->
        related_entities = Map.get(finding, :related_entities, [])

        Enum.map(related_entities, fn entity ->
          %{
            type: detect_entity_type(entity),
            name: format_entity_name(entity),
            discovered_at: created_at,
            verified: verified,
            source: investigation.investigation_id
          }
        end)
      end)

    # Extract from results
    results_entities =
      results
      |> Map.get(:entities, [])
      |> Enum.map(fn entity ->
        %{
          type: detect_entity_type(entity),
          name: format_entity_name(entity),
          discovered_at: created_at,
          verified: verified,
          source: investigation.investigation_id
        }
      end)

    findings_entities ++ results_entities
  end

  defp get_discoveries_from_reports(limit) do
    # Query recent OSINT reports and extract discovered entities
    case OsintPersistent.get_recent_reports(50) do
      reports when is_list(reports) ->
        reports
        |> Enum.take(limit)
        |> Enum.flat_map(fn report ->
          # Extract entities from report findings
          findings = Map.get(report, :findings, [])

          created_at =
            Map.get(report, :created_at, DateTime.truncate(DateTime.utc_now(), :second))

          Enum.flat_map(findings, fn finding ->
            related_entities = Map.get(finding, :related_entities, [])

            Enum.map(related_entities, fn entity ->
              %{
                type: detect_entity_type(entity),
                name: format_entity_name(entity),
                discovered_at: created_at,
                verified: true,
                source: report.id
              }
            end)
          end)
        end)
        |> Enum.take(limit)

      _ ->
        []
    end
  rescue
    e in [ArgumentError, MatchError, FunctionClauseError, KeyError] ->
      Logger.warning("Failed to get discoveries from reports: #{inspect(e)}")
      []
  end

  defp detect_entity_type(entity) when is_map(entity) do
    # Detect entity type from structure or explicit type field
    cond do
      Map.has_key?(entity, :type) -> Map.get(entity, :type)
      Map.has_key?(entity, :entity_type) -> Map.get(entity, :entity_type)
      Map.has_key?(entity, :email) -> "email"
      Map.has_key?(entity, :phone) -> "phone"
      Map.has_key?(entity, :company_name) -> "company"
      Map.has_key?(entity, :person_name) -> "person"
      true -> "unknown"
    end
  end

  defp detect_entity_type(entity) when is_binary(entity) do
    # Detect entity type from string format
    cond do
      String.contains?(entity, "@") -> "email"
      String.starts_with?(entity, "+") -> "phone"
      String.contains?(entity, "s.r.o.") or String.contains?(entity, "a.s.") -> "company"
      true -> "person"
    end
  end

  defp detect_entity_type(_), do: "unknown"

  defp format_entity_name(entity) when is_map(entity) do
    # Extract name from entity structure
    Map.get(entity, :name) ||
      Map.get(entity, :entity_name) ||
      Map.get(entity, :email) ||
      Map.get(entity, :phone) ||
      Map.get(entity, :company_name) ||
      Map.get(entity, :person_name) ||
      "Unknown Entity"
  end

  defp format_entity_name(entity) when is_binary(entity), do: entity
  defp format_entity_name(_), do: "Unknown Entity"

  defp get_discoveries_from_telemetry(limit) do
    # Fallback: Get recent discoveries from telemetry/ETS
    case :ets.lookup(:osint_metrics, :recent_entity_discoveries) do
      [{:recent_entity_discoveries, discoveries}] when is_list(discoveries) ->
        Enum.take(discoveries, limit)

      _ ->
        # Final fallback: Return mock data for development
        get_mock_recent_discoveries(limit)
    end
  end

  defp get_mock_recent_discoveries(_limit) do
    # No telemetry data available - return honest empty state
    # Run an OSINT investigation to populate discoveries
    []
  end

  defp generate_activity_chart_data do
    # No activity data available - charts will populate from live PubSub events
    []
  end

  defp generate_performance_chart_data do
    # No performance data available - populates from OSINT source telemetry
    []
  end

  defp generate_distribution_chart_data do
    # No distribution data available - populates from entity discovery events
    []
  end

  defp prepare_export_data(assigns) do
    # Prepare CSV data for export
    headers = ["timestamp", "active_investigations", "entities_discovered", "sources_queried", "verification_rate"]

    rows =
      Enum.map(assigns.investigation_activity_data, fn data ->
        [
          DateTime.to_iso8601(data.timestamp),
          data.investigations,
          data.discoveries,
          assigns.sources_queried_per_minute,
          assigns.verification_rate
        ]
      end)

    Enum.map_join([headers | rows], "\n", &Enum.join(&1, ","))
  end
end
