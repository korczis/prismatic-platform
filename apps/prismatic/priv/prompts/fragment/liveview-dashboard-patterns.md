+++
title = "Enhanced LiveView Dashboard Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/liveview-dashboard-patterns.md"
provider = "any"
variables = ["company_name", "customization_notes", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 5834
use_cases = ["Code snippet integration", "Reusable component", "Data visualization", "Elixir module generation"]
related_prompts = ["network-health-dashboard", "development-coordination-patterns", "chart-patterns", "tactical-communication-protocols", "typography-ux-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

Advanced patterns for building sophisticated real-time dashboards with Phoenix LiveView, Chart.js,
and Flowbite.

## Advanced Real-time Data Architecture

### Async Data Loading with assign_async

```elixir
defmodule MyAppWeb.DashboardLive do
  use MyAppWeb, :live_view
  alias Phoenix.LiveView.AsyncResult

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to multiple real-time streams
      Phoenix.PubSub.subscribe(MyApp.PubSub, "system_metrics")
      Phoenix.PubSub.subscribe(MyApp.PubSub, "performance_data")
      Phoenix.PubSub.subscribe(MyApp.PubSub, "adapter_health")

      # Start staggered periodic updates for performance
      schedule_metric_updates()
    end

    {:ok,
     socket
     |> assign(:page_title, "Intelligence Dashboard")
     |> assign(:current_page, :dashboard)
     |> assign(:selected_timeframe, "1h")
     |> assign(:chart_theme, "professional")
     |> assign_async(:system_health, fn -> load_system_health() end)
     |> assign_async(:adapter_metrics, fn -> load_adapter_metrics() end)
     |> assign_async(:performance_analytics, fn -> load_performance_analytics() end)
     |> assign(:real_time_data, %{})
     |> assign(:websocket_status, :connecting)}
  end

  @impl true
  def handle_async(:system_health, {:ok, health_data}, socket) do
    # Process successful async data loading
    push_event(socket, "initialize-health-charts", %{data: health_data})
    {:noreply, assign(socket, :websocket_status, :connected)}
  end

  @impl true
  def handle_async(:system_health, {:exit, reason}, socket) do
    # Handle async failure gracefully
    {:noreply,
     socket
     |> put_flash(:error, "Failed to load system health: #{inspect(reason)}")
     |> assign(:websocket_status, :error)}
  end

  # High-frequency real-time updates
  @impl true
  def handle_info(:update_real_time_metrics, socket) do
    # Fetch only lightweight, real-time data
    real_time_data = %{
      timestamp: DateTime.utc_now(),
      ops_per_second: fetch_current_ops(),
      active_connections: fetch_active_connections(),
      memory_usage: fetch_memory_usage(),
      cpu_usage: fetch_cpu_usage()
    }

    # Push to client-side chart updates with batching
    push_event(socket, "stream-metrics", %{
      data: real_time_data,
      chart_updates: %{
        "ops-chart" => %{value: real_time_data.ops_per_second},
        "memory-chart" => %{value: real_time_data.memory_usage},
        "cpu-chart" => %{value: real_time_data.cpu_usage}
      }
    })

    # Schedule next update
    Process.send_after(self(), :update_real_time_metrics, 2000)

    {:noreply, assign(socket, :real_time_data, real_time_data)}
  end

  # Business intelligence updates (lower frequency)
  @impl true
  def handle_info(:update_bi_analytics, socket) do
    # Heavy analytics processing
    socket = assign_async(socket, :performance_analytics, fn ->
      %{
        adapter_performance: analyze_adapter_performance(),
        trend_analysis: calculate_performance_trends(),
        predictive_metrics: generate_predictive_insights(),
        efficiency_scores: calculate_efficiency_scores()
      }
    end)

    # Schedule next BI update (less frequent)
    Process.send_after(self(), :update_bi_analytics, 30_000)

    {:noreply, socket}
  end

  # Handle external data streams
  @impl true
  def handle_info({:system_alert, alert_data}, socket) do
    push_event(socket, "system-alert", %{
      type: alert_data.severity,
      message: alert_data.message,
      timestamp: alert_data.timestamp
    })

    {:noreply, socket}
  end

  private

  defp schedule_metric_updates do
    # Stagger updates to avoid overwhelming the system
    Process.send_after(self(), :update_real_time_metrics, 1000)
    Process.send_after(self(), :update_bi_analytics, 5000)
  end
end
```

### Advanced Chart.js Integration with Real-time Streaming

```elixir
# Chart management with memory optimization
def handle_event("chart_config_change", params, socket) do
  %{"chart_id" => chart_id, "config" => config} = params

  # Update chart configuration with validation
  validated_config = validate_chart_config(config)

  push_event(socket, "update-chart-config", %{
    chart_id: chart_id,
    config: validated_config,
    animate: true
  })

  {:noreply, assign(socket, :chart_configs,
    Map.put(socket.assigns.chart_configs, chart_id, validated_config))}
end

def handle_event("chart_timeframe_change", %{"timeframe" => timeframe, "chart_id" => chart_id}, socket) do
  # Async data loading with progress indication
  socket =
    socket
    |> assign(:loading_charts, MapSet.put(socket.assigns.loading_charts, chart_id))
    |> assign_async(:chart_data, fn ->
      %{
        chart_id => load_chart_data(chart_id, timeframe),
        metadata: %{
          timeframe: timeframe,
          data_points: calculate_data_points(timeframe),
          refresh_interval: calculate_refresh_interval(timeframe)
        }
      }
    end)

  {:noreply, socket}
end

def handle_async(:chart_data, {:ok, chart_data}, socket) do
  chart_id = extract_chart_id(chart_data)

  # Remove loading state
  loading_charts = MapSet.delete(socket.assigns.loading_charts, chart_id)

  # Push optimized data to Chart.js with streaming configuration
  push_event(socket, "update-chart-data", %{
    chart_id: chart_id,
    data: chart_data[chart_id],
    metadata: chart_data.metadata,
    streaming: %{
      enabled: true,
      max_points: get_max_data_points(chart_data.metadata.timeframe),
      update_interval: chart_data.metadata.refresh_interval
    }
  })

  {:noreply, assign(socket, :loading_charts, loading_charts)}
end

# Real-time data streaming with backpressure
def handle_event("enable_chart_streaming", %{"chart_id" => chart_id}, socket) do
  # Configure streaming parameters based on chart type
  streaming_config = get_streaming_config(chart_id)

  push_event(socket, "start-chart-streaming", %{
    chart_id: chart_id,
    config: streaming_config
  })

  # Start server-side data generation
  schedule_chart_update(chart_id, streaming_config.interval)

  {:noreply, assign(socket, :streaming_charts,
    MapSet.put(socket.assigns.streaming_charts, chart_id))}
end

# Handle chart interaction events
def handle_event("chart_data_point_click", params, socket) do
  %{"chart_id" => chart_id, "data_point" => point, "dataset_index" => dataset_idx} = params

  # Generate contextual drill-down data
  drill_down_data = generate_drill_down_data(chart_id, point, dataset_idx)

  push_event(socket, "show-chart-details", %{
    chart_id: chart_id,
    data_point: point,
    details: drill_down_data,
    modal_config: %{
      title: "Detailed Analysis - #{format_data_point(point)}",
      charts: drill_down_data.sub_charts
    }
  })

  {:noreply, socket}
end

# Export functionality with format optimization
def handle_event("export_chart", %{"chart_id" => chart_id, "format" => format}, socket) do
  socket = assign_async(socket, :export_task, fn ->
    export_data = case format do
      "png" -> export_chart_image(chart_id, socket.assigns.chart_configs[chart_id])
      "pdf" -> export_chart_pdf(chart_id, socket.assigns.chart_configs[chart_id])
      "csv" -> export_chart_csv(chart_id, socket.assigns.chart_data[chart_id])
      "json" -> export_chart_json(chart_id, socket.assigns.chart_data[chart_id])
    end

    %{download_url: export_data.url, filename: export_data.filename}
  end)

  {:noreply, socket}
end

def handle_async(:export_task, {:ok, export_result}, socket) do
  push_event(socket, "download-ready", export_result)
  {:noreply, socket}
end

# Memory management for continuous streaming
def handle_info({:cleanup_chart_data, chart_id}, socket) do
  # Clean up old data points to prevent memory leaks
  updated_data = cleanup_chart_memory(socket.assigns.chart_data, chart_id)

  push_event(socket, "optimize-chart-memory", %{chart_id: chart_id})

  # Schedule next cleanup
  schedule_chart_cleanup(chart_id)

  {:noreply, assign(socket, :chart_data, updated_data)}
end

# Intelligent chart updates based on visibility
def handle_event("chart_visibility_change", %{"chart_id" => chart_id, "visible" => visible}, socket) do
  if visible do
    # Resume updates for visible charts
    schedule_chart_update(chart_id, get_chart_update_interval(chart_id))

    push_event(socket, "resume-chart-updates", %{chart_id: chart_id})
  else
    # Pause updates for hidden charts to save resources
    cancel_chart_updates(chart_id)

    push_event(socket, "pause-chart-updates", %{chart_id: chart_id})
  end

  {:noreply, socket}
end
```

## Business Intelligence Dashboard Patterns

### Professional BI Dashboard with Flowbite

```elixir
defmodule MyAppWeb.BIDashboardLive do
  use MyAppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to BI data streams
      Phoenix.PubSub.subscribe(MyApp.PubSub, "bi_analytics")
      Phoenix.PubSub.subscribe(MyApp.PubSub, "kpi_updates")

      # Start intelligent update scheduling
      schedule_intelligent_updates()
    end

    {:ok,
     socket
     |> assign(:page_title, "Business Intelligence")
     |> assign(:current_page, :bi_dashboard)
     |> assign(:selected_period, "7d")
     |> assign(:active_filters, %{})
     |> assign(:dashboard_layout, "executive")
     |> assign_async(:kpi_data, fn -> load_kpi_metrics() end)
     |> assign_async(:revenue_analytics, fn -> load_revenue_analytics() end)
     |> assign_async(:operational_metrics, fn -> load_operational_metrics() end)
     |> assign_async(:predictive_insights, fn -> load_predictive_insights() end)}
  end

  # Adaptive update scheduling based on data importance
  @impl true
  def handle_info(:update_critical_kpis, socket) do
    # Critical KPIs update every 30 seconds
    socket = assign_async(socket, :critical_kpis, fn ->
      %{
        revenue_rate: calculate_real_time_revenue_rate(),
        active_users: count_active_users(),
        system_health: calculate_system_health_score(),
        alert_count: count_active_alerts()
      }
    end)

    # Schedule next critical update
    Process.send_after(self(), :update_critical_kpis, 30_000)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_analytical_insights, socket) do
    # Analytical insights update every 5 minutes
    socket = assign_async(socket, :analytical_insights, fn ->
      %{
        trend_analysis: perform_trend_analysis(),
        anomaly_detection: detect_anomalies(),
        forecasting: generate_forecasts(),
        recommendations: generate_recommendations()
      }
    end)

    # Schedule next analytical update
    Process.send_after(self(), :update_analytical_insights, 300_000)

    {:noreply, socket}
  end

  # Advanced filtering and drill-down
  def handle_event("apply_advanced_filter", params, socket) do
    %{"filter_type" => filter_type, "filter_value" => filter_value, "drill_down" => drill_down} = params

    # Build complex filter criteria
    filters = build_advanced_filters(socket.assigns.active_filters, filter_type, filter_value)

    socket =
      socket
      |> assign(:active_filters, filters)
      |> assign(:drill_down_active, drill_down)
      |> assign_async(:filtered_data, fn ->
        load_filtered_analytics(filters, drill_down)
      end)

    # Update all relevant charts with filtered data
    push_event(socket, "update-all-charts", %{
      filters: filters,
      drill_down: drill_down
    })

    {:noreply, socket}
  end

  # Executive summary generation
  def handle_event("generate_executive_summary", params, socket) do
    %{"period" => period, "focus_areas" => focus_areas} = params

    socket = assign_async(socket, :executive_summary, fn ->
      %{
        key_insights: generate_key_insights(period, focus_areas),
        performance_summary: summarize_performance(period),
        action_items: generate_action_items(period, focus_areas),
        executive_charts: prepare_executive_charts(period)
      }
    end)

    {:noreply, socket}
  end

  def handle_async(:executive_summary, {:ok, summary}, socket) do
    push_event(socket, "show-executive-summary", %{
      summary: summary,
      modal: true
    })

    {:noreply, socket}
  end

  # Performance optimization for large datasets
  def handle_event("load_detailed_analysis", %{"metric_id" => metric_id}, socket) do
    # Load detailed data only when requested
    socket = assign_async(socket, :detailed_analysis, fn ->
      %{
        metric_id => load_detailed_metric_analysis(metric_id),
        related_metrics: find_related_metrics(metric_id),
        historical_context: load_historical_context(metric_id)
      }
    end)

    {:noreply, socket}
  end

  def handle_async(:detailed_analysis, {:ok, analysis}, socket) do
    push_event(socket, "render-detailed-analysis", %{
      analysis: analysis,
      chart_configs: generate_detailed_chart_configs(analysis)
    })

    {:noreply, socket}
  end

  private

  defp schedule_intelligent_updates do
    # Different update frequencies for different data types
    Process.send_after(self(), :update_critical_kpis, 1000)
    Process.send_after(self(), :update_analytical_insights, 60_000)
  end

  defp build_advanced_filters(current_filters, filter_type, filter_value) do
    case filter_type do
      "date_range" -> Map.put(current_filters, :date_range, parse_date_range(filter_value))
      "business_unit" -> Map.put(current_filters, :business_unit, filter_value)
      "performance_threshold" -> Map.put(current_filters, :performance_threshold, filter_value)
      "custom_metric" -> add_custom_metric_filter(current_filters, filter_value)
    end
  end
end
```

## Mobile-Responsive Dashboard Patterns

### Adaptive Layout with Flowbite

```elixir
defmodule MyAppWeb.MobileDashboardLive do
  use MyAppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Mobile Dashboard")
     |> assign(:viewport_size, "desktop")
     |> assign(:collapsed_sections, MapSet.new())
     |> assign(:mobile_navigation_open, false)
     |> assign(:chart_display_mode, "adaptive")}
  end

  # Handle viewport size changes
  def handle_event("viewport_change", %{"width" => width, "height" => height}, socket) do
    viewport_size = determine_viewport_size(width, height)

    # Adapt chart configurations for mobile
    chart_configs = adapt_charts_for_viewport(viewport_size)

    socket =
      socket
      |> assign(:viewport_size, viewport_size)
      |> assign(:chart_configs, chart_configs)

    # Push viewport-specific chart updates
    push_event(socket, "adapt-charts-viewport", %{
      viewport: viewport_size,
      configs: chart_configs
    })

    {:noreply, socket}
  end

  # Mobile-optimized navigation
  def handle_event("toggle_mobile_nav", _params, socket) do
    {:noreply, assign(socket, :mobile_navigation_open, !socket.assigns.mobile_navigation_open)}
  end

  # Section collapse/expand for mobile
  def handle_event("toggle_section", %{"section_id" => section_id}, socket) do
    collapsed_sections =
      if MapSet.member?(socket.assigns.collapsed_sections, section_id) do
        MapSet.delete(socket.assigns.collapsed_sections, section_id)
      else
        MapSet.put(socket.assigns.collapsed_sections, section_id)
      end

    {:noreply, assign(socket, :collapsed_sections, collapsed_sections)}
  end

  # Gesture-based interactions
  def handle_event("chart_gesture", params, socket) do
    %{"chart_id" => chart_id, "gesture" => gesture, "data" => gesture_data} = params

    case gesture do
      "swipe_left" -> handle_chart_navigation(socket, chart_id, :next)
      "swipe_right" -> handle_chart_navigation(socket, chart_id, :previous)
      "pinch_zoom" -> handle_chart_zoom(socket, chart_id, gesture_data)
      "double_tap" -> handle_chart_fullscreen(socket, chart_id)
    end
  end

  private

  defp determine_viewport_size(width, height) do
    cond do
      width < 640 -> "mobile"
      width < 1024 -> "tablet"
      true -> "desktop"
    end
  end

  defp adapt_charts_for_viewport("mobile") do
    %{
      chart_height: 200,
      show_legend: false,
      show_grid: false,
      font_size: 10,
      point_radius: 2,
      line_width: 1
    }
  end

  defp adapt_charts_for_viewport("tablet") do
    %{
      chart_height: 300,
      show_legend: true,
      show_grid: true,
      font_size: 12,
      point_radius: 3,
      line_width: 2
    }
  end

  defp adapt_charts_for_viewport("desktop") do
    %{
      chart_height: 400,
      show_legend: true,
      show_grid: true,
      font_size: 14,
      point_radius: 4,
      line_width: 3
    }
  end
end
```

## Performance Optimization Patterns

### Memory Management and Caching

```elixir
defmodule MyAppWeb.OptimizedDashboardLive do
  use MyAppWeb, :live_view

  # Cache frequently accessed data
  @cache_ttl 300_000  # 5 minutes

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:data_cache, %{})
     |> assign(:cache_timestamps, %{})
     |> assign(:memory_usage, %{})
     |> schedule_memory_cleanup()}
  end

  # Intelligent data caching
  defp get_cached_or_load(socket, cache_key, loader_fn) do
    cache_timestamp = Map.get(socket.assigns.cache_timestamps, cache_key, 0)
    current_time = System.system_time(:millisecond)

    if current_time - cache_timestamp < @cache_ttl do
      # Return cached data
      {:cached, Map.get(socket.assigns.data_cache, cache_key)}
    else
      # Load fresh data
      case loader_fn.() do
        {:ok, data} ->
          updated_cache = Map.put(socket.assigns.data_cache, cache_key, data)
          updated_timestamps = Map.put(socket.assigns.cache_timestamps, cache_key, current_time)

          socket =
            socket
            |> assign(:data_cache, updated_cache)
            |> assign(:cache_timestamps, updated_timestamps)

          {:fresh, data, socket}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  # Memory cleanup
  @impl true
  def handle_info(:cleanup_memory, socket) do
    # Remove expired cache entries
    current_time = System.system_time(:millisecond)

    {valid_cache, valid_timestamps} =
      Enum.reduce(socket.assigns.cache_timestamps, {%{}, %{}}, fn {key, timestamp}, {cache_acc, ts_acc} ->
        if current_time - timestamp < @cache_ttl do
          {
            Map.put(cache_acc, key, socket.assigns.data_cache[key]),
            Map.put(ts_acc, key, timestamp)
          }
        else
          {cache_acc, ts_acc}
        end
      end)

    # Monitor memory usage
    memory_usage = %{
      cache_size: map_size(valid_cache),
      process_memory: Process.info(self(), :memory) |> elem(1),
      system_memory: :erlang.memory(:total)
    }

    # Schedule next cleanup
    schedule_memory_cleanup()

    {:noreply,
     socket
     |> assign(:data_cache, valid_cache)
     |> assign(:cache_timestamps, valid_timestamps)
     |> assign(:memory_usage, memory_usage)}
  end

  # Batch chart updates for performance
  def handle_info(:batch_chart_updates, socket) do
    # Collect all pending chart updates
    pending_updates = collect_pending_chart_updates()

    # Send single batched update to client
    push_event(socket, "batch-chart-updates", %{
      updates: pending_updates,
      timestamp: System.system_time(:millisecond)
    })

    {:noreply, socket}
  end

  private

  defp schedule_memory_cleanup do
    Process.send_after(self(), :cleanup_memory, 60_000)  # Every minute
  end

  defp collect_pending_chart_updates do
    # Implementation would collect updates from various sources
    # and batch them for efficient client-side processing
    []
  end
end
```

## Error Handling and Resilience

### Graceful Degradation Patterns

```elixir
defmodule MyAppWeb.ResilientDashboardLive do
  use MyAppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:error_count, 0)
     |> assign(:fallback_mode, false)
     |> assign(:last_successful_update, DateTime.utc_now())
     |> assign(:health_status, :healthy)}
  end

  # Resilient data loading with fallbacks
  def handle_async(:primary_data, {:exit, reason}, socket) do
    error_count = socket.assigns.error_count + 1

    socket =
      socket
      |> assign(:error_count, error_count)
      |> handle_data_loading_failure(reason, error_count)

    {:noreply, socket}
  end

  defp handle_data_loading_failure(socket, reason, error_count) do
    cond do
      error_count >= 3 ->
        # Enter fallback mode after 3 failures
        socket
        |> assign(:fallback_mode, true)
        |> assign(:health_status, :degraded)
        |> load_fallback_data()
        |> put_flash(:warning, "Using cached data due to connectivity issues")

      error_count >= 1 ->
        # Try alternative data source
        assign_async(socket, :alternative_data, fn ->
          load_from_backup_source()
        end)

      true ->
        # Single failure, retry with backoff
        schedule_retry_with_backoff(error_count)
        assign(socket, :health_status, :recovering)
    end
  end

  # Circuit breaker pattern
  defp should_attempt_primary_load?(socket) do
    case socket.assigns.health_status do
      :healthy -> true
      :recovering -> true
      :degraded -> false
    end
  end

  # Progressive enhancement
  def handle_event("enable_advanced_features", _params, socket) do
    if socket.assigns.health_status == :healthy do
      push_event(socket, "enable-advanced-charts", %{})
      {:noreply, assign(socket, :advanced_features_enabled, true)}
    else
      put_flash(socket, :info, "Advanced features disabled due to system status")
      {:noreply, socket}
    end
  end

  private

  defp load_fallback_data do
    # Load from local cache or simplified data set
  end

  defp schedule_retry_with_backoff(attempt) do
    delay = min(1000 * :math.pow(2, attempt), 30_000)
    Process.send_after(self(), :retry_primary_load, round(delay))
  end
end
```

This enhanced LiveView dashboard patterns fragment provides sophisticated real-time dashboard
implementations with:

1. **Advanced async patterns** with `assign_async` and proper error handling
1. **Real-time Chart.js integration** with memory management and performance optimization
1. **Business Intelligence patterns** with adaptive updates and executive summary generation
1. **Mobile-responsive design** with viewport adaptation and gesture support
1. **Performance optimization** with intelligent caching and batched updates
1. **Error handling and resilience** with circuit breaker patterns and graceful degradation

These patterns demonstrate world-class Phoenix LiveView implementations suitable for
enterprise-grade dashboards with sophisticated real-time capabilities.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
