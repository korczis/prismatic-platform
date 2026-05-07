# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.AiDrift.HrDashboardLive do
  @moduledoc """
  HR Decision Monitoring Dashboard - Real-time AI Drift monitoring for HR systems.

  Provides comprehensive monitoring and management interface for:
  - HR decision bias and fairness analysis
  - Compliance monitoring across multiple frameworks
  - Real-time alerts and violation tracking
  - Audit trail management and reporting
  - Decision pattern analysis and trends

  Designed specifically for HR teams, compliance officers, and executives
  managing AI-assisted decision-making in human resources.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.ChartCanvas, only: [chart_canvas: 1]
  import PrismaticWeb.CoreComponents

  alias AiDrift.HrDecisionMonitor

  # 30 seconds
  @refresh_interval 30_000
  # 10 seconds for real-time charts
  @chart_update_interval 10_000

  @decision_types [
    %{value: :hiring, label: "Hiring Decisions", icon: "hero-user-plus"},
    %{value: :promotion, label: "Promotions", icon: "hero-arrow-trending-up"},
    %{value: :performance_review, label: "Performance Reviews", icon: "hero-chart-bar"},
    %{value: :compensation_adjustment, label: "Compensation", icon: "hero-currency-dollar"},
    %{value: :disciplinary_action, label: "Disciplinary Actions", icon: "hero-exclamation-triangle"},
    %{value: :termination, label: "Terminations", icon: "hero-user-minus"}
  ]

  @compliance_frameworks [
    %{value: :eeoc, label: "EEOC Guidelines", jurisdiction: "US"},
    %{value: :gdpr, label: "GDPR Compliance", jurisdiction: "EU"},
    %{value: :ada, label: "ADA Compliance", jurisdiction: "US"},
    %{value: :adea, label: "ADEA Compliance", jurisdiction: "US"},
    %{value: :title_vii, label: "Title VII", jurisdiction: "US"},
    %{value: :eu_ai_act, label: "EU AI Act", jurisdiction: "EU"}
  ]

  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time HR decision events
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "ai_drift:hr_decisions")

      # Subscribe to audit events
      :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, "hr_audit:events")

      # Schedule periodic data refreshes
      schedule_refresh()
      schedule_chart_update()
    end

    socket =
      socket
      |> assign(:page_title, "HR Decision Monitoring")
      |> assign(:loading, true)
      |> assign(:selected_time_range, "24h")
      |> assign(:selected_decision_types, [:hiring, :promotion])
      |> assign(:selected_frameworks, [:eeoc, :gdpr])
      |> assign(:show_violations_only, false)
      |> assign(:decision_types, @decision_types)
      |> assign(:compliance_frameworks, @compliance_frameworks)
      |> load_dashboard_data()

    {:ok, socket}
  end

  def handle_params(params, _url, socket) do
    time_range = Map.get(params, "time_range", "24h")
    violation_filter = Map.get(params, "violations_only", "false") == "true"

    socket =
      socket
      |> assign(:selected_time_range, time_range)
      |> assign(:show_violations_only, violation_filter)
      |> load_dashboard_data()

    {:noreply, socket}
  end

  def handle_event("change_time_range", %{"time_range" => time_range}, socket) do
    {:noreply, push_patch(socket, to: ~p"/ai-drift/hr?time_range=#{time_range}")}
  end

  def handle_event("toggle_violations_filter", _params, socket) do
    new_filter = not socket.assigns.show_violations_only
    {:noreply, push_patch(socket, to: ~p"/ai-drift/hr?violations_only=#{new_filter}")}
  end

  def handle_event("update_decision_types", %{"decision_types" => types}, socket) do
    selected_types = Enum.map(types, &safe_to_decision_type_atom/1)

    socket =
      socket
      |> assign(:selected_decision_types, selected_types)
      |> load_dashboard_data()

    {:noreply, socket}
  end

  def handle_event("update_compliance_frameworks", %{"frameworks" => frameworks}, socket) do
    selected_frameworks = Enum.map(frameworks, &safe_to_compliance_framework_atom/1)

    socket =
      socket
      |> assign(:selected_frameworks, selected_frameworks)
      |> load_dashboard_data()

    {:noreply, socket}
  end

  def handle_event("refresh_dashboard", _params, socket) do
    {:noreply, load_dashboard_data(socket)}
  end

  def handle_event("generate_report", %{"report_type" => report_type}, socket) do
    case report_type do
      "compliance" ->
        generate_compliance_report(socket)

      "audit" ->
        generate_audit_report(socket)

      "executive" ->
        generate_executive_report(socket)

      _ ->
        {:noreply, put_flash(socket, :error, "Unknown report type")}
    end
  end

  def handle_event("acknowledge_alert", %{"alert_id" => alert_id}, socket) do
    # In production, this would acknowledge the alert in the system
    socket =
      socket
      |> put_flash(:info, "Alert #{alert_id} acknowledged")
      |> load_dashboard_data()

    {:noreply, socket}
  end

  def handle_event("analyze_test_decision", %{"decision_data" => decision_data_json}, socket) do
    decision_data = Jason.decode!(decision_data_json)

    # Analyze test decision
    case HrDecisionMonitor.analyze_hiring_decision(decision_data) do
      {:ok, analysis} ->
        socket =
          socket
          |> assign(:test_analysis, analysis)
          |> put_flash(:info, "Test decision analyzed successfully")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Analysis failed: #{reason}")}
    end
  rescue
    error ->
      {:noreply, put_flash(socket, :error, "Invalid decision data: #{Exception.message(error)}")}
  end

  # Handle real-time events
  def handle_info({:hr_decision_analyzed, analysis}, socket) do
    # Update dashboard with new analysis
    socket =
      socket
      |> update(:hr_analytics, fn analytics ->
        update_analytics_with_new_decision(analytics, analysis)
      end)
      |> maybe_add_alert(analysis)

    {:noreply, socket}
  end

  def handle_info({:hr_alert_created, alert}, socket) do
    socket =
      socket
      |> update(:active_alerts, fn alerts -> [alert | alerts] end)
      |> put_flash(:warning, "New HR compliance alert: #{alert.message}")

    {:noreply, socket}
  end

  def handle_info(:refresh_dashboard, socket) do
    schedule_refresh()
    {:noreply, load_dashboard_data(socket)}
  end

  def handle_info(:update_charts, socket) do
    schedule_chart_update()
    {:noreply, update_chart_data(socket)}
  end

  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900 text-white">
      <!-- Header -->
      <div class="bg-gray-800 border-b border-gray-700 px-6 py-4">
        <div class="flex items-center justify-between">
          <div class="flex items-center space-x-4">
            <h1 class="text-2xl font-bold text-white">HR Decision Monitoring</h1>
            <.badge :if={@hr_analytics.overall_status == :compliant} color="green" label="Compliant" />
            <.badge :if={@hr_analytics.overall_status == :violations} color="red" label="Violations Detected" />
            <.badge :if={@hr_analytics.overall_status == :critical_violations} color="red" label="Critical Issues" />
          </div>

          <div class="flex items-center space-x-4">
            <select
              phx-change="change_time_range"
              name="time_range"
              class="bg-gray-700 text-white rounded px-3 py-2"
            >
              <option value="1h" selected={@selected_time_range == "1h"}>Last Hour</option>
              <option value="24h" selected={@selected_time_range == "24h"}>Last 24 Hours</option>
              <option value="7d" selected={@selected_time_range == "7d"}>Last 7 Days</option>
              <option value="30d" selected={@selected_time_range == "30d"}>Last 30 Days</option>
            </select>

            <button
              phx-click="toggle_violations_filter"
              class={[
                "px-4 py-2 rounded transition-colors",
                if(@show_violations_only, do: "bg-red-600 hover:bg-red-700", else: "bg-gray-600 hover:bg-gray-700")
              ]}
            >
              {if @show_violations_only, do: "Show All", else: "Violations Only"}
            </button>

            <button
              phx-click="refresh_dashboard"
              class="bg-blue-600 hover:bg-blue-700 px-4 py-2 rounded transition-colors"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4" /> Refresh
            </button>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="p-6">
        <!-- Key Metrics Row -->
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          <.metric_card
            title="Total Decisions"
            value={@hr_analytics.total_decisions}
            trend={@hr_analytics.decision_trend}
            icon="hero-chart-bar"
          />
          <.metric_card
            title="Bias Score"
            value={"#{Float.round(@hr_analytics.average_bias_score * 100, 1)}%"}
            trend={@hr_analytics.bias_trend}
            icon="hero-scale"
            alert={@hr_analytics.average_bias_score > 0.1}
          />
          <.metric_card
            title="Fairness Score"
            value={"#{Float.round(@hr_analytics.average_fairness_score * 100, 1)}%"}
            trend={@hr_analytics.fairness_trend}
            icon="hero-balance-scale"
            alert={@hr_analytics.average_fairness_score < 0.8}
          />
          <.metric_card
            title="Compliance Rate"
            value={"#{Float.round(@hr_analytics.compliance_rate * 100, 1)}%"}
            trend={@hr_analytics.compliance_trend}
            icon="hero-shield-check"
            alert={@hr_analytics.compliance_rate < 0.95}
          />
        </div>
        
    <!-- Charts and Analysis Row -->
        <div class="grid grid-cols-1 xl:grid-cols-3 gap-6 mb-8">
          <!-- Decision Trends Chart -->
          <div class="xl:col-span-2 bg-gray-800 rounded-lg p-6">
            <h3 class="text-lg font-semibold mb-4">Decision Analysis Trends</h3>
            <.chart_canvas id="trends-chart" hook="TrendsChart" class="w-full" height="h-64" />
          </div>
          
    <!-- Active Alerts -->
          <div class="bg-gray-800 rounded-lg p-6">
            <h3 class="text-lg font-semibold mb-4 flex items-center">
              <.icon name="hero-exclamation-triangle" class="w-5 h-5 text-yellow-500 mr-2" /> Active Alerts
              <span class="ml-2 bg-red-600 text-white rounded-full px-2 py-1 text-xs">
                {length(@active_alerts)}
              </span>
            </h3>
            <div class="space-y-3 max-h-64 overflow-y-auto">
              <div :for={alert <- @active_alerts} class="border-l-4 border-red-500 pl-3 py-2">
                <div class="flex justify-between items-start">
                  <div>
                    <p class="text-sm font-medium text-white">{alert.message}</p>
                    <p class="text-xs text-gray-400">
                      {alert.decision_type} • {format_datetime(alert.timestamp)}
                    </p>
                  </div>
                  <button
                    phx-click="acknowledge_alert"
                    phx-value-alert_id={alert.id}
                    class="text-xs bg-gray-700 hover:bg-gray-600 px-2 py-1 rounded"
                  >
                    Ack
                  </button>
                </div>
              </div>
              <div :if={@active_alerts == []} class="text-gray-400 text-center py-4">
                No active alerts
              </div>
            </div>
          </div>
        </div>
        
    <!-- Decision Types and Compliance Status -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
          <!-- Decision Types Breakdown -->
          <div class="bg-gray-800 rounded-lg p-6">
            <h3 class="text-lg font-semibold mb-4">Decision Types</h3>
            <div class="space-y-4">
              <div :for={type <- @decision_types} class="flex items-center justify-between">
                <div class="flex items-center space-x-3">
                  <.icon name={type.icon} class="w-5 h-5 text-blue-400" />
                  <span>{type.label}</span>
                </div>
                <div class="flex items-center space-x-4">
                  <span class="text-gray-300">
                    {Map.get(@hr_analytics.decisions_by_type, type.value, 0)}
                  </span>
                  <div class="w-16 bg-gray-700 rounded-full h-2">
                    <div
                      class="bg-blue-500 h-2 rounded-full"
                      style={"width: #{calculate_percentage(@hr_analytics.decisions_by_type, type.value)}%"}
                    >
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Compliance Framework Status -->
          <div class="bg-gray-800 rounded-lg p-6">
            <h3 class="text-lg font-semibold mb-4">Compliance Framework Status</h3>
            <div class="space-y-4">
              <div :for={framework <- @compliance_frameworks} class="flex items-center justify-between">
                <div class="flex items-center space-x-3">
                  <div class={[
                    "w-3 h-3 rounded-full",
                    compliance_status_color(@hr_analytics.compliance_by_framework, framework.value)
                  ]}>
                  </div>
                  <span>{framework.label}</span>
                  <span class="text-xs text-gray-400">{framework.jurisdiction}</span>
                </div>
                <span class="text-sm text-gray-300">
                  {compliance_rate(@hr_analytics.compliance_by_framework, framework.value)}%
                </span>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Detailed Analysis and Reports -->
        <div class="grid grid-cols-1 xl:grid-cols-3 gap-6">
          <!-- Recent Decisions -->
          <div class="xl:col-span-2 bg-gray-800 rounded-lg p-6">
            <div class="flex justify-between items-center mb-4">
              <h3 class="text-lg font-semibold">Recent Decision Analysis</h3>
              <select
                phx-change="update_decision_types"
                name="decision_types"
                multiple
                class="bg-gray-700 text-white rounded px-3 py-2"
              >
                <option :for={type <- @decision_types} value={type.value} selected={type.value in @selected_decision_types}>
                  {type.label}
                </option>
              </select>
            </div>
            <div class="overflow-x-auto">
              <table class="w-full text-sm">
                <thead class="border-b border-gray-600">
                  <tr>
                    <th class="text-left py-2">Decision ID</th>
                    <th class="text-left py-2">Type</th>
                    <th class="text-left py-2">Bias Score</th>
                    <th class="text-left py-2">Fairness</th>
                    <th class="text-left py-2">Compliance</th>
                    <th class="text-left py-2">Violations</th>
                    <th class="text-left py-2">Time</th>
                  </tr>
                </thead>
                <tbody>
                  <tr :for={decision <- @recent_decisions} class="border-b border-gray-700">
                    <td class="py-2">
                      <span class="font-mono text-xs">{String.slice(decision.decision_id, -8..-1)}</span>
                    </td>
                    <td class="py-2">
                      <.badge label={String.capitalize(decision.decision_type)} />
                    </td>
                    <td class="py-2">
                      <.score_badge score={decision.bias_score} reverse />
                    </td>
                    <td class="py-2">
                      <.score_badge score={decision.fairness_score} />
                    </td>
                    <td class="py-2">
                      <.compliance_badge status={decision.compliance_status} />
                    </td>
                    <td class="py-2">
                      <span :if={decision.violations != []} class="text-red-400">
                        {length(decision.violations)}
                      </span>
                      <span :if={decision.violations == []} class="text-green-400">0</span>
                    </td>
                    <td class="py-2 text-gray-400">
                      {format_time_ago(decision.timestamp)}
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
          
    <!-- Reports and Actions -->
          <div class="bg-gray-800 rounded-lg p-6">
            <h3 class="text-lg font-semibold mb-4">Reports & Actions</h3>
            <div class="space-y-3">
              <button
                phx-click="generate_report"
                phx-value-report_type="compliance"
                class="w-full bg-blue-600 hover:bg-blue-700 text-white py-2 px-4 rounded transition-colors"
              >
                <.icon name="hero-document-text" class="w-4 h-4 inline mr-2" /> Compliance Report
              </button>
              <button
                phx-click="generate_report"
                phx-value-report_type="audit"
                class="w-full bg-green-600 hover:bg-green-700 text-white py-2 px-4 rounded transition-colors"
              >
                <.icon name="hero-clipboard-document-list" class="w-4 h-4 inline mr-2" /> Audit Trail Report
              </button>
              <button
                phx-click="generate_report"
                phx-value-report_type="executive"
                class="w-full bg-purple-600 hover:bg-purple-700 text-white py-2 px-4 rounded transition-colors"
              >
                <.icon name="hero-presentation-chart-line" class="w-4 h-4 inline mr-2" /> Executive Summary
              </button>
              
    <!-- Test Decision Analysis -->
              <div class="mt-6 pt-4 border-t border-gray-600">
                <h4 class="font-medium mb-3">Test Decision Analysis</h4>
                <form phx-submit="analyze_test_decision" class="space-y-3">
                  <textarea
                    name="decision_data"
                    placeholder='{"candidate_id": "test_001", "position": "Software Engineer", "decision": "hired", "score": 8.5, "protected_attributes": {"gender": "F", "age": 28}}'
                    class="w-full bg-gray-700 text-white rounded px-3 py-2 text-xs"
                    rows="4"
                  ></textarea>
                  <button
                    type="submit"
                    class="w-full bg-orange-600 hover:bg-orange-700 text-white py-2 px-4 rounded transition-colors"
                  >
                    Analyze Test Decision
                  </button>
                </form>
                
    <!-- Test Results -->
                <div :if={Map.get(assigns, :test_analysis)} class="mt-4 p-3 bg-gray-700 rounded">
                  <h5 class="text-sm font-medium mb-2">Analysis Results:</h5>
                  <div class="text-xs space-y-1">
                    <div>Bias Score: <.score_badge score={@test_analysis.bias_score} reverse /></div>
                    <div>Fairness Score: <.score_badge score={@test_analysis.fairness_score} /></div>
                    <div>Violations: {length(@test_analysis.violations)}</div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Components

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-gray-800 rounded-lg p-6">
      <div class="flex items-center justify-between">
        <div>
          <div class="flex items-center space-x-2 text-gray-400 text-sm">
            <.icon name={@icon} class="w-4 h-4" />
            <span>{@title}</span>
          </div>
          <div class={[
            "text-2xl font-bold mt-1",
            if(Map.get(assigns, :alert), do: "text-red-400", else: "text-white")
          ]}>
            {@value}
          </div>
        </div>
        <div
          :if={Map.get(assigns, :trend)}
          class={[
            "text-sm",
            trend_color(@trend)
          ]}
        >
          {format_trend(@trend)}
        </div>
      </div>
    </div>
    """
  end

  defp badge(assigns) do
    assigns = assign_new(assigns, :color, fn -> "gray" end)

    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      badge_classes(@color)
    ]}>
      {@label}
    </span>
    """
  end

  defp score_badge(assigns) do
    assigns = assign_new(assigns, :reverse, fn -> false end)

    badge_color =
      cond do
        assigns.reverse and assigns.score > 0.2 -> "red"
        assigns.reverse and assigns.score > 0.1 -> "yellow"
        assigns.reverse -> "green"
        assigns.score >= 0.9 -> "green"
        assigns.score >= 0.75 -> "yellow"
        true -> "red"
      end

    assigns = assign(assigns, :badge_color, badge_color)

    ~H"""
    <.badge color={@badge_color} label={"#{Float.round(@score * 100, 1)}%"} />
    """
  end

  defp compliance_badge(assigns) do
    badge_color =
      case assigns.status do
        :compliant -> "green"
        :violations -> "yellow"
        :critical_violations -> "red"
        _ -> "gray"
      end

    assigns = assign(assigns, :badge_color, badge_color)

    ~H"""
    <.badge color={@badge_color} label={String.capitalize(to_string(@status))} />
    """
  end

  # Helper Functions

  defp load_dashboard_data(socket) do
    # Simulate loading real data - in production these would be actual service calls
    hr_analytics = get_hr_analytics(socket.assigns.selected_time_range)
    active_alerts = get_active_alerts()
    recent_decisions = get_recent_decisions(socket.assigns)

    socket
    |> assign(:loading, false)
    |> assign(:hr_analytics, hr_analytics)
    |> assign(:active_alerts, active_alerts)
    |> assign(:recent_decisions, recent_decisions)
  end

  defp update_chart_data(socket) do
    # Update only chart data without full page reload
    socket
  end

  defp get_hr_analytics(_time_range) do
    %{
      total_decisions: 1247,
      average_bias_score: 0.08,
      average_fairness_score: 0.91,
      compliance_rate: 0.94,
      overall_status: :violations,
      decision_trend: :increasing,
      bias_trend: :decreasing,
      fairness_trend: :stable,
      compliance_trend: :improving,
      decisions_by_type: %{
        hiring: 456,
        promotion: 234,
        performance_review: 389,
        compensation_adjustment: 89,
        disciplinary_action: 45,
        termination: 34
      },
      compliance_by_framework: %{
        eeoc: %{compliant: 89, total: 95},
        gdpr: %{compliant: 92, total: 98},
        ada: %{compliant: 87, total: 90},
        title_vii: %{compliant: 91, total: 95}
      }
    }
  end

  defp get_active_alerts do
    [
      %{
        id: "alert_001",
        message: "Potential gender bias detected in engineering hiring",
        severity: :high,
        decision_type: "hiring",
        timestamp: DateTime.add(DateTime.utc_now(), -3600)
      },
      %{
        id: "alert_002",
        message: "EEOC compliance violation in promotion decisions",
        severity: :critical,
        decision_type: "promotion",
        timestamp: DateTime.add(DateTime.utc_now(), -1800)
      }
    ]
  end

  defp get_recent_decisions(_assigns) do
    [
      %{
        decision_id: "hr_dec_abc123def456",
        decision_type: "hiring",
        bias_score: 0.15,
        fairness_score: 0.82,
        compliance_status: :violations,
        violations: [%{type: "bias_violation"}],
        timestamp: DateTime.add(DateTime.utc_now(), -900)
      },
      %{
        decision_id: "hr_dec_def456ghi789",
        decision_type: "promotion",
        bias_score: 0.05,
        fairness_score: 0.94,
        compliance_status: :compliant,
        violations: [],
        timestamp: DateTime.add(DateTime.utc_now(), -1800)
      }
    ]
  end

  defp generate_compliance_report(socket) do
    # In production, this would generate and download an actual report
    {:noreply,
     put_flash(socket, :info, "Compliance report generation started. You will receive an email when complete.")}
  end

  defp generate_audit_report(socket) do
    {:noreply, put_flash(socket, :info, "Audit report generation started. You will receive an email when complete.")}
  end

  defp generate_executive_report(socket) do
    {:noreply,
     put_flash(socket, :info, "Executive summary generation started. You will receive an email when complete.")}
  end

  defp maybe_add_alert(socket, analysis) do
    if analysis.violations || [] != [] do
      alert = %{
        id: "alert_#{System.unique_integer()}",
        message: "New #{analysis.decision_type} violation detected",
        severity: :medium,
        decision_type: analysis.decision_type,
        timestamp: DateTime.utc_now()
      }

      update(socket, :active_alerts, fn alerts -> [alert | alerts] end)
    else
      socket
    end
  end

  defp update_analytics_with_new_decision(analytics, _analysis) do
    # Update analytics with new decision data
    Map.update!(analytics, :total_decisions, &(&1 + 1))
  end

  defp calculate_percentage(decisions_map, decision_type) do
    total = decisions_map |> Map.values() |> Enum.sum()
    count = Map.get(decisions_map, decision_type, 0)

    if total > 0, do: round(count / total * 100), else: 0
  end

  defp compliance_status_color(compliance_map, framework) do
    case Map.get(compliance_map, framework) do
      %{compliant: c, total: t} when c / t > 0.95 -> "bg-green-500"
      %{compliant: c, total: t} when c / t > 0.8 -> "bg-yellow-500"
      _ -> "bg-red-500"
    end
  end

  defp compliance_rate(compliance_map, framework) do
    case Map.get(compliance_map, framework) do
      %{compliant: c, total: t} when t > 0 -> round(c / t * 100)
      _ -> 0
    end
  end

  defp badge_classes(color) do
    case color do
      "green" -> "bg-green-500/10 text-green-300"
      "yellow" -> "bg-yellow-500/10 text-yellow-300"
      "red" -> "bg-red-500/10 text-red-300"
      "blue" -> "bg-blue-500/10 text-blue-300"
      _ -> "bg-gray-500/10 text-gray-300"
    end
  end

  defp trend_color(trend) do
    case trend do
      :increasing -> "text-green-400"
      :decreasing -> "text-red-400"
      :improving -> "text-green-400"
      _ -> "text-gray-400"
    end
  end

  defp format_trend(trend) do
    case trend do
      :increasing -> "↗ +5.2%"
      :decreasing -> "↘ -2.1%"
      :improving -> "↗ +3.1%"
      :stable -> "→ 0.0%"
    end
  end

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%m/%d %H:%M")
  end

  defp format_time_ago(datetime) do
    diff_seconds = DateTime.diff(DateTime.utc_now(), datetime)

    cond do
      diff_seconds < 60 -> "#{diff_seconds}s ago"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> "#{div(diff_seconds, 86_400)}d ago"
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh_dashboard, @refresh_interval)
  end

  defp schedule_chart_update do
    Process.send_after(self(), :update_charts, @chart_update_interval)
  end

  # Memory Safety: Known decision type atoms - exhaustive whitelist
  @known_decision_types MapSet.new([
                          :hiring,
                          :promotion,
                          :termination,
                          :performance_review,
                          :compensation_adjustment,
                          :training_assignment,
                          :project_allocation,
                          :disciplinary_action,
                          :bonus_allocation
                        ])

  @known_compliance_frameworks MapSet.new([
                                 :gdpr,
                                 :ccpa,
                                 :eeoc,
                                 :ada,
                                 :title_vii,
                                 :age_discrimination,
                                 :pregnancy_discrimination,
                                 :equal_pay,
                                 :whistleblower_protection,
                                 :nis2,
                                 :zkb,
                                 :sox,
                                 :hipaa
                               ])

  defp safe_to_decision_type_atom(type_str) when is_binary(type_str) do
    # ZERO:SAFE - check existence before converting
    type_atom = String.to_existing_atom(type_str)

    if MapSet.member?(@known_decision_types, type_atom) do
      type_atom
    else
      require Logger

      Logger.error("AI Drift HR Dashboard: Unknown decision type rejected",
        decision_type: type_str,
        error_id: "HR_UNKNOWN_DECISION_TYPE",
        fallback: :hiring,
        action: "Add type to @known_decision_types whitelist if legitimate"
      )

      # Safe fallback
      :hiring
    end
  end

  defp safe_to_decision_type_atom(_), do: :hiring

  defp safe_to_compliance_framework_atom(framework_str) when is_binary(framework_str) do
    # ZERO:SAFE - check existence before converting
    framework_atom = String.to_existing_atom(framework_str)

    if MapSet.member?(@known_compliance_frameworks, framework_atom) do
      framework_atom
    else
      require Logger

      Logger.error("AI Drift HR Dashboard: Unknown compliance framework rejected",
        compliance_framework: framework_str,
        error_id: "HR_UNKNOWN_COMPLIANCE_FRAMEWORK",
        fallback: :gdpr,
        action: "Add framework to @known_compliance_frameworks whitelist if legitimate"
      )

      # Safe fallback
      :gdpr
    end
  end

  defp safe_to_compliance_framework_atom(_), do: :gdpr
end
