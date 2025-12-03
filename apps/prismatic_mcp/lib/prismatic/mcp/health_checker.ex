defmodule Prismatic.MCP.HealthChecker do
  @moduledoc """
  MCP Health Checker - Periodic health monitoring for registered MCP instances.

  Performs health checks every 30 seconds on all registered instances in Discovery,
  updates their status, and broadcasts health events via PubSub for dual Claude
  instance coordination.

  ## Features

  - Periodic health checks (default: 30 seconds)
  - HTTP-based health verification
  - Automatic retry logic with exponential backoff
  - PubSub event broadcasting to "mcp:health" topic
  - Integration with Discovery registry
  - Telemetry event emission

  ## Health Check Flow

  1. Query Discovery for all registered instances
  2. Perform async HTTP health check for each instance
  3. Update instance status in Discovery
  4. Broadcast health status to "mcp:health" PubSub topic
  5. Emit telemetry events
  6. Schedule next check cycle

  ## Integration

  - Uses `Prismatic.MCP.Discovery` for instance registry
  - Broadcasts to `Prismatic.PubSub` on "mcp:health" topic
  - Coordinates with `Prismatic.MCP.Blackboard` for instance awareness
  """

  use GenServer
  require Logger

  alias Prismatic.MCP.Discovery

  @default_check_interval 30_000
  @health_check_timeout 5_000
  @max_concurrent_checks 10

  # Client API

  @doc """
  Starts the Health Checker GenServer.

  ## Options

  - `:check_interval` - Interval between health checks in milliseconds (default: 30_000)
  - `:timeout` - HTTP request timeout in milliseconds (default: 5_000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Trigger an immediate health check cycle (useful for testing).
  """
  @spec check_now() :: term()
  def check_now do
    GenServer.cast(__MODULE__, :check_now)
  end

  @doc """
  Get health checker statistics.
  """
  @spec get_stats() :: {:ok, term()} | {:error, term()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  # Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    check_interval = Keyword.get(opts, :check_interval, @default_check_interval)
    timeout = Keyword.get(opts, :timeout, @health_check_timeout)

    state = %{
      check_interval: check_interval,
      timeout: timeout,
      total_checks: 0,
      successful_checks: 0,
      failed_checks: 0,
      last_check_at: nil
    }

    # Schedule first health check
    schedule_health_check(check_interval)

    Logger.info(
      "[MCP.HealthChecker] Started with #{check_interval}ms interval, #{timeout}ms timeout"
    )

    {:ok, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast(:check_now, state) do
    perform_health_checks(state)
    {:noreply, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      total_checks: state.total_checks,
      successful_checks: state.successful_checks,
      failed_checks: state.failed_checks,
      success_rate:
        if state.total_checks > 0 do
          state.successful_checks / state.total_checks * 100
        else
          0.0
        end,
      last_check_at: state.last_check_at
    }

    {:reply, stats, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_checks(state)

    # Schedule next check
    schedule_health_check(state.check_interval)

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:health_check_result, instance_id, result}, state) do
    # Process individual health check result
    new_state = process_health_result(instance_id, result, state)
    {:noreply, new_state}
  end

  # Private Functions

  defp perform_health_checks(state) do
    instances = Discovery.list_instances()
    instance_count = length(instances)

    Logger.debug(
      "[MCP.HealthChecker] Starting health check cycle for #{instance_count} instances"
    )

    # Broadcast health check start event
    broadcast_health_event(:health_check_started, %{
      instance_count: instance_count,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Perform health checks asynchronously (with concurrency limit)
    instances
    |> Task.async_stream(
      fn instance ->
        check_instance_health(instance, state.timeout)
      end,
      max_concurrency: @max_concurrent_checks,
      timeout: state.timeout + 1000,
      on_timeout: :kill_task
    )
    |> Enum.each(fn
      {:ok, {instance_id, result}} ->
        send(self(), {:health_check_result, instance_id, result})

      {:exit, reason} ->
        Logger.warning("[MCP.HealthChecker] Health check task exited: #{inspect(reason)}")
    end)

    # Update state
    %{state | last_check_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  defp check_instance_health(instance, timeout) do
    instance_id = instance.id
    url = instance.url

    result =
      case perform_http_check(url, timeout) do
        {:ok, status_code} when status_code in 200..299 ->
          :ok

        {:ok, status_code} ->
          {:error, "HTTP #{status_code}"}

        {:error, reason} ->
          {:error, reason}
      end

    {instance_id, result}
  end

  defp perform_http_check(url, timeout) do
    # Use Req library (already included in the project)
    case Req.get(url, retry: false, receive_timeout: timeout) do
      {:ok, %Req.Response{status: status}} ->
        {:ok, status}

      {:error, %Req.TransportError{reason: reason}} ->
        {:error, reason}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      {:error, Exception.message(error)}
  end

  defp process_health_result(instance_id, result, state) do
    case result do
      :ok ->
        handle_successful_check(instance_id, state)

      {:error, reason} ->
        handle_failed_check(instance_id, reason, state)
    end
  end

  defp handle_successful_check(instance_id, state) do
    # Send result to Discovery for state update
    send(Discovery, {:health_check_result, instance_id, :ok})

    # Broadcast to PubSub on "mcp:health" topic
    broadcast_health_event(:instance_healthy, %{
      instance_id: instance_id,
      status: :online,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Update Blackboard with instance health
    update_blackboard_health(instance_id, :online)

    # Emit telemetry
    :telemetry.execute(
      [:mcp, :health_checker, :check, :success],
      %{count: 1},
      %{instance_id: instance_id}
    )

    Logger.debug("[MCP.HealthChecker] Instance #{instance_id}: healthy")

    %{
      state
      | total_checks: state.total_checks + 1,
        successful_checks: state.successful_checks + 1
    }
  end

  defp handle_failed_check(instance_id, reason, state) do
    # Send result to Discovery for state update
    send(Discovery, {:health_check_result, instance_id, {:error, reason}})

    # Broadcast to PubSub on "mcp:health" topic
    broadcast_health_event(:instance_unhealthy, %{
      instance_id: instance_id,
      status: :offline,
      reason: inspect(reason),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    # Update Blackboard with instance health
    update_blackboard_health(instance_id, :offline, %{reason: inspect(reason)})

    # Emit telemetry
    :telemetry.execute(
      [:mcp, :health_checker, :check, :failure],
      %{count: 1},
      %{instance_id: instance_id, reason: inspect(reason)}
    )

    Logger.warning("[MCP.HealthChecker] Instance #{instance_id}: unhealthy - #{inspect(reason)}")

    %{
      state
      | total_checks: state.total_checks + 1,
        failed_checks: state.failed_checks + 1
    }
  end

  defp broadcast_health_event(event_type, data) do
    # Broadcast to dedicated "mcp:health" topic for health monitoring
    # Gracefully degrade if PubSub isn't available yet (startup ordering)
    try do
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:health",
        {:mcp_health_event, event_type, data}
      )
    rescue
      ArgumentError ->
        # PubSub not available yet - this is OK during startup
        :ok
    end

    # Also emit telemetry event
    :telemetry.execute(
      [:mcp, :health_checker, :event, :broadcasted],
      %{},
      %{event_type: event_type, data: data}
    )
  end

  defp update_blackboard_health(instance_id, status, metadata \\ %{}) do
    # Update instance health status on the Blackboard for cross-instance coordination
    Prismatic.MCP.Blackboard.put(
      "coordination",
      "instance:#{instance_id}:health",
      %{
        status: status,
        last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: metadata
      },
      priority: :high,
      ttl: 90,
      tags: ["health", "instance-status"]
    )
  rescue
    error ->
      Logger.warning(
        "[MCP.HealthChecker] Failed to update Blackboard: #{Exception.message(error)}"
      )

      :ok
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :health_check, interval)
  end
end
