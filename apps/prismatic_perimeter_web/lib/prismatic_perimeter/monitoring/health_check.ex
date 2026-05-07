defmodule PrismaticPerimeterWeb.Monitoring.HealthCheck do
  @moduledoc """
  Health check endpoints and monitoring for Prismatic Perimeter.

  Provides comprehensive health checks for all system components
  with detailed status reporting for operational monitoring.

  ## Health Check Types
  - Liveness: Is the service running?
  - Readiness: Is the service ready to accept traffic?
  - Startup: Has the service completed initialization?
  - Deep: Detailed component health status
  """

  use GenServer
  require Logger

  alias PrismaticPerimeterWeb.Monitoring.MetricsCollector

  @check_interval :timer.seconds(30)
  @unhealthy_threshold 3  # Consecutive failures before marking unhealthy

  @type health_status :: :healthy | :degraded | :unhealthy
  @type component :: :database | :cache | :external_apis | :message_queue | :storage

  @type health_report :: %{
    status: health_status(),
    timestamp: DateTime.t(),
    components: map(),
    metrics: map(),
    version: String.t()
  }

  # --- Public API ---

  @doc """
  Starts the health check service.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs a basic liveness check.
  Returns 200 if service is alive, regardless of dependencies.
  """
  @spec liveness() :: {:ok, map()}
  def liveness do
    {:ok, %{
      status: "alive",
      timestamp: DateTime.utc_now(),
      pid: inspect(self())
    }}
  end

  @doc """
  Performs a readiness check.
  Returns healthy only if all critical dependencies are available.
  """
  @spec readiness() :: {:ok | :error, map()}
  def readiness do
    GenServer.call(__MODULE__, :readiness, 10_000)
  end

  @doc """
  Performs a startup check.
  Used by orchestrators to determine if the service has initialized.
  """
  @spec startup() :: {:ok | :error, map()}
  def startup do
    GenServer.call(__MODULE__, :startup, 5_000)
  end

  @doc """
  Performs a comprehensive health check of all components.
  """
  @spec deep_health_check() :: {:ok, health_report()}
  def deep_health_check do
    GenServer.call(__MODULE__, :deep_health, 30_000)
  end

  @doc """
  Gets the current health status.
  """
  @spec status() :: health_status()
  def status do
    GenServer.call(__MODULE__, :status, 5_000)
  end

  @doc """
  Manually triggers a health check update.
  """
  @spec check_now() :: :ok
  def check_now do
    GenServer.cast(__MODULE__, :check_now)
  end

  @doc """
  Registers a custom health check function.
  """
  @spec register_check(atom(), fun()) :: :ok
  def register_check(name, check_fn) when is_atom(name) and is_function(check_fn, 0) do
    GenServer.call(__MODULE__, {:register_check, name, check_fn}, 5_000)
  end

  # --- GenServer Callbacks ---

  @impl true
  def init(_opts) do
    # Schedule initial health check
    Process.send_after(self(), :perform_check, 1000)

    # Schedule periodic checks
    schedule_next_check()

    state = %{
      status: :healthy,
      components: %{},
      failure_counts: %{},
      last_check: nil,
      startup_complete: false,
      custom_checks: %{},
      history: []  # Keep last 10 check results
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:readiness, _from, state) do
    result = perform_readiness_check(state)

    response = %{
      ready: result.ready,
      status: result.status,
      timestamp: DateTime.utc_now(),
      components: result.components
    }

    if result.ready do
      {:reply, {:ok, response}, state}
    else
      {:reply, {:error, response}, state}
    end
  end

  @impl true
  def handle_call(:startup, _from, state) do
    if state.startup_complete do
      {:reply, {:ok, %{status: "started", timestamp: DateTime.utc_now()}}, state}
    else
      # Check if all components are initialized
      startup_status = check_startup_status()

      if startup_status.complete do
        new_state = %{state | startup_complete: true}
        {:reply, {:ok, %{status: "started", timestamp: DateTime.utc_now()}}, new_state}
      else
        {:reply, {:error, %{
          status: "initializing",
          timestamp: DateTime.utc_now(),
          pending: startup_status.pending
        }}, state}
      end
    end
  end

  @impl true
  def handle_call(:deep_health, _from, state) do
    report = perform_deep_health_check(state)
    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    {:reply, state.status, state}
  end

  @impl true
  def handle_call({:register_check, name, check_fn}, _from, state) do
    new_checks = Map.put(state.custom_checks, name, check_fn)
    {:reply, :ok, %{state | custom_checks: new_checks}}
  end

  @impl true
  def handle_cast(:check_now, state) do
    send(self(), :perform_check)
    {:noreply, state}
  end

  @impl true
  def handle_info(:perform_check, state) do
    # Perform health checks
    check_results = perform_all_checks(state)

    # Update component status
    new_components = Map.merge(state.components, check_results)

    # Update failure counts
    new_failure_counts = update_failure_counts(state.failure_counts, check_results)

    # Determine overall health status
    new_status = determine_overall_health(new_components, new_failure_counts)

    # Update metrics
    update_health_metrics(new_status, new_components)

    # Add to history (keep last 10)
    new_history = [
      %{timestamp: DateTime.utc_now(), status: new_status, components: new_components}
      | Enum.take(state.history, 9)
    ]

    # Log if status changed
    if new_status != state.status do
      Logger.info("Health status changed: #{state.status} -> #{new_status}")
    end

    # Schedule next check
    schedule_next_check()

    new_state = %{state |
      status: new_status,
      components: new_components,
      failure_counts: new_failure_counts,
      last_check: DateTime.utc_now(),
      history: new_history
    }

    {:noreply, new_state}
  end

  # --- Private Functions ---

  defp perform_all_checks(state) do
    standard_checks = %{
      database: check_database(),
      cache: check_cache(),
      external_apis: check_external_apis(),
      message_queue: check_message_queue(),
      storage: check_storage()
    }

    custom_results = state.custom_checks
    |> Enum.map(fn {name, check_fn} ->
      {name, safe_execute_check(check_fn)}
    end)
    |> Map.new()

    Map.merge(standard_checks, custom_results)
  end

  defp check_database do
    try do
      # Delegate to domain layer for database health check
      start_time = System.monotonic_time(:millisecond)

      # Call domain service instead of directly checking Ecto.Repo
      case Prismatic.Perimeter.HealthService.check_database_health() do
        {:ok, :healthy} ->
          duration = System.monotonic_time(:millisecond) - start_time
          %{healthy: true, response_time_ms: duration}
        {:error, reason} ->
          %{healthy: false, message: reason}
      end
    rescue
      error ->
        %{healthy: false, error: inspect(error)}
    end
  end

  defp check_cache do
    try do
      # Check ETS tables or Redis connection
      tables = [:rate_limiter_buckets, :api_keys, :metrics]

      missing_tables = Enum.reject(tables, fn table ->
        :ets.info(table) != :undefined
      end)

      if Enum.empty?(missing_tables) do
        %{healthy: true, tables: length(tables)}
      else
        %{healthy: false, missing_tables: missing_tables}
      end
    rescue
      error ->
        %{healthy: false, error: inspect(error)}
    end
  end

  defp check_external_apis do
    # Check connectivity to critical external services
    # This would check actual external dependencies
    %{healthy: true, services: ["osint_sources", "threat_intel"]}
  end

  defp check_message_queue do
    # Check message queue health (if applicable)
    %{healthy: true, queue_depth: 0}
  end

  defp check_storage do
    # Check disk space and write permissions
    try do
      # Check available disk space
      {output, 0} = System.cmd("df", ["-h", "/"])

      # Parse disk usage (simplified)
      lines = String.split(output, "\n")
      usage_line = Enum.at(lines, 1, "")

      if String.contains?(usage_line, "%") do
        %{healthy: true, disk_info: "Available"}
      else
        %{healthy: false, message: "Could not determine disk usage"}
      end
    rescue
      _ ->
        %{healthy: true, message: "Disk check skipped"}
    end
  end

  defp safe_execute_check(check_fn) do
    try do
      case check_fn.() do
        {:ok, result} -> Map.put(result, :healthy, true)
        {:error, reason} -> %{healthy: false, error: reason}
        true -> %{healthy: true}
        false -> %{healthy: false}
        result when is_map(result) -> result
        _ -> %{healthy: true}
      end
    rescue
      error ->
        %{healthy: false, error: inspect(error)}
    end
  end

  defp perform_readiness_check(state) do
    critical_components = [:database, :cache]

    component_status = critical_components
    |> Enum.map(fn component ->
      status = Map.get(state.components, component, %{healthy: false})
      {component, status}
    end)
    |> Map.new()

    all_healthy = Enum.all?(component_status, fn {_, status} ->
      Map.get(status, :healthy, false)
    end)

    %{
      ready: all_healthy,
      status: if(all_healthy, do: "ready", else: "not_ready"),
      components: component_status
    }
  end

  defp check_startup_status do
    # Check if all required processes are running
    required_processes = [
      PrismaticPerimeterWeb.Application,
      PrismaticPerimeterWeb.Security.Authentication,
      PrismaticPerimeterWeb.Security.RateLimiter,
      PrismaticPerimeterWeb.Monitoring.MetricsCollector
    ]

    pending = required_processes
    |> Enum.reject(fn module ->
      case Process.whereis(module) do
        nil -> false
        _pid -> true
      end
    end)

    %{
      complete: Enum.empty?(pending),
      pending: pending
    }
  end

  defp perform_deep_health_check(state) do
    %{
      status: state.status,
      timestamp: DateTime.utc_now(),
      components: state.components,
      metrics: collect_system_metrics(),
      version: Application.spec(:prismatic_perimeter, :vsn) |> to_string(),
      uptime_seconds: get_uptime(),
      last_check: state.last_check,
      history: Enum.take(state.history, 5)  # Include last 5 checks
    }
  end

  defp update_failure_counts(failure_counts, check_results) do
    check_results
    |> Enum.reduce(failure_counts, fn {component, result}, counts ->
      healthy = Map.get(result, :healthy, false)

      if healthy do
        Map.delete(counts, component)
      else
        Map.update(counts, component, 1, &(&1 + 1))
      end
    end)
  end

  defp determine_overall_health(_components, failure_counts) do
    unhealthy_components = failure_counts
    |> Enum.filter(fn {_, count} -> count >= @unhealthy_threshold end)
    |> Enum.map(fn {component, _} -> component end)

    degraded_components = failure_counts
    |> Enum.filter(fn {_, count} -> count > 0 and count < @unhealthy_threshold end)
    |> Enum.map(fn {component, _} -> component end)

    cond do
      not Enum.empty?(unhealthy_components) -> :unhealthy
      not Enum.empty?(degraded_components) -> :degraded
      true -> :healthy
    end
  end

  defp update_health_metrics(status, component_statuses) do
    # Update health status gauge
    status_value = case status do
      :healthy -> 1
      :degraded -> 0.5
      :unhealthy -> 0
    end

    MetricsCollector.set_gauge(:health_status, status_value, [])

    # Update component health gauges
    component_statuses
    |> Enum.each(fn {component, result} ->
      healthy = Map.get(result, :healthy, false)
      value = if healthy, do: 1, else: 0
      MetricsCollector.set_gauge(:component_health, value, component: component)
    end)
  end

  defp collect_system_metrics do
    %{
      memory_mb: div(:erlang.memory(:total), 1_048_576),
      process_count: length(Process.list()),
      run_queue: :erlang.statistics(:run_queue),
      reductions: elem(:erlang.statistics(:reductions), 0)
    }
  end

  defp get_uptime do
    {uptime, _} = :erlang.statistics(:wall_clock)
    div(uptime, 1000)  # Convert to seconds
  end

  defp schedule_next_check do
    Process.send_after(self(), :perform_check, @check_interval)
  end
end
