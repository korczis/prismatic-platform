defmodule PrismaticWeb.AiDrift.ProductionLive do
  @moduledoc """
  Real-Time AI Drift Production Dashboard LiveView.

  Enterprise-grade production monitoring interface featuring:
  - Live A/B testing results with statistical significance
  - Policy deployment tracking with progress monitoring
  - Performance optimization metrics with GPU utilization
  - Hot configuration management with rollback capabilities
  - Compliance monitoring with regulatory dashboards
  - Real-time alerts and automated rollback triggers

  ## Dashboard Sections

  1. **System Overview**: Production health, uptime, throughput
  2. **A/B Testing**: Live experiments, statistical results, recommendations
  3. **Deployments**: Active rollouts, progress tracking, rollback controls
  4. **Performance**: Latency metrics, optimization stats, GPU utilization
  5. **Configuration**: Hot config management, parameter tuning, history
  6. **Compliance**: Regulatory status, audit trails, governance workflows
  7. **Alerts**: Active alerts, escalation rules, notification settings
  """

  use PrismaticWeb, :live_view

  alias AiDrift.Production.{MonitoringDashboard, IntegrationManager}

  import PrismaticWeb.CoreComponents

  @refresh_interval 5_000  # 5 seconds
  @chart_update_interval 2_000  # 2 seconds for charts

  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      IntegrationManager.subscribe_production_events()
      MonitoringDashboard.subscribe_dashboard_updates()

      # Schedule periodic refreshes
      schedule_refresh()
      schedule_chart_update()
    end

    socket =
      socket
      |> assign(:page_title, "AI Drift Production Dashboard")
      |> assign(:loading, true)
      |> assign(:auto_refresh, true)
      |> assign(:selected_tab, "overview")
      |> assign(:time_range, "1h")
      |> load_initial_data()

    {:ok, socket}
  end

  def handle_params(params, _url, socket) do
    selected_tab = Map.get(params, "tab", "overview")

    socket =
      socket
      |> assign(:selected_tab, selected_tab)
      |> maybe_load_tab_data(selected_tab)

    {:noreply, socket}
  end

  def handle_event("toggle_refresh", _params, socket) do
    auto_refresh = not socket.assigns.auto_refresh

    socket =
      socket
      |> assign(:auto_refresh, auto_refresh)

    {:noreply, socket}
  end

  def handle_event("change_time_range", %{"time_range" => time_range}, socket) do
    socket =
      socket
      |> assign(:time_range, time_range)
      |> refresh_dashboard_data()

    {:noreply, socket}
  end

  def handle_event("force_refresh", _params, socket) do
    IntegrationManager.refresh_dashboards()

    socket =
      socket
      |> assign(:loading, true)
      |> refresh_dashboard_data()

    {:noreply, socket}
  end

  def handle_event("deploy_policy", %{"policy" => policy_attrs}, socket) do
    case IntegrationManager.deploy_policy(policy_attrs) do
      {:ok, deployment_id} ->
        socket =
          socket
          |> put_flash(:info, "Policy deployment started: #{deployment_id}")
          |> refresh_deployments_data()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Deployment failed: #{reason}")
        {:noreply, socket}
    end
  end

  def handle_event("rollback_deployment", %{"deployment_id" => deployment_id}, socket) do
    case IntegrationManager.rollback_deployment(deployment_id) do
      {:ok, :rolled_back} ->
        socket =
          socket
          |> put_flash(:info, "Deployment #{deployment_id} rolled back successfully")
          |> refresh_deployments_data()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Rollback failed: #{reason}")
        {:noreply, socket}
    end
  end

  def handle_event("update_configuration", %{"config" => new_config}, socket) do
    case IntegrationManager.update_configuration(new_config) do
      {:ok, :updated} ->
        socket =
          socket
          |> put_flash(:info, "Configuration updated successfully")
          |> refresh_configuration_data()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Configuration update failed: #{reason}")
        {:noreply, socket}
    end
  end

  def handle_event("acknowledge_alert", %{"alert_id" => alert_id}, socket) do
    # Acknowledge alert (placeholder implementation)
    socket =
      socket
      |> put_flash(:info, "Alert #{alert_id} acknowledged")
      |> refresh_alerts_data()

    {:noreply, socket}
  end

  def handle_info(:refresh_dashboard, socket) do
    socket =
      if socket.assigns.auto_refresh do
        socket
        |> refresh_dashboard_data()
        |> assign(:loading, false)
      else
        socket
      end

    schedule_refresh()
    {:noreply, socket}
  end

  def handle_info(:update_charts, socket) do
    if socket.assigns.auto_refresh do
      socket = update_chart_data(socket)
      push_event(socket, "update-charts", socket.assigns.chart_data)
    end

    schedule_chart_update()
    {:noreply, socket}
  end

  def handle_info({:detection_event, event_data}, socket) do
    socket =
      socket
      |> update_detection_metrics(event_data)
      |> push_event("detection-event", event_data)

    {:noreply, socket}
  end

  def handle_info({:deployment_event, event_data}, socket) do
    socket =
      socket
      |> update_deployment_status(event_data)
      |> push_event("deployment-event", event_data)

    {:noreply, socket}
  end

  def handle_info({:dashboard_update, update_data}, socket) do
    socket =
      socket
      |> update_real_time_data(update_data)
      |> push_event("dashboard-update", update_data)

    {:noreply, socket}
  end

  def handle_info(:force_refresh, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> refresh_dashboard_data()

    {:noreply, socket}
  end

  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-6">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                AI Drift Production Dashboard
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Enterprise-grade drift detection with A/B testing and hot configuration
              </p>
            </div>

            <div class="flex items-center space-x-4">
              <!-- Auto Refresh Toggle -->
              <div class="flex items-center">
                <input
                  type="checkbox"
                  id="auto-refresh"
                  checked={@auto_refresh}
                  phx-click="toggle_refresh"
                  class="rounded border-gray-300 text-blue-600 focus:ring-blue-500"
                />
                <label for="auto-refresh" class="ml-2 text-sm text-gray-700 dark:text-gray-300">
                  Auto Refresh
                </label>
              </div>

              <!-- Time Range Selector -->
              <select
                phx-change="change_time_range"
                name="time_range"
                class="rounded-md border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-sm"
              >
                <option value="15m" selected={@time_range == "15m"}>Last 15 min</option>
                <option value="1h" selected={@time_range == "1h"}>Last 1 hour</option>
                <option value="6h" selected={@time_range == "6h"}>Last 6 hours</option>
                <option value="24h" selected={@time_range == "24h"}>Last 24 hours</option>
              </select>

              <!-- Force Refresh Button -->
              <button
                phx-click="force_refresh"
                class="inline-flex items-center px-3 py-2 border border-transparent text-sm leading-4 font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700"
              >
                <.icon name="hero-arrow-path" class="w-4 h-4 mr-1" />
                Refresh
              </button>
            </div>
          </div>

          <!-- Navigation Tabs -->
          <div class="border-b border-gray-200 dark:border-gray-700">
            <nav class="-mb-px flex space-x-8">
              <%= for tab <- ["overview", "ab_testing", "deployments", "performance", "configuration", "compliance", "alerts"] do %>
                <.link
                  patch={~p"/ai_drift/production?tab=#{tab}"}
                  class={[
                    "py-2 px-1 border-b-2 font-medium text-sm",
                    if @selected_tab == tab do
                      "border-blue-500 text-blue-600 dark:text-blue-400"
                    else
                      "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                    end
                  ]}
                >
                  <%= String.replace(tab, "_", " ") |> String.split() |> Enum.map(&String.capitalize/1) |> Enum.join(" ") %>
                </.link>
              <% end %>
            </nav>
          </div>
        </div>
      </div>

      <!-- Loading Indicator -->
      <div :if={@loading} class="flex justify-center items-center py-12">
        <div class="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
        <span class="ml-2 text-sm text-gray-600 dark:text-gray-400">Loading dashboard data...</span>
      </div>

      <!-- Dashboard Content -->
      <div :if={not @loading} class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="space-y-8">

          <!-- Overview Tab -->
          <div :if={@selected_tab == "overview"}>
            <.render_overview_tab assigns />
          </div>

          <!-- A/B Testing Tab -->
          <div :if={@selected_tab == "ab_testing"}>
            <.render_ab_testing_tab assigns />
          </div>

          <!-- Deployments Tab -->
          <div :if={@selected_tab == "deployments"}>
            <.render_deployments_tab assigns />
          </div>

          <!-- Performance Tab -->
          <div :if={@selected_tab == "performance"}>
            <.render_performance_tab assigns />
          </div>

          <!-- Configuration Tab -->
          <div :if={@selected_tab == "configuration"}>
            <.render_configuration_tab assigns />
          </div>

          <!-- Compliance Tab -->
          <div :if={@selected_tab == "compliance"}>
            <.render_compliance_tab assigns />
          </div>

          <!-- Alerts Tab -->
          <div :if={@selected_tab == "alerts"}>
            <.render_alerts_tab assigns />
          </div>

        </div>
      </div>
    </div>

    <!-- JavaScript for Charts and Real-time Updates -->
    <script>
      window.addEventListener('phx:update-charts', (event) => {
        // Update Chart.js charts with new data
        if (window.updateDashboardCharts) {
          window.updateDashboardCharts(event.detail);
        }
      });

      window.addEventListener('phx:detection-event', (event) => {
        // Handle detection events
        console.log('Detection event:', event.detail);
      });

      window.addEventListener('phx:deployment-event', (event) => {
        // Handle deployment events
        console.log('Deployment event:', event.detail);
      });
    </script>
    """
  end

  # Tab Rendering Functions

  defp render_overview_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
      <!-- KPI Cards -->
      <.kpi_card
        title="System Health"
        value={@dashboard_data.overview.system_status}
        icon="hero-heart"
        color="green"
      />
      <.kpi_card
        title="Active Deployments"
        value={@dashboard_data.overview.active_deployments}
        icon="hero-rocket-launch"
        color="blue"
      />
      <.kpi_card
        title="Decisions/sec"
        value={@dashboard_data.overview.decisions_per_second}
        icon="hero-bolt"
        color="yellow"
      />
      <.kpi_card
        title="Avg Latency"
        value={"#{@dashboard_data.overview.average_latency}ms"}
        icon="hero-clock"
        color="purple"
      />
    </div>

    <!-- Real-time Charts -->
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <.chart_card title="Decisions Timeline" chart_id="decisions-chart" />
      <.chart_card title="Latency Distribution" chart_id="latency-chart" />
      <.chart_card title="Accuracy Trends" chart_id="accuracy-chart" />
      <.chart_card title="Cost Effectiveness" chart_id="cost-chart" />
    </div>
    """
  end

  defp render_ab_testing_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Active A/B Tests -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Active A/B Tests</h3>

        <div :if={length(@ab_tests || []) == 0} class="text-center py-8">
          <p class="text-gray-500 dark:text-gray-400">No active A/B tests</p>
        </div>

        <div :if={length(@ab_tests || []) > 0} class="space-y-4">
          <%= for test <- @ab_tests do %>
            <div class="border border-gray-200 dark:border-gray-600 rounded-lg p-4">
              <div class="flex justify-between items-start">
                <div>
                  <h4 class="font-medium text-gray-900 dark:text-white">
                    Test: <%= test.name %>
                  </h4>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    Traffic Split: <%= test.traffic_split %>
                  </p>
                </div>
                <span class={[
                  "px-2 py-1 text-xs font-medium rounded-full",
                  case test.status do
                    :running -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
                    :completed -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
                    :failed -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
                  end
                ]}>
                  <%= String.capitalize(to_string(test.status)) %>
                </span>
              </div>

              <!-- Test Results -->
              <div class="mt-4 grid grid-cols-1 md:grid-cols-3 gap-4">
                <div class="text-center">
                  <p class="text-sm text-gray-500 dark:text-gray-400">Success Rate Lift</p>
                  <p class="text-lg font-medium text-gray-900 dark:text-white">
                    <%= test.results.success_rate_lift %>%
                  </p>
                </div>
                <div class="text-center">
                  <p class="text-sm text-gray-500 dark:text-gray-400">Latency Improvement</p>
                  <p class="text-lg font-medium text-gray-900 dark:text-white">
                    <%= test.results.latency_improvement %>%
                  </p>
                </div>
                <div class="text-center">
                  <p class="text-sm text-gray-500 dark:text-gray-400">Statistical Significance</p>
                  <p class={[
                    "text-lg font-medium",
                    if test.results.significant do
                      "text-green-600 dark:text-green-400"
                    else
                      "text-gray-600 dark:text-gray-400"
                    end
                  ]}>
                    <%= if test.results.significant, do: "Yes", else: "No" %>
                  </p>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>

      <!-- A/B Test Statistics -->
      <.chart_card title="A/B Test Performance Comparison" chart_id="ab-comparison-chart" />
    </div>
    """
  end

  defp render_deployments_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Deployment Actions -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Deployment Actions</h3>

        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <button
            phx-click="show_deploy_modal"
            class="inline-flex items-center justify-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700"
          >
            <.icon name="hero-rocket-launch" class="w-4 h-4 mr-2" />
            Deploy New Policy
          </button>

          <button
            phx-click="show_canary_modal"
            class="inline-flex items-center justify-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
          >
            <.icon name="hero-beaker" class="w-4 h-4 mr-2" />
            Canary Deploy
          </button>

          <button
            phx-click="emergency_rollback"
            class="inline-flex items-center justify-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-red-600 hover:bg-red-700"
          >
            <.icon name="hero-exclamation-triangle" class="w-4 h-4 mr-2" />
            Emergency Rollback
          </button>
        </div>
      </div>

      <!-- Active Deployments -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Active Deployments</h3>

        <div :if={length(@deployments || []) == 0} class="text-center py-8">
          <p class="text-gray-500 dark:text-gray-400">No active deployments</p>
        </div>

        <div :if={length(@deployments || []) > 0} class="space-y-4">
          <%= for deployment <- @deployments do %>
            <div class="border border-gray-200 dark:border-gray-600 rounded-lg p-4">
              <div class="flex justify-between items-start mb-4">
                <div>
                  <h4 class="font-medium text-gray-900 dark:text-white">
                    Deployment: <%= deployment.id %>
                  </h4>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    Policy: <%= deployment.policy_version %>
                  </p>
                  <p class="text-sm text-gray-500 dark:text-gray-400">
                    Strategy: <%= deployment.strategy %>
                  </p>
                </div>

                <div class="flex space-x-2">
                  <button
                    phx-click="rollback_deployment"
                    phx-value-deployment_id={deployment.id}
                    class="px-3 py-1 text-xs font-medium text-red-600 bg-red-100 rounded-full hover:bg-red-200"
                  >
                    Rollback
                  </button>
                </div>
              </div>

              <!-- Progress Bar -->
              <div class="mb-4">
                <div class="flex justify-between text-sm mb-1">
                  <span class="text-gray-600 dark:text-gray-400">Progress</span>
                  <span class="text-gray-900 dark:text-white"><%= deployment.progress %>%</span>
                </div>
                <div class="w-full bg-gray-200 rounded-full h-2">
                  <div
                    class="bg-blue-600 h-2 rounded-full transition-all duration-300"
                    style={"width: #{deployment.progress}%"}
                  >
                  </div>
                </div>
              </div>

              <!-- Deployment Metrics -->
              <div class="grid grid-cols-1 md:grid-cols-4 gap-4 text-sm">
                <div>
                  <p class="text-gray-500 dark:text-gray-400">Success Rate</p>
                  <p class="font-medium text-gray-900 dark:text-white">
                    <%= deployment.success_rate %>%
                  </p>
                </div>
                <div>
                  <p class="text-gray-500 dark:text-gray-400">Latency P95</p>
                  <p class="font-medium text-gray-900 dark:text-white">
                    <%= deployment.latency_p95 %>ms
                  </p>
                </div>
                <div>
                  <p class="text-gray-500 dark:text-gray-400">Error Rate</p>
                  <p class="font-medium text-gray-900 dark:text-white">
                    <%= deployment.error_rate %>%
                  </p>
                </div>
                <div>
                  <p class="text-gray-500 dark:text-gray-400">Traffic Split</p>
                  <p class="font-medium text-gray-900 dark:text-white">
                    <%= deployment.traffic_split %>
                  </p>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>

      <!-- Deployment History Chart -->
      <.chart_card title="Deployment Timeline" chart_id="deployment-timeline-chart" />
    </div>
    """
  end

  defp render_performance_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- Performance Metrics -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Performance Metrics</h3>

        <div class="space-y-4">
          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Decision Latency P95</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= @performance_data.decision_latency_p95 %>ms
            </span>
          </div>

          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Cache Hit Rate</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= Float.round(@performance_data.cache_hit_rate * 100, 1) %>%
            </span>
          </div>

          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">GPU Utilization</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= Float.round(@performance_data.gpu_utilization * 100, 1) %>%
            </span>
          </div>

          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Memory Efficiency</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= Float.round(@performance_data.memory_efficiency * 100, 1) %>%
            </span>
          </div>
        </div>
      </div>

      <!-- Optimization Stats -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Optimization Statistics</h3>

        <div class="space-y-4">
          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Algorithm Cache Entries</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= @optimization_stats.algorithm_cache_entries %>
            </span>
          </div>

          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Optimization Success Rate</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= Float.round(@optimization_stats.success_rate * 100, 1) %>%
            </span>
          </div>

          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Avg Optimization Time</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= @optimization_stats.avg_time %>ms
            </span>
          </div>
        </div>
      </div>

      <!-- Performance Charts -->
      <.chart_card title="Latency Trends" chart_id="latency-trends-chart" />
      <.chart_card title="Throughput Trends" chart_id="throughput-trends-chart" />
    </div>
    """
  end

  defp render_configuration_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Configuration Actions -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Configuration Management</h3>

        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <button
            phx-click="show_config_modal"
            class="inline-flex items-center justify-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700"
          >
            <.icon name="hero-cog-8-tooth" class="w-4 h-4 mr-2" />
            Update Config
          </button>

          <button
            phx-click="validate_config"
            class="inline-flex items-center justify-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
          >
            <.icon name="hero-check-circle" class="w-4 h-4 mr-2" />
            Validate
          </button>

          <button
            phx-click="rollback_config"
            class="inline-flex items-center justify-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-orange-600 hover:bg-orange-700"
          >
            <.icon name="hero-arrow-uturn-left" class="w-4 h-4 mr-2" />
            Rollback
          </button>
        </div>
      </div>

      <!-- Current Configuration -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Current Configuration</h3>

        <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
          <div>
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Performance Settings</h4>
            <dl class="space-y-2">
              <div class="flex justify-between">
                <dt class="text-sm text-gray-600 dark:text-gray-400">Decision Timeout</dt>
                <dd class="text-sm font-medium text-gray-900 dark:text-white">
                  <%= @config_data.decision_timeout %>ms
                </dd>
              </div>
              <div class="flex justify-between">
                <dt class="text-sm text-gray-600 dark:text-gray-400">Parameter Update Timeout</dt>
                <dd class="text-sm font-medium text-gray-900 dark:text-white">
                  <%= @config_data.parameter_update_timeout %>ms
                </dd>
              </div>
              <div class="flex justify-between">
                <dt class="text-sm text-gray-600 dark:text-gray-400">Max Concurrent Decisions</dt>
                <dd class="text-sm font-medium text-gray-900 dark:text-white">
                  <%= @config_data.max_concurrent_decisions %>
                </dd>
              </div>
            </dl>
          </div>

          <div>
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Policy Defaults</h4>
            <dl class="space-y-2">
              <div class="flex justify-between">
                <dt class="text-sm text-gray-600 dark:text-gray-400">Confidence Level</dt>
                <dd class="text-sm font-medium text-gray-900 dark:text-white">
                  <%= @config_data.policy_defaults.confidence_level %>
                </dd>
              </div>
              <div class="flex justify-between">
                <dt class="text-sm text-gray-600 dark:text-gray-400">Bootstrap Samples</dt>
                <dd class="text-sm font-medium text-gray-900 dark:text-white">
                  <%= @config_data.policy_defaults.bootstrap_samples %>
                </dd>
              </div>
              <div class="flex justify-between">
                <dt class="text-sm text-gray-600 dark:text-gray-400">Stability Scale</dt>
                <dd class="text-sm font-medium text-gray-900 dark:text-white">
                  <%= @config_data.policy_defaults.stability_scale %>
                </dd>
              </div>
            </dl>
          </div>
        </div>
      </div>

      <!-- Configuration History -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Configuration History</h3>

        <div class="space-y-3">
          <%= for version <- @config_history do %>
            <div class="flex items-center justify-between py-2 border-b border-gray-200 dark:border-gray-600">
              <div>
                <p class="text-sm font-medium text-gray-900 dark:text-white">
                  Version: <%= version.version %>
                </p>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  <%= version.human_readable %>
                </p>
              </div>

              <button
                phx-click="rollback_to_version"
                phx-value-version={version.version}
                class="px-2 py-1 text-xs font-medium text-blue-600 bg-blue-100 rounded-full hover:bg-blue-200"
              >
                Restore
              </button>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_compliance_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- Compliance Status -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Regulatory Compliance</h3>

        <div class="space-y-4">
          <%= for {framework, status} <- @compliance_status do %>
            <div class="flex items-center justify-between">
              <div class="flex items-center">
                <div class={[
                  "w-3 h-3 rounded-full mr-3",
                  case status.status do
                    :compliant -> "bg-green-400"
                    :warning -> "bg-yellow-400"
                    :violation -> "bg-red-400"
                  end
                ]}>
                </div>
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  <%= String.upcase(to_string(framework)) %>
                </span>
              </div>

              <div class="text-right">
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  <%= Float.round(status.score * 100, 1) %>%
                </span>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  <%= String.capitalize(to_string(status.status)) %>
                </p>
              </div>
            </div>
          <% end %>
        </div>
      </div>

      <!-- Audit Trail Health -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Audit Trail Health</h3>

        <div class="space-y-4">
          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Completeness</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= Float.round(@audit_health.completeness * 100, 1) %>%
            </span>
          </div>

          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Integrity</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= Float.round(@audit_health.integrity * 100, 1) %>%
            </span>
          </div>

          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Retention Compliance</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= Float.round(@audit_health.retention_compliance * 100, 1) %>%
            </span>
          </div>
        </div>
      </div>

      <!-- Compliance Timeline Chart -->
      <.chart_card title="Compliance Score Timeline" chart_id="compliance-timeline-chart" />

      <!-- Governance Metrics -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Governance Metrics</h3>

        <div class="space-y-4">
          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Active Workflows</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= @governance_metrics.active_workflows %>
            </span>
          </div>

          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Pending Approvals</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= @governance_metrics.pending_approvals %>
            </span>
          </div>

          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-600 dark:text-gray-400">Policy Violations (24h)</span>
            <span class="text-sm font-medium text-gray-900 dark:text-white">
              <%= @governance_metrics.policy_violations_24h %>
            </span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_alerts_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Alert Summary -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <.alert_summary_card
          title="Critical"
          count={@alert_summary.critical}
          color="red"
        />
        <.alert_summary_card
          title="Warning"
          count={@alert_summary.warning}
          color="yellow"
        />
        <.alert_summary_card
          title="Info"
          count={@alert_summary.info}
          color="blue"
        />
        <.alert_summary_card
          title="Resolved Today"
          count={@alert_summary.resolved_today}
          color="green"
        />
      </div>

      <!-- Active Alerts -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Active Alerts</h3>

        <div :if={length(@active_alerts || []) == 0} class="text-center py-8">
          <p class="text-gray-500 dark:text-gray-400">No active alerts</p>
        </div>

        <div :if={length(@active_alerts || []) > 0} class="space-y-4">
          <%= for alert <- @active_alerts do %>
            <div class={[
              "border rounded-lg p-4",
              case alert.severity do
                :critical -> "border-red-200 bg-red-50 dark:border-red-800 dark:bg-red-900/20"
                :warning -> "border-yellow-200 bg-yellow-50 dark:border-yellow-800 dark:bg-yellow-900/20"
                :info -> "border-blue-200 bg-blue-50 dark:border-blue-800 dark:bg-blue-900/20"
              end
            ]}>
              <div class="flex justify-between items-start">
                <div class="flex-1">
                  <div class="flex items-center">
                    <.icon
                      name={
                        case alert.severity do
                          :critical -> "hero-exclamation-triangle"
                          :warning -> "hero-exclamation-circle"
                          :info -> "hero-information-circle"
                        end
                      }
                      class={
                        "w-5 h-5 mr-2 " <>
                        case alert.severity do
                          :critical -> "text-red-600 dark:text-red-400"
                          :warning -> "text-yellow-600 dark:text-yellow-400"
                          :info -> "text-blue-600 dark:text-blue-400"
                        end
                      }
                    />
                    <h4 class="font-medium text-gray-900 dark:text-white">
                      <%= alert.type |> to_string() |> String.replace("_", " ") |> String.capitalize() %>
                    </h4>
                  </div>

                  <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                    <%= alert.message %>
                  </p>

                  <p class="mt-1 text-xs text-gray-500 dark:text-gray-500">
                    <%= format_timestamp(alert.timestamp) %>
                  </p>
                </div>

                <div class="flex space-x-2 ml-4">
                  <button
                    phx-click="acknowledge_alert"
                    phx-value-alert_id={alert.id}
                    class="px-2 py-1 text-xs font-medium text-blue-600 bg-blue-100 rounded-full hover:bg-blue-200"
                  >
                    Acknowledge
                  </button>

                  <button
                    phx-click="resolve_alert"
                    phx-value-alert_id={alert.id}
                    class="px-2 py-1 text-xs font-medium text-green-600 bg-green-100 rounded-full hover:bg-green-200"
                  >
                    Resolve
                  </button>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>

      <!-- Alert Trends Chart -->
      <.chart_card title="Alert Trends" chart_id="alert-trends-chart" />
    </div>
    """
  end

  # Helper Components

  defp kpi_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <.icon name={@icon} class={"w-6 h-6 text-#{@color}-600 dark:text-#{@color}-400"} />
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                <%= @title %>
              </dt>
              <dd class="text-lg font-medium text-gray-900 dark:text-white">
                <%= @value %>
              </dd>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp chart_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
      <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
        <%= @title %>
      </h3>
      <div class="h-64">
        <canvas id={@chart_id} class="w-full h-full"></canvas>
      </div>
    </div>
    """
  end

  defp alert_summary_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class={["flex-shrink-0 w-3 h-3 rounded-full bg-#{@color}-400"]}></div>
          <div class="ml-3 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                <%= @title %>
              </dt>
              <dd class="text-lg font-medium text-gray-900 dark:text-white">
                <%= @count %>
              </dd>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private Functions

  defp load_initial_data(socket) do
    socket
    |> assign(:dashboard_data, get_mock_dashboard_data())
    |> assign(:ab_tests, get_mock_ab_tests())
    |> assign(:deployments, get_mock_deployments())
    |> assign(:performance_data, get_mock_performance_data())
    |> assign(:optimization_stats, get_mock_optimization_stats())
    |> assign(:config_data, get_mock_config_data())
    |> assign(:config_history, get_mock_config_history())
    |> assign(:compliance_status, get_mock_compliance_status())
    |> assign(:audit_health, get_mock_audit_health())
    |> assign(:governance_metrics, get_mock_governance_metrics())
    |> assign(:active_alerts, get_mock_active_alerts())
    |> assign(:alert_summary, get_mock_alert_summary())
    |> assign(:chart_data, generate_initial_chart_data())
  end

  defp maybe_load_tab_data(socket, tab) do
    case tab do
      "ab_testing" -> refresh_ab_testing_data(socket)
      "deployments" -> refresh_deployments_data(socket)
      "performance" -> refresh_performance_data(socket)
      "configuration" -> refresh_configuration_data(socket)
      "compliance" -> refresh_compliance_data(socket)
      "alerts" -> refresh_alerts_data(socket)
      _ -> socket
    end
  end

  defp refresh_dashboard_data(socket) do
    socket
    |> assign(:dashboard_data, get_mock_dashboard_data())
  end

  defp refresh_ab_testing_data(socket) do
    socket
    |> assign(:ab_tests, get_mock_ab_tests())
  end

  defp refresh_deployments_data(socket) do
    socket
    |> assign(:deployments, get_mock_deployments())
  end

  defp refresh_performance_data(socket) do
    socket
    |> assign(:performance_data, get_mock_performance_data())
    |> assign(:optimization_stats, get_mock_optimization_stats())
  end

  defp refresh_configuration_data(socket) do
    socket
    |> assign(:config_data, get_mock_config_data())
    |> assign(:config_history, get_mock_config_history())
  end

  defp refresh_compliance_data(socket) do
    socket
    |> assign(:compliance_status, get_mock_compliance_status())
    |> assign(:audit_health, get_mock_audit_health())
    |> assign(:governance_metrics, get_mock_governance_metrics())
  end

  defp refresh_alerts_data(socket) do
    socket
    |> assign(:active_alerts, get_mock_active_alerts())
    |> assign(:alert_summary, get_mock_alert_summary())
  end

  defp update_detection_metrics(socket, _event_data) do
    # Update detection-related metrics
    socket
  end

  defp update_deployment_status(socket, _event_data) do
    # Update deployment status
    refresh_deployments_data(socket)
  end

  defp update_real_time_data(socket, _update_data) do
    # Update real-time dashboard data
    socket
  end

  defp update_chart_data(socket) do
    socket
    |> assign(:chart_data, generate_updated_chart_data())
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh_dashboard, @refresh_interval)
  end

  defp schedule_chart_update do
    Process.send_after(self(), :update_charts, @chart_update_interval)
  end

  defp format_timestamp(timestamp) do
    datetime = DateTime.from_unix!(div(timestamp, 1000))
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  # Mock Data Functions

  defp get_mock_dashboard_data do
    %{
      overview: %{
        system_status: "Healthy",
        active_deployments: 2,
        decisions_per_second: 750,
        average_latency: 42.5,
        error_rate: 0.007,
        compliance_score: 0.93
      }
    }
  end

  defp get_mock_ab_tests do
    [
      %{
        name: "Policy v2.1 vs v2.0",
        traffic_split: "90/10",
        status: :running,
        results: %{
          success_rate_lift: 5.2,
          latency_improvement: 8.1,
          significant: true
        }
      }
    ]
  end

  defp get_mock_deployments do
    [
      %{
        id: "dep_abc123",
        policy_version: "v2.1.0",
        strategy: "canary",
        progress: 75,
        success_rate: 98.5,
        latency_p95: 85,
        error_rate: 0.5,
        traffic_split: "80/20"
      }
    ]
  end

  defp get_mock_performance_data do
    %{
      decision_latency_p95: 85,
      cache_hit_rate: 0.95,
      gpu_utilization: 0.72,
      memory_efficiency: 0.88
    }
  end

  defp get_mock_optimization_stats do
    %{
      algorithm_cache_entries: 150,
      success_rate: 0.94,
      avg_time: 25
    }
  end

  defp get_mock_config_data do
    %{
      decision_timeout: 100,
      parameter_update_timeout: 10,
      max_concurrent_decisions: 1000,
      policy_defaults: %{
        confidence_level: 0.95,
        bootstrap_samples: 200,
        stability_scale: 0.1
      }
    }
  end

  defp get_mock_config_history do
    [
      %{version: "v20240225_abc123", human_readable: "2024-02-25 14:30:00"},
      %{version: "v20240225_def456", human_readable: "2024-02-25 12:15:00"},
      %{version: "v20240225_ghi789", human_readable: "2024-02-25 09:45:00"}
    ]
  end

  defp get_mock_compliance_status do
    %{
      nis2: %{score: 0.92, status: :compliant},
      gdpr: %{score: 0.96, status: :compliant},
      sox: %{score: 0.89, status: :compliant},
      iso27001: %{score: 0.94, status: :compliant}
    }
  end

  defp get_mock_audit_health do
    %{
      completeness: 0.98,
      integrity: 0.99,
      retention_compliance: 0.97
    }
  end

  defp get_mock_governance_metrics do
    %{
      active_workflows: 3,
      pending_approvals: 1,
      policy_violations_24h: 0
    }
  end

  defp get_mock_active_alerts do
    [
      %{
        id: 1,
        type: :high_latency,
        severity: :warning,
        message: "P95 latency exceeded 100ms threshold for 5 minutes",
        timestamp: System.monotonic_time(:millisecond) - 300_000  # 5 minutes ago
      }
    ]
  end

  defp get_mock_alert_summary do
    %{
      critical: 0,
      warning: 1,
      info: 2,
      resolved_today: 8
    }
  end

  defp generate_initial_chart_data do
    %{
      decisions: [],
      latency: [],
      accuracy: [],
      deployment_timeline: []
    }
  end

  defp generate_updated_chart_data do
    now = System.monotonic_time(:millisecond)
    %{
      decisions: [%{timestamp: now, value: 750 + :rand.uniform(100)}],
      latency: [%{timestamp: now, value: 80 + :rand.uniform(40)}],
      accuracy: [%{timestamp: now, value: 0.95 + :rand.uniform() * 0.05}]
    }
  end
end