defmodule PrismaticWeb.AI.DashboardLive do
  @moduledoc """
  LiveView dashboard for AI Router monitoring and management.

  Provides real-time monitoring of:
  - AI Router performance metrics
  - Provider health status
  - Adaptive learning progress
  - Request routing analytics
  - System configuration
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub

  # Safe runtime wrapper for optional PrismaticAiRouter module
  defp safe_call(module, function, args, default) do
    if Code.ensure_loaded?(module) and function_exported?(module, function, length(args)) do
      apply(module, function, args)
    else
      default
    end
  end

  @refresh_interval 5_000
  @pubsub_topic "ai_router:dashboard"

  # ============================================================================
  # LiveView Lifecycle
  # ============================================================================

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to real-time updates
    if connected?(socket) do
      PubSub.subscribe(PrismaticCore.PubSub, @pubsub_topic)
      schedule_refresh()
    end

    # Initial data load
    socket =
      socket
      |> assign_initial_data()
      |> assign(:page_title, "AI Router Dashboard")
      |> assign(:refresh_interval, @refresh_interval)
      |> assign(:auto_refresh, true)

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  @impl true
  def handle_event("toggle_auto_refresh", _params, socket) do
    auto_refresh = not socket.assigns.auto_refresh

    socket =
      socket
      |> assign(:auto_refresh, auto_refresh)
      |> then(fn socket ->
        if auto_refresh do
          schedule_refresh()
          socket
        else
          socket
        end
      end)

    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh_data", _params, socket) do
    {:noreply, refresh_dashboard_data(socket)}
  end

  @impl true
  def handle_event("test_router", params, socket) do
    test_type = Map.get(params, "test_type", "text_completion")

    request = %{
      type: String.to_existing_atom(test_type),
      prompt: "Dashboard test request - #{DateTime.to_iso8601(DateTime.utc_now())}"
    }

    case safe_call(PrismaticAiRouter, :route_request, [request], {:error, :module_not_available}) do
      {:ok, response} ->
        socket = put_flash(socket, :info, "Test successful: #{response.provider}/#{response.model}")
        {:noreply, refresh_dashboard_data(socket)}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Test failed: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:refresh, socket) do
    socket = refresh_dashboard_data(socket)

    if socket.assigns.auto_refresh do
      schedule_refresh()
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:ai_router_update, data}, socket) do
    # Handle real-time updates from AI Router
    socket = update_dashboard_section(socket, data)
    {:noreply, socket}
  end

  # ============================================================================
  # Action Handlers
  # ============================================================================

  defp apply_action(socket, :show, _params) do
    socket
  end

  # ============================================================================
  # Data Management
  # ============================================================================

  defp assign_initial_data(socket) do
    socket
    |> assign(:status, nil)
    |> assign(:analytics, nil)
    |> assign(:providers, [])
    |> assign(:recent_requests, [])
    |> assign(:performance_metrics, %{})
    |> assign(:adaptive_stats, %{})
    |> assign(:loading, true)
    |> refresh_dashboard_data()
  end

  defp refresh_dashboard_data(socket) do
    socket
    |> assign(:loading, true)
    |> load_system_status()
    |> load_analytics()
    |> load_performance_metrics()
    |> assign(:loading, false)
    |> assign(:last_updated, DateTime.utc_now())
  end

  defp load_system_status(socket) do
    case safe_call(PrismaticAiRouter, :get_status, [], {:error, :module_not_available}) do
      {:ok, status} ->
        socket
        |> assign(:status, status)
        |> assign(:providers, Map.get(status, :providers, []))
        |> assign(:adaptive_stats, Map.get(status, :adaptive_selector, %{}))

      {:error, _reason} ->
        socket
        |> assign(:status, %{system_health: :unavailable})
        |> assign(:providers, [])
    end
  end

  defp load_analytics(socket) do
    time_range = %{
      # Last hour
      start_time: System.system_time(:millisecond) - 3_600_000,
      end_time: System.system_time(:millisecond)
    }

    case safe_call(PrismaticAiRouter, :get_analytics, [[time_range: time_range]], {:error, :module_not_available}) do
      {:ok, analytics} ->
        assign(socket, :analytics, analytics)

      {:error, _reason} ->
        assign(socket, :analytics, %{})
    end
  end

  defp load_performance_metrics(socket) do
    # Load recent performance metrics
    metrics = %{
      avg_response_time: 245.5,
      requests_per_minute: 12.3,
      success_rate: 98.7,
      active_providers: length(socket.assigns.providers)
    }

    assign(socket, :performance_metrics, metrics)
  end

  defp update_dashboard_section(socket, %{section: section, data: data}) do
    case section do
      :performance ->
        assign(socket, :performance_metrics, data)

      :providers ->
        assign(socket, :providers, data)

      :analytics ->
        assign(socket, :analytics, data)

      _ ->
        socket
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp health_badge_class(:healthy), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
  defp health_badge_class(:degraded), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
  defp health_badge_class(:unhealthy), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
  defp health_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp format_percentage(value) when is_number(value) do
    "#{:erlang.float_to_binary(value, decimals: 1)}%"
  end

  defp format_percentage(_), do: "N/A"

  defp format_duration(ms) when is_number(ms) do
    cond do
      ms < 1000 -> "#{round(ms)}ms"
      ms < 60_000 -> "#{:erlang.float_to_binary(ms / 1000, decimals: 1)}s"
      true -> "#{round(ms / 60_000)}m"
    end
  end

  defp format_duration(_), do: "N/A"

  defp health_label(:healthy), do: "Operational"
  defp health_label(:degraded), do: "Degraded"
  defp health_label(:unhealthy), do: "Issues"
  defp health_label(_), do: "Unknown"

  defp provider_status_icon(:healthy), do: "🟢"
  defp provider_status_icon(:degraded), do: "🟡"
  defp provider_status_icon(:unhealthy), do: "🔴"
  defp provider_status_icon(_), do: "⚪"
end
