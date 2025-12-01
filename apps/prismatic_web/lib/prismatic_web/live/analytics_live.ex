defmodule PrismaticWeb.AnalyticsLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Process.send_after(self(), :update_analytics, 1000)
    end

    {:ok,
     socket
     |> assign(:current_page, :analytics)
     |> assign(:analytics_type, "")
     |> assign(:page_title, "Analytics")
     |> assign(:metrics, %{})
     |> assign(:historical_data, [])
     |> assign(:time_range, "24h")}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _uri, socket) do
    # Get live_action from socket assigns (set by router)
    {analytics_type, page_title} =
      case socket.assigns.live_action do
        :operations ->
          {"operations", "Operations Analytics"}

        :latency ->
          {"latency", "Latency Analytics"}

        :ml ->
          {"ml", "Machine Learning Analytics"}

        :datascience ->
          {"datascience", "Data Science Analytics"}

        :predictive ->
          {"predictive", "Predictive Analytics"}

        :bi ->
          {"bi", "Business Intelligence"}

        _ ->
          {"general", "Analytics Dashboard"}
      end

    {:noreply,
     socket
     |> assign(:analytics_type, analytics_type)
     |> assign(:page_title, page_title)
     |> load_analytics_data()}
  end

  @impl true
  def handle_info(:update_analytics, socket) do
    Process.send_after(self(), :update_analytics, 2000)

    # Generate realistic analytics data
    current_data = generate_analytics_data(socket.assigns.analytics_type)

    # Push data to JavaScript charts
    push_event(socket, "update_analytics_chart", current_data)

    {:noreply,
     socket
     |> assign(:metrics, current_data)
     |> update_historical_analytics(current_data)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_time_range", %{"time_range" => time_range}, socket) do
    {:noreply,
     socket
     |> assign(:time_range, time_range)
     |> load_analytics_data()
     |> put_flash(:info, "Time range updated to #{time_range}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> load_analytics_data()
     |> put_flash(:info, "Analytics data refreshed")}
  end

  defp load_analytics_data(socket) do
    metrics = generate_analytics_data(socket.assigns.analytics_type)
    assign(socket, :metrics, metrics)
  end

  defp generate_analytics_data("operations") do
    # 400-1200 ops/sec
    current_ops = :rand.uniform(800) + 400
    peak_ops = current_ops + :rand.uniform(300) + 100
    avg_ops = Float.round(current_ops * 0.7, 1)

    %{
      current_value: current_ops,
      peak_value: peak_ops,
      average_value: avg_ops,
      # 1M-1.5M total ops
      total_today: :rand.uniform(500_000) + 1_000_000,
      # 98.5-99.9%
      success_rate: Float.round(98.5 + :rand.uniform() * 1.4, 2),
      # 0.1-1.5%
      error_rate: Float.round(0.1 + :rand.uniform() * 1.4, 2),
      top_adapters: [
        %{name: "ETS Cache", operations: :rand.uniform(300) + 200, percentage: 35},
        %{name: "PostgreSQL", operations: :rand.uniform(200) + 150, percentage: 28},
        %{name: "Meilisearch", operations: :rand.uniform(150) + 100, percentage: 22},
        %{name: "Redis", operations: :rand.uniform(100) + 80, percentage: 15}
      ],
      hourly_breakdown: generate_hourly_operations()
    }
  end

  defp generate_analytics_data("latency") do
    # 15-65ms
    current_latency = :rand.uniform(50) + 15
    best_latency = Float.round(current_latency * 0.6, 1)
    avg_latency = Float.round(current_latency * 0.8, 1)

    %{
      current_value: current_latency,
      best_value: best_latency,
      average_value: avg_latency,
      p95_latency: Float.round(current_latency * 1.5, 1),
      p99_latency: Float.round(current_latency * 2.2, 1),
      # 0.01-0.05%
      timeout_rate: Float.round(0.01 + :rand.uniform() * 0.04, 3),
      adapter_latencies: [
        %{name: "ETS Cache", latency: :rand.uniform(5) + 1, status: "excellent"},
        %{name: "Redis", latency: :rand.uniform(10) + 5, status: "good"},
        %{name: "PostgreSQL", latency: :rand.uniform(30) + 20, status: "normal"},
        %{name: "Meilisearch", latency: :rand.uniform(40) + 30, status: "normal"}
      ],
      hourly_trend: generate_hourly_latency()
    }
  end

  defp generate_analytics_data("ml") do
    %{
      # 92.5-97.5%
      model_accuracy: Float.round(92.5 + :rand.uniform() * 5.0, 2),
      training_progress: :rand.uniform(100),
      predictions_today: :rand.uniform(50_000) + 10_000,
      feature_importance: [
        %{feature: "Email Domain", importance: 0.34},
        %{feature: "Response Time", importance: 0.28},
        %{feature: "Geographic Location", importance: 0.22},
        %{feature: "Historical Patterns", importance: 0.16}
      ],
      model_performance: %{
        precision: Float.round(0.91 + :rand.uniform() * 0.08, 3),
        recall: Float.round(0.89 + :rand.uniform() * 0.09, 3),
        f1_score: Float.round(0.90 + :rand.uniform() * 0.08, 3)
      },
      training_data_quality: Float.round(94.0 + :rand.uniform() * 4.0, 1)
    }
  end

  defp generate_analytics_data("datascience") do
    %{
      datasets_processed: :rand.uniform(500) + 200,
      data_quality_score: Float.round(88.5 + :rand.uniform() * 8.0, 1),
      correlations_found: :rand.uniform(50) + 25,
      statistical_tests: [
        %{test: "Correlation Analysis", p_value: 0.001, significant: true},
        %{test: "Regression Analysis", r_squared: 0.847, significant: true},
        %{test: "Chi-Square Test", p_value: 0.023, significant: true}
      ],
      data_exploration: %{
        outliers_detected: :rand.uniform(100) + 20,
        missing_values: Float.round(:rand.uniform() * 5.0, 2),
        duplicate_records: Float.round(:rand.uniform() * 2.0, 2)
      },
      insights_generated: :rand.uniform(25) + 10
    }
  end

  defp generate_analytics_data("predictive") do
    %{
      forecast_accuracy: Float.round(89.2 + :rand.uniform() * 8.0, 2),
      predictions_generated: :rand.uniform(1000) + 500,
      anomalies_detected: :rand.uniform(15) + 5,
      trend_analysis: [
        %{metric: "System Load", trend: "increasing", confidence: 0.87},
        %{metric: "Error Rate", trend: "stable", confidence: 0.94},
        %{metric: "Response Time", trend: "decreasing", confidence: 0.91}
      ],
      risk_assessment: %{
        high_risk_events: :rand.uniform(5) + 2,
        medium_risk_events: :rand.uniform(15) + 8,
        low_risk_events: :rand.uniform(25) + 15
      },
      forecast_horizon: "7 days"
    }
  end

  defp generate_analytics_data("bi") do
    %{
      revenue_today: :rand.uniform(50_000) + 25_000,
      active_users: :rand.uniform(5_000) + 2_000,
      conversion_rate: Float.round(2.5 + :rand.uniform() * 2.0, 2),
      kpi_dashboard: [
        %{
          metric: "Monthly Recurring Revenue",
          value: "$#{:rand.uniform(100_000) + 50_000}",
          change: "+12.5%"
        },
        %{
          metric: "Customer Acquisition Cost",
          value: "$#{:rand.uniform(200) + 100}",
          change: "-8.2%"
        },
        %{metric: "Lifetime Value", value: "$#{:rand.uniform(5_000) + 2_000}", change: "+15.7%"},
        %{
          metric: "Churn Rate",
          value: "#{Float.round(:rand.uniform() * 5.0, 1)}%",
          change: "-2.1%"
        }
      ],
      business_segments: [
        %{segment: "Enterprise", revenue: 65, growth: 18.5},
        %{segment: "SMB", revenue: 25, growth: 12.3},
        %{segment: "Startup", revenue: 10, growth: 8.7}
      ],
      executive_summary: %{
        total_operations: :rand.uniform(1_000_000) + 500_000,
        system_efficiency: Float.round(94.0 + :rand.uniform() * 4.0, 1),
        strategic_goals_met: 85
      }
    }
  end

  defp generate_analytics_data(_) do
    %{
      status: "healthy",
      total_requests: 0,
      average_response_time: 0
    }
  end

  defp generate_hourly_operations do
    Enum.map(0..23, fn hour ->
      %{
        hour: hour,
        # 30k-80k ops per hour
        operations: :rand.uniform(50_000) + 30_000
      }
    end)
  end

  defp generate_hourly_latency do
    Enum.map(0..23, fn hour ->
      %{
        hour: hour,
        # 15-45ms
        latency: :rand.uniform(30) + 15
      }
    end)
  end

  defp update_historical_analytics(socket, current_data) do
    new_point = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(),
      value: Map.get(current_data, :current_value)
    }

    # Keep last 30 data points for analytics
    historical = socket.assigns.historical_data
    updated_historical = Enum.take([new_point | historical], 30)

    assign(socket, :historical_data, updated_historical)
  end

  defp get_status_badge("excellent"), do: "bg-green-100 text-green-800"
  defp get_status_badge("good"), do: "bg-blue-100 text-blue-800"
  defp get_status_badge("normal"), do: "bg-yellow-100 text-yellow-800"
  defp get_status_badge("slow"), do: "bg-orange-100 text-orange-800"
  defp get_status_badge(_), do: "bg-gray-100 text-gray-800"

  defp format_number(num) when num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  defp format_number(num) when num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  defp format_number(num), do: to_string(num)

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- 1. BREADCRUMBS -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:analytics}
          current_path={"/analytics/#{@analytics_type}"}
          page_title={@page_title}
        /> --%>
      </div>
      
    <!-- 2. PAGE HEADER -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={@page_title}
          subtitle={"Detailed analytics and performance insights for #{String.replace(@analytics_type, "_", " ")}"}
        />
      </div>
      
    <!-- 3. MAIN CONTENT -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <!-- Quick actions -->
        <div class="mb-6 flex justify-between items-center">
          <div class="flex space-x-4">
            <button
              phx-click="refresh"
              class="inline-flex items-center px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
            </button>
          </div>

          <div class="flex items-center space-x-2">
            <div class="flex h-2 w-2 items-center">
              <div class="animate-pulse h-2 w-2 rounded-full bg-blue-500"></div>
            </div>
            <span class="text-sm text-gray-600">Live updates every 2 seconds</span>
          </div>
        </div>
        
    <!-- Key Metrics Overview -->
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          <%= if @analytics_type == "operations" do %>
            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Current Ops/sec</p>
                  <p class="text-3xl font-bold text-indigo-600 dark:text-indigo-400">
                    {Map.get(@metrics, :current_value, 0)}
                  </p>
                </div>
                <.icon name="hero-chart-bar" class="w-8 h-8 text-indigo-500 dark:text-indigo-400" />
              </div>
            </div>

            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Peak Today</p>
                  <p class="text-2xl font-bold text-green-600 dark:text-green-400">
                    {Map.get(@metrics, :peak_value, 0)}
                  </p>
                </div>
                <.icon
                  name="hero-arrow-trending-up"
                  class="w-8 h-8 text-green-500 dark:text-green-400"
                />
              </div>
            </div>

            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Success Rate</p>
                  <p class="text-2xl font-bold text-green-600 dark:text-green-400">
                    {Map.get(@metrics, :success_rate, 0)}%
                  </p>
                </div>
                <.icon
                  name="hero-check-circle"
                  class="w-8 h-8 text-green-500 dark:text-green-400"
                />
              </div>
            </div>

            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Total Today</p>
                  <p class="text-2xl font-bold text-gray-900 dark:text-white">
                    {format_number(Map.get(@metrics, :total_today, 0))}
                  </p>
                </div>
                <.icon name="hero-calculator" class="w-8 h-8 text-gray-500 dark:text-gray-400" />
              </div>
            </div>
          <% end %>

          <%= if @analytics_type == "latency" do %>
            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Current Latency</p>
                  <p class="text-3xl font-bold text-blue-600 dark:text-blue-400">
                    {Map.get(@metrics, :current_value, 0)}ms
                  </p>
                </div>
                <.icon name="hero-clock" class="w-8 h-8 text-blue-500 dark:text-blue-400" />
              </div>
            </div>

            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">Best Today</p>
                  <p class="text-2xl font-bold text-green-600 dark:text-green-400">
                    {Map.get(@metrics, :best_value, 0)}ms
                  </p>
                </div>
                <.icon name="hero-bolt" class="w-8 h-8 text-green-500 dark:text-green-400" />
              </div>
            </div>

            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">P95 Latency</p>
                  <p class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">
                    {Map.get(@metrics, :p95_latency, 0)}ms
                  </p>
                </div>
                <.icon
                  name="hero-chart-bar-square"
                  class="w-8 h-8 text-yellow-500 dark:text-yellow-400"
                />
              </div>
            </div>

            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center justify-between">
                <div>
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">P99 Latency</p>
                  <p class="text-2xl font-bold text-red-600 dark:text-red-400">
                    {Map.get(@metrics, :p99_latency, 0)}ms
                  </p>
                </div>
                <.icon
                  name="hero-exclamation-triangle"
                  class="w-8 h-8 text-red-500 dark:text-red-400"
                />
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Real-time Chart -->
        <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6 mb-8">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
              {if @analytics_type == "operations", do: "Operations Trend", else: "Latency Trend"}
            </h3>
            <div class="flex items-center space-x-2">
              <div class="flex h-2 w-2 items-center">
                <div class="animate-pulse h-2 w-2 rounded-full bg-blue-500"></div>
              </div>
              <span class="text-sm text-gray-600 dark:text-gray-400">Live data</span>
            </div>
          </div>

          <div class="h-96">
            <canvas id="analytics-chart" phx-hook="AnalyticsChart" class="w-full h-full"></canvas>
          </div>
        </div>
        
    <!-- Detailed Analytics -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <%= if @analytics_type == "operations" do %>
            <!-- Top Adapters -->
            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                  Top Performing Adapters
                </h3>
              </div>
              <div class="p-6">
                <div class="space-y-4">
                  <%= for {adapter, index} <- Enum.with_index(Map.get(@metrics, :top_adapters, [])) do %>
                    <div class="flex items-center justify-between">
                      <div class="flex items-center space-x-3">
                        <div class={"flex items-center justify-center w-8 h-8 rounded-full text-sm font-medium #{if index == 0, do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900/50 dark:text-yellow-400", else: "bg-gray-100 text-gray-800 dark:bg-gray-800 dark:text-gray-400"}"}>
                          {index + 1}
                        </div>
                        <div>
                          <p class="text-sm font-medium text-gray-900 dark:text-white">
                            {adapter.name}
                          </p>
                          <p class="text-xs text-gray-500 dark:text-gray-400">
                            {adapter.operations} ops/sec
                          </p>
                        </div>
                      </div>
                      <div class="text-right">
                        <p class="text-sm font-medium text-gray-900 dark:text-white">
                          {adapter.percentage}%
                        </p>
                        <div class="w-20 bg-gray-200 dark:bg-gray-700 rounded-full h-2 mt-1">
                          <div
                            class="bg-indigo-600 dark:bg-indigo-500 h-2 rounded-full"
                            style={"width: #{adapter.percentage}%"}
                          >
                          </div>
                        </div>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>
            </div>
          <% end %>

          <%= if @analytics_type == "latency" do %>
            <!-- Adapter Latencies -->
            <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Adapter Latencies</h3>
              </div>
              <div class="p-6">
                <div class="space-y-4">
                  <%= for adapter <- Map.get(@metrics, :adapter_latencies, []) do %>
                    <div class="flex items-center justify-between py-3 border-b border-gray-100 dark:border-gray-800 last:border-0">
                      <div>
                        <p class="text-sm font-medium text-gray-900 dark:text-white">
                          {adapter.name}
                        </p>
                        <p class="text-xs text-gray-500 dark:text-gray-400">Current latency</p>
                      </div>
                      <div class="text-right flex items-center space-x-3">
                        <span class="text-sm font-medium text-gray-900 dark:text-white">
                          {adapter.latency}ms
                        </span>
                        <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{get_status_badge(adapter.status)}"}>
                          {String.capitalize(adapter.status)}
                        </span>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>
            </div>
          <% end %>
          
    <!-- Performance Summary -->
          <div class="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-lg shadow-md hover:shadow-lg transition-all duration-200">
            <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Performance Summary</h3>
            </div>
            <div class="p-6">
              <div class="space-y-4">
                <%= if @analytics_type == "operations" do %>
                  <div class="flex justify-between items-center py-2 border-b border-gray-100 dark:border-gray-800">
                    <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
                      Average Ops/sec
                    </span>
                    <span class="text-sm text-gray-900 dark:text-white">
                      {Map.get(@metrics, :average_value, 0)}
                    </span>
                  </div>
                  <div class="flex justify-between items-center py-2 border-b border-gray-100 dark:border-gray-800">
                    <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
                      Error Rate
                    </span>
                    <span class="text-sm text-red-600 dark:text-red-400">
                      {Map.get(@metrics, :error_rate, 0)}%
                    </span>
                  </div>
                  <div class="flex justify-between items-center py-2">
                    <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
                      Total Operations Today
                    </span>
                    <span class="text-sm text-gray-900 dark:text-white">
                      {format_number(Map.get(@metrics, :total_today, 0))}
                    </span>
                  </div>
                <% end %>

                <%= if @analytics_type == "latency" do %>
                  <div class="flex justify-between items-center py-2 border-b border-gray-100 dark:border-gray-800">
                    <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
                      Average Latency
                    </span>
                    <span class="text-sm text-gray-900 dark:text-white">
                      {Map.get(@metrics, :average_value, 0)}ms
                    </span>
                  </div>
                  <div class="flex justify-between items-center py-2 border-b border-gray-100 dark:border-gray-800">
                    <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
                      Timeout Rate
                    </span>
                    <span class="text-sm text-red-600 dark:text-red-400">
                      {Map.get(@metrics, :timeout_rate, 0)}%
                    </span>
                  </div>
                  <div class="flex justify-between items-center py-2">
                    <span class="text-sm font-medium text-gray-600 dark:text-gray-400">
                      Best Latency Today
                    </span>
                    <span class="text-sm text-green-600 dark:text-green-400">
                      {Map.get(@metrics, :best_value, 0)}ms
                    </span>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
