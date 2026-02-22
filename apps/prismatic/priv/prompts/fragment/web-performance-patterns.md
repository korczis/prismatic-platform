+++
title = "Web Performance Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "elixir"]
source = ".claude/fragments"
source_file = ".claude/fragments/web-performance-patterns.md"
provider = "any"
variables = ["company_name", "customization_notes", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 8032
use_cases = ["Code snippet integration", "Reusable component", "Data visualization", "Elixir module generation", "Test pattern reference"]
related_prompts = ["storage-performance-patterns", "development-coordination-patterns", "chart-patterns", "tactical-communication-protocols", "typography-ux-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

Advanced performance optimization patterns for Phoenix LiveView applications with Chart.js
integration, focusing on real-time dashboards and enterprise-grade performance.

## LiveView Performance Optimization

### Efficient Assign Patterns

```elixir
defmodule MyAppWeb.OptimizedDashboardLive do
  use MyAppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    # Use assign_new for expensive calculations that shouldn't re-run
    socket =
      socket
      |> assign_new(:static_config, fn -> load_expensive_config() end)
      |> assign_new(:user_preferences, fn -> load_user_preferences() end)
      |> assign(:dynamic_data, %{})
      |> assign(:performance_metrics, %{})

    {:ok, socket}
  end

  # Batch assigns for efficiency
  @impl true
  def handle_info(:batch_update, socket) do
    # Collect all data in a single operation
    {metrics, analytics, alerts} = fetch_dashboard_data_batch()

    # Single assign operation instead of multiple
    socket =
      socket
      |> assign(:metrics, metrics)
      |> assign(:analytics, analytics)
      |> assign(:alerts, alerts)
      |> assign(:last_updated, DateTime.utc_now())

    {:noreply, socket}
  end

  # Use stream/3 for large datasets
  @impl true
  def handle_event("load_large_dataset", params, socket) do
    # Stream large datasets efficiently
    socket = stream(socket, :data_items, fetch_paginated_data(params),
      at: -1,  # Append to end
      limit: 1000  # Limit DOM elements
    )

    {:noreply, socket}
  end

  # Optimize assigns with selective updates
  defp update_metrics_selectively(socket, new_metrics) do
    current_metrics = socket.assigns.metrics || %{}

    # Only update changed values
    changed_metrics =
      new_metrics
      |> Enum.filter(fn {key, value} ->
        Map.get(current_metrics, key) != value
      end)
      |> Map.new()

    if map_size(changed_metrics) > 0 do
      updated_metrics = Map.merge(current_metrics, changed_metrics)
      assign(socket, :metrics, updated_metrics)
    else
      socket
    end
  end

  # Efficient conditional rendering
  defp render_conditional_section(assigns) do
    # Use function components for expensive renders
    ~H"""
    <%= if should_render_section?(@user_role, @section_config) do %>
      <.expensive_component data={@section_data} />
    <% end %>
    """
  end

  # Memoized expensive calculations using Cachex
  defp calculate_complex_metric(data) do
    cache_key = "metric_#{:erlang.phash2(data)}"

    case Cachex.get(:metric_cache, cache_key) do
      {:ok, nil} ->
        result = perform_expensive_calculation(data)
        Cachex.put(:metric_cache, cache_key, result, ttl: :timer.minutes(5))
        result

      {:ok, result} ->
        result

      {:error, _} ->
        # Cache error, compute without caching
        perform_expensive_calculation(data)
    end
  end

  private

  defp fetch_dashboard_data_batch do
    # Use Task.async_stream for parallel data fetching
    tasks = [
      Task.async(fn -> fetch_system_metrics() end),
      Task.async(fn -> fetch_analytics_data() end),
      Task.async(fn -> fetch_active_alerts() end)
    ]

    results = Task.await_many(tasks, 5000)
    List.to_tuple(results)
  end
end
```

### Memory Management and Garbage Collection

```elixir
defmodule MyAppWeb.MemoryOptimizedLive do
  use MyAppWeb, :live_view

  # Define memory limits
  @max_cache_size 1000
  @gc_interval 300_000  # 5 minutes

  @impl true
  def mount(_params, _session, socket) do
    # Schedule periodic garbage collection
    if connected?(socket) do
      schedule_gc()
    end

    {:ok,
     socket
     |> assign(:data_cache, %{})
     |> assign(:cache_size, 0)
     |> assign(:memory_stats, %{})}
  end

  @impl true
  def handle_info(:perform_gc, socket) do
    # Perform memory cleanup
    socket = cleanup_memory(socket)

    # Schedule next cleanup
    schedule_gc()

    {:noreply, socket}
  end

  # Efficient data caching with automatic cleanup
  defp cache_data(socket, key, data) do
    current_cache = socket.assigns.data_cache
    current_size = socket.assigns.cache_size

    # Check if we need to cleanup cache
    socket =
      if current_size >= @max_cache_size do
        cleanup_cache(socket)
      else
        socket
      end

    # Add new data to cache
    updated_cache = Map.put(socket.assigns.data_cache, key, data)
    updated_size = socket.assigns.cache_size + 1

    socket
    |> assign(:data_cache, updated_cache)
    |> assign(:cache_size, updated_size)
  end

  defp cleanup_cache(socket) do
    # Remove oldest 30% of cache entries
    cache = socket.assigns.data_cache
    sorted_keys = Map.keys(cache) |> Enum.sort()
    keep_count = round(length(sorted_keys) * 0.7)

    keys_to_keep = Enum.take(sorted_keys, -keep_count)
    cleaned_cache = Map.take(cache, keys_to_keep)

    socket
    |> assign(:data_cache, cleaned_cache)
    |> assign(:cache_size, map_size(cleaned_cache))
  end

  defp cleanup_memory(socket) do
    # Force garbage collection
    :erlang.garbage_collect(self())

    # Clean up old assigns
    socket = remove_old_assigns(socket)

    # Update memory statistics
    memory_stats = %{
      process_memory: Process.info(self(), :memory) |> elem(1),
      system_memory: :erlang.memory(:total),
      cleanup_time: DateTime.utc_now()
    }

    assign(socket, :memory_stats, memory_stats)
  end

  defp remove_old_assigns(socket) do
    # Remove assigns that are no longer needed
    current_time = DateTime.utc_now()

    # Example: Remove old chart data
    if socket.assigns[:old_chart_data] do
      socket
      |> assign(:old_chart_data, nil)
    else
      socket
    end
  end

  defp schedule_gc do
    Process.send_after(self(), :perform_gc, @gc_interval)
  end
end
```

## Asset Optimization

### Advanced JavaScript Bundling

```javascript
// assets/js/app.js - Optimized entry point
import 'phoenix_html';
import { Socket } from 'phoenix';
import { LiveSocket } from 'phoenix_live_view';

// Lazy load Chart.js and hooks
let ChartHooks = {};

// Performance-optimized hook loading
async function loadChartHooks() {
  if (!window.Chart) {
    // Load Chart.js only when needed
    const { default: Chart } = await import(
      /* webpackChunkName: "chart-js" */ 'chart.js/auto'
    );

    // Load Chart.js plugins
    const { default: zoomPlugin } = await import(
      /* webpackChunkName: "chartjs-zoom" */ 'chartjs-plugin-zoom'
    );

    Chart.register(zoomPlugin);
    window.Chart = Chart;
  }

  // Load chart hooks dynamically
  if (Object.keys(ChartHooks).length === 0) {
    const hooks = await Promise.all([
      import(/* webpackChunkName: "chart-hooks" */ './hooks/professional_chart'),
      import(/* webpackChunkName: "chart-hooks" */ './hooks/multi_series_chart'),
      import(/* webpackChunkName: "chart-hooks" */ './hooks/realtime_doughnut'),
      import(/* webpackChunkName: "chart-hooks" */ './hooks/realtime_bar_chart')
    ]);

    ChartHooks = {
      ProfessionalChart: hooks[0].ProfessionalChart,
      MultiSeriesChart: hooks[1].MultiSeriesChart,
      RealtimeDoughnut: hooks[2].RealtimeDoughnut,
      RealtimeBarChart: hooks[3].RealtimeBarChart
    };
  }

  return ChartHooks;
}

// Optimized LiveSocket configuration
const liveSocket = new LiveSocket('/live', Socket, {
  params: { _csrf_token: csrfToken },
  hooks: {
    // Lazy loading hook wrapper
    LazyChart: {
      async mounted() {
        const hooks = await loadChartHooks();
        const hookName = this.el.dataset.hookType;
        const hook = hooks[hookName];

        if (hook) {
          // Apply the actual hook
          Object.assign(this, hook);
          if (this.mounted) {
            this.mounted();
          }
        }
      }
    },

    // Performance monitoring hook
    PerformanceMonitor: {
      mounted() {
        this.observer = new PerformanceObserver((list) => {
          const entries = list.getEntries();
          this.pushEvent('performance-metrics', {
            entries: entries.map(entry => ({
              name: entry.name,
              duration: entry.duration,
              startTime: entry.startTime
            }))
          });
        });

        this.observer.observe({ entryTypes: ['measure', 'navigation'] });
      },

      destroyed() {
        if (this.observer) {
          this.observer.disconnect();
        }
      }
    }
  },

  // Optimize DOM patching
  dom: {
    onBeforeElUpdated(from, to) {
      // Preserve Chart.js canvas elements
      if (from.tagName === 'CANVAS' && from._chart) {
        to._chart = from._chart;
      }
    }
  },

  // Connection optimization
  reconnectOnBlur: false,
  timeout: 10000
});

// Performance-optimized connection management
let connectionRetries = 0;
const maxRetries = 5;

liveSocket.connect({
  onOpen: () => {
    connectionRetries = 0;
    console.log('LiveSocket connected');
  },

  onError: (error) => {
    connectionRetries++;
    if (connectionRetries > maxRetries) {
      console.error('Max connection retries exceeded');
      // Implement fallback behavior
    }
  }
});

// Expose for debugging
window.liveSocket = liveSocket;
```

### CSS Optimization Patterns

```css
/* assets/css/app.css - Performance-optimized styles */

/* Use CSS containment for performance */
.dashboard-card {
  contain: layout style paint;
  transform: translateZ(0); /* Force GPU acceleration */
}

/* Optimize chart containers */
.chart-container {
  contain: strict;
  will-change: transform; /* Hint to browser for optimization */
  transform: translateZ(0);
}

/* Efficient grid layouts */
.dashboard-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
  gap: 1rem;
  contain: layout;
}

/* Optimize animations */
@keyframes slideIn {
  from {
    transform: translateX(-100%);
    opacity: 0;
  }
  to {
    transform: translateX(0);
    opacity: 1;
  }
}

.slide-in {
  animation: slideIn 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  will-change: transform, opacity;
}

/* Remove will-change after animation */
.slide-in.animation-complete {
  will-change: auto;
}

/* Efficient transitions */
.smooth-transition {
  transition: all 0.2s cubic-bezier(0.4, 0, 0.2, 1);
}

/* Optimize for mobile performance */
@media (max-width: 768px) {
  .dashboard-card {
    contain: layout; /* Less strict containment on mobile */
  }

  /* Reduce animation complexity on mobile */
  .slide-in {
    animation-duration: 0.2s;
  }
}

/* Critical CSS inlining for above-the-fold content */
.critical-content {
  /* Inline these styles in the HTML head */
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
  line-height: 1.6;
  color: #1f2937;
}

/* Preload hints for important resources */
.chart-canvas {
  /* Browser will prioritize loading */
  content-visibility: auto;
  contain-intrinsic-size: 400px 300px;
}
```

## WebSocket Optimization

### Efficient Message Handling

```elixir
defmodule MyAppWeb.OptimizedChannel do
  use Phoenix.Channel

  # Message batching for performance
  @batch_interval 100  # milliseconds
  @max_batch_size 50

  def join("dashboard:" <> _user_id, _params, socket) do
    # Initialize batching state
    socket =
      socket
      |> assign(:message_batch, [])
      |> assign(:batch_timer, nil)

    {:ok, socket}
  end

  # Batch messages for efficiency
  def handle_in("metric_update", payload, socket) do
    socket = add_to_batch(socket, payload)
    {:noreply, socket}
  end

  defp add_to_batch(socket, message) do
    current_batch = socket.assigns.message_batch
    updated_batch = [message | current_batch]

    # Check if we should flush the batch
    socket =
      if length(updated_batch) >= @max_batch_size do
        flush_batch(socket, updated_batch)
      else
        socket
        |> assign(:message_batch, updated_batch)
        |> maybe_schedule_batch_flush()
      end

    socket
  end

  defp maybe_schedule_batch_flush(socket) do
    if socket.assigns.batch_timer == nil do
      timer = Process.send_after(self(), :flush_batch, @batch_interval)
      assign(socket, :batch_timer, timer)
    else
      socket
    end
  end

  def handle_info(:flush_batch, socket) do
    socket = flush_batch(socket, socket.assigns.message_batch)
    {:noreply, socket}
  end

  defp flush_batch(socket, batch) when length(batch) > 0 do
    # Send batched messages
    push(socket, "batch_update", %{messages: Enum.reverse(batch)})

    # Reset batch state
    socket
    |> assign(:message_batch, [])
    |> assign(:batch_timer, nil)
  end

  defp flush_batch(socket, _empty_batch), do: socket

  # Efficient broadcasting with selective targeting
  def broadcast_metric_update(metric_type, data) do
    # Only broadcast to interested clients
    topic_filters = %{
      "cpu_metrics" => ["dashboard:admin", "dashboard:ops"],
      "memory_metrics" => ["dashboard:admin", "dashboard:ops"],
      "business_metrics" => ["dashboard:admin", "dashboard:manager"]
    }

    topics = Map.get(topic_filters, metric_type, [])

    Enum.each(topics, fn topic ->
      MyAppWeb.Endpoint.broadcast(topic, "metric_update", %{
        type: metric_type,
        data: data,
        timestamp: System.system_time(:millisecond)
      })
    end)
  end
end
```

### Connection Pool Optimization

```elixir
# config/config.exs - WebSocket optimization
config :my_app, MyAppWeb.Endpoint,
  # Optimize for high-frequency updates
  live_view: [
    signing_salt: "...",
    # Reduce overhead for frequent updates
    hibernate_after: 15_000,
    # Optimize message handling
    max_frame_size: 1_048_576  # 1MB frames
  ],

  # Phoenix Channel optimization
  socket: [
    # Connection pooling
    pool_size: :erlang.system_info(:schedulers_online) * 2,
    # Optimize for real-time performance
    timeout: 60_000,
    transport_log: false  # Disable in production
  ]

# WebSocket-specific optimizations
config :phoenix, :logger, false  # Disable socket logging in production

# Cowboy WebSocket tuning
config :my_app, MyAppWeb.Endpoint,
  http: [
    # Optimize for WebSocket connections
    max_connections: 16_384,
    # Tune for real-time performance
    timeout: 60_000,
    # WebSocket-specific options
    websocket: [
      compress: true,
      max_frame_size: 1_048_576,  # 1MB
      timeout: 60_000,
      idle_timeout: 300_000  # 5 minutes
    ]
  ]
```

## Caching Strategies

### Multi-Layer Caching

```elixir
defmodule MyApp.CacheManager do
  @moduledoc """
  Multi-layer caching strategy for dashboard data.

  Layers:
  1. Process-local cache (fastest)
  2. Cachex cache (fast, shared, automatic TTL/LRU) - PREFERRED for caching
  3. Redis cache (persistent, distributed)
  4. Database (source of truth)

  NOTE: Use Cachex instead of raw ETS for caching layers with TTL/LRU requirements.
  Cachex provides O(1) LRU eviction, automatic TTL management, and better statistics.

  Use raw ETS only for:
  - Atomic counter operations (e.g., rate limiting with :ets.update_element)
  - Decentralized counters requiring maximum performance
  - Custom data structures not suited for Cachex
  """

  # Cache configuration
  @process_cache_ttl :timer.seconds(30)
  @cachex_ttl :timer.minutes(5)
  @redis_cache_ttl :timer.minutes(30)

  def get_dashboard_data(key, loader_fn) do
    case get_from_process_cache(key) do
      {:ok, data} ->
        data

      :miss ->
        case get_from_cachex(key) do
          {:ok, data} ->
            set_process_cache(key, data)
            data

          :miss ->
            case get_from_redis_cache(key) do
              {:ok, data} ->
                set_cachex(key, data)
                set_process_cache(key, data)
                data

              :miss ->
                # Load from source and populate all caches
                data = loader_fn.()
                set_redis_cache(key, data)
                set_cachex(key, data)
                set_process_cache(key, data)
                data
            end
        end
    end
  end

  # Process-local cache (fastest)
  defp get_from_process_cache(key) do
    case Process.get({:cache, key}) do
      {data, expiry} when expiry > System.system_time(:millisecond) ->
        {:ok, data}

      _ ->
        :miss
    end
  end

  defp set_process_cache(key, data) do
    expiry = System.system_time(:millisecond) + @process_cache_ttl
    Process.put({:cache, key}, {data, expiry})
  end

  # Cachex cache (fast, shared across processes, automatic TTL/LRU)
  defp get_from_cachex(key) do
    case Cachex.get(:dashboard_cache, key) do
      {:ok, nil} ->
        :miss

      {:ok, data} ->
        {:ok, data}

      {:error, _} ->
        :miss
    end
  end

  defp set_cachex(key, data) do
    Cachex.put(:dashboard_cache, key, data, ttl: @cachex_ttl)
  end

  # Redis cache (persistent, distributed)
  defp get_from_redis_cache(key) do
    case Redix.command(:redix, ["GET", "dashboard:#{key}"]) do
      {:ok, nil} ->
        :miss

      {:ok, serialized_data} ->
        {:ok, :erlang.binary_to_term(serialized_data)}

      {:error, _} ->
        :miss
    end
  end

  defp set_redis_cache(key, data) do
    serialized = :erlang.term_to_binary(data)
    ttl_seconds = div(@redis_cache_ttl, 1000)

    Redix.command(:redix, ["SETEX", "dashboard:#{key}", ttl_seconds, serialized])
  end

  # Cache warming strategies
  def warm_cache do
    # Pre-populate frequently accessed data
    critical_keys = [
      "system_metrics",
      "adapter_performance",
      "business_kpis"
    ]

    Task.async_stream(critical_keys, &warm_cache_key/1, max_concurrency: 3)
    |> Stream.run()
  end

  defp warm_cache_key(key) do
    loader_fn = get_loader_function(key)
    get_dashboard_data(key, loader_fn)
  end

  defp get_loader_function("system_metrics"), do: &load_system_metrics/0
  defp get_loader_function("adapter_performance"), do: &load_adapter_performance/0
  defp get_loader_function("business_kpis"), do: &load_business_kpis/0

  # Cache invalidation
  def invalidate_cache(key) do
    # Remove from all cache layers
    Process.delete({:cache, key})
    Cachex.del(:dashboard_cache, key)
    Redix.command(:redix, ["DEL", "dashboard:#{key}"])
  end

  def invalidate_pattern(pattern) do
    # Invalidate multiple keys matching pattern in Redis
    case Redix.command(:redix, ["KEYS", "dashboard:#{pattern}"]) do
      {:ok, keys} ->
        if length(keys) > 0 do
          Redix.command(:redix, ["DEL" | keys])
        end

      _ ->
        :ok
    end

    # Clear Cachex entries matching pattern
    # Note: Cachex doesn't have built-in pattern delete, so we need to clear all or implement custom logic
    Cachex.clear(:dashboard_cache)
  end

  # Cache statistics
  def cache_stats do
    process_cache_size = Process.get() |> Enum.count(fn {{:cache, _}, _} -> true; _ -> false end)

    cachex_stats = case Cachex.stats(:dashboard_cache) do
      {:ok, stats} -> %{
        size: Map.get(stats, :count, 0),
        memory: Map.get(stats, :memory, 0),
        hit_rate: Map.get(stats, :hit_rate, 0.0)
      }
      _ -> %{size: 0, memory: 0, hit_rate: 0.0}
    end

    %{
      process_cache_size: process_cache_size,
      cachex_cache_size: cachex_stats.size,
      cachex_memory_bytes: cachex_stats.memory,
      cachex_hit_rate: cachex_stats.hit_rate,
      redis_connected: redis_connected?()
    }
  end

  defp redis_connected? do
    case Redix.command(:redix, ["PING"]) do
      {:ok, "PONG"} -> true
      _ -> false
    end
  end
end
```

## Progressive Loading Patterns

### Smart Component Loading

```elixir
defmodule MyAppWeb.ProgressiveLoadingLive do
  use MyAppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    # Load critical content immediately
    socket =
      socket
      |> assign(:critical_data, load_critical_data())
      |> assign(:loading_states, %{
        secondary_charts: true,
        detailed_analytics: true,
        historical_data: true
      })

    # Schedule progressive loading
    if connected?(socket) do
      schedule_progressive_loading()
    end

    {:ok, socket}
  end

  @impl true
  def handle_info(:load_secondary_charts, socket) do
    # Load secondary content
    secondary_data = load_secondary_charts()

    socket =
      socket
      |> assign(:secondary_charts, secondary_data)
      |> update(:loading_states, &Map.put(&1, :secondary_charts, false))

    # Notify client that secondary charts are ready
    push_event(socket, "secondary-charts-loaded", %{data: secondary_data})

    {:noreply, socket}
  end

  @impl true
  def handle_info(:load_detailed_analytics, socket) do
    # Load detailed analytics
    analytics_data = load_detailed_analytics()

    socket =
      socket
      |> assign(:detailed_analytics, analytics_data)
      |> update(:loading_states, &Map.put(&1, :detailed_analytics, false))

    push_event(socket, "detailed-analytics-loaded", %{data: analytics_data})

    {:noreply, socket}
  end

  @impl true
  def handle_info(:load_historical_data, socket) do
    # Load historical data last
    historical_data = load_historical_data()

    socket =
      socket
      |> assign(:historical_data, historical_data)
      |> update(:loading_states, &Map.put(&1, :historical_data, false))

    push_event(socket, "historical-data-loaded", %{data: historical_data})

    {:noreply, socket}
  end

  # Load content based on user interaction
  @impl true
  def handle_event("request_detailed_view", %{"section" => section}, socket) do
    case section do
      "performance" ->
        # Load detailed performance data on demand
        detailed_data = load_detailed_performance_data()
        push_event(socket, "detailed-performance-loaded", %{data: detailed_data})

      "usage_analytics" ->
        # Load usage analytics on demand
        usage_data = load_usage_analytics()
        push_event(socket, "usage-analytics-loaded", %{data: usage_data})

      _ ->
        nil
    end

    {:noreply, socket}
  end

  # Intersection Observer for lazy loading
  @impl true
  def handle_event("element_visible", %{"element_id" => element_id}, socket) do
    case element_id do
      "chart-" <> chart_type ->
        # Load chart data when it becomes visible
        chart_data = load_chart_data(chart_type)
        push_event(socket, "load-chart", %{
          chart_type: chart_type,
          data: chart_data
        })

      "table-" <> table_type ->
        # Load table data when it becomes visible
        table_data = load_table_data(table_type)
        push_event(socket, "load-table", %{
          table_type: table_type,
          data: table_data
        })

      _ ->
        nil
    end

    {:noreply, socket}
  end

  defp schedule_progressive_loading do
    # Stagger loading to avoid overwhelming the system
    Process.send_after(self(), :load_secondary_charts, 500)
    Process.send_after(self(), :load_detailed_analytics, 1500)
    Process.send_after(self(), :load_historical_data, 3000)
  end

  # Template with progressive loading placeholders
  def render(assigns) do
    ~H"""
    <div class="dashboard-container">
      <!-- Critical content loads immediately -->
      <div class="critical-section">
        <.render_critical_charts data={@critical_data} />
      </div>

      <!-- Secondary content with loading states -->
      <div class="secondary-section">
        <%= if @loading_states.secondary_charts do %>
          <.loading_skeleton type="charts" />
        <% else %>
          <.render_secondary_charts data={@secondary_charts} />
        <% end %>
      </div>

      <!-- Lazy-loaded sections -->
      <div
        id="detailed-analytics"
        class="detailed-section"
        phx-hook="LazyLoader"
        data-section="detailed_analytics"
      >
        <%= if @loading_states.detailed_analytics do %>
          <.loading_skeleton type="analytics" />
        <% else %>
          <.render_detailed_analytics data={@detailed_analytics} />
        <% end %>
      </div>

      <!-- Historical data loaded last -->
      <div
        id="historical-data"
        class="historical-section"
        phx-hook="LazyLoader"
        data-section="historical_data"
      >
        <%= if @loading_states.historical_data do %>
          <.loading_skeleton type="historical" />
        <% else %>
          <.render_historical_data data={@historical_data} />
        <% end %>
      </div>
    </div>
    """
  end
end
```

### JavaScript Lazy Loading Hook

```javascript
// assets/js/hooks/lazy_loader.js
export const LazyLoader = {
  mounted() {
    this.setupIntersectionObserver();
  },

  setupIntersectionObserver() {
    // Configure intersection observer for lazy loading
    const options = {
      root: null,
      rootMargin: '100px', // Load 100px before element is visible
      threshold: 0.1
    };

    this.observer = new IntersectionObserver((entries) => {
      entries.forEach(entry => {
        if (entry.isIntersecting) {
          this.loadElement(entry.target);
          this.observer.unobserve(entry.target);
        }
      });
    }, options);

    // Observe this element
    this.observer.observe(this.el);

    // Also observe child elements with lazy-load attribute
    const lazyElements = this.el.querySelectorAll('[data-lazy-load]');
    lazyElements.forEach(element => {
      this.observer.observe(element);
    });
  },

  loadElement(element) {
    const elementId = element.id;
    const section = element.dataset.section;

    // Notify LiveView that element is visible
    this.pushEvent('element_visible', {
      element_id: elementId,
      section: section
    });

    // Add loading class for visual feedback
    element.classList.add('loading');
  },

  // Handle successful load
  handleEvent('element_loaded', (data) => {
    const element = document.getElementById(data.element_id);
    if (element) {
      element.classList.remove('loading');
      element.classList.add('loaded');

      // Trigger any post-load animations
      this.triggerLoadAnimation(element);
    }
  }),

  triggerLoadAnimation(element) {
    // Add entrance animation
    element.style.opacity = '0';
    element.style.transform = 'translateY(20px)';

    requestAnimationFrame(() => {
      element.style.transition = 'opacity 0.3s ease, transform 0.3s ease';
      element.style.opacity = '1';
      element.style.transform = 'translateY(0)';
    });
  },

  destroyed() {
    if (this.observer) {
      this.observer.disconnect();
    }
  }
};
```

## Performance Monitoring

### Real-time Performance Tracking

```elixir
defmodule MyApp.PerformanceMonitor do
  use GenServer

  @metrics_interval 5_000  # 5 seconds

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    # Initialize performance tracking with Cachex
    {:ok, _} = Cachex.start_link(:performance_metrics, [
      limit: 1000,
      stats: true,
      expiration: [
        default: :timer.minutes(5),
        interval: :timer.minutes(1)
      ]
    ])

    # Schedule periodic metrics collection
    schedule_metrics_collection()

    {:ok, %{
      start_time: System.system_time(:millisecond),
      request_count: 0,
      response_times: []
    }}
  end

  def handle_info(:collect_metrics, state) do
    # Collect comprehensive performance metrics
    metrics = collect_performance_metrics()

    # Store in Cachex for fast access with automatic TTL
    Cachex.put(:performance_metrics, :latest, metrics, ttl: :timer.minutes(5))

    # Broadcast to interested LiveViews
    Phoenix.PubSub.broadcast(MyApp.PubSub, "performance_metrics", {:metrics_update, metrics})

    # Schedule next collection
    schedule_metrics_collection()

    {:noreply, state}
  end

  defp collect_performance_metrics do
    %{
      # System metrics
      system: %{
        memory: :erlang.memory(),
        schedulers: :erlang.system_info(:schedulers_online),
        process_count: :erlang.system_info(:process_count),
        port_count: :erlang.system_info(:port_count)
      },

      # Application metrics
      application: %{
        uptime: System.system_time(:millisecond) - Application.get_env(:my_app, :start_time, 0),
        connected_users: count_connected_users(),
        active_liveviews: count_active_liveviews(),
        cache_hit_rate: calculate_cache_hit_rate()
      },

      # Real-time metrics
      realtime: %{
        websocket_connections: count_websocket_connections(),
        message_rate: calculate_message_rate(),
        average_response_time: calculate_average_response_time()
      },

      # Chart-specific metrics
      charts: %{
        active_charts: count_active_charts(),
        update_frequency: calculate_chart_update_frequency(),
        memory_usage: calculate_chart_memory_usage()
      },

      timestamp: System.system_time(:millisecond)
    }
  end

  # Performance tracking functions
  def track_request(start_time, end_time) do
    response_time = end_time - start_time
    GenServer.cast(__MODULE__, {:track_request, response_time})
  end

  def handle_cast({:track_request, response_time}, state) do
    updated_times = [response_time | state.response_times]
    # Keep only last 100 response times
    trimmed_times = Enum.take(updated_times, 100)

    new_state = %{
      state |
      request_count: state.request_count + 1,
      response_times: trimmed_times
    }

    {:noreply, new_state}
  end

  # Utility functions
  defp count_connected_users do
    # Implementation depends on your user tracking system
    Registry.count_match(MyApp.UserRegistry, :_, :_)
  end

  defp count_active_liveviews do
    # Count active LiveView processes
    Registry.count_match(MyApp.LiveViewRegistry, :_, :_)
  end

  defp calculate_cache_hit_rate do
    # Calculate cache hit rate from your cache implementation
    MyApp.CacheManager.cache_stats()[:hit_rate] || 0.0
  end

  defp count_websocket_connections do
    # Count active WebSocket connections
    :ranch.procs(:my_app_endpoint_http, :connections) |> length()
  end

  defp calculate_message_rate do
    # Calculate messages per second
    # Implementation depends on your message tracking
    0.0
  end

  defp calculate_average_response_time do
    case Cachex.get(:performance_metrics, :response_times) do
      {:ok, times} when is_list(times) and length(times) > 0 ->
        Enum.sum(times) / length(times)

      _ ->
        0.0
    end
  end

  defp count_active_charts do
    # Count active chart instances
    Registry.count_match(MyApp.ChartRegistry, :_, :_)
  end

  defp calculate_chart_update_frequency do
    # Calculate chart updates per second
    # Implementation depends on your chart tracking
    0.0
  end

  defp calculate_chart_memory_usage do
    # Estimate memory usage of active charts
    # Implementation depends on your chart tracking
    0
  end

  defp schedule_metrics_collection do
    Process.send_after(self(), :collect_metrics, @metrics_interval)
  end
end
```

This comprehensive web performance patterns fragment provides:

1. **LiveView optimization** with efficient assigns, memory management, and garbage collection
1. **Asset optimization** with lazy loading, code splitting, and efficient bundling
1. **WebSocket optimization** with message batching and connection pooling
1. **Multi-layer caching** with process, ETS, and Redis caching strategies
1. **Progressive loading** with smart component loading and intersection observers
1. **Performance monitoring** with real-time metrics tracking and analysis

These patterns ensure enterprise-grade performance for sophisticated real-time dashboards with
optimal user experience and system efficiency.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
