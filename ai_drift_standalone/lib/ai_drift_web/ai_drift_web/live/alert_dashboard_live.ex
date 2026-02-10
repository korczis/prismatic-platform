defmodule AiDriftWeb.AlertDashboardLive do
  @moduledoc """
  LiveView dashboard for AI Drift alerts management.

  Displays real-time alerts, their status, and provides management capabilities.
  """

  use AiDriftWeb, :live_view

  import Ecto.Query, only: [from: 2]

  alias AiDrift.Repo
  alias AiDrift.Alerting.Alert
  alias AiDrift.Core.{RiskScore, DriftDetection}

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

  @valid_filters ~w(all active acknowledged)a

  @impl true
  def handle_event("filter", %{"filter" => filter}, socket) do
    filter_atom = safe_to_atom(filter, @valid_filters, :all)

    socket =
      socket
      |> assign(:filter, filter_atom)
      |> load_alerts()

    {:noreply, socket}
  end

  @impl true
  def handle_event("acknowledge", %{"id" => id}, socket) do
    tenant_id = socket.assigns.tenant_id

    # Update alert status to acknowledged
    case Repo.get_by(Alert, id: id, tenant_id: tenant_id) do
      nil ->
        socket = put_flash(socket, :error, "Alert not found")
        {:noreply, socket}

      alert ->
        changeset = Alert.changeset(alert, %{
          status: "acknowledged",
          assigned_to: socket.assigns[:current_user_id] || "system"
        })

        case Repo.update(changeset) do
          {:ok, _updated_alert} ->
            socket =
              socket
              |> put_flash(:info, "Alert acknowledged")
              |> load_alerts()

            # Broadcast the update
            Phoenix.PubSub.broadcast(AiDrift.PubSub, "alerts:#{tenant_id}", {:alert_updated, alert})

            {:noreply, socket}

          {:error, _changeset} ->
            socket = put_flash(socket, :error, "Failed to acknowledge alert")
            {:noreply, socket}
        end
    end
  end

  @impl true
  def handle_event("dismiss", %{"id" => id}, socket) do
    tenant_id = socket.assigns.tenant_id

    # Update alert status to closed
    case Repo.get_by(Alert, id: id, tenant_id: tenant_id) do
      nil ->
        socket = put_flash(socket, :error, "Alert not found")
        {:noreply, socket}

      alert ->
        changeset = Alert.changeset(alert, %{
          status: "closed",
          resolved_by: socket.assigns[:current_user_id] || "system",
          resolved_at: DateTime.utc_now()
        })

        case Repo.update(changeset) do
          {:ok, _updated_alert} ->
            socket =
              socket
              |> put_flash(:info, "Alert dismissed")
              |> load_alerts()

            # Broadcast the update
            Phoenix.PubSub.broadcast(AiDrift.PubSub, "alerts:#{tenant_id}", {:alert_updated, alert})

            {:noreply, socket}

          {:error, _changeset} ->
            socket = put_flash(socket, :error, "Failed to dismiss alert")
            {:noreply, socket}
        end
    end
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
    tenant_id = socket.assigns.tenant_id
    filter = socket.assigns.filter

    # Base query for alerts
    base_query =
      from(a in Alert,
        where: a.tenant_id == ^tenant_id,
        select: %{
          id: a.id,
          title: a.title,
          severity: a.severity,
          status: a.status,
          created_at: a.inserted_at,
          system: a.system_id,
          message: a.message,
          assigned_to: a.assigned_to
        }
      )

    # Apply filter based on status
    filtered_query =
      case filter do
        :active ->
          from(a in base_query, where: a.status == "open")
        :acknowledged ->
          from(a in base_query, where: a.status == "acknowledged")
        :all ->
          from(a in base_query, where: a.status in ["open", "acknowledged", "resolved"])
        _ ->
          base_query
      end

    # Add sorting
    sorted_query =
      case socket.assigns[:sort_by] do
        :severity ->
          from(a in filtered_query,
            order_by: [
              fragment("""
                CASE ?
                  WHEN 'critical' THEN 0
                  WHEN 'high' THEN 1
                  WHEN 'medium' THEN 2
                  WHEN 'low' THEN 3
                  ELSE 4
                END
              """, a.severity),
              desc: a.inserted_at
            ]
          )
        _ ->
          # Default sort by created_at desc
          from(a in filtered_query, order_by: [desc: a.inserted_at])
      end

    # Execute query and transform results
    alerts =
      sorted_query
      |> Repo.all()
      |> Enum.map(fn alert ->
        %{alert |
          severity: safe_to_atom(alert.severity, @valid_severities, :medium),
          status: safe_to_atom(alert.status, @valid_statuses, :unknown)
        }
      end)

    assign(socket, :alerts, alerts)
  end

  defp load_alert_details(socket, id) do
    tenant_id = socket.assigns.tenant_id

    # Query full alert details with associated risk score and detection
    alert_details =
      from(a in Alert,
        where: a.id == ^id and a.tenant_id == ^tenant_id,
        left_join: r in RiskScore,
        on: r.id == a.risk_score_id,
        left_join: d in DriftDetection,
        on: d.id == a.detection_id,
        select: %{
          id: a.id,
          title: a.title,
          severity: a.severity,
          status: a.status,
          created_at: a.inserted_at,
          system: a.system_id,
          message: a.message,
          metadata: a.metadata,
          assigned_to: a.assigned_to,
          resolved_by: a.resolved_by,
          resolved_at: a.resolved_at,
          # Include associated risk score metrics
          risk_score: r.score,
          risk_components: r.components,
          # Include associated detection metrics
          drift_confidence: d.confidence,
          drift_type: d.drift_type,
          detection_metrics: d.metrics
        }
      )
      |> Repo.one()
      |> case do
        nil ->
          # Return a default if not found
          %{
            id: id,
            title: "Alert not found",
            severity: :medium,
            status: :unknown,
            created_at: DateTime.utc_now(),
            system: "Unknown",
            description: "Alert details could not be loaded",
            metrics: %{}
          }
        alert ->
          # Transform and enrich the alert details
          %{alert |
            severity: safe_to_atom(alert.severity, @valid_severities, :medium),
            status: safe_to_atom(alert.status, @valid_statuses, :unknown),
            description: alert.message,
            metrics: %{
              drift_score: alert.drift_confidence || 0.0,
              risk_score: alert.risk_score || 0.0,
              drift_type: alert.drift_type || "unknown",
              detection_metrics: alert.detection_metrics || %{}
            }
          }
      end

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

  @valid_severities ~w(high medium low critical)a
  @valid_statuses ~w(active acknowledged resolved open closed unknown)a

  defp safe_to_atom(value, _valid_atoms, default) when is_atom(value), do: value

  defp safe_to_atom(value, valid_atoms, default) when is_binary(value) do
    atom = String.to_existing_atom(value)
    if atom in valid_atoms, do: atom, else: default
  rescue
    ArgumentError -> default
  end

  defp severity_class(:high), do: "bg-red-100 text-red-800"
  defp severity_class(:medium), do: "bg-yellow-100 text-yellow-800"
  defp severity_class(:low), do: "bg-green-100 text-green-800"

  defp status_class(:active), do: "bg-blue-100 text-blue-800"
  defp status_class(:acknowledged), do: "bg-gray-100 text-gray-800"
  defp status_class(:resolved), do: "bg-green-100 text-green-800"
end