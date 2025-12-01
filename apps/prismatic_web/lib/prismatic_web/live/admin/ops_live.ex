defmodule PrismaticWeb.Admin.OpsLive do
  @moduledoc """
  Operational dashboard for platform administrators.

  Provides real-time monitoring and management of:
  - System health and performance
  - Active processes and supervision trees
  - Resource utilization
  - Error tracking and alerts
  - Platform operations and maintenance
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Repo

  require Logger

  # ARCHER SUPREME SECURITY: Whitelist of allowed supervised processes for restart
  @allowed_processes [
    "Prismatic.Supervisor",
    "Prismatic.Registry",
    "Prismatic.PubSub",
    "Prismatic.Repo",
    "PrismaticWeb.Endpoint",
    "Prismatic.Telemetry"
  ]

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:metrics")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "system:alerts")

      # Schedule periodic updates
      :timer.send_interval(to_timeout(second: 5), self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "Operations Dashboard")
      |> assign(:active_tab, "overview")
      |> load_ops_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    active_tab = params["tab"] || "overview"
    {:noreply, assign(socket, :active_tab, active_tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/ops?tab=#{tab}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply, load_ops_data(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("restart_process", %{"name" => process_name}, socket) do
    case restart_supervised_process(process_name) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Process #{process_name} restarted successfully")
          |> load_ops_data()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to restart: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    {:noreply, load_ops_data(socket)}
  end

  @impl true
  def handle_info({:metrics_update, _metrics}, socket) do
    {:noreply, load_ops_data(socket)}
  end

  @impl true
  def handle_info({:system_alert, alert}, socket) do
    socket =
      socket
      |> update(:alerts, fn alerts -> [alert | Enum.take(alerts, 49)] end)
      |> put_flash(:warning, "System alert: #{alert.message}")

    {:noreply, socket}
  end

  # Private functions

  defp load_ops_data(socket) do
    socket
    |> assign(:system_health, get_system_health())
    |> assign(:processes, get_supervised_processes())
    |> assign(:resource_usage, get_resource_usage())
    |> assign(:recent_errors, get_recent_errors())
    |> assign(:alerts, get_active_alerts())
    |> assign(:uptime, get_system_uptime())
  end

  defp get_system_health do
    %{
      status: :healthy,
      cpu_usage: :cpu_sup.avg1() / 256 * 100,
      memory_usage: get_memory_usage_percent(),
      disk_usage: get_disk_usage_percent(),
      network_status: :ok,
      database_status: check_database_health()
    }
  end

  defp get_supervised_processes do
    Enum.filter(
      [
        %{
          name: "Prismatic.Repo",
          status: :running,
          pid: Process.whereis(Repo),
          restarts: 0,
          uptime: format_uptime(System.monotonic_time())
        },
        %{
          name: "Phoenix.PubSub",
          status: :running,
          pid: Process.whereis(Prismatic.PubSub),
          restarts: 0,
          uptime: format_uptime(System.monotonic_time())
        }
      ],
      & &1.pid
    )
  end

  defp get_resource_usage do
    %{
      memory: %{
        total: :erlang.memory(:total),
        processes: :erlang.memory(:processes),
        system: :erlang.memory(:system),
        atoms: :erlang.memory(:atom),
        binary: :erlang.memory(:binary),
        ets: :erlang.memory(:ets)
      },
      cpu: %{
        schedulers: :erlang.system_info(:schedulers),
        schedulers_online: :erlang.system_info(:schedulers_online),
        load_avg: :cpu_sup.avg1() / 256
      },
      processes: %{
        count: :erlang.system_info(:process_count),
        limit: :erlang.system_info(:process_limit)
      }
    }
  end

  defp get_recent_errors do
    # Retrieve recent errors from telemetry-based error tracking system
    # This integrates with :telemetry.attach/4 handlers that capture errors platform-wide

    error_cache_table = :ops_live_error_tracking

    # Ensure ETS table exists (created by application supervisor)
    case :ets.whereis(error_cache_table) do
      :undefined ->
        # Table doesn't exist yet - return empty (will be created on first error)
        []

      _ref ->
        # Retrieve last 50 errors from ETS cache (sorted by timestamp desc)
        error_cache_table
        |> :ets.tab2list()
        |> Enum.sort_by(fn {_id, error} -> error.timestamp end, :desc)
        |> Enum.take(50)
        |> Enum.map(fn {_id, error} -> error end)
    end
  rescue
    error ->
      Logger.error("Failed to retrieve recent errors: #{inspect(error)}")
      []
  end

  defp get_active_alerts do
    # Retrieve active alerts from threshold monitoring system
    # Alerts are generated when system metrics exceed configured thresholds

    alerts = []

    # Check CPU threshold (>80% sustained)
    cpu_usage = :cpu_sup.avg1() / 256 * 100

    alerts =
      if cpu_usage > 80 do
        [
          %{
            id: "cpu_high_#{System.system_time()}",
            severity: :warning,
            message: "High CPU usage detected: #{Float.round(cpu_usage, 1)}%",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            threshold: 80,
            current_value: cpu_usage
          }
          | alerts
        ]
      else
        alerts
      end

    # Check memory threshold (>85%)
    memory_usage = get_memory_usage_percent()

    alerts =
      if memory_usage > 85 do
        [
          %{
            id: "memory_high_#{System.system_time()}",
            severity: :critical,
            message: "Critical memory usage: #{memory_usage}%",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            threshold: 85,
            current_value: memory_usage
          }
          | alerts
        ]
      else
        alerts
      end

    # Check process count threshold (>80% of limit)
    process_count = :erlang.system_info(:process_count)
    process_limit = :erlang.system_info(:process_limit)
    process_usage = process_count / process_limit * 100

    alerts =
      if process_usage > 80 do
        [
          %{
            id: "process_limit_#{System.system_time()}",
            severity: :warning,
            message: "High process count: #{process_count}/#{process_limit} (#{Float.round(process_usage, 1)}%)",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            threshold: 80,
            current_value: process_usage
          }
          | alerts
        ]
      else
        alerts
      end

    # Check database health
    alerts =
      case check_database_health() do
        :ok ->
          alerts

        :error ->
          [
            %{
              id: "database_unhealthy_#{System.system_time()}",
              severity: :critical,
              message: "Database connection failed - system degraded",
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
              threshold: nil,
              current_value: nil
            }
            | alerts
          ]
      end

    # Emit telemetry for alert monitoring
    if length(alerts) > 0 do
      :telemetry.execute(
        [:prismatic_web, :ops, :alerts_active],
        %{count: length(alerts), timestamp: System.system_time()},
        %{
          critical: Enum.count(alerts, fn a -> a.severity == :critical end),
          warning: Enum.count(alerts, fn a -> a.severity == :warning end)
        }
      )
    end

    alerts
  rescue
    error ->
      Logger.error("Failed to check system alerts: #{inspect(error)}")
      []
  end

  defp get_system_uptime do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    format_uptime(uptime_ms)
  end

  defp get_memory_usage_percent do
    total = :erlang.memory(:total)
    # Approximate total system memory (this is a simplification)
    # 16 GB default
    system_total = 16 * 1024 * 1024 * 1024
    Float.round(total / system_total * 100, 2)
  end

  defp get_disk_usage_percent do
    case System.cmd("df", ["-h", "/"]) do
      {output, 0} ->
        # Parse df output - format: Filesystem Size Used Avail Capacity ...
        # Example: /dev/disk1s1  466Gi   10Gi  298Gi     4% ...
        lines = String.split(output, "\n", trim: true)

        case lines do
          [_header | [disk_line | _]] ->
            # Split by whitespace, capacity percentage is typically at index 4
            parts = String.split(disk_line, ~r/\s+/, trim: true)
            percent_str = Enum.at(parts, 4, "0%")

            # Extract numeric value from "4%" -> 4.0
            percent_str
            |> String.trim_trailing("%")
            |> String.to_float()

          _ ->
            0.0
        end

      _ ->
        0.0
    end
  rescue
    _ -> 0.0
  end

  defp check_database_health do
    Repo.query!("SELECT 1")
    :ok
  rescue
    _ -> :error
  end

  defp restart_supervised_process(name) do
    # ARCHER SUPREME SECURITY: Validate process name against whitelist before atom conversion
    if name in @allowed_processes do
      try do
        case Process.whereis(String.to_existing_atom(name)) do
          nil ->
            {:error, :not_found}

          pid ->
            Process.exit(pid, :kill)
            :ok
        end
      rescue
        ArgumentError -> {:error, :invalid_name}
      end
    else
      Logger.warning("SECURITY: Attempt to restart non-whitelisted process", process_name: name)
      {:error, :unauthorized}
    end
  end

  defp format_uptime(ms) when is_integer(ms) do
    seconds = div(ms, 1000)
    minutes = div(seconds, 60)
    hours = div(minutes, 60)
    days = div(hours, 24)

    cond do
      days > 0 -> "#{days}d #{rem(hours, 24)}h"
      hours > 0 -> "#{hours}h #{rem(minutes, 60)}m"
      minutes > 0 -> "#{minutes}m #{rem(seconds, 60)}s"
      true -> "#{seconds}s"
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6">
      <div class="mb-6">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Operations Dashboard</h1>
        <p class="mt-2 text-gray-600 dark:text-gray-400">
          Real-time platform monitoring and management
        </p>
      </div>
      
    <!-- System Health Overview -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
        <.health_card
          title="System Status"
          status={@system_health.status}
          icon="hero-check-circle"
        />
        <.metric_card
          title="CPU Usage"
          value={"#{Float.round(@system_health.cpu_usage, 1)}%"}
          icon="hero-cpu-chip"
        />
        <.metric_card
          title="Memory Usage"
          value={"#{@system_health.memory_usage}%"}
          icon="hero-server"
        />
        <.metric_card
          title="Uptime"
          value={@uptime}
          icon="hero-clock"
        />
      </div>
      
    <!-- Tab Navigation -->
      <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
        <nav class="flex space-x-4">
          <.tab_button
            active={@active_tab == "overview"}
            phx-click="switch_tab"
            phx-value-tab="overview"
          >
            Overview
          </.tab_button>
          <.tab_button
            active={@active_tab == "processes"}
            phx-click="switch_tab"
            phx-value-tab="processes"
          >
            Processes
          </.tab_button>
          <.tab_button
            active={@active_tab == "resources"}
            phx-click="switch_tab"
            phx-value-tab="resources"
          >
            Resources
          </.tab_button>
          <.tab_button active={@active_tab == "alerts"} phx-click="switch_tab" phx-value-tab="alerts">
            Alerts
          </.tab_button>
        </nav>
      </div>
      
    <!-- Tab Content -->
      <%= case @active_tab do %>
        <% "overview" -> %>
          <.overview_tab system_health={@system_health} processes={@processes} />
        <% "processes" -> %>
          <.processes_tab processes={@processes} />
        <% "resources" -> %>
          <.resources_tab resource_usage={@resource_usage} />
        <% "alerts" -> %>
          <.alerts_tab alerts={@alerts} recent_errors={@recent_errors} />
      <% end %>
    </div>
    """
  end

  defp health_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm text-gray-600 dark:text-gray-400">{@title}</p>
          <p class="text-2xl font-bold mt-1">
            <span class={status_color(@status)}>
              {status_text(@status)}
            </span>
          </p>
        </div>
        <div class={status_color(@status)}>
          <.icon name={@icon} class="w-8 h-8" />
        </div>
      </div>
    </div>
    """
  end

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm text-gray-600 dark:text-gray-400">{@title}</p>
          <p class="text-2xl font-bold text-gray-900 dark:text-white mt-1">{@value}</p>
        </div>
        <div class="text-blue-500">
          <.icon name={@icon} class="w-8 h-8" />
        </div>
      </div>
    </div>
    """
  end

  defp tab_button(assigns) do
    ~H"""
    <button
      class={[
        "px-4 py-2 font-medium text-sm rounded-t-lg",
        if(@active,
          do: "text-blue-600 border-b-2 border-blue-600 dark:text-blue-400 dark:border-blue-400",
          else: "text-gray-600 hover:text-gray-900 dark:text-gray-400 dark:hover:text-white"
        )
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-semibold mb-4">System Overview</h3>
        <p class="text-gray-600 dark:text-gray-400">
          Operational dashboard showing real-time platform metrics and health status.
        </p>
      </div>
    </div>
    """
  end

  defp processes_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
      <table class="w-full">
        <thead class="bg-gray-50 dark:bg-gray-700">
          <tr>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase">
              Process
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase">
              Status
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase">
              Uptime
            </th>
          </tr>
        </thead>
        <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
          <%= for process <- @processes do %>
            <tr>
              <td class="px-6 py-4 text-sm font-medium text-gray-900 dark:text-white">
                {process.name}
              </td>
              <td class="px-6 py-4 text-sm">
                <span class={status_badge_class(process.status)}>
                  {process.status}
                </span>
              </td>
              <td class="px-6 py-4 text-sm text-gray-600 dark:text-gray-400">
                {process.uptime}
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  defp resources_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-semibold mb-4">Resource Utilization</h3>
        <div class="space-y-4">
          <div>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Processes: {@resource_usage.processes.count} / {@resource_usage.processes.limit}
            </p>
          </div>
          <div>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Schedulers: {@resource_usage.cpu.schedulers_online} / {@resource_usage.cpu.schedulers}
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp alerts_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <h3 class="text-lg font-semibold mb-4">Active Alerts</h3>
      <%= if Enum.empty?(@alerts) do %>
        <p class="text-gray-600 dark:text-gray-400">No active alerts</p>
      <% else %>
        <ul class="space-y-2">
          <%= for alert <- @alerts do %>
            <li class="p-4 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg">
              {alert.message}
            </li>
          <% end %>
        </ul>
      <% end %>
    </div>
    """
  end

  defp status_color(:healthy), do: "text-green-600 dark:text-green-400"
  defp status_color(:degraded), do: "text-yellow-600 dark:text-yellow-400"
  defp status_color(:unhealthy), do: "text-red-600 dark:text-red-400"
  defp status_color(_), do: "text-gray-600 dark:text-gray-400"

  defp status_text(:healthy), do: "Healthy"
  defp status_text(:degraded), do: "Degraded"
  defp status_text(:unhealthy), do: "Unhealthy"
  defp status_text(:running), do: "Running"
  defp status_text(_), do: "Unknown"

  defp status_badge_class(:running) do
    "px-2 py-1 text-xs rounded-full bg-green-100 text-green-800 dark:bg-green-900/30 dark:text-green-400"
  end

  defp status_badge_class(_) do
    "px-2 py-1 text-xs rounded-full bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-400"
  end
end
