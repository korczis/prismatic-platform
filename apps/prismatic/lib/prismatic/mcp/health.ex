defmodule Prismatic.MCP.Health do
  @moduledoc """
  MCP Server Health Monitoring - Centralized health tracking and aggregation.

  Provides comprehensive health monitoring for all MCP servers with:
  - Real-time health status tracking
  - Exponential backoff retry logic
  - Health metrics aggregation
  - Failure pattern detection
  - Auto-recovery coordination

  ## Health Status Levels

  - `:healthy` - Server responding normally (response time < 1s)
  - `:degraded` - Server responding slowly (response time 1s-5s)
  - `:unhealthy` - Server not responding or erroring
  - `:not_loaded` - Server not yet loaded
  - `:recovering` - Server in recovery process

  ## Usage

      # Start health monitoring
      {:ok, _pid} = Prismatic.MCP.Health.start_link()

      # Register server for monitoring
      Prismatic.MCP.Health.register_server("prismatic-mcp", %{
        type: :http,
        base_url: "http://localhost:4000/api/mcp"
      })

      # Get health status
      status = Prismatic.MCP.Health.get_status("prismatic-mcp")

      # Get aggregated metrics
      metrics = Prismatic.MCP.Health.get_metrics()
  """

  use GenServer
  require Logger

  # 30 seconds
  @health_check_interval 30_000
  # 1 second
  @degraded_threshold_ms 1_000
  # 5 seconds
  @unhealthy_threshold_ms 5_000
  @max_retry_attempts 5
  # 1 second
  @retry_backoff_base_ms 1_000
  # 32 seconds
  @max_backoff_ms 32_000

  ## Client API

  @doc "Start the health monitoring GenServer"
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register a server for health monitoring.

  ## Parameters
  - `server_name` - Unique server identifier
  - `server_config` - Server configuration map with `:type`, `:base_url`, etc.

  ## Examples

      Prismatic.MCP.Health.register_server("context7", %{
        type: :stdio,
        command: "npx",
        args: ["-y", "@upstash/context7-mcp"]
      })
  """
  @spec register_server(String.t(), map()) :: :ok
  def register_server(server_name, server_config) do
    GenServer.cast(__MODULE__, {:register_server, server_name, server_config})
  end

  @doc """
  Unregister a server from health monitoring.

  ## Examples

      Prismatic.MCP.Health.unregister_server("slack")
  """
  @spec unregister_server(String.t()) :: :ok
  def unregister_server(server_name) do
    GenServer.cast(__MODULE__, {:unregister_server, server_name})
  end

  @doc """
  Get health status for a specific server.

  Returns:
  - `{:ok, status_map}` - Server status with health metrics
  - `{:error, :not_registered}` - Server not registered

  ## Examples

      {:ok, status} = Prismatic.MCP.Health.get_status("prismatic-mcp")
      # => %{
      #      status: :healthy,
      #      last_check: ~U[2025-11-05 12:00:00Z],
      #      response_time_ms: 45,
      #      consecutive_failures: 0,
      #      uptime_percentage: 99.8
      #    }
  """
  @spec get_status(String.t()) :: {:ok, map()} | {:error, :not_registered}
  def get_status(server_name) do
    GenServer.call(__MODULE__, {:get_status, server_name}, 30_000)
  end

  @doc """
  Get health status for all registered servers.

  Returns a map of server_name => status.

  ## Examples

      statuses = Prismatic.MCP.Health.get_all_statuses()
      # => %{
      #      "prismatic-mcp" => :healthy,
      #      "context7" => :healthy,
      #      "github" => :degraded
      #    }
  """
  @spec get_all_statuses() :: map()
  def get_all_statuses do
    GenServer.call(__MODULE__, :get_all_statuses, 30_000)
  end

  @doc """
  Get aggregated health metrics across all servers.

  ## Examples

      metrics = Prismatic.MCP.Health.get_metrics()
      # => %{
      #      total_servers: 7,
      #      healthy_count: 5,
      #      degraded_count: 1,
      #      unhealthy_count: 1,
      #      avg_response_time_ms: 150,
      #      uptime_percentage: 95.2
      #    }
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  @doc """
  Trigger immediate health check for a specific server.

  ## Examples

      Prismatic.MCP.Health.check_now("prismatic-mcp")
  """
  @spec check_now(String.t()) :: :ok
  def check_now(server_name) do
    GenServer.cast(__MODULE__, {:check_now, server_name})
  end

  @doc """
  Calculate exponential backoff delay for retry attempts.

  ## Examples

      iex> Prismatic.MCP.Health.calculate_backoff(1)
      1000
      iex> Prismatic.MCP.Health.calculate_backoff(3)
      4000
      iex> Prismatic.MCP.Health.calculate_backoff(10)
      32000  # capped at max
  """
  @spec calculate_backoff(non_neg_integer()) :: non_neg_integer()
  def calculate_backoff(attempt) do
    backoff = (@retry_backoff_base_ms * :math.pow(2, attempt - 1)) |> round()
    min(backoff, @max_backoff_ms)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("[MCP.Health] Starting health monitoring service...")

    # Schedule periodic health checks
    schedule_health_check()

    state = %{
      # server_name => config
      servers: %{},
      # server_name => status_map
      statuses: %{},
      # server_name => attempt_count
      retry_attempts: %{},
      # server_name => timestamp
      last_healthy: %{},
      # circular buffer of metrics snapshots
      metrics_history: []
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:register_server, server_name, server_config}, state) do
    Logger.info("[MCP.Health] Registering server: #{server_name}")

    new_servers = Map.put(state.servers, server_name, server_config)
    new_statuses = Map.put(state.statuses, server_name, initial_status())
    new_retry = Map.put(state.retry_attempts, server_name, 0)

    emit_telemetry(:server_registered, %{server: server_name})

    {:noreply, %{state | servers: new_servers, statuses: new_statuses, retry_attempts: new_retry}}
  end

  @impl true
  def handle_cast({:unregister_server, server_name}, state) do
    Logger.info("[MCP.Health] Unregistering server: #{server_name}")

    new_state = %{
      state
      | servers: Map.delete(state.servers, server_name),
        statuses: Map.delete(state.statuses, server_name),
        retry_attempts: Map.delete(state.retry_attempts, server_name),
        last_healthy: Map.delete(state.last_healthy, server_name)
    }

    emit_telemetry(:server_unregistered, %{server: server_name})

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:check_now, server_name}, state) do
    case Map.get(state.servers, server_name) do
      nil ->
        Logger.warning("[MCP.Health] Cannot check unregistered server: #{server_name}")
        {:noreply, state}

      server_config ->
        new_state = perform_health_check(server_name, server_config, state)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_call({:get_status, server_name}, _from, state) do
    case Map.get(state.statuses, server_name) do
      nil -> {:reply, {:error, :not_registered}, state}
      status -> {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call(:get_all_statuses, _from, state) do
    simple_statuses =
      state.statuses
      |> Enum.into(%{}, fn {name, status_map} ->
        {name, Map.get(status_map, :status, :unknown)}
      end)

    {:reply, simple_statuses, state}
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = calculate_aggregated_metrics(state)
    {:reply, metrics, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    Logger.debug("[MCP.Health] Running periodic health checks...")

    new_state =
      state.servers
      |> Enum.reduce(state, fn {server_name, server_config}, acc_state ->
        perform_health_check(server_name, server_config, acc_state)
      end)

    # Store metrics snapshot
    metrics = calculate_aggregated_metrics(new_state)
    new_history = add_metrics_snapshot(new_state.metrics_history, metrics)

    # Schedule next check
    schedule_health_check()

    {:noreply, %{new_state | metrics_history: new_history}}
  end

  @impl true
  def handle_info({:attempt_recovery, server_name, attempt}, state) do
    Logger.info("[MCP.Health] Attempting recovery for #{server_name} (attempt #{attempt})")

    case Map.get(state.servers, server_name) do
      nil ->
        Logger.warning("[MCP.Health] Cannot recover unregistered server: #{server_name}")
        {:noreply, state}

      server_config ->
        # Perform health check to attempt recovery
        new_state = perform_health_check(server_name, server_config, state)
        {:noreply, new_state}
    end
  end

  ## Private Functions

  defp initial_status do
    %{
      status: :not_loaded,
      last_check: nil,
      response_time_ms: nil,
      consecutive_failures: 0,
      total_checks: 0,
      successful_checks: 0,
      uptime_percentage: 0.0
    }
  end

  defp perform_health_check(server_name, server_config, state) do
    start_time = System.monotonic_time(:millisecond)

    {health_status, response_time_ms} = check_server(server_config)

    elapsed_time = System.monotonic_time(:millisecond) - start_time

    current_status = Map.get(state.statuses, server_name, initial_status())
    retry_count = Map.get(state.retry_attempts, server_name, 0)

    # Update status based on health check result
    new_status =
      update_server_status(current_status, health_status, response_time_ms || elapsed_time)

    # Update retry attempts
    new_retry_count =
      if health_status == :healthy do
        # Reset on success
        0
      else
        min(retry_count + 1, @max_retry_attempts)
      end

    # Update last healthy timestamp
    new_last_healthy =
      if health_status == :healthy do
        Map.put(state.last_healthy, server_name, DateTime.utc_now() |> DateTime.truncate(:second))
      else
        state.last_healthy
      end

    # Emit telemetry
    emit_health_telemetry(server_name, health_status, response_time_ms || elapsed_time)

    # Handle recovery if needed
    if should_attempt_recovery?(health_status, new_retry_count) do
      Logger.warning(
        "[MCP.Health] Server #{server_name} unhealthy, scheduling recovery (attempt #{new_retry_count})"
      )

      schedule_recovery(server_name, new_retry_count)
    end

    %{
      state
      | statuses: Map.put(state.statuses, server_name, new_status),
        retry_attempts: Map.put(state.retry_attempts, server_name, new_retry_count),
        last_healthy: new_last_healthy
    }
  end

  defp check_server(%{type: :http, base_url: base_url}) do
    health_url = "#{base_url}/health"

    case Finch.build(:get, health_url)
         |> Finch.request(Prismatic.Finch, receive_timeout: @unhealthy_threshold_ms) do
      {:ok, %{status: 200, headers: headers}} ->
        response_time = extract_response_time(headers)
        status = classify_health_by_latency(response_time)
        {status, response_time}

      {:ok, %{status: status}} when status >= 500 ->
        {:unhealthy, nil}

      {:ok, _} ->
        {:degraded, nil}

      {:error, %Finch.Error{reason: :timeout}} ->
        {:unhealthy, @unhealthy_threshold_ms}

      {:error, _} ->
        {:unhealthy, nil}
    end
  rescue
    _ -> {:unhealthy, nil}
  end

  defp check_server(%{type: :stdio}) do
    # stdio servers are considered healthy if registered
    # (actual process health would require more complex monitoring)
    {:healthy, 0}
  end

  defp check_server(_) do
    {:unknown, nil}
  end

  defp extract_response_time(headers) do
    case Enum.find(headers, fn {key, _} -> String.downcase(key) == "x-response-time" end) do
      {_, value} ->
        case Integer.parse(value) do
          {ms, _} -> ms
          :error -> nil
        end

      nil ->
        nil
    end
  end

  defp classify_health_by_latency(nil), do: :healthy
  defp classify_health_by_latency(ms) when ms < @degraded_threshold_ms, do: :healthy
  defp classify_health_by_latency(ms) when ms < @unhealthy_threshold_ms, do: :degraded
  defp classify_health_by_latency(_), do: :unhealthy

  defp update_server_status(current, health_result, response_time_ms) do
    total_checks = current.total_checks + 1

    successful_checks =
      if health_result == :healthy do
        current.successful_checks + 1
      else
        current.successful_checks
      end

    consecutive_failures =
      if health_result == :healthy do
        0
      else
        current.consecutive_failures + 1
      end

    uptime_percentage =
      if total_checks > 0 do
        successful_checks / total_checks * 100.0
      else
        0.0
      end

    %{
      status: health_result,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      response_time_ms: response_time_ms,
      consecutive_failures: consecutive_failures,
      total_checks: total_checks,
      successful_checks: successful_checks,
      uptime_percentage: Float.round(uptime_percentage, 2)
    }
  end

  defp should_attempt_recovery?(:unhealthy, retry_count) when retry_count < @max_retry_attempts,
    do: true

  defp should_attempt_recovery?(_, _), do: false

  defp schedule_recovery(server_name, attempt) do
    backoff_ms = calculate_backoff(attempt)
    Process.send_after(self(), {:attempt_recovery, server_name, attempt}, backoff_ms)
  end

  defp calculate_aggregated_metrics(state) do
    statuses = Map.values(state.statuses)

    total = length(statuses)
    healthy = Enum.count(statuses, &(&1.status == :healthy))
    degraded = Enum.count(statuses, &(&1.status == :degraded))
    unhealthy = Enum.count(statuses, &(&1.status == :unhealthy))
    not_loaded = Enum.count(statuses, &(&1.status == :not_loaded))

    response_times =
      statuses
      |> Enum.map(& &1.response_time_ms)
      |> Enum.reject(&is_nil/1)

    avg_response_time =
      if length(response_times) > 0 do
        (Enum.sum(response_times) / length(response_times)) |> Float.round(2)
      else
        0.0
      end

    overall_uptime =
      if total > 0 do
        total_uptime =
          statuses
          |> Enum.map(& &1.uptime_percentage)
          |> Enum.sum()

        (total_uptime / total) |> Float.round(2)
      else
        0.0
      end

    %{
      total_servers: total,
      healthy_count: healthy,
      degraded_count: degraded,
      unhealthy_count: unhealthy,
      not_loaded_count: not_loaded,
      avg_response_time_ms: avg_response_time,
      overall_uptime_percentage: overall_uptime,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp add_metrics_snapshot(history, metrics) do
    # Keep last 100 snapshots (50 minutes at 30s intervals)
    new_history = [metrics | history]
    Enum.take(new_history, 100)
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :mcp, :health, event],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end

  defp emit_health_telemetry(server_name, status, response_time_ms) do
    measurements = %{
      response_time_ms: response_time_ms || 0,
      timestamp: System.system_time(:millisecond)
    }

    metadata = %{
      server: server_name,
      status: status
    }

    :telemetry.execute(
      [:prismatic, :mcp, :health, :check_completed],
      measurements,
      metadata
    )
  end
end
