defmodule PrismaticApi.Realtime.SystemChannel do
  @moduledoc """
  Phoenix Channel for system-level events and monitoring.

  Provides real-time access to:
  - System health status
  - Registry changes (new/removed endpoints)
  - Performance metrics
  - Configuration updates

  ## Topics

  - `system:health` - Health status updates
  - `system:metrics` - Performance metrics stream
  - `system:registry` - Registry change notifications
  - `system:config` - Configuration change events

  ## Events

  Incoming:
  - `get_health` - Request current health status
  - `get_metrics` - Request current metrics
  - `subscribe_metric` - Subscribe to specific metric updates

  Outgoing:
  - `health_update` - Health status changed
  - `registry_update` - Endpoints added/removed
  - `metric_update` - Metric value changed
  - `config_update` - Configuration changed
  """

  use Phoenix.Channel

  alias PrismaticApi.Discovery.Registry

  require Logger

  @health_interval 5_000
  @metrics_interval 10_000

  @impl true
  def join("system:" <> subtopic, _payload, socket) do
    case authorize_join(subtopic, socket) do
      :ok ->
        send(self(), {:after_join, subtopic})
        {:ok, assign(socket, :system_topic, subtopic)}

      {:error, reason} ->
        {:error, %{reason: reason}}
    end
  end

  @impl true
  def handle_info({:after_join, "health"}, socket) do
    # Start health monitoring
    schedule_health_check()
    push_health_status(socket)
    {:noreply, socket}
  end

  def handle_info({:after_join, "metrics"}, socket) do
    # Start metrics streaming
    schedule_metrics_push()
    push_current_metrics(socket)
    {:noreply, socket}
  end

  def handle_info({:after_join, "registry"}, socket) do
    # Send current registry state
    push_registry_state(socket)
    {:noreply, socket}
  end

  def handle_info({:after_join, _topic}, socket) do
    {:noreply, socket}
  end

  def handle_info(:health_check, socket) do
    push_health_status(socket)
    schedule_health_check()
    {:noreply, socket}
  end

  def handle_info(:metrics_push, socket) do
    push_current_metrics(socket)
    schedule_metrics_push()
    {:noreply, socket}
  end

  def handle_info({:registry_changed, change}, socket) do
    push(socket, "registry_update", change)
    {:noreply, socket}
  end

  def handle_info({:config_changed, change}, socket) do
    push(socket, "config_update", change)
    {:noreply, socket}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_in("get_health", _payload, socket) do
    health = get_health_status()
    {:reply, {:ok, health}, socket}
  end

  def handle_in("get_metrics", _payload, socket) do
    metrics = get_current_metrics()
    {:reply, {:ok, metrics}, socket}
  end

  def handle_in("get_registry", _payload, socket) do
    registry_state = get_registry_state()
    {:reply, {:ok, registry_state}, socket}
  end

  def handle_in("subscribe_metric", %{"metric" => metric_name}, socket) do
    subscribed_metrics =
      MapSet.put(Map.get(socket.assigns, :subscribed_metrics, MapSet.new()), metric_name)

    socket = assign(socket, :subscribed_metrics, subscribed_metrics)
    {:reply, {:ok, %{subscribed: metric_name}}, socket}
  end

  def handle_in("unsubscribe_metric", %{"metric" => metric_name}, socket) do
    subscribed_metrics =
      MapSet.delete(Map.get(socket.assigns, :subscribed_metrics, MapSet.new()), metric_name)

    socket = assign(socket, :subscribed_metrics, subscribed_metrics)
    {:reply, {:ok, %{unsubscribed: metric_name}}, socket}
  end

  def handle_in("rescan_registry", _payload, socket) do
    # Only admins can trigger rescan
    if authorized_for_admin?(socket) do
      Registry.rescan()
      {:reply, {:ok, %{status: "rescan_initiated"}}, socket}
    else
      {:reply, {:error, %{error: "admin_required"}}, socket}
    end
  end

  def handle_in("ping", _payload, socket) do
    {:reply, {:ok, %{pong: DateTime.utc_now() |> DateTime.to_iso8601()}}, socket}
  end

  def handle_in(event, _payload, socket) do
    Logger.warning("Unknown event in SystemChannel: #{event}")
    {:reply, {:error, %{error: "unknown_event"}}, socket}
  end

  @impl true
  def terminate(reason, _socket) do
    Logger.debug("SystemChannel terminated: #{inspect(reason)}")
    :ok
  end

  # Private functions

  defp authorize_join("health", _socket), do: :ok
  defp authorize_join("metrics", _socket), do: :ok
  defp authorize_join("registry", _socket), do: :ok

  defp authorize_join("config", socket) do
    if authorized_for_admin?(socket), do: :ok, else: {:error, "admin_required"}
  end

  defp authorize_join(_subtopic, _socket), do: {:error, "unknown_topic"}

  defp authorized_for_admin?(socket) do
    user_context = Map.get(socket.assigns, :user_context, %{})
    roles = Map.get(user_context, :roles, [])
    :admin in roles
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_interval)
  end

  defp schedule_metrics_push do
    Process.send_after(self(), :metrics_push, @metrics_interval)
  end

  defp push_health_status(socket) do
    health = get_health_status()
    push(socket, "health_update", health)
  end

  defp push_current_metrics(socket) do
    metrics = get_current_metrics()
    push(socket, "metric_update", metrics)
  end

  defp push_registry_state(socket) do
    state = get_registry_state()
    push(socket, "registry_state", state)
  end

  defp get_health_status do
    registry_health = Registry.health()
    endpoint_count = Registry.count()

    %{
      status: if(registry_health == :ok, do: "healthy", else: "degraded"),
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      components: %{
        registry: %{
          status: registry_health,
          endpoint_count: endpoint_count
        },
        websocket: %{
          status: :ok,
          connected_clients: get_connected_client_count()
        }
      },
      version: Application.spec(:prismatic_api, :vsn) |> to_string()
    }
  end

  defp get_current_metrics do
    %{
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      endpoints: %{
        total: Registry.count(),
        by_method: count_by_method()
      },
      system: %{
        memory_mb: (:erlang.memory(:total) / 1_048_576) |> Float.round(2),
        process_count: :erlang.system_info(:process_count),
        scheduler_count: :erlang.system_info(:schedulers)
      },
      websocket: %{
        connected_clients: get_connected_client_count()
      }
    }
  end

  defp get_registry_state do
    endpoints = Registry.all_endpoints()

    by_app =
      endpoints
      |> Enum.group_by(& &1.app_name)
      |> Enum.map(fn {app, eps} ->
        {app,
         %{
           count: length(eps),
           actions: Enum.map(eps, & &1.action_name)
         }}
      end)
      |> Map.new()

    %{
      total_endpoints: length(endpoints),
      apps: by_app,
      last_scan: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp count_by_method do
    Registry.all_endpoints()
    |> Enum.group_by(& &1.http_method)
    |> Enum.map(fn {method, eps} -> {method, length(eps)} end)
    |> Map.new()
  end

  defp get_connected_client_count do
    # This would ideally use a presence tracker
    # For now, return a placeholder
    0
  end
end
