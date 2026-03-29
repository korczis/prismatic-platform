defmodule PrismaticWeb.CzechCrawlerLive do
  @moduledoc """
  Real-time Czech Crawler Dashboard.

  Displays live Czech crawler progress with:
  - Pipeline health and statistics
  - Source-specific metrics (Justice, ARES, MFCR, ČÚZK)
  - Job queue status
  - Rate limiting information
  - Manual trigger controls
  - Entity extraction statistics
  """

  use PrismaticWeb, :live_view

  import Ecto.Query

  alias Phoenix.LiveView.Socket
  alias Prismatic.Catch.Evidence
  alias Prismatic.CzechCrawler.Dashboard
  alias Prismatic.CzechCrawler.Pipeline
  alias Prismatic.Repo

  require Logger

  @topic "czech_crawler:progress"
  @refresh_interval to_timeout(second: 5)

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to Czech crawler progress events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @topic)
      # Set up periodic refresh
      :timer.send_interval(@refresh_interval, self(), :refresh_data)
    end

    {:ok,
     socket
     |> assign(:page_title, "Czech Crawler Dashboard")
     |> assign(:loading, true)
     |> assign(:error, nil)
     |> assign(:last_error_time, nil)
     |> assign(:chart_loading, false)
     |> assign(:drill_down_active, false)
     |> assign(:drill_down_time, nil)
     |> assign(:drill_down_type, nil)
     |> assign(:drill_down_count, nil)
     |> assign_filter_defaults()
     |> assign_dashboard_data()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("trigger_discovery", %{"source" => source}, socket) do
    case Pipeline.trigger_source_discovery(source) do
      {:ok, :scheduled} ->
        socket = put_flash(socket, :info, "Discovery job for #{source} scheduled successfully")
        {:noreply, assign_dashboard_data(socket)}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to schedule discovery: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("trigger_all_discovery", _params, socket) do
    case Pipeline.trigger_discovery() do
      {:ok, count} ->
        socket = put_flash(socket, :info, "Scheduled #{count} discovery jobs")
        {:noreply, assign_dashboard_data(socket)}

      error ->
        socket = put_flash(socket, :error, "Failed to trigger discovery: #{inspect(error)}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("monitor_pipeline", _params, socket) do
    case Pipeline.monitor_pipeline() do
      {:ok, health} ->
        socket = put_flash(socket, :info, "Pipeline monitoring updated - Health Score: #{health.score}")
        {:noreply, assign_dashboard_data(socket)}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to monitor pipeline: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("dismiss_error", _params, socket) do
    {:noreply,
     socket
     |> assign(:error, nil)
     |> assign(:last_error_time, nil)}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("chart_point_clicked", %{"time" => time, "type" => type, "count" => count}, socket) do
    # Handle chart point click - show detailed drill-down
    Logger.info("Chart point clicked: time=#{time}, type=#{type}, count=#{count}")

    # Fetch detailed entities for this time period and type
    socket =
      socket
      |> assign(:drill_down_active, true)
      |> assign(:drill_down_time, time)
      |> assign(:drill_down_type, type)
      |> assign(:drill_down_count, count)
      |> put_flash(:info, "Viewing #{count} #{type} entities from #{time}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_drill_down", _params, socket) do
    {:noreply,
     socket
     |> assign(:drill_down_active, false)
     |> assign(:drill_down_time, nil)
     |> assign(:drill_down_type, nil)
     |> assign(:drill_down_count, nil)}
  end

  # Filter event handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_filters", _params, socket) do
    {:noreply, assign(socket, :filters_expanded, !socket.assigns.filters_expanded)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_date_range", %{"date_range" => range}, socket) do
    {:noreply, assign(socket, :date_range, range)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_source", %{"source" => source}, socket) do
    selected = socket.assigns.selected_sources

    updated_sources =
      if source in selected do
        List.delete(selected, source)
      else
        [source | selected]
      end

    {:noreply, assign(socket, :selected_sources, updated_sources)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_entity_type", %{"type" => type}, socket) do
    selected = socket.assigns.selected_entity_types

    updated_types =
      if type in selected do
        List.delete(selected, type)
      else
        [type | selected]
      end

    {:noreply, assign(socket, :selected_entity_types, updated_types)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_ico", %{"ico" => ico}, socket) do
    {:noreply, assign(socket, :ico_filter, ico)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("apply_filters", _params, socket) do
    Logger.info("Applying filters: #{inspect(socket.assigns)}")

    socket =
      socket
      |> assign(:filters_active, true)
      |> put_flash(:info, "Filters applied successfully")
      |> assign_dashboard_data()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reset_filters", _params, socket) do
    socket =
      socket
      |> assign_filter_defaults()
      |> assign(:filters_active, false)
      |> put_flash(:info, "Filters reset to defaults")
      |> assign_dashboard_data()

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    {:noreply, assign_dashboard_data(socket)}
  end

  @impl true
  def handle_info({:czech_crawler_update, data}, socket) do
    {:noreply, assign(socket, :dashboard_data, data)}
  end

  @impl true
  def handle_info({:entity_extracted, event_data}, socket) do
    # Handle real-time entity extraction event
    Logger.info("Entity extracted: #{event_data.source} - #{event_data.type}")

    # Refresh dashboard data to show new entity with error handling
    socket =
      try do
        socket
        |> assign(:chart_loading, true)
        |> assign_dashboard_data()
        |> assign(:chart_loading, false)
      rescue
        e ->
          Logger.error("Failed to refresh dashboard on entity extraction: #{inspect(e)}")

          socket
          |> assign(:chart_loading, false)
          |> assign(:error, "Failed to update dashboard")
      end

    # Push updated chart data to client (only if no errors)
    socket =
      if socket.assigns.error == nil do
        socket
        |> push_event("update_timeline_chart", %{data: socket.assigns.chart_data.timeline})
        |> push_event("update_activity_chart", %{data: socket.assigns.chart_data.activity})
      else
        socket
      end

    {:noreply, socket}
  end

  defp assign_dashboard_data(socket) do
    case Dashboard.get_dashboard_data() do
      {:ok, data} ->
        socket
        |> assign(:dashboard_data, data)
        |> assign(:chart_data, generate_chart_data(socket, data))
        |> assign(:loading, false)
        |> assign(:error, nil)
        |> assign(:last_error_time, nil)

      {:error, reason} ->
        error_message = format_error_message(reason)
        Logger.error("Dashboard data load failed: #{inspect(reason)}")

        socket
        |> assign(:dashboard_data, %{
          pipeline: %{pipeline_health: %{status: :unhealthy, score: 0}},
          sources: %{},
          rate_limiting: %{},
          recent_activities: [],
          summary: %{total_sources: 0, active_jobs: 0, errors: 1},
          last_updated: DateTime.truncate(DateTime.utc_now(), :second)
        })
        |> assign(:chart_data, empty_chart_data())
        |> assign(:loading, false)
        |> assign(:error, error_message)
        |> assign(:last_error_time, DateTime.truncate(DateTime.utc_now(), :second))
        |> put_flash(:error, "Dashboard Error: #{error_message}")
    end
  end

  # Format error messages for user-friendly display
  defp format_error_message(:timeout), do: "Request timed out. Please try again."
  defp format_error_message(:database_error), do: "Database connection error. Retrying..."
  defp format_error_message(:no_data), do: "No data available yet. Please trigger a discovery job."

  defp format_error_message(reason) when is_binary(reason), do: reason

  defp format_error_message(reason), do: "An unexpected error occurred: #{inspect(reason)}"

  defp generate_chart_data(socket, dashboard_data) do
    # Generate chart data with error handling for each chart, respecting filters
    %{
      timeline: safe_generate_chart(:timeline, &generate_timeline_data/2, socket, dashboard_data),
      activity: safe_generate_chart(:activity, &generate_activity_data/2, socket, dashboard_data),
      gauge: safe_generate_chart(:gauge, &generate_gauge_data/2, socket, dashboard_data),
      performance: safe_generate_chart(:performance, &generate_performance_data/2, socket, dashboard_data)
    }
  end

  # Safely generate chart data with error handling
  defp safe_generate_chart(chart_name, generator_fn, socket, data) do
    generator_fn.(socket, data)
  rescue
    e ->
      Logger.error("Chart generation failed for #{chart_name}: #{inspect(e)}")
      empty_chart_data_for(chart_name)
  end

  # Return empty chart data for specific chart type
  defp empty_chart_data_for(_chart_name) do
    %{labels: [], datasets: []}
  end

  # Calculate time range based on filter selection
  defp calculate_time_range("1h", now), do: DateTime.add(now, -1 * 3600, :second)
  defp calculate_time_range("6h", now), do: DateTime.add(now, -6 * 3600, :second)
  defp calculate_time_range("24h", now), do: DateTime.add(now, -24 * 3600, :second)
  defp calculate_time_range("7d", now), do: DateTime.add(now, -7 * 24 * 3600, :second)
  defp calculate_time_range("30d", now), do: DateTime.add(now, -30 * 24 * 3600, :second)
  defp calculate_time_range(_, now), do: DateTime.add(now, -24 * 3600, :second)

  defp generate_timeline_data(socket, _dashboard_data) do
    # Query real data with filters applied
    now = DateTime.truncate(DateTime.utc_now(), :second)
    time_ago = calculate_time_range(socket.assigns.date_range, now)

    base_query =
      from(e in Evidence,
        where: fragment("? -> 'crawler_source' IS NOT NULL", e.meta),
        where: e.inserted_at >= ^time_ago
      )

    # Apply source filter
    query =
      if length(socket.assigns.selected_sources) < 4 do
        from(e in base_query,
          where: fragment("? ->> 'crawler_source'", e.meta) in ^socket.assigns.selected_sources
        )
      else
        base_query
      end

    # Apply entity type filter
    query =
      if length(socket.assigns.selected_entity_types) < 4 do
        from(e in query,
          where: fragment("? ->> 'data_classification'", e.meta) in ^socket.assigns.selected_entity_types
        )
      else
        query
      end

    # Apply IČO filter if present
    query =
      if socket.assigns.ico_filter == "" do
        query
      else
        from(e in query,
          where: fragment("? ->> 'ico'", e.meta) == ^socket.assigns.ico_filter
        )
      end

    # Complete query with grouping and aggregation
    query =
      from(e in query,
        group_by: [
          fragment("date_trunc('hour', ?)", e.inserted_at),
          fragment("? ->> 'data_classification'", e.meta)
        ],
        select: {
          fragment("date_trunc('hour', ?)", e.inserted_at),
          fragment("? ->> 'data_classification'", e.meta),
          count(e.id)
        },
        order_by: [asc: fragment("date_trunc('hour', ?)", e.inserted_at)],
        limit: 1000
      )

    results = Repo.all(query)

    # Create 24-hour time slots
    timestamps = for i <- 23..0//-1, do: DateTime.add(now, -i * 3600, :second)
    hour_labels = Enum.map(timestamps, &Calendar.strftime(&1, "%H:%M"))

    # Group results by type
    data_by_type =
      results
      |> Enum.group_by(fn {_hour, type, _count} -> type end)
      |> Map.new(fn {type, records} ->
        counts_by_hour =
          Map.new(records, fn {hour, _type, count} -> {hour, count} end)

        {type, counts_by_hour}
      end)

    # Build datasets for each entity type
    types = [
      {"legal", "Legal Entities", "rgb(59, 130, 246)"},
      {"corporate", "Corporate Entities", "rgb(16, 185, 129)"},
      {"financial", "Financial Entities", "rgb(245, 158, 11)"},
      {"real_estate", "Real Estate", "rgb(239, 68, 68)"}
    ]

    datasets =
      Enum.map(types, fn {type_key, label, color} ->
        type_data = Map.get(data_by_type, type_key, %{})

        data =
          Enum.map(timestamps, fn timestamp ->
            truncated = DateTime.truncate(timestamp, :second)
            Map.get(type_data, truncated, 0)
          end)

        %{
          label: label,
          data: data,
          borderColor: color,
          backgroundColor: color |> String.replace("rgb", "rgba") |> String.replace(")", ", 0.1)"),
          tension: 0.4
        }
      end)

    %{
      labels: hour_labels,
      datasets: datasets
    }
  end

  defp generate_activity_data(_socket, dashboard_data) do
    source_counts =
      Enum.map(dashboard_data.sources, fn {source, data} ->
        {source_display_name(source), Map.get(data, :entity_count, 0)}
      end)

    %{
      labels: Enum.map(source_counts, &elem(&1, 0)),
      datasets: [
        %{
          label: "Evidence Count",
          data: Enum.map(source_counts, &elem(&1, 1)),
          backgroundColor: [
            "rgb(59, 130, 246)",
            "rgb(16, 185, 129)",
            "rgb(245, 158, 11)",
            "rgb(239, 68, 68)"
          ]
        }
      ]
    }
  end

  defp generate_gauge_data(_socket, dashboard_data) do
    # Extract rate limiting data
    rate_data = Map.values(dashboard_data.rate_limiting)

    {available, max} =
      if rate_data == [] do
        {100, 100}
      else
        first_source = List.first(rate_data)
        {first_source.available_tokens, first_source.max_tokens}
      end

    used = max - available
    available_percent = Float.round(available / max * 100, 1)
    used_percent = Float.round(used / max * 100, 1)

    %{
      labels: ["Available (#{available_percent}%)", "Used (#{used_percent}%)"],
      datasets: [
        %{
          data: [available, used],
          backgroundColor: [
            "rgb(16, 185, 129)",
            "rgb(239, 68, 68)"
          ]
        }
      ]
    }
  end

  defp generate_performance_data(_socket, _dashboard_data) do
    # Query average processing times by type from last 7 days
    week_ago = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-7 * 24 * 3600, :second)

    query =
      from(e in Evidence,
        where: fragment("? -> 'crawler_source' IS NOT NULL", e.meta),
        where: e.inserted_at >= ^week_ago,
        where: fragment("? -> 'processing_time_ms' IS NOT NULL", e.meta),
        group_by: fragment("? ->> 'data_classification'", e.meta),
        select: {
          fragment("? ->> 'data_classification'", e.meta),
          fragment("avg((?->>'processing_time_ms')::integer)", e.meta)
        },
        limit: 1000
      )

    results = Repo.all(query)

    # Map results by type
    times_by_type = Map.new(results, fn {type, avg_time} -> {type, avg_time || 0} end)

    types = [
      {"legal", "Legal", "rgb(59, 130, 246)"},
      {"corporate", "Corporate", "rgb(16, 185, 129)"},
      {"financial", "Financial", "rgb(245, 158, 11)"},
      {"real_estate", "Real Estate", "rgb(239, 68, 68)"}
    ]

    labels = Enum.map(types, fn {_key, label, _color} -> label end)
    data = Enum.map(types, fn {key, _label, _color} -> times_by_type |> Map.get(key, 0) |> trunc() end)
    colors = Enum.map(types, fn {_key, _label, color} -> color end)

    %{
      labels: labels,
      datasets: [
        %{
          label: "Avg Processing Time (ms)",
          data: data,
          backgroundColor: colors
        }
      ]
    }
  end

  # Filter management functions

  defp assign_filter_defaults(socket) do
    socket
    |> assign(:filters_expanded, false)
    |> assign(:filters_active, false)
    |> assign(:date_range, "24h")
    |> assign(:selected_sources, ["justice", "ares", "tax_admin", "cuzk"])
    |> assign(:selected_entity_types, ["legal", "corporate", "financial", "real_estate"])
    |> assign(:ico_filter, "")
  end

  defp empty_chart_data do
    %{
      timeline: %{labels: [], datasets: []},
      activity: %{labels: [], datasets: []},
      gauge: %{labels: [], datasets: []},
      performance: %{labels: [], datasets: []}
    }
  end

  defp health_status_color(:healthy), do: "text-green-600"
  defp health_status_color(:degraded), do: "text-yellow-600"
  defp health_status_color(:unhealthy), do: "text-red-600"
  defp health_status_color(_), do: "text-gray-600"

  defp health_status_icon(:healthy), do: "hero-check-circle"
  defp health_status_icon(:degraded), do: "hero-exclamation-triangle"
  defp health_status_icon(:unhealthy), do: "hero-x-circle"
  defp health_status_icon(_), do: "hero-question-mark-circle"

  defp format_health_score(score) when is_number(score), do: "#{score}/100"
  defp format_health_score(_), do: "N/A"

  defp source_display_name("justice"), do: "Czech Justice System"
  defp source_display_name("ares"), do: "ARES Business Registry"
  defp source_display_name("tax_admin"), do: "Tax Administration"
  defp source_display_name("cuzk"), do: "ČÚZK Cadastral Office"
  defp source_display_name(source), do: String.capitalize(source)

  defp queue_type_display("discovery"), do: "Discovery"
  defp queue_type_display("extraction"), do: "Extraction"
  defp queue_type_display("processing"), do: "Processing"
  defp queue_type_display(type), do: String.capitalize(type)

  defp rate_limit_status_color(true), do: "text-red-600"
  defp rate_limit_status_color(false), do: "text-green-600"

  defp rate_limit_status_text(true), do: "Backing Off"
  defp rate_limit_status_text(false), do: "Available"
end
