defmodule AppAiDriftWeb.GovernanceDashboardLive do
  @moduledoc """
  LiveView dashboard for AI Drift Governance monitoring.
  Real-time visualization of HRAiME compliance framework.
  """

  use AppAiDriftWeb, :live_view
  alias Phoenix.PubSub

  # 5 seconds
  @refresh_interval 5_000
  @pubsub_topic "governance:updates"

  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to governance updates
      PubSub.subscribe(AppAiDrift.PubSub, @pubsub_topic)

      # Schedule periodic refresh
      Process.send_after(self(), :refresh_metrics, @refresh_interval)
    end

    socket =
      socket
      |> assign_defaults()
      |> load_governance_metrics()
      |> load_recent_decisions()
      |> load_non_conclusions()
      |> load_risk_trends()

    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div class="governance-dashboard p-6">
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900">AI Drift Governance Dashboard</h1>
        <p class="mt-2 text-gray-600">
          HRAiME Compliance Monitoring - Real-time
          <span class="ml-4 text-sm text-gray-500">
            Last updated: <%= format_time(@last_updated) %>
          </span>
        </p>
      </div>

      <!-- Key Metrics Grid -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6 mt-6">
        <.metric_card
          title="Total Decisions"
          value={@metrics.total_decisions}
          change={@metrics.decisions_change}
          icon="hero-scale"
          color="blue"
        />

        <.metric_card
          title="Compliance Rate"
          value={"#{@metrics.compliance_rate}%"}
          change={@metrics.compliance_change}
          icon="hero-shield-check"
          color="green"
        />

        <.metric_card
          title="Risk Score"
          value={Float.round(@metrics.risk_score, 2)}
          change={@metrics.risk_change}
          icon="hero-exclamation-triangle"
          color={risk_color(@metrics.risk_score)}
        />

        <.metric_card
          title="Non-Conclusions"
          value={@metrics.non_conclusions}
          change={@metrics.non_conclusions_change}
          icon="hero-question-mark-circle"
          color="yellow"
        />
      </div>

      <!-- Risk Trend Chart -->
      <div class="mt-8 bg-white rounded-lg shadow p-6">
        <h3 class="text-lg font-semibold mb-4">Risk Accumulation Trend (24h)</h3>
        <div class="h-64">
          <canvas id="risk-trend-chart" phx-hook="RiskTrendChart" data-points={Jason.encode!(@risk_trends)}></canvas>
        </div>
      </div>

      <!-- Two Column Layout -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mt-8">

        <!-- Recent Decisions -->
        <div class="bg-white rounded-lg shadow">
          <div class="px-6 py-4 border-b border-gray-200">
            <h3 class="text-lg font-semibold">Recent Decisions</h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <%= for decision <- @recent_decisions do %>
                <.decision_item decision={decision} />
              <% end %>
              <%= if Enum.empty?(@recent_decisions) do %>
                <p class="text-gray-500 text-center py-4">No recent decisions</p>
              <% end %>
            </div>
          </div>
        </div>

        <!-- Non-Conclusions Requiring Review -->
        <div class="bg-white rounded-lg shadow">
          <div class="px-6 py-4 border-b border-gray-200">
            <h3 class="text-lg font-semibold">
              Non-Conclusions Pending Review
              <span class="ml-2 text-sm text-gray-500">(<%= length(@non_conclusions) %>)</span>
            </h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <%= for nc <- @non_conclusions do %>
                <.non_conclusion_item non_conclusion={nc} />
              <% end %>
              <%= if Enum.empty?(@non_conclusions) do %>
                <p class="text-gray-500 text-center py-4">No pending reviews</p>
              <% end %>
            </div>
          </div>
        </div>
      </div>

      <!-- Model Performance Grid -->
      <div class="mt-8 bg-white rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200">
          <h3 class="text-lg font-semibold">Model Performance Matrix</h3>
        </div>
        <div class="p-6">
          <div class="overflow-x-auto">
            <table class="min-w-full divide-y divide-gray-200">
              <thead>
                <tr>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Model ID
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Decisions (24h)
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Avg Confidence
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Risk Level
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Non-Conclusion Rate
                  </th>
                  <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                    Status
                  </th>
                </tr>
              </thead>
              <tbody class="divide-y divide-gray-200">
                <%= for model <- @model_performance do %>
                  <tr>
                    <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900">
                      <%= model.model_id %>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      <%= model.decision_count %>
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      <%= Float.round(model.avg_confidence * 100, 1) %>%
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.risk_badge level={model.risk_level} />
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                      <%= Float.round(model.non_conclusion_rate * 100, 1) %>%
                    </td>
                    <td class="px-6 py-4 whitespace-nowrap">
                      <.status_badge status={model.status} />
                    </td>
                  </tr>
                <% end %>
              </tbody>
            </table>
          </div>
        </div>
      </div>

      <!-- Alert Panel -->
      <%= if @active_alerts != [] do %>
        <div class="mt-8 bg-red-50 border border-red-200 rounded-lg p-6">
          <h3 class="text-lg font-semibold text-red-800 mb-4">
            Active Alerts (<%= length(@active_alerts) %>)
          </h3>
          <div class="space-y-3">
            <%= for alert <- @active_alerts do %>
              <.alert_item alert={alert} />
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Component Functions

  defp metric_card(assigns) do
    ~H"""
    <div class={"bg-white rounded-lg shadow p-6 border-l-4 border-#{@color}-500"}>
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-600"><%= @title %></p>
          <p class="mt-1 text-3xl font-semibold text-gray-900"><%= @value %></p>
          <%= if @change do %>
            <p class={"mt-1 text-sm #{change_color(@change)}"}>
              <%= format_change(@change) %> from yesterday
            </p>
          <% end %>
        </div>
        <div class={"text-#{@color}-500"}>
          <span class="text-3xl">📊</span>
        </div>
      </div>
    </div>
    """
  end

  defp decision_item(assigns) do
    ~H"""
    <div class="border-l-4 border-blue-400 pl-4">
      <div class="flex justify-between items-start">
        <div>
          <p class="text-sm font-medium text-gray-900">
            <%= @decision.decision_type %> - <%= @decision.model_id %>
          </p>
          <p class="text-xs text-gray-500 mt-1">
            Confidence: <%= Float.round(@decision.confidence_score * 100, 1) %>%
            | Risk: <span class={risk_text_color(@decision.risk_level)}><%= @decision.risk_level %></span>
          </p>
        </div>
        <span class="text-xs text-gray-400">
          <%= format_relative_time(@decision.inserted_at) %>
        </span>
      </div>
    </div>
    """
  end

  defp non_conclusion_item(assigns) do
    ~H"""
    <div class="border-l-4 border-yellow-400 pl-4">
      <div class="flex justify-between items-start">
        <div>
          <p class="text-sm font-medium text-gray-900">
            <%= @non_conclusion.uncertainty_type %>
          </p>
          <p class="text-xs text-gray-500 mt-1">
            Model: <%= @non_conclusion.model_id %> | Score: <%= Float.round(@non_conclusion.uncertainty_score * 100, 1) %>%
          </p>
          <%= if @non_conclusion.human_review_required do %>
            <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-red-100 text-red-800 mt-1">
              Human Review Required
            </span>
          <% end %>
        </div>
        <button
          phx-click="review_non_conclusion"
          phx-value-id={@non_conclusion.id}
          class="text-xs text-blue-600 hover:text-blue-800"
        >
          Review →
        </button>
      </div>
    </div>
    """
  end

  defp risk_badge(assigns) do
    color =
      case assigns.level do
        "critical" -> "red"
        "high" -> "orange"
        "medium" -> "yellow"
        _ -> "green"
      end

    assigns = assign(assigns, :color, color)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-#{@color}-100 text-#{@color}-800"}>
      <%= @level %>
    </span>
    """
  end

  defp status_badge(assigns) do
    {color, text} =
      case assigns.status do
        :healthy -> {"green", "Healthy"}
        :warning -> {"yellow", "Warning"}
        :critical -> {"red", "Critical"}
        _ -> {"gray", "Unknown"}
      end

    assigns = assign(assigns, color: color, text: text)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-#{@color}-100 text-#{@color}-800"}>
      <%= @text %>
    </span>
    """
  end

  defp alert_item(assigns) do
    ~H"""
    <div class="flex items-start space-x-3 p-3 bg-white rounded-lg">
      <span class="text-red-500">⚠️</span>
      <div class="flex-1">
        <p class="text-sm font-medium text-gray-900"><%= @alert.title %></p>
        <p class="text-xs text-gray-600 mt-1"><%= @alert.description %></p>
      </div>
      <button
        phx-click="dismiss_alert"
        phx-value-id={@alert.id}
        class="text-gray-400 hover:text-gray-600"
      >
        ✕
      </button>
    </div>
    """
  end

  # Event Handlers

  def handle_event("review_non_conclusion", %{"id" => id}, socket) do
    # Handle review action
    # Mock review action for now
    socket =
      socket
      |> put_flash(:info, "Review started for non-conclusion #{id}")
      |> load_non_conclusions()

    {:noreply, socket}
  end

  def handle_event("dismiss_alert", %{"id" => id}, socket) do
    # Dismiss alert
    alerts = Enum.reject(socket.assigns.active_alerts, &(&1.id == id))
    {:noreply, assign(socket, :active_alerts, alerts)}
  end

  def handle_info(:refresh_metrics, socket) do
    # Refresh metrics periodically
    socket =
      socket
      |> load_governance_metrics()
      |> load_recent_decisions()
      |> assign(:last_updated, DateTime.utc_now())

    # Schedule next refresh
    Process.send_after(self(), :refresh_metrics, @refresh_interval)

    {:noreply, socket}
  end

  def handle_info({:governance_update, update}, socket) do
    # Handle real-time updates via PubSub
    socket =
      case update.type do
        :new_decision ->
          socket
          |> load_governance_metrics()
          |> load_recent_decisions()

        :new_non_conclusion ->
          socket
          |> load_governance_metrics()
          |> load_non_conclusions()

        :risk_alert ->
          alerts = [update.alert | socket.assigns.active_alerts]
          assign(socket, :active_alerts, alerts)

        _ ->
          socket
      end

    {:noreply, socket}
  end

  # Private Functions

  defp assign_defaults(socket) do
    assign(socket,
      metrics: %{
        total_decisions: 0,
        compliance_rate: 0.0,
        risk_score: 0.0,
        non_conclusions: 0,
        decisions_change: nil,
        compliance_change: nil,
        risk_change: nil,
        non_conclusions_change: nil
      },
      recent_decisions: [],
      non_conclusions: [],
      risk_trends: [],
      model_performance: [],
      active_alerts: [],
      last_updated: DateTime.utc_now()
    )
  end

  defp load_governance_metrics(socket) do
    # Mock metrics for now
    metrics = %{
      total_systems: 5,
      active_systems: 4,
      total_decisions: 150,
      high_risk_decisions: 12
    }

    assign(socket, :metrics, metrics)
  end

  defp load_recent_decisions(socket) do
    # Mock recent decisions
    decisions = [
      %{
        id: "sys_001",
        name: "HR Screening Model v2.1",
        risk_level: :medium,
        timestamp: DateTime.utc_now()
      },
      %{
        id: "sys_002",
        name: "Promotion Engine v1.3",
        risk_level: :low,
        timestamp: DateTime.utc_now()
      }
    ]

    assign(socket, :recent_decisions, decisions)
  end

  defp load_non_conclusions(socket) do
    # Mock non-conclusions
    non_conclusions = [
      %{id: 1, text: "This system does not analyze individual behavior", status: :active},
      %{id: 2, text: "This system does not evaluate performance", status: :active}
    ]

    assign(socket, :non_conclusions, non_conclusions)
  end

  defp load_risk_trends(socket) do
    # Mock trends data
    trends = %{
      "low" => [10, 12, 8, 15],
      "medium" => [5, 3, 7, 4],
      "high" => [1, 2, 1, 3]
    }

    # Mock model performance
    models = [
      %{name: "HR Screening v2.1", performance: 0.92, drift_score: 0.15},
      %{name: "Promotion Engine v1.3", performance: 0.88, drift_score: 0.08}
    ]

    socket
    |> assign(:risk_trends, trends)
    |> assign(:model_performance, models)
  end

  defp risk_color(score) when score >= 0.8, do: "red"
  defp risk_color(score) when score >= 0.6, do: "orange"
  defp risk_color(score) when score >= 0.4, do: "yellow"
  defp risk_color(_), do: "green"

  defp risk_text_color("critical"), do: "text-red-600"
  defp risk_text_color("high"), do: "text-orange-600"
  defp risk_text_color("medium"), do: "text-yellow-600"
  defp risk_text_color(_), do: "text-green-600"

  defp change_color(change) when change > 0, do: "text-green-600"
  defp change_color(change) when change < 0, do: "text-red-600"
  defp change_color(_), do: "text-gray-600"

  defp format_change(change) when change > 0, do: "+#{change}%"
  defp format_change(change), do: "#{change}%"

  defp format_time(datetime) do
    Calendar.strftime(datetime, "%H:%M:%S")
  end

  defp format_relative_time(datetime) do
    diff = DateTime.diff(DateTime.utc_now(), datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86400)}d ago"
    end
  end
end
