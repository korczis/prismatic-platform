defmodule AiDriftWeb.AlertDashboardLive do
  @moduledoc """
  LiveView dashboard for AI Drift alerts management.

  Displays real-time alerts, their status, and provides management capabilities.
  """

  use AiDriftWeb, :live_view

  @impl true
  def mount(_params, session, socket) do
    tenant_id = session["tenant_id"] || "default"

    socket =
      socket
      |> assign(:tenant_id, tenant_id)
      |> assign(:alerts, [])
      |> assign(:filter, :all)
      |> assign(:sort_by, :created_at)
      |> assign(:sort_order, :desc)
      |> assign(:page_title, "AI Drift Alerts")
      |> load_alerts()

    if connected?(socket) do
      # Subscribe to real-time alert updates
      Phoenix.PubSub.subscribe(AiDrift.PubSub, "alerts:#{tenant_id}")
    end

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => id}, _url, socket) do
    socket =
      socket
      |> assign(:selected_alert_id, id)
      |> load_alert_details(id)

    {:noreply, socket}
  end

  def handle_params(_params, _url, socket) do
    {:noreply, assign(socket, :selected_alert_id, nil)}
  end

  @impl true
  def handle_event("filter", %{"filter" => filter}, socket) do
    filter_atom = String.to_atom(filter)

    socket =
      socket
      |> assign(:filter, filter_atom)
      |> load_alerts()

    {:noreply, socket}
  end

  @impl true
  def handle_event("acknowledge", %{"id" => _id}, socket) do
    # Acknowledge alert logic would go here
    socket =
      socket
      |> put_flash(:info, "Alert acknowledged")
      |> load_alerts()

    {:noreply, socket}
  end

  @impl true
  def handle_event("dismiss", %{"id" => _id}, socket) do
    # Dismiss alert logic would go here
    socket =
      socket
      |> put_flash(:info, "Alert dismissed")
      |> load_alerts()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:alert_created, alert}, socket) do
    socket =
      socket
      |> update(:alerts, fn alerts -> [alert | alerts] end)
      |> put_flash(:info, "New alert received")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:alert_updated, _alert}, socket) do
    socket =
      socket
      |> load_alerts()
      |> put_flash(:info, "Alert updated")

    {:noreply, socket}
  end

  defp load_alerts(socket) do
    # Mock alerts for now - would connect to real data source
    alerts = [
      %{
        id: "1",
        title: "High drift detected in decision system",
        severity: :high,
        status: :active,
        created_at: DateTime.utc_now(),
        system: "HR Decision Engine"
      },
      %{
        id: "2",
        title: "Risk score threshold exceeded",
        severity: :medium,
        status: :acknowledged,
        created_at: DateTime.utc_now() |> DateTime.add(-3600, :second),
        system: "Loan Approval System"
      }
    ]

    filtered_alerts =
      case socket.assigns.filter do
        :active -> Enum.filter(alerts, & &1.status == :active)
        :acknowledged -> Enum.filter(alerts, & &1.status == :acknowledged)
        :all -> alerts
      end

    assign(socket, :alerts, filtered_alerts)
  end

  defp load_alert_details(socket, id) do
    # Mock alert details - would fetch from database
    alert_details = %{
      id: id,
      title: "High drift detected in decision system",
      severity: :high,
      status: :active,
      created_at: DateTime.utc_now(),
      system: "HR Decision Engine",
      description: "Significant deviation detected in decision patterns",
      metrics: %{
        drift_score: 0.89,
        baseline_deviation: 0.34,
        affected_decisions: 125
      }
    }

    assign(socket, :alert_details, alert_details)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="alert-dashboard">
      <h1 class="text-3xl font-bold mb-6">AI Drift Alerts</h1>

      <div class="filters mb-4">
        <button
          phx-click="filter"
          phx-value-filter="all"
          class={"px-4 py-2 rounded #{if @filter == :all, do: "bg-blue-500 text-white", else: "bg-gray-200"}"}
        >
          All
        </button>
        <button
          phx-click="filter"
          phx-value-filter="active"
          class={"px-4 py-2 rounded #{if @filter == :active, do: "bg-blue-500 text-white", else: "bg-gray-200"}"}
        >
          Active
        </button>
        <button
          phx-click="filter"
          phx-value-filter="acknowledged"
          class={"px-4 py-2 rounded #{if @filter == :acknowledged, do: "bg-blue-500 text-white", else: "bg-gray-200"}"}
        >
          Acknowledged
        </button>
      </div>

      <div class="alerts-list">
        <%= for alert <- @alerts do %>
          <div class="alert-item border rounded p-4 mb-3">
            <div class="flex justify-between items-start">
              <div>
                <h3 class="text-lg font-semibold"><%= alert.title %></h3>
                <p class="text-gray-600">System: <%= alert.system %></p>
                <p class="text-sm text-gray-500">
                  Created: <%= Calendar.strftime(alert.created_at, "%Y-%m-%d %H:%M:%S") %>
                </p>
              </div>
              <div class="flex gap-2">
                <span class={"px-2 py-1 rounded text-sm #{severity_class(alert.severity)}"}>
                  <%= alert.severity %>
                </span>
                <span class={"px-2 py-1 rounded text-sm #{status_class(alert.status)}"}>
                  <%= alert.status %>
                </span>
              </div>
            </div>
            <%= if alert.status == :active do %>
              <div class="mt-3 flex gap-2">
                <button
                  phx-click="acknowledge"
                  phx-value-id={alert.id}
                  class="px-3 py-1 bg-blue-500 text-white rounded hover:bg-blue-600"
                >
                  Acknowledge
                </button>
                <button
                  phx-click="dismiss"
                  phx-value-id={alert.id}
                  class="px-3 py-1 bg-gray-500 text-white rounded hover:bg-gray-600"
                >
                  Dismiss
                </button>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp severity_class(:high), do: "bg-red-100 text-red-800"
  defp severity_class(:medium), do: "bg-yellow-100 text-yellow-800"
  defp severity_class(:low), do: "bg-green-100 text-green-800"

  defp status_class(:active), do: "bg-blue-100 text-blue-800"
  defp status_class(:acknowledged), do: "bg-gray-100 text-gray-800"
  defp status_class(:resolved), do: "bg-green-100 text-green-800"
end