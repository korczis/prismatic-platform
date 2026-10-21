defmodule Prismatic.HealthMonitor do
  @moduledoc """
  Periodic health monitoring for registered applications.

  The HealthMonitor provides automated health checking with:
  - Configurable check intervals (default: 30 seconds)
  - Failure detection and notification
  - Health status aggregation across all applications
  - Recovery monitoring and alerting
  - Integration with telemetry and observability systems

  ## Architecture

  The health monitor uses a simple timer-based polling approach:
  1. Periodic timer triggers health check cycle
  2. All registered applications checked in parallel
  3. Results aggregated and status updated
  4. Changes broadcast via PubSub
  5. Telemetry events emitted for monitoring

  ## Health States

  - **:healthy** - Application functioning normally
  - **:degraded** - Application operational but suboptimal
  - **:unhealthy** - Application failing health checks
  - **:unknown** - Health status cannot be determined

  ## Failure Detection

  The monitor tracks:
  - Consecutive health check failures
  - Time since last successful check
  - Error patterns and frequency
  - Recovery time after failures

  After N consecutive failures (default: 3), application marked unhealthy
  and notifications sent to:
  - PubSub subscribers
  - Telemetry handlers
  - Blackboard (for agent awareness)
  - MCP coordination layer

  ## Example Usage

      # Start health monitor
      {:ok, pid} = HealthMonitor.start_link(check_interval: 30_000)

      # Get current health status for all applications
      {:ok, statuses} = HealthMonitor.get_health_status()

      # Get status for specific application
      {:ok, status} = HealthMonitor.get_health_status(:my_app)

      # Subscribe to health change notifications
      :ok = HealthMonitor.subscribe()

      # Manually trigger health check (for testing)
      :ok = HealthMonitor.trigger_health_check()

  ## PubSub Topics

  The monitor publishes to `"health_monitor"` topic:

      # Subscribe to health changes
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "health_monitor")

      # Receive health change events
      receive do
        {:health_changed, app_name, old_status, new_status, metadata} ->
          Logger.warning("\#{app_name} health: \#{old_status} -> \#{new_status}")
      end

  ## Telemetry Events

  The monitor emits these telemetry events:

      # Health check started
      [:prismatic, :health_monitor, :check, :start]
      %{system_time: ...}
      %{applications: [...]}

      # Health check completed
      [:prismatic, :health_monitor, :check, :stop]
      %{duration: ...}
      %{healthy: 5, degraded: 1, unhealthy: 0, total: 6}

      # Application health changed
      [:prismatic, :health_monitor, :status_change]
      %{system_time: ...}
      %{app: :my_app, old_status: :healthy, new_status: :degraded}

  ## Configuration

      config :prismatic, Prismatic.HealthMonitor,
        check_interval: 30_000,        # 30 seconds
        failure_threshold: 3,           # Mark unhealthy after 3 failures
        check_timeout: 5_000,           # Timeout individual checks at 5s
        parallel_checks: true,          # Check applications in parallel
        notify_on_change: true,         # Send notifications on status change
        include_metadata: true          # Include full metadata in notifications

  ## Performance Considerations

  - Health checks run in parallel using Task.async_stream
  - Individual checks timeout after 5 seconds (configurable)
  - Failed checks don't block other applications
  - Telemetry events are fire-and-forget
  - PubSub notifications are asynchronous

  ## Integration with ApplicationRegistry

  The HealthMonitor works closely with ApplicationRegistry:

      ApplicationRegistry
      ├── Registers applications
      ├── Stores health status in ETS
      └── Provides application list to HealthMonitor

      HealthMonitor
      ├── Retrieves registered applications
      ├── Calls health_check/0 on each
      ├── Updates status via ApplicationRegistry
      └── Triggers notifications

  ## Testing

  For testing, you can control the health monitor manually:

      # Start with longer interval for testing
      {:ok, _pid} = HealthMonitor.start_link(check_interval: :timer.minutes(5))

      # Trigger manual health checks
      :ok = HealthMonitor.trigger_health_check()

      # Subscribe to changes
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "health_monitor")

      # Verify health check ran
      assert_receive {:health_changed, _, _, _, _}, 1000
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:health_status_bounded,
    level: :L1,
    description: "Health status is bounded to :healthy, :degraded, :unhealthy",
    verification: :test
  )

  invariant(:check_interval_positive,
    level: :L1,
    description: "Health check interval is always positive",
    verification: :test
  )

  require Logger

  @default_check_interval :timer.seconds(30)
  @default_failure_threshold 3
  @default_check_timeout :timer.seconds(5)
  @pubsub_topic "health_monitor"

  defmodule State do
    @moduledoc false
    @enforce_keys [:check_interval, :failure_threshold, :check_timeout]
    defstruct [
      :check_interval,
      :failure_threshold,
      :check_timeout,
      :timer_ref,
      parallel_checks: true,
      notify_on_change: true,
      include_metadata: true,
      last_check: nil,
      check_count: 0
    ]

    @type t :: %__MODULE__{
            check_interval: pos_integer(),
            failure_threshold: pos_integer(),
            check_timeout: pos_integer(),
            timer_ref: reference() | nil,
            parallel_checks: boolean(),
            notify_on_change: boolean(),
            include_metadata: boolean(),
            last_check: DateTime.t() | nil,
            check_count: non_neg_integer()
          }
  end

  # Client API

  @doc """
  Starts the health monitor with optional configuration.

  ## Options

  - `:check_interval` - Milliseconds between health checks (default: 30_000)
  - `:failure_threshold` - Failures before marking unhealthy (default: 3)
  - `:check_timeout` - Timeout for individual checks (default: 5_000)
  - `:parallel_checks` - Check applications in parallel (default: true)
  - `:notify_on_change` - Send notifications on status change (default: true)
  - `:include_metadata` - Include metadata in notifications (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns aggregated health status for all applications.

  Returns map with counts: %{healthy: N, degraded: M, unhealthy: K}
  """
  @spec get_health_status() :: {:ok, map()} | {:error, term()}
  def get_health_status do
    GenServer.call(__MODULE__, :get_health_status, 30_000)
  end

  @doc """
  Returns health status for a specific application.

  Returns {:ok, status} or {:error, :not_found}
  """
  @spec get_health_status(atom()) :: {:ok, map()} | {:error, term()}
  def get_health_status(app_name) when is_atom(app_name) do
    GenServer.call(__MODULE__, {:get_health_status, app_name}, 30_000)
  end

  @doc """
  Subscribes to health change notifications via PubSub.

  Messages received:
  - {:health_changed, app_name, old_status, new_status, metadata}
  - {:health_check_complete, summary}
  """
  @spec subscribe() :: :ok
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)
  end

  @doc """
  Unsubscribes from health change notifications.
  """
  @spec unsubscribe() :: :ok
  def unsubscribe do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, @pubsub_topic)
  end

  @doc """
  Manually triggers a health check cycle (useful for testing).

  Returns :ok immediately, health check runs asynchronously.
  """
  @spec trigger_health_check() :: :ok
  def trigger_health_check do
    GenServer.cast(__MODULE__, :trigger_health_check)
  end

  @doc """
  Returns statistics about health monitoring activity.

  Includes: total checks, last check time, average check duration.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    GenServer.call(__MODULE__, :get_statistics, 30_000)
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    Process.flag(:trap_exit, true)

    state = %State{
      check_interval: Keyword.get(opts, :check_interval) || @default_check_interval,
      failure_threshold: Keyword.get(opts, :failure_threshold) || @default_failure_threshold,
      check_timeout: Keyword.get(opts, :check_timeout) || @default_check_timeout,
      parallel_checks: Keyword.get(opts, :parallel_checks, true),
      notify_on_change: Keyword.get(opts, :notify_on_change, true),
      include_metadata: Keyword.get(opts, :include_metadata, true)
    }

    # Schedule first health check
    timer_ref = schedule_health_check(state.check_interval)

    Logger.info("[HealthMonitor] Started with check interval: #{state.check_interval}ms")

    {:ok, %{state | timer_ref: timer_ref}}
  end

  @impl true
  def handle_call(:get_health_status, _from, state) do
    status = aggregate_health_status()
    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_health_status, app_name}, _from, state) do
    result =
      case Prismatic.ApplicationRegistry.get_application(app_name) do
        {:ok, app_data} ->
          {:ok, Map.get(app_data, :health_status, %{status: :unknown})}

        error ->
          error
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_statistics, _from, state) do
    stats = %{
      last_check: state.last_check,
      total_checks: state.check_count,
      check_interval_ms: state.check_interval,
      failure_threshold: state.failure_threshold
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast(:trigger_health_check, state) do
    # Cancel existing timer and run check immediately
    if state.timer_ref, do: Process.cancel_timer(state.timer_ref)

    send(self(), :perform_health_check)

    # Reschedule regular checks
    timer_ref = schedule_health_check(state.check_interval)

    {:noreply, %{state | timer_ref: timer_ref}}
  end

  # Catch-all: the only cast this server understands is :trigger_health_check.
  # Any other cast would raise FunctionClauseError and restart the monitor,
  # dropping its schedule and statistics.
  @impl true
  def handle_cast(request, state) do
    summary = inspect(request, limit: 10, printable_limit: 200)
    Logger.warning("[HealthMonitor] Unexpected cast ignored: #{summary}")

    {:noreply, state}
  end

  @impl true
  def handle_info(:perform_health_check, state) do
    # Run health checks
    new_state = perform_health_checks(state)

    # Schedule next check
    timer_ref = schedule_health_check(state.check_interval)

    {:noreply, %{new_state | timer_ref: timer_ref}}
  end

  # Catch-all: this process traps exits (init/1), so it can receive
  # {:EXIT, pid, reason} from a linked process, as well as a stray monitor
  # :DOWN or a message from a misconfigured caller. Without this clause any
  # such message raises FunctionClauseError and restarts the monitor.
  @impl true
  def handle_info(message, state) do
    summary = inspect(message, limit: 10, printable_limit: 200)
    Logger.warning("[HealthMonitor] Unexpected message ignored: #{summary}")

    {:noreply, state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  def terminate(reason, _state) do
    Logger.info("[HealthMonitor] Terminating: #{inspect(reason)}")
    :ok
  end

  # Private Functions

  defp schedule_health_check(interval) do
    Process.send_after(self(), :perform_health_check, interval)
  end

  defp perform_health_checks(state) do
    start_time = System.monotonic_time()

    emit_telemetry(:start, %{system_time: System.system_time()}, %{
      check_interval: state.check_interval
    })

    # Get all registered applications
    {:ok, applications} = Prismatic.ApplicationRegistry.list_applications()

    # Perform health checks (parallel or sequential)
    check_results =
      if state.parallel_checks do
        check_applications_parallel(applications, state.check_timeout)
      else
        check_applications_sequential(applications)
      end

    # Process results and update registry
    summary = process_health_results(check_results, state)

    # Calculate duration
    duration = System.monotonic_time() - start_time

    # Emit completion telemetry
    emit_telemetry(:stop, %{duration: duration}, summary)

    # Broadcast completion
    if state.notify_on_change do
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        @pubsub_topic,
        {:health_check_complete, summary}
      )
    end

    Logger.debug(
      "[HealthMonitor] Health check complete: " <>
        "healthy=#{summary.healthy}, degraded=#{summary.degraded}, " <>
        "unhealthy=#{summary.unhealthy}, duration=#{div(duration, 1_000_000)}ms"
    )

    %{
      state
      | last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        check_count: state.check_count + 1
    }
  end

  defp check_applications_parallel(applications, timeout) do
    applications
    |> Task.async_stream(
      fn {app_name, app_module} ->
        check_application_health(app_name, app_module, timeout)
      end,
      timeout: timeout + 1000,
      on_timeout: :kill_task,
      max_concurrency: System.schedulers_online() * 2
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:exit, reason} -> {:error, :timeout, reason}
    end)
  end

  defp check_applications_sequential(applications) do
    Enum.map(applications, fn {app_name, app_module} ->
      check_application_health(app_name, app_module, nil)
    end)
  end

  defp check_application_health(app_name, app_module, timeout) do
    result =
      if timeout do
        Task.await(Task.async(fn -> app_module.health_check() end), timeout)
      else
        app_module.health_check()
      end

    case result do
      {:ok, metadata} ->
        {:ok, app_name, metadata}

      {:error, reason} ->
        {:error, app_name, reason}

      invalid ->
        Logger.warning(
          "[HealthMonitor] Invalid health check result from #{app_name}: #{inspect(invalid)}"
        )

        {:error, app_name, :invalid_result}
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError, UndefinedFunctionError] ->
      Logger.error(
        "[HealthMonitor] Health check exception for #{app_name}: #{Exception.message(e)}"
      )

      {:error, app_name, {:exception, Exception.message(e)}}
  catch
    :exit, reason ->
      {:error, app_name, {:exit, reason}}
  end

  defp process_health_results(results, state) do
    results
    |> Enum.reduce(%{healthy: 0, degraded: 0, unhealthy: 0, total: 0}, fn
      {:ok, app_name, metadata}, acc ->
        health_status = Map.get(metadata, :status, :healthy)
        update_application_health(app_name, health_status, metadata, state)

        acc
        |> Map.update!(health_status, &(&1 + 1))
        |> Map.update!(:total, &(&1 + 1))

      {:error, app_name, reason}, acc ->
        handle_health_check_failure(app_name, reason, state)

        acc
        |> Map.update!(:unhealthy, &(&1 + 1))
        |> Map.update!(:total, &(&1 + 1))

      _other, acc ->
        Map.update!(acc, :total, &(&1 + 1))
    end)
  end

  defp update_application_health(app_name, health_status, metadata, state) do
    # Get previous health status
    {:ok, app_data} = Prismatic.ApplicationRegistry.get_application(app_name)
    previous_status = get_in(app_data, [:health_status, :status]) || :unknown

    # Update health in registry
    :ok =
      Prismatic.ApplicationRegistry.update_health(app_name, health_status, metadata)

    # Reset failure count on success
    if health_status == :healthy do
      :ok = Prismatic.ApplicationRegistry.reset_failure_count(app_name)
    end

    # Notify if status changed
    if state.notify_on_change and previous_status != health_status do
      notify_health_change(app_name, previous_status, health_status, metadata)
    end
  end

  defp handle_health_check_failure(app_name, reason, state) do
    Logger.warning("[HealthMonitor] Health check failed for #{app_name}: #{inspect(reason)}")

    # Increment failure count
    {:ok, failure_count} = Prismatic.ApplicationRegistry.increment_failure_count(app_name)

    # Mark unhealthy if threshold exceeded
    if failure_count >= state.failure_threshold do
      health_status = :unhealthy

      metadata = %{
        status: health_status,
        failure_count: failure_count,
        last_error: reason,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      :ok =
        Prismatic.ApplicationRegistry.update_health(app_name, health_status, metadata)

      # Get previous status
      {:ok, app_data} = Prismatic.ApplicationRegistry.get_application(app_name)
      previous_status = get_in(app_data, [:health_status, :status]) || :unknown

      # Notify if changed
      if state.notify_on_change and previous_status != health_status do
        notify_health_change(app_name, previous_status, health_status, metadata)
      end
    end
  end

  defp notify_health_change(app_name, old_status, new_status, metadata) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topic,
      {:health_changed, app_name, old_status, new_status, metadata}
    )

    emit_telemetry(:status_change, %{system_time: System.system_time()}, %{
      app: app_name,
      old_status: old_status,
      new_status: new_status,
      metadata: metadata
    })

    Logger.info("[HealthMonitor] #{app_name} health changed: #{old_status} -> #{new_status}")
  end

  defp aggregate_health_status do
    {:ok, applications} = Prismatic.ApplicationRegistry.list_applications()

    applications
    |> Enum.reduce(%{healthy: 0, degraded: 0, unhealthy: 0, unknown: 0, total: 0}, fn
      {app_name, _module}, acc ->
        status =
          case Prismatic.ApplicationRegistry.get_application(app_name) do
            {:ok, app_data} ->
              get_in(app_data, [:health_status, :status]) || :unknown

            _ ->
              :unknown
          end

        acc
        |> Map.update!(status, &(&1 + 1))
        |> Map.update!(:total, &(&1 + 1))
    end)
  end

  defp emit_telemetry(event_type, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :health_monitor, event_type],
      measurements,
      metadata
    )
  end
end
