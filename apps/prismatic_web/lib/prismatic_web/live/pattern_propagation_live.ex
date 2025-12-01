defmodule PrismaticWeb.Live.PatternPropagationLive do
  @moduledoc """
  Real-time Pattern Propagation Dashboard for Mycelial Networks.

  Provides comprehensive visualization of pattern propagation across domains
  with real-time updates, learning metrics, and performance analytics.

  ## Features

  - **Real-time Updates**: Live pattern propagation events via PubSub
  - **Domain Visualization**: Cross-domain pattern distribution charts
  - **Learning Metrics**: Pattern success rates and weight adaptations
  - **Performance Analytics**: Throughput, latency, and system health
  - **Interactive Controls**: Filter, search, and drill-down capabilities

  ## Chart Integration

  Uses Chart.js for rich visualizations:
  - Line charts for throughput over time
  - Pie charts for domain distribution
  - Bar charts for success rates
  - Scatter plots for pattern weights vs performance

  """

  use PrismaticWeb, :live_view

  alias Prismatic.Mycelium.PatternLearningEngine
  alias Prismatic.Mycelium.PatternStreamingPropagator
  alias Prismatic.Orchestrator.EventStreamingAdapter

  require Logger

  # Update intervals
  @metrics_update_interval to_timeout(second: 5)

  defmodule DashboardState do
    @moduledoc "LiveView state for pattern propagation dashboard"

    defstruct [
      :connected,
      :propagation_stats,
      :learning_metrics,
      :real_time_events,
      :domain_distribution,
      :throughput_history,
      :success_rates,
      :top_patterns,
      :system_health,
      :last_update,
      :filters,
      :selected_domain
    ]

    @type t :: %__MODULE__{
            connected: boolean(),
            propagation_stats: map() | nil,
            learning_metrics: map() | nil,
            real_time_events: [map()],
            domain_distribution: map(),
            throughput_history: [map()],
            success_rates: map(),
            top_patterns: [map()],
            system_health: map(),
            last_update: DateTime.t() | nil,
            filters: map(),
            selected_domain: atom() | nil
          }
  end

  @impl Phoenix.LiveView
  def mount(_params, _session, socket) do
    # Subscribe to real-time events when connected
    if connected?(socket) do
      subscribe_to_events()
      schedule_metrics_update()
    end

    initial_state = %DashboardState{
      connected: connected?(socket),
      propagation_stats: get_initial_propagation_stats(),
      learning_metrics: get_initial_learning_metrics(),
      real_time_events: [],
      domain_distribution: %{osint: 0, nabla: 0, catch: 0, societies: 0},
      throughput_history: [],
      success_rates: %{},
      top_patterns: [],
      system_health: %{status: :unknown},
      last_update: DateTime.truncate(DateTime.utc_now(), :second),
      filters: %{domain: :all, time_range: :last_hour},
      selected_domain: nil
    }

    {:ok, assign(socket, dashboard_state: initial_state)}
  end

  @impl Phoenix.LiveView
  def handle_params(params, _url, socket) do
    # Handle URL parameters for deep linking
    selected_domain = parse_domain_param(params["domain"])
    time_range = parse_time_range_param(params["time_range"])

    updated_filters = %{
      socket.assigns.dashboard_state.filters
      | domain: selected_domain || :all,
        time_range: time_range || :last_hour
    }

    updated_state = %{
      socket.assigns.dashboard_state
      | filters: updated_filters,
        selected_domain: selected_domain
    }

    {:noreply, assign(socket, dashboard_state: updated_state)}
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex items-center justify-between h-16">
            <div class="flex items-center">
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                🧠 Mycelial Pattern Propagation
              </h1>
              <div class="ml-4 flex items-center space-x-2">
                <span class={[
                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                  if(@dashboard_state.connected, do: "bg-green-100 text-green-800", else: "bg-red-100 text-red-800")
                ]}>
                  {if @dashboard_state.connected, do: "🟢 Live", else: "🔴 Offline"}
                </span>
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  Updated: {format_datetime(@dashboard_state.last_update)}
                </span>
              </div>
            </div>
            
    <!-- Controls -->
            <div class="flex items-center space-x-4">
              <select
                phx-change="filter_domain"
                class="rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600"
                value={@dashboard_state.filters.domain}
              >
                <option value="all">All Domains</option>
                <option value="osint">OSINT</option>
                <option value="nabla">Nabla</option>
                <option value="catch">CATCH</option>
                <option value="societies">Societies</option>
              </select>

              <select
                phx-change="filter_time_range"
                class="rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 dark:bg-gray-700 dark:border-gray-600"
                value={@dashboard_state.filters.time_range}
              >
                <option value="last_hour">Last Hour</option>
                <option value="last_6_hours">Last 6 Hours</option>
                <option value="last_day">Last 24 Hours</option>
                <option value="last_week">Last Week</option>
              </select>

              <button
                phx-click="refresh_data"
                class="inline-flex items-center px-3 py-2 border border-transparent text-sm leading-4 font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                🔄 Refresh
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Dashboard -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <!-- Metrics Cards -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          <.metric_card
            title="Total Patterns"
            value={Map.get(@dashboard_state.propagation_stats || %{}, :patterns_processed, 0)}
            change="+12.5%"
            trend="up"
            icon="🧩"
          />
          <.metric_card
            title="Propagation Rate"
            value={"#{format_number(Map.get(@dashboard_state.propagation_stats || %{}, :propagation_rate, 0))}/sec"}
            change="+8.3%"
            trend="up"
            icon="⚡"
          />
          <.metric_card
            title="Success Rate"
            value={"#{Float.round((Map.get(@dashboard_state.learning_metrics || %{}, :success_rate, 0.0)) * 100, 1)}%"}
            change="+2.1%"
            trend="up"
            icon="✅"
          />
          <.metric_card
            title="Avg Latency"
            value={"#{Map.get(@dashboard_state.propagation_stats || %{}, :processing_latency_ms, 0)}ms"}
            change="-5.7%"
            trend="down"
            icon="⏱️"
          />
        </div>
        
    <!-- Charts Grid -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
          <!-- Throughput Chart -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Pattern Propagation Throughput
            </h3>
            <div class="h-64">
              <canvas
                id="throughput-chart"
                phx-hook="ThroughputChart"
                data-throughput={Jason.encode!(@dashboard_state.throughput_history)}
              >
              </canvas>
            </div>
          </div>
          
    <!-- Domain Distribution -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Domain Distribution
            </h3>
            <div class="h-64">
              <canvas
                id="domain-chart"
                phx-hook="DomainChart"
                data-distribution={Jason.encode!(@dashboard_state.domain_distribution)}
              >
              </canvas>
            </div>
          </div>
        </div>
        
    <!-- Success Rates & Top Patterns -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
          <!-- Success Rates by Domain -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Success Rates by Domain
            </h3>
            <div class="h-64">
              <canvas
                id="success-chart"
                phx-hook="SuccessChart"
                data-success-rates={Jason.encode!(@dashboard_state.success_rates)}
              >
              </canvas>
            </div>
          </div>
          
    <!-- Top Performing Patterns -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Top Performing Patterns
            </h3>
            <div class="space-y-3">
              <%= for pattern <- Enum.take(@dashboard_state.top_patterns, 8) do %>
                <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div class="flex items-center space-x-3">
                    <div class="flex-shrink-0">
                      <span class="text-sm font-mono bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 px-2 py-1 rounded">
                        {String.slice(Map.get(pattern, :pattern_fingerprint, ""), 0, 8)}...
                      </span>
                    </div>
                    <div>
                      <p class="text-sm font-medium text-gray-900 dark:text-white">
                        {String.capitalize(to_string(Map.get(pattern, :domain, :unknown)))}
                      </p>
                      <p class="text-xs text-gray-500 dark:text-gray-400">
                        {Map.get(pattern, :outcome_count, 0)} outcomes
                      </p>
                    </div>
                  </div>
                  <div class="text-right">
                    <p class="text-sm font-medium text-gray-900 dark:text-white">
                      {Float.round(Map.get(pattern, :weight, 0.0), 3)}
                    </p>
                    <div class="w-16 bg-gray-200 rounded-full h-2 dark:bg-gray-600">
                      <div class="bg-blue-600 h-2 rounded-full" style={"width: #{Map.get(pattern, :weight, 0.0) * 100}%"}>
                      </div>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Real-time Events -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white">
              Real-time Events
            </h3>
          </div>
          <div class="max-h-64 overflow-y-auto">
            <%= if Enum.empty?(@dashboard_state.real_time_events) do %>
              <div class="p-6 text-center text-gray-500 dark:text-gray-400">
                No recent events. Patterns will appear here as they are propagated.
              </div>
            <% else %>
              <%= for event <- Enum.take(@dashboard_state.real_time_events, 20) do %>
                <div class="px-6 py-3 border-b border-gray-100 dark:border-gray-700 last:border-b-0 hover:bg-gray-50 dark:hover:bg-gray-700">
                  <div class="flex items-center justify-between">
                    <div class="flex items-center space-x-3">
                      <span class={[
                        "inline-flex items-center px-2 py-1 rounded-full text-xs font-medium",
                        event_type_color(Map.get(event, :type))
                      ]}>
                        {Map.get(event, :type)}
                      </span>
                      <span class="text-sm text-gray-900 dark:text-white">
                        {Map.get(event, :domain)} → {Enum.join(Map.get(event, :target_domains) || [], ", ")}
                      </span>
                    </div>
                    <span class="text-xs text-gray-500 dark:text-gray-400">
                      {format_relative_time(Map.get(event, :timestamp))}
                    </span>
                  </div>
                  <%= if Map.get(event, :details) do %>
                    <p class="mt-1 text-xs text-gray-600 dark:text-gray-300">
                      {Map.get(event, :details)}
                    </p>
                  <% end %>
                </div>
              <% end %>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Component for metric cards
  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center">
        <div class="flex-shrink-0">
          <span class="text-2xl">{@icon}</span>
        </div>
        <div class="ml-4 w-0 flex-1">
          <dl>
            <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
              {@title}
            </dt>
            <dd class="text-2xl font-semibold text-gray-900 dark:text-white">
              {@value}
            </dd>
          </dl>
        </div>
        <div class={[
          "flex items-center text-sm font-medium ml-2",
          if(@trend == "up", do: "text-green-600", else: "text-red-600")
        ]}>
          <%= if @trend == "up" do %>
            <svg class="w-4 h-4 mr-1" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M5.293 9.707a1 1 0 010-1.414l4-4a1 1 0 011.414 0l4 4a1 1 0 01-1.414 1.414L11 7.414V15a1 1 0 11-2 0V7.414L6.707 9.707a1 1 0 01-1.414 0z"
                clip-rule="evenodd"
              />
            </svg>
          <% else %>
            <svg class="w-4 h-4 mr-1" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M14.707 10.293a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 111.414-1.414L9 12.586V5a1 1 0 012 0v7.586l2.293-2.293a1 1 0 011.414 0z"
                clip-rule="evenodd"
              />
            </svg>
          <% end %>
          {@change}
        </div>
      </div>
    </div>
    """
  end

  @impl Phoenix.LiveView
  def handle_event("filter_domain", %{"value" => domain}, socket) do
    domain_atom = if domain == "all", do: :all, else: String.to_existing_atom(domain)

    updated_filters = %{socket.assigns.dashboard_state.filters | domain: domain_atom}
    updated_state = %{socket.assigns.dashboard_state | filters: updated_filters}

    # Update URL with new filter
    {:noreply,
     socket |> push_patch(to: build_url(updated_filters), replace: true) |> assign(dashboard_state: updated_state)}
  end

  def handle_event("filter_time_range", %{"value" => time_range}, socket) do
    time_range_atom = String.to_existing_atom(time_range)

    updated_filters = %{socket.assigns.dashboard_state.filters | time_range: time_range_atom}
    updated_state = %{socket.assigns.dashboard_state | filters: updated_filters}

    # Refresh data with new time range
    refreshed_state = refresh_dashboard_data(updated_state)

    {:noreply,
     socket |> push_patch(to: build_url(updated_filters), replace: true) |> assign(dashboard_state: refreshed_state)}
  end

  def handle_event("refresh_data", _params, socket) do
    refreshed_state = refresh_dashboard_data(socket.assigns.dashboard_state)
    {:noreply, assign(socket, dashboard_state: refreshed_state)}
  end

  @impl Phoenix.LiveView
  def handle_info(:update_metrics, socket) do
    updated_state = refresh_dashboard_data(socket.assigns.dashboard_state)
    schedule_metrics_update()
    {:noreply, assign(socket, dashboard_state: updated_state)}
  end

  def handle_info({:pattern_propagated, event_data}, socket) do
    # Add new event to real-time feed
    new_event = %{
      type: :pattern_propagated,
      domain: Map.get(event_data, :domain),
      target_domains: Map.get(event_data, :target_domains),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      details: "Pattern #{String.slice(Map.get(event_data, :fingerprint, ""), 0, 8)}... propagated"
    }

    updated_events = Enum.take([new_event | socket.assigns.dashboard_state.real_time_events], 50)
    updated_state = %{socket.assigns.dashboard_state | real_time_events: updated_events}

    {:noreply, assign(socket, dashboard_state: updated_state)}
  end

  def handle_info({:pattern_learned, learning_data}, socket) do
    # Add learning event to real-time feed
    new_event = %{
      type: :pattern_learned,
      domain: Map.get(learning_data, :domain),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      details: "Pattern weight updated: #{Map.get(learning_data, :old_weight)} → #{Map.get(learning_data, :new_weight)}"
    }

    updated_events = Enum.take([new_event | socket.assigns.dashboard_state.real_time_events], 50)
    updated_state = %{socket.assigns.dashboard_state | real_time_events: updated_events}

    {:noreply, assign(socket, dashboard_state: updated_state)}
  end

  # Private helper functions

  defp subscribe_to_events do
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "pattern_propagation")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "pattern_learning")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mycelium_metrics")
  end

  defp schedule_metrics_update do
    Process.send_after(self(), :update_metrics, @metrics_update_interval)
  end

  defp get_initial_propagation_stats do
    PatternStreamingPropagator.stats()
  rescue
    _ -> %{patterns_processed: 0, propagation_rate: 0.0, processing_latency_ms: 0}
  end

  defp get_initial_learning_metrics do
    PatternLearningEngine.get_learning_stats()
  rescue
    _ -> %{success_rate: 0.0, patterns_tracked: 0, learning_cycles: 0}
  end

  defp refresh_dashboard_data(state) do
    %{
      state
      | propagation_stats: get_initial_propagation_stats(),
        learning_metrics: get_initial_learning_metrics(),
        domain_distribution: get_domain_distribution(state.filters),
        throughput_history: get_throughput_history(state.filters),
        success_rates: get_success_rates(state.filters),
        top_patterns: get_top_patterns(state.filters),
        system_health: get_system_health(),
        last_update: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp get_domain_distribution(filters) do
    # Mock data based on filters
    base_data = %{osint: 4500, nabla: 3200, catch: 4800, societies: 2500}

    case filters.domain do
      :all -> base_data
      domain -> Map.take(base_data, [domain])
    end
  end

  defp get_throughput_history(filters) do
    # Generate mock throughput data based on time range
    points =
      case filters.time_range do
        :last_hour -> 12
        :last_6_hours -> 24
        :last_day -> 24
        :last_week -> 7
      end

    now = DateTime.truncate(DateTime.utc_now(), :second)

    for i <- (points - 1)..0 do
      %{
        # 5-minute intervals
        timestamp: DateTime.add(now, -i * 300, :second),
        # 8000-9000 range
        value: :rand.uniform(1000) + 8000
      }
    end
  end

  defp get_success_rates(filters) do
    base_rates = %{osint: 0.92, nabla: 0.78, catch: 0.85, societies: 0.81}

    case filters.domain do
      :all -> base_rates
      domain -> Map.take(base_rates, [domain])
    end
  end

  defp get_top_patterns(_filters) do
    Map.get(PatternLearningEngine.get_learning_stats(), :top_patterns, [])
  rescue
    _ -> []
  end

  defp get_system_health do
    streaming_active = EventStreamingAdapter.streaming_active?()

    %{
      status: if(streaming_active, do: :healthy, else: :degraded),
      streaming_active: streaming_active,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  rescue
    _ -> %{status: :unknown, last_check: DateTime.truncate(DateTime.utc_now(), :second)}
  end

  defp parse_domain_param(nil), do: nil
  defp parse_domain_param("all"), do: :all

  defp parse_domain_param(domain) when domain in ["osint", "nabla", "catch", "societies"] do
    String.to_existing_atom(domain)
  end

  defp parse_domain_param(_), do: nil

  defp parse_time_range_param(nil), do: nil

  defp parse_time_range_param(range) when range in ["last_hour", "last_6_hours", "last_day", "last_week"] do
    String.to_existing_atom(range)
  end

  defp parse_time_range_param(_), do: nil

  defp build_url(filters) do
    query_params =
      filters
      |> Enum.reject(fn {_k, v} -> v == :all end)
      |> Enum.map_join("&", fn {k, v} -> "#{k}=#{v}" end)

    if query_params == "" do
      "/pattern-propagation"
    else
      "/pattern-propagation?#{query_params}"
    end
  end

  defp format_datetime(nil), do: "Never"

  defp format_datetime(datetime) do
    datetime
    |> DateTime.truncate(:second)
    |> DateTime.to_string()
  end

  defp format_relative_time(nil), do: "Unknown"

  defp format_relative_time(datetime) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    diff_seconds = DateTime.diff(now, datetime, :second)

    cond do
      diff_seconds < 60 -> "#{diff_seconds}s ago"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> "#{div(diff_seconds, 86_400)}d ago"
    end
  end

  defp format_number(num) when is_number(num) do
    cond do
      num >= 1_000_000 -> "#{Float.round(num / 1_000_000, 1)}M"
      num >= 1_000 -> "#{Float.round(num / 1_000, 1)}K"
      true -> to_string(round(num))
    end
  end

  defp format_number(_), do: "0"

  defp event_type_color(:pattern_propagated), do: "bg-blue-100 text-blue-800"
  defp event_type_color(:pattern_learned), do: "bg-green-100 text-green-800"
  defp event_type_color(:pattern_rejected), do: "bg-red-100 text-red-800"
  defp event_type_color(_), do: "bg-gray-100 text-gray-800"
end
