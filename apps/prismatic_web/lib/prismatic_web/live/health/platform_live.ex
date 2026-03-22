# TACH:EXEMPT - Defensive error handling change only
defmodule PrismaticWeb.Health.PlatformLive do
  @moduledoc """
  Platform Health Monitoring LiveView Dashboard.

  Comprehensive health monitoring for all 125 platform applications with:
  - Real-time 5-tier health visualization
  - WebSocket integration for live updates
  - Critical failure alerts for Tier 1 services
  - Recovery action buttons via PlatformCoordinator
  - Modern Flowbite UI with TailwindCSS

  ## Architecture

  Integrates with PrismaticHealth.PlatformCoordinator for unified health status
  across the 5-tier application hierarchy:

  - Tier 1: Critical Infrastructure (17 apps) - <5s failure detection
  - Tier 2: Critical Services (22 apps) - Core business features
  - Tier 3: Specialized Features (26 apps) - Advanced functionality
  - Tier 4: AI & Research (22 apps) - Research applications
  - Tier 5: Tools & Utilities (38 apps) - Development tools

  ## Real-time Updates

  - PubSub subscription to "platform:health:updates"
  - 5-second automatic refresh interval
  - WebSocket connection health monitoring
  - Circuit breaker for degraded backends

  ## NO MERCY, NO DOUBTS Enforcement

  - Zero tolerance for incomplete health data
  - Immediate alerts for Tier 1 failures
  - Complete platform coverage visualization
  - Auto-recovery coordination integration
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.AsyncResult
  alias Phoenix.LiveView.Socket
  alias PrismaticHealth.PlatformCoordinator

  require Logger

  @refresh_interval 5_000
  @pubsub_topic "platform:health:updates"

  # Tier configuration
  @tier_configs %{
    1 => %{
      name: "Critical Infrastructure",
      color: "red",
      priority: "P0 - IMMEDIATE",
      description: "API, storage, security, supervision"
    },
    2 => %{
      name: "Critical Services",
      color: "orange",
      priority: "P1 - NEXT PHASE",
      description: "OSINT, features, intelligence, monitoring"
    },
    3 => %{
      name: "Specialized Features",
      color: "yellow",
      priority: "P2 - ADVANCED",
      description: "Academy, investigations, analytics"
    },
    4 => %{
      name: "AI & Research",
      color: "blue",
      priority: "P3 - RESEARCH",
      description: "AI applications, research tools"
    },
    5 => %{
      name: "Tools & Utilities",
      color: "green",
      priority: "P4 - SUPPORT",
      description: "Development, testing, legacy tools"
    }
  }

  ## LiveView Callbacks

  @impl true
  @spec mount(term(), term(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to platform health updates
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, @pubsub_topic)

      # Schedule initial health check
      send(self(), :load_health_data)

      # Schedule periodic refresh
      :timer.send_interval(@refresh_interval, self(), :refresh_health_data)

      Logger.debug("[PlatformHealthLive] Connected and subscribed to #{@pubsub_topic}")
    end

    socket =
      socket
      |> assign(:page_title, "Platform Health Monitor")
      |> assign(:current_page, :platform_health)
      |> assign(:platform_health, %AsyncResult{})
      |> assign(:tier_health, %{})
      |> assign(:recovery_actions, %AsyncResult{})
      |> assign(:last_update, DateTime.utc_now())
      |> assign(:connection_status, :connected)
      |> assign(:selected_tier, nil)
      |> assign(:critical_alerts, [])
      |> assign(:recovery_in_progress, MapSet.new())

    {:ok, socket}
  end

  ## Event Handlers

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("refresh_health", _params, socket) do
    socket =
      start_async(socket, :refresh_health, fn ->
        fetch_platform_health()
      end)

    {:noreply, socket}
  end

  def handle_event("recover_app", %{"app" => app, "issue" => issue}, socket) when is_binary(app) do
    app_atom = String.to_existing_atom(app)
    issue_atom = String.to_existing_atom(issue)

    # Track recovery in progress
    socket = update(socket, :recovery_in_progress, &MapSet.put(&1, app_atom))

    # Start async recovery
    socket =
      start_async(socket, {:recovery, app_atom}, fn ->
        PlatformCoordinator.coordinate_recovery(app_atom, issue_atom)
      end)

    socket = put_flash(socket, :info, "Starting recovery for #{app}...")

    {:noreply, socket}
  end

  def handle_event("select_tier", %{"tier" => tier_str}, socket) do
    tier = String.to_integer(tier_str)
    socket = assign(socket, :selected_tier, tier)
    {:noreply, socket}
  end

  def handle_event("clear_tier_selection", _params, socket) do
    socket = assign(socket, :selected_tier, nil)
    {:noreply, socket}
  end

  def handle_event("noop", _params, socket) do
    {:noreply, socket}
  end

  ## Info Handlers

  @impl true
  @spec handle_info(term(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_info(:load_health_data, socket) do
    socket =
      start_async(socket, :load_health, fn ->
        fetch_platform_health()
      end)

    {:noreply, socket}
  end

  def handle_info(:refresh_health_data, socket) do
    # Only refresh if no async operation is currently running
    case socket.assigns.platform_health do
      %AsyncResult{loading: true} ->
        {:noreply, socket}

      _ ->
        socket =
          start_async(socket, :refresh_health, fn ->
            fetch_platform_health()
          end)

        {:noreply, socket}
    end
  end

  def handle_info({:platform_health_update, health_data}, socket) do
    # Real-time update from PubSub
    socket =
      socket
      |> assign(:platform_health, AsyncResult.ok(health_data))
      |> assign(:last_update, DateTime.utc_now())
      |> update_critical_alerts(health_data)

    {:noreply, socket}
  end

  ## Async Result Handlers

  @impl true
  @spec handle_async(atom(), {:ok, term()} | {:exit, term()}, Socket.t()) :: {:noreply, Socket.t()}
  def handle_async(:load_health, {:ok, health_data}, socket) do
    socket =
      socket
      |> assign(:platform_health, AsyncResult.ok(health_data))
      |> assign(:last_update, DateTime.utc_now())
      |> update_tier_health(health_data)
      |> update_critical_alerts(health_data)

    {:noreply, socket}
  end

  def handle_async(:load_health, {:exit, reason}, socket) do
    Logger.error("[PlatformHealthLive] Failed to load health data: #{inspect(reason)}")

    socket =
      socket
      |> assign(:platform_health, AsyncResult.failed(AsyncResult.loading(), reason))
      |> assign(:connection_status, :degraded)
      |> put_flash(:error, "Failed to load platform health data")

    {:noreply, socket}
  end

  def handle_async(:refresh_health, {:ok, health_data}, socket) do
    socket =
      socket
      |> assign(:platform_health, AsyncResult.ok(health_data))
      |> assign(:last_update, DateTime.utc_now())
      |> assign(:connection_status, :connected)
      |> update_tier_health(health_data)
      |> update_critical_alerts(health_data)

    {:noreply, socket}
  end

  def handle_async(:refresh_health, {:exit, reason}, socket) do
    Logger.warning("[PlatformHealthLive] Health refresh failed: #{inspect(reason)}")

    socket = assign(socket, :connection_status, :degraded)
    {:noreply, socket}
  end

  def handle_async({:recovery, app}, {:ok, result}, socket) do
    # Recovery completed
    socket =
      socket
      |> update(:recovery_in_progress, &MapSet.delete(&1, app))
      |> put_flash(:info, "Recovery completed for #{app}: #{inspect(result)}")

    # Trigger health refresh to see recovery results
    send(self(), :refresh_health_data)

    {:noreply, socket}
  end

  def handle_async({:recovery, app}, {:exit, reason}, socket) do
    Logger.error("[PlatformHealthLive] Recovery failed for #{app}: #{inspect(reason)}")

    socket =
      socket
      |> update(:recovery_in_progress, &MapSet.delete(&1, app))
      |> put_flash(:error, "Recovery failed for #{app}: #{inspect(reason)}")

    {:noreply, socket}
  end

  ## Private Functions

  @spec fetch_platform_health() :: {:ok, map()} | {:error, term()}
  defp fetch_platform_health do
    case PlatformCoordinator.platform_health() do
      {:ok, health} -> health
      {:error, reason} -> raise "Platform health check failed: #{inspect(reason)}"
    end
  end

  @spec update_tier_health(Socket.t(), map()) :: Socket.t()
  defp update_tier_health(socket, health_data) do
    tier_health =
      Map.new(1..5, fn tier ->
        tier_key = :"tier_#{tier}"
        tier_data = Map.get(health_data, tier_key, %{})
        {tier, tier_data}
      end)

    assign(socket, :tier_health, tier_health)
  end

  @spec update_critical_alerts(Socket.t(), map()) :: Socket.t()
  defp update_critical_alerts(socket, health_data) when not is_map(health_data) do
    socket
  end

  defp update_critical_alerts(socket, health_data) do
    alerts = []

    # Check Tier 1 critical failures (safe access for nested maps)
    tier_1_unhealthy = get_in(health_data, [:tier_1, :unhealthy]) || 0

    alerts =
      if tier_1_unhealthy > 0 do
        [
          %{
            type: :critical,
            tier: 1,
            message: "#{health_data[:tier_1][:unhealthy]} critical infrastructure failures detected",
            timestamp: DateTime.utc_now()
          }
          | alerts
        ]
      else
        alerts
      end

    # Check overall platform score
    overall_score = Map.get(health_data, :overall_score, 1.0)

    alerts =
      if is_number(overall_score) and overall_score < 0.8 do
        [
          %{
            type: :warning,
            tier: :all,
            message: "Platform health score below threshold: #{Float.round(overall_score, 2)}",
            timestamp: DateTime.utc_now()
          }
          | alerts
        ]
      else
        alerts
      end

    assign(socket, :critical_alerts, alerts)
  end

  ## Template Helpers

  @spec tier_config(integer()) :: map()
  def tier_config(tier), do: Map.get(@tier_configs, tier, %{})

  @spec health_badge_class(atom() | String.t()) :: String.t()
  def health_badge_class(:healthy), do: "bg-green-900 text-green-300"
  def health_badge_class(:degraded), do: "bg-yellow-900 text-yellow-300"
  def health_badge_class(:unhealthy), do: "bg-red-900 text-red-300"
  def health_badge_class(:unknown), do: "bg-gray-700 text-gray-300"
  def health_badge_class("healthy"), do: health_badge_class(:healthy)
  def health_badge_class("degraded"), do: health_badge_class(:degraded)
  def health_badge_class("unhealthy"), do: health_badge_class(:unhealthy)
  def health_badge_class("unknown"), do: health_badge_class(:unknown)
  def health_badge_class(_), do: health_badge_class(:unknown)

  @spec tier_color_class(String.t()) :: String.t()
  def tier_color_class("red"), do: "border-red-500 bg-red-900/20"
  def tier_color_class("orange"), do: "border-orange-500 bg-orange-900/20"
  def tier_color_class("yellow"), do: "border-yellow-500 bg-yellow-900/20"
  def tier_color_class("blue"), do: "border-blue-500 bg-blue-900/20"
  def tier_color_class("green"), do: "border-green-500 bg-green-900/20"
  def tier_color_class(_), do: "border-gray-500 bg-gray-900/20"

  @spec format_score(float()) :: String.t()
  def format_score(score) when is_float(score), do: "#{Float.round(score * 100, 1)}%"
  def format_score(_), do: "N/A"

  @spec format_timestamp(DateTime.t()) :: String.t()
  def format_timestamp(datetime) do
    datetime
    |> DateTime.truncate(:second)
    |> DateTime.to_string()
    |> String.replace("Z", " UTC")
  end

  @spec calculate_tier_health_status(map()) :: atom()
  def calculate_tier_health_status(%{unhealthy: unhealthy, degraded: _degraded}) when unhealthy > 0, do: :unhealthy
  def calculate_tier_health_status(%{degraded: degraded}) when degraded > 0, do: :degraded
  def calculate_tier_health_status(%{healthy: healthy, total: total}) when healthy == total and total > 0, do: :healthy
  def calculate_tier_health_status(_), do: :unknown
end
