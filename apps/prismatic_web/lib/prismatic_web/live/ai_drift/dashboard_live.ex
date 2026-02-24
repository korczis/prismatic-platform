defmodule PrismaticWeb.AiDrift.DashboardLive do
  @moduledoc """
  Real-time AI Drift Calibration Laboratory Dashboard.

  Enterprise-grade monitoring interface for the AI Drift 5-layer pipeline with:
  - Real-time calibration performance monitoring
  - Policy deployment tracking
  - Executive KPIs and health metrics
  - Interactive cost model tuning
  - Automatic alerting integration
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.AiDriftComponents

  alias AiDrift.{Enterprise, Policy, Decision}
  alias PrismaticWeb.Components.AiDriftComponents

  @telemetry_events [
    [:ai_drift, :detection, :complete],
    [:ai_drift, :calibration, :update],
    [:ai_drift, :policy, :deploy],
    [:ai_drift, :policy, :rollback]
  ]

  @update_interval 5_000  # 5 seconds

  def mount(_params, _session, socket) do
    # Subscribe to real-time events
    if connected?(socket) do
      Enum.each(@telemetry_events, &Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, telemetry_topic(&1)))
      schedule_update()
    end

    socket =
      socket
      |> assign(:page_title, "AI Drift Dashboard")
      |> assign(:loading, true)
      |> assign(:refresh_interval, @update_interval)
      |> assign(:auto_refresh, true)
      |> assign_dashboard_data()

    {:ok, socket}
  end

  def handle_params(params, _url, socket) do
    environment = Map.get(params, "env", "production")
    time_range = Map.get(params, "range", "24h")

    socket =
      socket
      |> assign(:environment, environment)
      |> assign(:time_range, time_range)
      |> assign_dashboard_data()

    {:noreply, socket}
  end

  def handle_event("toggle_auto_refresh", _params, socket) do
    auto_refresh = !socket.assigns.auto_refresh

    socket =
      socket
      |> assign(:auto_refresh, auto_refresh)
      |> then(fn socket ->
        if auto_refresh do
          schedule_update()
          socket
        else
          socket
        end
      end)

    {:noreply, socket}
  end

  def handle_event("refresh_dashboard", _params, socket) do
    {:noreply, assign_dashboard_data(socket)}
  end

  def handle_event("change_environment", %{"environment" => env}, socket) do
    {:noreply, push_patch(socket, to: ~p"/ai-drift/dashboard?env=#{env}&range=#{socket.assigns.time_range}")}
  end

  def handle_event("change_time_range", %{"range" => range}, socket) do
    {:noreply, push_patch(socket, to: ~p"/ai-drift/dashboard?env=#{socket.assigns.environment}&range=#{range}")}
  end

  def handle_event("emergency_rollback", %{"policy_id" => policy_id}, socket) do
    case Enterprise.emergency_rollback(policy_id, reason: "Dashboard emergency rollback") do
      {:ok, _deployment} ->
        socket =
          socket
          |> put_flash(:info, "Emergency rollback initiated successfully")
          |> assign_dashboard_data()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Rollback failed: #{inspect(reason)}")}
    end
  end

  # Handle telemetry events
  def handle_info({:telemetry_event, [:ai_drift, :detection, :complete], measurements, metadata}, socket) do
    # Update real-time detection metrics
    socket =
      socket
      |> update(:real_time_detections, fn detections ->
        detection_event = %{
          timestamp: DateTime.utc_now(),
          probability: measurements.probability,
          threshold: measurements.threshold,
          detected: measurements.detected,
          policy_version: metadata.policy_version,
          duration: measurements.duration
        }

        [detection_event | Enum.take(detections, 99)]  # Keep last 100 events
      end)

    {:noreply, socket}
  end

  def handle_info({:telemetry_event, [:ai_drift, :policy, :deploy], measurements, metadata}, socket) do
    # Update deployment tracking
    socket =
      socket
      |> put_flash(:info, "Policy #{metadata.policy_version} deployed to #{metadata.environment}")
      |> assign_dashboard_data()

    {:noreply, socket}
  end

  def handle_info({:telemetry_event, [:ai_drift, :policy, :rollback], measurements, metadata}, socket) do
    # Handle rollback events
    socket =
      socket
      |> put_flash(:warning, "Policy rolled back: #{metadata.reason}")
      |> assign_dashboard_data()

    {:noreply, socket}
  end

  def handle_info(:update_dashboard, socket) do
    if socket.assigns.auto_refresh do
      schedule_update()
    end

    {:noreply, assign_dashboard_data(socket)}
  end

  # Template rendering
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900 text-white">
      <!-- Dashboard Header -->
      <div class="bg-gray-800 border-b border-gray-700 px-6 py-4">
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-4">
            <h1 class="text-2xl font-bold text-white">AI Drift Calibration Laboratory</h1>
            <.environment_badge environment={@environment} />
            <.health_status_indicator health={@dashboard_data.overall_health} />
          </div>

          <div class="flex items-center space-x-4">
            <.time_range_selector current_range={@time_range} />
            <.auto_refresh_toggle enabled={@auto_refresh} />
            <button
              phx-click="refresh_dashboard"
              class="bg-blue-600 hover:bg-blue-700 px-4 py-2 rounded-lg transition-colors"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4" />
              Refresh
            </button>
          </div>
        </div>
      </div>

      <!-- Main Dashboard Content -->
      <div class="p-6">
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-6 mb-8">
          <!-- Executive KPIs -->
          <.kpi_card
            title="Detection Accuracy"
            value={@dashboard_data.detection_accuracy}
            format="percentage"
            trend={@dashboard_data.accuracy_trend}
          />
          <.kpi_card
            title="False Positive Rate"
            value={@dashboard_data.false_positive_rate}
            format="percentage"
            trend={@dashboard_data.fp_rate_trend}
            alert={@dashboard_data.false_positive_rate > 0.05}
          />
          <.kpi_card
            title="Policy Compliance"
            value={@dashboard_data.policy_compliance}
            format="percentage"
            trend={@dashboard_data.compliance_trend}
          />
          <.kpi_card
            title="System Health"
            value={@dashboard_data.overall_health}
            format="health_score"
            trend={@dashboard_data.health_trend}
          />
        </div>

        <div class="grid grid-cols-1 xl:grid-cols-3 gap-6">
          <!-- Real-time Detection Monitor -->
          <div class="xl:col-span-2">
            <.card>
              <.card_header title="Real-time Detection Activity" />
              <.detection_timeline detections={@real_time_detections} />
            </.card>
          </div>

          <!-- Policy Status -->
          <div>
            <.card>
              <.card_header title="Active Policies" />
              <.policy_status_list policies={@dashboard_data.active_policies} />
            </.card>
          </div>
        </div>

        <div class="grid grid-cols-1 xl:grid-cols-2 gap-6 mt-6">
          <!-- Calibration Performance -->
          <.card>
            <.card_header title="Calibration Performance" />
            <.calibration_metrics metrics={@dashboard_data.calibration_metrics} />
          </.card>

          <!-- Recent Deployments -->
          <.card>
            <.card_header title="Recent Deployments" />
            <.deployment_history deployments={@dashboard_data.recent_deployments} />
          </.card>
        </div>

        <!-- Alerts and Notifications -->
        <div class="mt-6">
          <.card>
            <.card_header title="System Alerts" />
            <.alerts_panel alerts={@dashboard_data.active_alerts} />
          </.card>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions for data loading

  defp assign_dashboard_data(socket) do
    environment = socket.assigns[:environment] || "production"
    time_range = socket.assigns[:time_range] || "24h"

    dashboard_data = load_dashboard_data(environment, time_range)

    socket
    |> assign(:dashboard_data, dashboard_data)
    |> assign(:real_time_detections, dashboard_data.recent_detections)
    |> assign(:loading, false)
  end

  defp load_dashboard_data(environment, time_range) do
    %{
      # Executive KPIs
      detection_accuracy: get_detection_accuracy(environment, time_range),
      false_positive_rate: get_false_positive_rate(environment, time_range),
      policy_compliance: get_policy_compliance(environment),
      overall_health: get_system_health(),

      # Trends
      accuracy_trend: get_trend(:accuracy, environment, time_range),
      fp_rate_trend: get_trend(:fp_rate, environment, time_range),
      compliance_trend: get_trend(:compliance, environment, time_range),
      health_trend: get_trend(:health, environment, time_range),

      # Policy and deployment data
      active_policies: Enterprise.list_active_policies(environment: environment),
      recent_deployments: Enterprise.list_recent_deployments(environment: environment, limit: 10),
      calibration_metrics: get_calibration_metrics(environment, time_range),

      # Real-time data
      recent_detections: get_recent_detections(environment, 50),
      active_alerts: get_active_alerts(environment)
    }
  end

  # Data fetching functions

  defp get_detection_accuracy(environment, time_range) do
    # Implementation: Query decision history for accuracy metrics
    # Placeholder for now
    0.92
  end

  defp get_false_positive_rate(environment, time_range) do
    # Implementation: Calculate FP rate from decision history
    0.03
  end

  defp get_policy_compliance(environment) do
    # Implementation: Check policy compliance across active policies
    0.98
  end

  defp get_system_health do
    # Implementation: Aggregate system health from various metrics
    85
  end

  defp get_trend(metric, environment, time_range) do
    # Implementation: Calculate trend direction (up/down/stable)
    :stable
  end

  defp get_calibration_metrics(environment, time_range) do
    %{
      accuracy: 0.92,
      precision: 0.89,
      recall: 0.94,
      f1_score: 0.91,
      calibration_error: 0.05
    }
  end

  defp get_recent_detections(environment, limit) do
    # Implementation: Fetch recent detection events
    []
  end

  defp get_active_alerts(environment) do
    [
      %{
        id: "alert-001",
        severity: :warning,
        message: "Calibration accuracy decreased by 2% in the last hour",
        timestamp: DateTime.utc_now() |> DateTime.add(-1, :hour),
        policy_id: "policy-123"
      }
    ]
  end

  # Utility functions

  defp schedule_update do
    Process.send_after(self(), :update_dashboard, @update_interval)
  end

  defp telemetry_topic(event) do
    "telemetry:" <> Enum.join(event, ":")
  end
end