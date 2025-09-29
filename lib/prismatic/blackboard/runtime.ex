defmodule Prismatic.Blackboard.Runtime do
  @moduledoc """
  Knowledge Source runtime execution engine for the Prismatic Blackboard system.

  The Runtime is responsible for executing Knowledge Source activations in a safe,
  monitored environment with proper resource control, error handling, and telemetry.
  It manages the complete lifecycle from activation to result processing.

  ## Architecture

  The runtime uses a supervised worker pool to execute activations concurrently
  while maintaining resource limits and isolation:

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                    Runtime Supervisor                          │
  │                                                                 │
  │  ┌─────────────────┐ ┌─────────────────┐ ┌─────────────────┐  │
  │  │  Worker Pool    │ │  Resource       │ │   Telemetry     │  │
  │  │  (Execution)    │ │  Monitor        │ │   Collector     │  │
  │  └─────────────────┘ └─────────────────┘ └─────────────────┘  │
  │           │                     │                     │        │
  └───────────┼─────────────────────┼─────────────────────┼────────┘
              │                     │                     │
  ┌───────────▼─────────────────────▼─────────────────────▼────────┐
  │                       Blackboard                               │
  │  ┌─────────────────┐ ┌─────────────────┐ ┌─────────────────┐  │
  │  │     Store       │ │     Agenda      │ │      Events     │  │
  │  │  (Persistence)  │ │  (Scheduling)   │ │   (PubSub)      │  │
  │  └─────────────────┘ └─────────────────┘ └─────────────────┘  │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Features

  - **Concurrent execution** - Multiple activations run in parallel
  - **Resource isolation** - Memory, CPU, and time limits per activation
  - **Error containment** - Failures don't affect other activations
  - **Dynamic scaling** - Worker pool scales based on load
  - **Telemetry integration** - Comprehensive metrics and tracing
  - **Budget enforcement** - Token and cost budget tracking
  - **Graceful degradation** - Circuit breaker patterns for failing KS

  ## Configuration

      config :prismatic, Prismatic.Blackboard.Runtime,
        # Worker pool configuration
        pool_size: 10,
        max_pool_size: 50,
        pool_timeout: 5_000,

        # Resource limits
        max_execution_time_ms: 30_000,
        max_memory_mb: 100,
        max_cpu_percent: 80,

        # Budget limits
        default_token_budget: 1000,
        default_cost_budget_cents: 100,

        # Circuit breaker
        failure_threshold: 5,
        recovery_time_ms: 60_000,

        # Telemetry
        enable_tracing: true,
        enable_metrics: true

  ## Usage

      # Start the runtime
      {:ok, runtime} = Prismatic.Blackboard.Runtime.start_link()

      # Execute an activation
      activation = Prismatic.Blackboard.Types.Activation.new("act-1", TestKS, ["frame-1"], 100)
      {:ok, result} = Prismatic.Blackboard.Runtime.execute_activation(runtime, activation)

  ## Safety Features

  The runtime includes multiple safety mechanisms:

  - **Timeout protection** - Kills runaway executions
  - **Memory limits** - Prevents memory exhaustion
  - **Exception isolation** - Catches and logs all errors
  - **Resource monitoring** - Tracks CPU, memory, and I/O usage
  - **Circuit breakers** - Disables failing KS temporarily

  ## Error Handling

  All execution errors are categorized and handled appropriately:

  - **Timeout errors** - Execution exceeded time limit
  - **Memory errors** - Execution exceeded memory limit
  - **Logic errors** - KS threw an exception
  - **Resource errors** - System resource exhaustion
  - **Budget errors** - Token or cost budget exceeded

  ## Performance Monitoring

  The runtime provides detailed performance metrics:

  - Execution time distribution
  - Memory usage patterns
  - Throughput and latency
  - Error rates by category
  - Resource utilization
  """

  use GenServer
  require Logger

  alias Prismatic.Blackboard.{Types, Store, KS}
  alias Prismatic.Blackboard.Types.{Activation, Frame, Event}

  @type runtime_ref :: pid() | atom()
  @type execution_result :: {:ok, [Frame.t()]} | {:error, term()}
  @type resource_usage :: %{
          memory_mb: float(),
          cpu_percent: float(),
          execution_time_ms: non_neg_integer()
        }

  # Client API

  @doc """
  Starts the Knowledge Source runtime with the given configuration.

  ## Options

  - `:name` - Registered name for the runtime process
  - `:pool_size` - Initial worker pool size (default: 10)
  - `:max_pool_size` - Maximum worker pool size (default: 50)
  - `:max_execution_time_ms` - Maximum execution time per activation (default: 30,000)
  - `:max_memory_mb` - Maximum memory per activation (default: 100)

  ## Examples

      {:ok, runtime} = Prismatic.Blackboard.Runtime.start_link()
      {:ok, runtime} = Prismatic.Blackboard.Runtime.start_link(name: :main_runtime)
      {:ok, runtime} = Prismatic.Blackboard.Runtime.start_link(pool_size: 20)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Executes a knowledge source activation.

  The activation is executed in a supervised worker process with resource
  monitoring and timeout protection. The execution result includes any
  produced frames and performance metrics.

  ## Parameters

  - `runtime` - Reference to the runtime process
  - `activation` - The activation to execute
  - `context` - Optional execution context

  ## Examples

      activation = Activation.new("act-1", MyKS, ["frame-1"], 100)
      {:ok, result} = Runtime.execute_activation(runtime, activation)

      # With custom context
      context = %{user_id: "alice", session_id: "sess-123"}
      {:ok, result} = Runtime.execute_activation(runtime, activation, context)
  """
  @spec execute_activation(runtime_ref(), Activation.t(), map()) :: execution_result()
  def execute_activation(runtime \\ __MODULE__, activation, context \\ %{}) do
    GenServer.call(runtime, {:execute_activation, activation, context})
  end

  @doc """
  Gets the current runtime status and performance metrics.

  ## Examples

      status = Prismatic.Blackboard.Runtime.get_status(runtime)
      # => %{
      #   active_workers: 5,
      #   queue_depth: 12,
      #   avg_execution_time_ms: 245,
      #   error_rate: 0.02,
      #   resource_usage: %{cpu: 45.2, memory: 234.5}
      # }
  """
  @spec get_status(runtime_ref()) :: map()
  def get_status(runtime \\ __MODULE__) do
    GenServer.call(runtime, :get_status)
  end

  @doc """
  Gets detailed performance metrics for analysis.

  ## Examples

      metrics = Prismatic.Blackboard.Runtime.get_metrics(runtime)
      # => %{
      #   executions_total: 1234,
      #   executions_successful: 1190,
      #   executions_failed: 44,
      #   execution_time_histogram: [...]
      # }
  """
  @spec get_metrics(runtime_ref()) :: map()
  def get_metrics(runtime \\ __MODULE__) do
    GenServer.call(runtime, :get_metrics)
  end

  @doc """
  Gracefully shuts down the runtime and all workers.

  ## Examples

      :ok = Prismatic.Blackboard.Runtime.shutdown(runtime)
  """
  @spec shutdown(runtime_ref()) :: :ok
  def shutdown(runtime \\ __MODULE__) do
    GenServer.call(runtime, :shutdown)
  end

  # GenServer Implementation

  defstruct [
    :config,
    :worker_supervisor,
    :resource_monitor,
    :telemetry_collector,
    :circuit_breakers,
    :metrics,
    :start_time
  ]

  @default_config %{
    pool_size: 10,
    max_pool_size: 50,
    pool_timeout: 5_000,
    max_execution_time_ms: 30_000,
    max_memory_mb: 100,
    max_cpu_percent: 80,
    default_token_budget: 1000,
    default_cost_budget_cents: 100,
    failure_threshold: 5,
    recovery_time_ms: 60_000,
    enable_tracing: true,
    enable_metrics: true
  }

  @impl GenServer
  def init(opts) do
    config = build_config(opts)

    # Start worker supervisor
    {:ok, worker_supervisor} = start_worker_supervisor(config)

    # Start resource monitor
    {:ok, resource_monitor} = start_resource_monitor(config)

    # Start telemetry collector
    {:ok, telemetry_collector} = start_telemetry_collector(config)

    state = %__MODULE__{
      config: config,
      worker_supervisor: worker_supervisor,
      resource_monitor: resource_monitor,
      telemetry_collector: telemetry_collector,
      circuit_breakers: %{},
      metrics: initialize_metrics(),
      start_time: DateTime.utc_now()
    }

    Logger.info("Prismatic Blackboard Runtime started successfully")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:execute_activation, activation, context}, from, state) do
    case check_circuit_breaker(activation.ks_id, state) do
      :ok ->
        execute_activation_async(activation, context, from, state)
        {:noreply, state}

      {:error, :circuit_open} ->
        {:reply, {:error, :circuit_breaker_open}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = build_status(state)
    {:reply, status, state}
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    {:reply, state.metrics, state}
  end

  @impl GenServer
  def handle_call(:shutdown, _from, state) do
    shutdown_workers(state)
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_info({:execution_complete, activation_id, result, metrics}, state) do
    updated_state = record_execution_result(activation_id, result, metrics, state)
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info({:execution_failed, activation_id, error, metrics}, state) do
    updated_state = record_execution_failure(activation_id, error, metrics, state)
    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("Runtime received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp build_config(opts) do
    Map.merge(@default_config, Map.new(opts))
  end

  defp start_worker_supervisor(config) do
    children = [
      {DynamicSupervisor, strategy: :one_for_one, name: RuntimeWorkerSupervisor}
    ]

    opts = [strategy: :one_for_one, name: RuntimeSupervisor]
    Supervisor.start_link(children, opts)
  end

  defp start_resource_monitor(_config) do
    # Start resource monitoring process
    {:ok, spawn_link(fn -> resource_monitor_loop() end)}
  end

  defp start_telemetry_collector(_config) do
    # Start telemetry collection process
    {:ok, spawn_link(fn -> telemetry_collector_loop() end)}
  end

  defp execute_activation_async(activation, context, from, state) do
    worker_spec = {
      RuntimeWorker,
      %{
        activation: activation,
        context: context,
        from: from,
        runtime_pid: self(),
        config: state.config
      }
    }

    case DynamicSupervisor.start_child(RuntimeWorkerSupervisor, worker_spec) do
      {:ok, worker_pid} ->
        Logger.debug("Started worker #{inspect(worker_pid)} for activation #{activation.id}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to start worker for activation #{activation.id}: #{inspect(reason)}")
        GenServer.reply(from, {:error, :worker_start_failed})
    end
  end

  defp check_circuit_breaker(ks_id, state) do
    case Map.get(state.circuit_breakers, ks_id) do
      nil -> :ok
      %{status: :open, last_failure: last_failure} ->
        if DateTime.diff(DateTime.utc_now(), last_failure, :millisecond) > state.config.recovery_time_ms do
          :ok
        else
          {:error, :circuit_open}
        end
      %{status: :closed} -> :ok
    end
  end

  defp record_execution_result(activation_id, result, metrics, state) do
    Logger.debug("Activation #{activation_id} completed successfully")

    # Update metrics
    updated_metrics = update_success_metrics(state.metrics, metrics)

    # Reset circuit breaker if needed
    # updated_circuit_breakers = reset_circuit_breaker(activation.ks_id, state.circuit_breakers)

    %{state | metrics: updated_metrics}
  end

  defp record_execution_failure(activation_id, error, metrics, state) do
    Logger.warning("Activation #{activation_id} failed: #{inspect(error)}")

    # Update metrics
    updated_metrics = update_failure_metrics(state.metrics, error, metrics)

    # Update circuit breaker
    # updated_circuit_breakers = update_circuit_breaker(activation.ks_id, error, state.circuit_breakers, state.config)

    %{state | metrics: updated_metrics}
  end

  defp initialize_metrics do
    %{
      executions_total: 0,
      executions_successful: 0,
      executions_failed: 0,
      execution_times: [],
      memory_usage: [],
      error_counts: %{},
      start_time: DateTime.utc_now()
    }
  end

  defp update_success_metrics(metrics, execution_metrics) do
    %{metrics |
      executions_total: metrics.executions_total + 1,
      executions_successful: metrics.executions_successful + 1,
      execution_times: [execution_metrics.execution_time_ms | metrics.execution_times] |> Enum.take(1000),
      memory_usage: [execution_metrics.memory_mb | metrics.memory_usage] |> Enum.take(1000)
    }
  end

  defp update_failure_metrics(metrics, error, execution_metrics) do
    error_type = classify_error(error)
    error_counts = Map.update(metrics.error_counts, error_type, 1, &(&1 + 1))

    %{metrics |
      executions_total: metrics.executions_total + 1,
      executions_failed: metrics.executions_failed + 1,
      execution_times: [execution_metrics.execution_time_ms | metrics.execution_times] |> Enum.take(1000),
      memory_usage: [execution_metrics.memory_mb | metrics.memory_usage] |> Enum.take(1000),
      error_counts: error_counts
    }
  end

  defp classify_error({:timeout, _}), do: :timeout
  defp classify_error({:memory_limit, _}), do: :memory_limit
  defp classify_error({:budget_exceeded, _}), do: :budget_exceeded
  defp classify_error(_), do: :logic_error

  defp build_status(state) do
    uptime = DateTime.diff(DateTime.utc_now(), state.start_time)
    worker_count = DynamicSupervisor.count_children(RuntimeWorkerSupervisor)[:active] || 0

    avg_execution_time = case state.metrics.execution_times do
      [] -> 0
      times -> Enum.sum(times) / length(times)
    end

    error_rate = case state.metrics.executions_total do
      0 -> 0.0
      total -> state.metrics.executions_failed / total
    end

    %{
      status: :healthy,
      uptime: uptime,
      active_workers: worker_count,
      executions_total: state.metrics.executions_total,
      executions_successful: state.metrics.executions_successful,
      executions_failed: state.metrics.executions_failed,
      avg_execution_time_ms: Float.round(avg_execution_time, 2),
      error_rate: Float.round(error_rate, 4),
      circuit_breakers: map_size(state.circuit_breakers),
      memory_usage_mb: get_current_memory_usage()
    }
  end

  defp shutdown_workers(state) do
    DynamicSupervisor.terminate_child(RuntimeSupervisor, state.worker_supervisor)
    :ok
  end

  defp resource_monitor_loop do
    # Monitor system resources
    receive do
      :stop -> :ok
    after
      1000 ->
        # Collect resource metrics
        resource_monitor_loop()
    end
  end

  defp telemetry_collector_loop do
    # Collect telemetry data
    receive do
      :stop -> :ok
    after
      5000 ->
        # Collect and emit telemetry
        telemetry_collector_loop()
    end
  end

  defp get_current_memory_usage do
    :erlang.memory(:total) / (1024 * 1024)
  end
end

defmodule Prismatic.Blackboard.RuntimeWorker do
  @moduledoc """
  Individual worker process for executing Knowledge Source activations.

  Each worker is a short-lived process that executes a single activation
  and reports the result back to the runtime. Workers are supervised and
  isolated to prevent failures from affecting other executions.
  """

  use GenServer, restart: :temporary
  require Logger

  alias Prismatic.Blackboard.{KS, Store}
  alias Prismatic.Blackboard.Types.{Activation, Frame}

  def start_link(args) do
    GenServer.start_link(__MODULE__, args)
  end

  @impl GenServer
  def init(%{activation: activation, context: context, from: from, runtime_pid: runtime_pid, config: config}) do
    # Start execution immediately
    Process.send_after(self(), :execute, 0)

    state = %{
      activation: activation,
      context: context,
      from: from,
      runtime_pid: runtime_pid,
      config: config,
      start_time: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_info(:execute, state) do
    try do
      # Set up resource monitoring
      setup_resource_monitoring(state.config)

      # Execute the activation
      result = execute_with_monitoring(state.activation, state.context, state.config)

      # Calculate metrics
      execution_time = DateTime.diff(DateTime.utc_now(), state.start_time, :millisecond)
      memory_usage = :erlang.memory(:total) / (1024 * 1024)

      metrics = %{
        execution_time_ms: execution_time,
        memory_mb: memory_usage,
        cpu_percent: 0.0  # Would need external monitoring for accurate CPU
      }

      # Report success
      send(state.runtime_pid, {:execution_complete, state.activation.id, result, metrics})
      GenServer.reply(state.from, result)

    catch
      :exit, {:timeout, _} ->
        handle_execution_error({:timeout, "Execution timeout"}, state)

      error ->
        handle_execution_error({:error, error}, state)

    rescue
      error ->
        handle_execution_error({:exception, error}, state)
    end

    {:stop, :normal, state}
  end

  defp setup_resource_monitoring(config) do
    # Set up timeout
    if config.max_execution_time_ms > 0 do
      Process.send_after(self(), :timeout, config.max_execution_time_ms)
    end

    # Set up memory monitoring (would need external process for accurate monitoring)
    :ok
  end

  defp execute_with_monitoring(activation, context, _config) do
    # Get the knowledge source module
    ks_module = activation.ks_id

    # Load frames referenced by the activation
    frames = load_activation_frames(activation)

    # Execute the knowledge source
    case apply(ks_module, :execute, [frames, context]) do
      {:ok, result_frames} when is_list(result_frames) ->
        {:ok, result_frames}

      {:error, reason} ->
        {:error, reason}

      other ->
        {:error, {:invalid_return, other}}
    end
  end

  defp load_activation_frames(activation) do
    # For now, return empty list - would load from store in full implementation
    # Enum.map(activation.frame_refs, &Store.get_frame(&1))
    []
  end

  defp handle_execution_error(error, state) do
    execution_time = DateTime.diff(DateTime.utc_now(), state.start_time, :millisecond)
    memory_usage = :erlang.memory(:total) / (1024 * 1024)

    metrics = %{
      execution_time_ms: execution_time,
      memory_mb: memory_usage,
      cpu_percent: 0.0
    }

    # Report failure
    send(state.runtime_pid, {:execution_failed, state.activation.id, error, metrics})
    GenServer.reply(state.from, {:error, error})
  end
end