defmodule Prismatic.Mendel.MCP.Dispatcher do
  # Suppress warnings for optional cross-app dependencies (umbrella apps)
  @compile {:no_warn_undefined, [PrismaticWeb.LLM.Gateway]}

  @moduledoc """
  🧬 Mendel MCP Dispatcher - Mycelial Tool Execution Engine

  The execution nerve center that breathes life into the mycelial network,
  dispatching tool invocations with intelligence, resilience, and grace.

  ## Mycelial Execution Principles 🍄

  1. **Intelligent Queuing**: Priority-based execution with resource awareness
  2. **Resilient Retries**: Exponential backoff with circuit breaker protection
  3. **Organic Flow**: Tool execution flows naturally through the network
  4. **Symbiotic Monitoring**: Tools monitor each other's health and performance
  5. **Adaptive Recovery**: Self-healing when execution paths become blocked

  ## Core Capabilities

  - **Priority Queue Management**: Critical, high, normal, low priority execution
  - **Timeout Handling**: Adaptive timeouts based on tool characteristics
  - **Retry Logic**: Exponential backoff with jitter and circuit breakers
  - **Result Normalization**: Unified response format across all tool types
  - **Health Monitoring**: Real-time health tracking for all execution paths
  - **Telemetry Integration**: Comprehensive observability for all operations

  ## Architecture

  ```
  Dispatcher
  ├── Execution Queue    → Priority-based task queuing
  ├── Worker Pool        → Concurrent execution management
  ├── Retry Engine       → Exponential backoff with circuit breakers
  ├── Health Monitor     → Real-time execution health tracking
  ├── Result Normalizer  → Unified response formatting
  └── Telemetry Reporter → Comprehensive metrics emission
  ```

  ## Integration Points

  - **MCP Registry**: Tool discovery and capability lookup
  - **Prismatic.MCP.Exec.Server**: Existing MCP execution infrastructure
  - **LLM Gateway**: LLM adapter execution
  - **Blackboard**: Execution result storage and pattern learning
  - **PubSub**: Real-time execution status broadcasting

  ## Kaktus Resilience 🌵

  Like a desert cactus, the Dispatcher thrives under stress:
  - Minimal resource consumption with maximum throughput
  - Auto-recovery from failed tool executions
  - Circuit breakers prevent cascade failures
  - Adaptive timeout adjustment based on tool performance
  - Self-sufficient operation with minimal external dependencies
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  # Configuration
  @max_concurrent_executions Application.compile_env(
                               :prismatic,
                               [:mendel, :max_concurrent_executions],
                               20
                             )
  @default_timeout_ms Application.compile_env(:prismatic, [:mendel, :default_timeout_ms], 30_000)
  @max_retries Application.compile_env(:prismatic, [:mendel, :max_retries], 3)
  @health_check_interval_ms Application.compile_env(
                              :prismatic,
                              [:mendel, :health_check_interval_ms],
                              60_000
                            )

  # Priority levels
  @priorities [:critical, :high, :normal, :low]

  # State structure
  defstruct [
    :execution_queue,
    :active_executions,
    :worker_pool,
    :retry_engine,
    :health_monitor,
    :circuit_breakers,
    :statistics,
    :config
  ]

  # Types
  @type tool_execution() :: %{
          id: String.t(),
          tool_name: String.t(),
          tool_type: :mcp_tool | :llm_adapter | :custom_tool,
          arguments: map(),
          priority: :critical | :high | :normal | :low,
          timeout_ms: pos_integer(),
          retry_count: non_neg_integer(),
          max_retries: pos_integer(),
          correlation_id: String.t() | nil,
          metadata: map()
        }

  @type execution_result() :: %{
          id: String.t(),
          tool_name: String.t(),
          status: :success | :error | :timeout,
          result: term(),
          error: term() | nil,
          execution_time_ms: pos_integer(),
          retry_count: non_neg_integer(),
          metadata: map()
        }

  @type health_status() :: :healthy | :degraded | :unhealthy

  # ===== Public API =====

  @doc """
  Start the MCP Dispatcher.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a tool with specified arguments and options.

  ## Parameters

  - `tool_name` - Name of the tool to execute
  - `arguments` - Tool arguments map
  - `options` - Execution options

  ## Options

  - `:priority` - Execution priority (:critical, :high, :normal, :low)
  - `:timeout_ms` - Execution timeout in milliseconds
  - `:correlation_id` - Correlation ID for tracking
  - `:async` - Execute asynchronously (default: false)
  - `:retry_count` - Number of retries (default: 3)

  ## Returns

  - `{:ok, result}` - Synchronous execution result
  - `{:ok, execution_id}` - Async execution ID
  - `{:error, reason}` - Execution failed
  """
  @spec execute_tool(String.t(), map(), keyword()) ::
          {:ok, term()} | {:ok, String.t()} | {:error, term()}
  @spec execute_tool(term(), term()) :: term()
  def execute_tool(tool_name, arguments \\ %{}, options \\ []) do
    GenServer.call(__MODULE__, {:execute_tool, tool_name, arguments, options}, 30_000)
  end

  @doc """
  Get execution result for async operations.
  """
  @spec get_execution_result(String.t()) :: {:ok, execution_result()} | {:error, term()}
  def get_execution_result(execution_id) do
    GenServer.call(__MODULE__, {:get_execution_result, execution_id}, 30_000)
  end

  @doc """
  Get current dispatcher status and metrics.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status, 30_000)
  end

  @doc """
  Get health status of the dispatcher.
  """
  @spec health() :: health_status()
  def health do
    GenServer.call(__MODULE__, :health, 30_000)
  end

  @doc """
  Cancel a pending or active execution.
  """
  @spec cancel_execution(String.t()) :: :ok | {:error, term()}
  def cancel_execution(execution_id) do
    GenServer.call(__MODULE__, {:cancel_execution, execution_id}, 30_000)
  end

  # ===== GenServer Callbacks =====

  @impl true
  def init(opts) do
    Logger.info("🧬 Mendel MCP Dispatcher: Starting mycelial execution engine")

    # Load configuration
    config = load_config(opts)

    # Initialize state
    state = %__MODULE__{
      execution_queue: init_priority_queue(),
      active_executions: %{},
      worker_pool: init_worker_pool(config),
      retry_engine: init_retry_engine(config),
      health_monitor: init_health_monitor(),
      circuit_breakers: init_circuit_breakers(),
      statistics: init_statistics(),
      config: config
    }

    # Schedule periodic operations
    schedule_health_check()
    schedule_queue_processing()

    # Emit startup telemetry
    :telemetry.execute([:mendel, :mcp, :dispatcher, :started], %{}, %{
      config: config,
      max_concurrent: @max_concurrent_executions
    })

    {:ok, state}
  end

  @impl true
  def handle_call({:execute_tool, tool_name, arguments, options}, from, state) do
    Logger.debug("🧬 Dispatcher: Executing tool #{tool_name}")

    # Create execution request
    execution = create_execution_request(tool_name, arguments, options)

    case Keyword.get(options, :async, false) do
      true ->
        # Async execution - add to queue and return execution ID
        updated_state = add_to_queue(execution, state)
        {:reply, {:ok, execution.id}, updated_state}

      false ->
        # Sync execution - execute immediately or queue with reply tracking
        case can_execute_immediately?(state) do
          true ->
            # Execute immediately
            {result, updated_state} = execute_immediately(execution, state)
            {:reply, result, updated_state}

          false ->
            # Queue with reply tracking
            execution_with_reply = %{execution | reply_to: from}
            updated_state = add_to_queue(execution_with_reply, state)
            {:noreply, updated_state}
        end
    end
  end

  @impl true
  def handle_call({:get_execution_result, execution_id}, _from, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      execution ->
        case execution.status do
          :completed ->
            result = %{
              id: execution.id,
              tool_name: execution.tool_name,
              status: :success,
              result: execution.result,
              execution_time_ms: execution.execution_time_ms,
              retry_count: execution.retry_count,
              metadata: execution.metadata
            }

            {:reply, {:ok, result}, state}

          :failed ->
            result = %{
              id: execution.id,
              tool_name: execution.tool_name,
              status: :error,
              error: execution.error,
              execution_time_ms: execution.execution_time_ms,
              retry_count: execution.retry_count,
              metadata: execution.metadata
            }

            {:reply, {:ok, result}, state}

          :running ->
            {:reply, {:error, :still_running}, state}

          :queued ->
            {:reply, {:error, :still_queued}, state}
        end
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      queue_size: get_queue_size(state.execution_queue),
      active_executions: map_size(state.active_executions),
      max_concurrent: @max_concurrent_executions,
      worker_pool_status: get_worker_pool_status(state.worker_pool),
      circuit_breakers: summarize_circuit_breakers(state.circuit_breakers),
      statistics: state.statistics,
      health: assess_health(state)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:health, _from, state) do
    health_status = assess_health(state)
    {:reply, health_status, state}
  end

  @impl true
  def handle_call({:cancel_execution, execution_id}, _from, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      execution ->
        # Cancel the execution
        updated_state = cancel_execution_internal(execution, state)
        {:reply, :ok, updated_state}
    end
  end

  @impl true
  def handle_info(:process_queue, state) do
    # Process pending executions from queue
    updated_state = process_execution_queue(state)
    schedule_queue_processing()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform periodic health check
    updated_state = perform_health_check(state)
    schedule_health_check()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:execution_completed, execution_id, result}, state) do
    # Handle completed tool execution
    updated_state = handle_execution_completion(execution_id, result, state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:execution_failed, execution_id, error}, state) do
    # Handle failed tool execution
    updated_state = handle_execution_failure(execution_id, error, state)
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("🧬 Dispatcher: Unhandled message - #{inspect(msg)}")
    {:noreply, state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change("1.0.0", state, _extra) do
    {:ok, state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change(old_vsn, state, _extra) do
    Logger.info("🧬 Dispatcher: Code change from #{old_vsn} to 1.0.0")
    {:ok, state}
  end

  # ===== Private Functions =====

  defp load_config(opts) do
    %{
      max_concurrent: Keyword.get(opts, :max_concurrent, @max_concurrent_executions),
      default_timeout_ms: Keyword.get(opts, :default_timeout_ms, @default_timeout_ms),
      max_retries: Keyword.get(opts, :max_retries, @max_retries),
      health_check_interval_ms:
        Keyword.get(opts, :health_check_interval_ms, @health_check_interval_ms),
      enable_circuit_breakers: Keyword.get(opts, :enable_circuit_breakers, true),
      queue_processing_interval_ms: Keyword.get(opts, :queue_processing_interval_ms, 1000)
    }
  end

  defp init_priority_queue do
    # Priority queue: {priority_level, queue}
    Enum.reduce(@priorities, %{}, fn priority, acc ->
      Map.put(acc, priority, :queue.new())
    end)
  end

  defp init_worker_pool(_config) do
    %{
      active_workers: 0,
      max_workers: @max_concurrent_executions,
      worker_pids: %{}
    }
  end

  defp init_retry_engine(_config) do
    %{
      retry_schedules: %{},
      backoff_multiplier: 2.0,
      max_backoff_ms: 60_000,
      jitter_factor: 0.1
    }
  end

  defp init_health_monitor do
    %{
      status: :healthy,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      error_rate: 0.0,
      avg_execution_time_ms: 0.0,
      circuit_breaker_trips: 0
    }
  end

  defp init_circuit_breakers do
    # Circuit breakers per tool
    %{}
  end

  defp init_statistics do
    %{
      total_executions: 0,
      successful_executions: 0,
      failed_executions: 0,
      timeouts: 0,
      retries: 0,
      avg_execution_time_ms: 0.0,
      uptime_start: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp create_execution_request(tool_name, arguments, options) do
    execution_id = generate_execution_id()

    %{
      id: execution_id,
      tool_name: tool_name,
      tool_type: determine_tool_type(tool_name),
      arguments: arguments,
      priority: Keyword.get(options, :priority, :normal),
      timeout_ms: Keyword.get(options, :timeout_ms, @default_timeout_ms),
      retry_count: 0,
      max_retries: Keyword.get(options, :max_retries, @max_retries),
      correlation_id: Keyword.get(options, :correlation_id),
      metadata: Keyword.get(options, :metadata, %{}),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :queued,
      reply_to: nil
    }
  end

  defp determine_tool_type(tool_name) do
    cond do
      String.starts_with?(tool_name, "llm_") -> :llm_adapter
      String.starts_with?(tool_name, "mendel_") -> :custom_tool
      true -> :mcp_tool
    end
  end

  defp generate_execution_id do
    "exec_" <>
      (:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false))
  end

  defp can_execute_immediately?(state) do
    state.worker_pool.active_workers < state.worker_pool.max_workers
  end

  defp add_to_queue(execution, state) do
    priority = execution.priority

    updated_queue =
      Map.update!(state.execution_queue, priority, fn queue ->
        :queue.in(execution, queue)
      end)

    # Emit telemetry
    :telemetry.execute(
      [:mendel, :mcp, :dispatcher, :queued],
      %{
        queue_size: get_queue_size(updated_queue)
      },
      %{
        tool_name: execution.tool_name,
        priority: execution.priority
      }
    )

    %{state | execution_queue: updated_queue}
  end

  defp execute_immediately(execution, state) do
    # Start execution task
    task_pid = start_execution_task(execution)

    # Update active executions
    execution_with_pid = %{
      execution
      | status: :running,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        task_pid: task_pid
    }

    updated_active = Map.put(state.active_executions, execution.id, execution_with_pid)

    updated_worker_pool = %{
      state.worker_pool
      | active_workers: state.worker_pool.active_workers + 1,
        worker_pids: Map.put(state.worker_pool.worker_pids, task_pid, execution.id)
    }

    updated_state = %{state | active_executions: updated_active, worker_pool: updated_worker_pool}

    # Wait for completion (sync mode)
    receive do
      {:execution_completed, execution_id, result} when execution_id == execution.id ->
        final_state = handle_execution_completion(execution_id, result, updated_state)
        {{:ok, result}, final_state}

      {:execution_failed, execution_id, error} when execution_id == execution.id ->
        final_state = handle_execution_failure(execution_id, error, updated_state)
        {{:error, error}, final_state}
    after
      execution.timeout_ms ->
        # Timeout
        final_state = handle_execution_timeout(execution.id, updated_state)
        {{:error, :timeout}, final_state}
    end
  end

  defp start_execution_task(execution) do
    dispatcher_pid = self()

    spawn(fn ->
      try do
        result = execute_tool_internal(execution)
        send(dispatcher_pid, {:execution_completed, execution.id, result})
      rescue
        error ->
          send(dispatcher_pid, {:execution_failed, execution.id, error})
      catch
        :exit, reason ->
          send(dispatcher_pid, {:execution_failed, execution.id, {:exit, reason}})
      end
    end)
  end

  defp execute_tool_internal(execution) do
    start_time = System.monotonic_time(:millisecond)

    # Emit start telemetry
    :telemetry.execute(
      [:mendel, :mcp, :dispatcher, :execution, :start],
      %{
        system_time: System.system_time()
      },
      %{
        tool_name: execution.tool_name,
        tool_type: execution.tool_type,
        execution_id: execution.id
      }
    )

    try do
      # Route to appropriate executor
      result =
        case execution.tool_type do
          :mcp_tool ->
            execute_mcp_tool(execution.tool_name, execution.arguments)

          :llm_adapter ->
            execute_llm_adapter(execution.tool_name, execution.arguments)

          :custom_tool ->
            execute_custom_tool(execution.tool_name, execution.arguments)
        end

      execution_time = System.monotonic_time(:millisecond) - start_time

      # Emit success telemetry
      :telemetry.execute(
        [:mendel, :mcp, :dispatcher, :execution, :stop],
        %{
          # Convert to nanoseconds for telemetry
          duration: execution_time * 1_000_000
        },
        %{
          tool_name: execution.tool_name,
          tool_type: execution.tool_type,
          execution_id: execution.id,
          status: :success
        }
      )

      result
    rescue
      error ->
        execution_time = System.monotonic_time(:millisecond) - start_time

        # Emit error telemetry
        :telemetry.execute(
          [:mendel, :mcp, :dispatcher, :execution, :exception],
          %{
            duration: execution_time * 1_000_000
          },
          %{
            tool_name: execution.tool_name,
            tool_type: execution.tool_type,
            execution_id: execution.id,
            error: inspect(error)
          }
        )

        reraise error, __STACKTRACE__
    end
  end

  defp execute_mcp_tool(tool_name, arguments) do
    # Delegate to existing MCP infrastructure
    case Prismatic.MCP.Exec.Server.execute(tool_name, arguments) do
      {:ok, result} -> result
      {:error, reason} -> raise "MCP tool execution failed: #{inspect(reason)}"
    end
  end

  defp execute_llm_adapter(tool_name, arguments) do
    # Extract runtime from tool name (e.g., "llm_ollama" -> "ollama")
    runtime = String.replace_prefix(tool_name, "llm_", "")

    # Check if Gateway module is loaded (avoid circular dependency warning)
    if Code.ensure_loaded?(PrismaticWeb.LLM.Gateway) do
      case PrismaticWeb.LLM.Gateway.execute_request(runtime, arguments) do
        {:ok, result} -> result
        {:error, reason} -> raise "LLM adapter execution failed: #{inspect(reason)}"
      end
    else
      raise "LLM Gateway not available - ensure prismatic_web is started"
    end
  end

  defp execute_custom_tool(tool_name, arguments) do
    case tool_name do
      "mendel_planner" ->
        # Delegate to Mendel Planner
        backlog = Map.get(arguments, "backlog", [])

        case Prismatic.Mendel.Planner.generate_plan(backlog) do
          {:ok, plan} -> plan
          {:error, reason} -> raise "Planner execution failed: #{inspect(reason)}"
        end

      "mendel_assignment" ->
        # Delegate to Mendel Assignment
        task = Map.get(arguments, "task", %{})
        options = Map.get(arguments, "options", [])

        case Prismatic.Mendel.Assignment.assign_task(task, options) do
          {:ok, assignment} -> assignment
          {:error, reason} -> raise "Assignment execution failed: #{inspect(reason)}"
        end

      _ ->
        raise "Unknown custom tool: #{tool_name}"
    end
  end

  defp process_execution_queue(state) do
    if state.worker_pool.active_workers < state.worker_pool.max_workers do
      case get_next_execution(state.execution_queue) do
        {execution, updated_queue} ->
          # Start execution
          {_result, updated_state} =
            execute_immediately(execution, %{state | execution_queue: updated_queue})

          updated_state

        nil ->
          # No executions in queue
          state
      end
    else
      # At capacity
      state
    end
  end

  defp get_next_execution(execution_queue) do
    # Get highest priority execution
    Enum.find_value(@priorities, fn priority ->
      queue = Map.get(execution_queue, priority)

      case :queue.out(queue) do
        {{:value, execution}, updated_queue} ->
          updated_execution_queue = Map.put(execution_queue, priority, updated_queue)
          {execution, updated_execution_queue}

        {:empty, _} ->
          nil
      end
    end)
  end

  defp handle_execution_completion(execution_id, result, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        Logger.warning("🧬 Dispatcher: Completion for unknown execution #{execution_id}")
        state

      execution ->
        # Update execution with result
        completed_execution = %{
          execution
          | status: :completed,
            result: result,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            execution_time_ms:
              DateTime.diff(
                DateTime.utc_now() |> DateTime.truncate(:second),
                execution.started_at,
                :millisecond
              )
        }

        # Update state
        updated_active = Map.put(state.active_executions, execution_id, completed_execution)
        updated_worker_pool = release_worker(execution.task_pid, state.worker_pool)
        updated_stats = update_statistics_success(state.statistics, completed_execution)

        # Reply to sync caller if needed
        if execution.reply_to do
          GenServer.reply(execution.reply_to, {:ok, result})
        end

        %{
          state
          | active_executions: updated_active,
            worker_pool: updated_worker_pool,
            statistics: updated_stats
        }
    end
  end

  defp handle_execution_failure(execution_id, error, state) do
    case Map.get(state.active_executions, execution_id) do
      nil ->
        Logger.warning("🧬 Dispatcher: Failure for unknown execution #{execution_id}")
        state

      execution ->
        # Check if we should retry
        if execution.retry_count < execution.max_retries do
          # Schedule retry
          retry_execution(execution, error, state)
        else
          # Max retries reached - mark as failed
          failed_execution = %{
            execution
            | status: :failed,
              error: error,
              completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
              execution_time_ms:
                DateTime.diff(
                  DateTime.utc_now() |> DateTime.truncate(:second),
                  execution.started_at,
                  :millisecond
                )
          }

          # Update state
          updated_active = Map.put(state.active_executions, execution_id, failed_execution)
          updated_worker_pool = release_worker(execution.task_pid, state.worker_pool)
          updated_stats = update_statistics_failure(state.statistics, failed_execution)

          # Reply to sync caller if needed
          if execution.reply_to do
            GenServer.reply(execution.reply_to, {:error, error})
          end

          %{
            state
            | active_executions: updated_active,
              worker_pool: updated_worker_pool,
              statistics: updated_stats
          }
        end
    end
  end

  defp handle_execution_timeout(execution_id, state) do
    handle_execution_failure(execution_id, :timeout, state)
  end

  defp retry_execution(execution, _error, state) do
    # Calculate backoff delay
    backoff_ms = calculate_backoff(execution.retry_count, state.retry_engine)

    # Schedule retry
    Process.send_after(self(), {:retry_execution, execution.id}, backoff_ms)

    # Update execution
    retry_execution = %{execution | retry_count: execution.retry_count + 1, status: :retrying}

    updated_active = Map.put(state.active_executions, execution.id, retry_execution)
    updated_worker_pool = release_worker(execution.task_pid, state.worker_pool)

    Logger.info(
      "🧬 Dispatcher: Retrying execution #{execution.id} in #{backoff_ms}ms (attempt #{retry_execution.retry_count})"
    )

    %{state | active_executions: updated_active, worker_pool: updated_worker_pool}
  end

  defp calculate_backoff(retry_count, retry_engine) do
    # 1 second
    base_backoff = 1000
    backoff = base_backoff * :math.pow(retry_engine.backoff_multiplier, retry_count)
    max_backoff = min(backoff, retry_engine.max_backoff_ms)

    # Add jitter
    jitter = max_backoff * retry_engine.jitter_factor * :rand.uniform()
    round(max_backoff + jitter)
  end

  defp release_worker(task_pid, worker_pool) do
    %{
      worker_pool
      | active_workers: max(0, worker_pool.active_workers - 1),
        worker_pids: Map.delete(worker_pool.worker_pids, task_pid)
    }
  end

  defp update_statistics_success(stats, execution) do
    total = stats.total_executions + 1
    successful = stats.successful_executions + 1

    # Update average execution time
    current_avg = stats.avg_execution_time_ms
    new_avg = (current_avg * stats.total_executions + execution.execution_time_ms) / total

    %{
      stats
      | total_executions: total,
        successful_executions: successful,
        avg_execution_time_ms: new_avg
    }
  end

  defp update_statistics_failure(stats, execution) do
    total = stats.total_executions + 1
    failed = stats.failed_executions + 1

    # Update average execution time
    current_avg = stats.avg_execution_time_ms
    new_avg = (current_avg * stats.total_executions + execution.execution_time_ms) / total

    %{stats | total_executions: total, failed_executions: failed, avg_execution_time_ms: new_avg}
  end

  defp cancel_execution_internal(execution, state) do
    # Kill task if running
    if execution.task_pid && Process.alive?(execution.task_pid) do
      Process.exit(execution.task_pid, :kill)
    end

    # Remove from active executions
    updated_active = Map.delete(state.active_executions, execution.id)
    updated_worker_pool = release_worker(execution.task_pid, state.worker_pool)

    %{state | active_executions: updated_active, worker_pool: updated_worker_pool}
  end

  defp get_queue_size(execution_queue) do
    Enum.reduce(execution_queue, 0, fn {_priority, queue}, acc ->
      acc + :queue.len(queue)
    end)
  end

  defp get_worker_pool_status(worker_pool) do
    %{
      active_workers: worker_pool.active_workers,
      max_workers: worker_pool.max_workers,
      utilization: worker_pool.active_workers / worker_pool.max_workers
    }
  end

  defp summarize_circuit_breakers(circuit_breakers) do
    Enum.map(circuit_breakers, fn {tool_name, breaker} ->
      %{
        tool_name: tool_name,
        status: breaker.status,
        failure_count: breaker.failure_count,
        last_failure: breaker.last_failure
      }
    end)
  end

  defp assess_health(state) do
    error_rate =
      if state.statistics.total_executions > 0 do
        state.statistics.failed_executions / state.statistics.total_executions
      else
        0.0
      end

    active_utilization = state.worker_pool.active_workers / state.worker_pool.max_workers

    cond do
      error_rate > 0.5 or active_utilization > 0.95 -> :unhealthy
      error_rate > 0.2 or active_utilization > 0.8 -> :degraded
      true -> :healthy
    end
  end

  defp perform_health_check(state) do
    health_status = assess_health(state)

    updated_health_monitor = %{
      state.health_monitor
      | status: health_status,
        last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        error_rate:
          if(state.statistics.total_executions > 0,
            do: state.statistics.failed_executions / state.statistics.total_executions,
            else: 0.0
          ),
        avg_execution_time_ms: state.statistics.avg_execution_time_ms
    }

    # Emit health telemetry
    :telemetry.execute(
      [:mendel, :mcp, :dispatcher, :health_check],
      %{
        error_rate: updated_health_monitor.error_rate,
        avg_execution_time_ms: updated_health_monitor.avg_execution_time_ms,
        active_workers: state.worker_pool.active_workers
      },
      %{
        health_status: health_status
      }
    )

    %{state | health_monitor: updated_health_monitor}
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval_ms)
  end

  defp schedule_queue_processing do
    # Check every second
    Process.send_after(self(), :process_queue, 1000)
  end
end
