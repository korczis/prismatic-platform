defmodule PVM.ProcessPool.Worker do
  @moduledoc """
  Process pool worker for executing PVM instructions.

  Each worker is a long-lived GenServer that can execute instructions
  with optimized state management and resource reuse.

  ## Features

  - Pre-warmed execution environment
  - Instruction caching for repeated operations
  - Resource pooling integration
  - Error isolation and recovery
  - Performance metrics collection

  ## Worker Lifecycle

  1. **Initialization**: Pre-warm caches, establish connections
  2. **Execution**: Handle instruction requests efficiently
  3. **Cleanup**: Release resources, update statistics
  4. **Recovery**: Handle errors gracefully

  """

  # Suppress warnings for instruction handlers called via case dispatch
  @compile {:nowarn_unused_function,
            [
              execute_read_data: 2,
              execute_transform: 2,
              execute_write_data: 2,
              execute_compute: 2,
              execute_control_flow: 2
            ]}

  use GenServer

  require Logger

  alias PVM.{Runtime, Instruction, ProcessPool}

  defmodule State do
    @moduledoc false

    defstruct [
      :worker_id,
      :pool_name,
      :runtime_cache,
      :instruction_cache,
      :resource_connections,
      :stats,
      :last_used,
      :warmup_complete
    ]

    @type t :: %__MODULE__{
      worker_id: String.t(),
      pool_name: atom(),
      runtime_cache: map(),
      instruction_cache: map(),
      resource_connections: map(),
      stats: map(),
      last_used: DateTime.t(),
      warmup_complete: boolean()
    }
  end

  # Client API

  @doc """
  Starts a new worker process.
  """
  @spec start_link(list()) :: GenServer.on_start()
  @doc """
  Starts link given args.

    iex> State.start_link(arg_1)
    result

    iex> State.start_link(arg_2)
    result

    iex> State.start_link(arg_3)
    result
  """
  def start_link(args) do
    GenServer.start_link(__MODULE__, args)
  end

  @doc """
  Executes an instruction using this worker.
  """
  @spec execute_instruction(pid(), Runtime.t(), Instruction.t()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes instruction given worker and given runtime and given instruction.

    iex> State.execute_instruction(arg_1, ~T[12:00:01], arg_1)
    result

    iex> State.execute_instruction(arg_2, ~T[12:00:02], arg_2)
    result

    iex> State.execute_instruction(arg_3, ~T[12:00:03], arg_3)
    result
  """
  def execute_instruction(worker, runtime, instruction) do
    GenServer.call(worker, {:execute_instruction, runtime, instruction}, 10_000)
  end

  @doc """
  Gets worker statistics.
  """
  @spec get_stats(pid()) :: map()
  @doc """
  Gets stats given worker.

    iex> State.get_stats(arg_1)
    {:ok, result}

    iex> State.get_stats(arg_2)
    {:ok, result}

    iex> State.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(worker) do
    GenServer.call(worker, :get_stats)
  end

  @doc """
  Warms up the worker with common resources.
  """
  @spec warmup(pid()) :: :ok
  @doc """
  Executes warmup.

    iex> State.warmup(arg_1)
    result

    iex> State.warmup(arg_2)
    result

    iex> State.warmup(arg_3)
    result
  """
  def warmup(worker) do
    GenServer.call(worker, :warmup)
  end

  @doc """
  Resets the worker state (for testing/debugging).
  """
  @spec reset(pid()) :: :ok
  @doc """
  Executes reset.

    iex> State.reset(arg_1)
    result

    iex> State.reset(arg_2)
    result

    iex> State.reset(arg_3)
    result
  """
  def reset(worker) do
    GenServer.call(worker, :reset)
  end

  # GenServer Callbacks

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given args.

    iex> State.init(arg_1)
    result

    iex> State.init(arg_2)
    result

    iex> State.init(arg_3)
    result
  """
  def init(args) do
    worker_id = generate_worker_id()
    pool_name = Keyword.get(args, :pool_name, :default_pool)

    state = %State{
      worker_id: worker_id,
      pool_name: pool_name,
      runtime_cache: %{},
      instruction_cache: %{},
      resource_connections: %{},
      stats: initial_stats(),
      last_used: DateTime.utc_now() |> DateTime.truncate(:second),
      warmup_complete: false
    }

    Logger.debug("ProcessPool.Worker #{worker_id} starting for pool #{pool_name}")

    # Schedule warmup
    send(self(), :perform_warmup)

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:execute_instruction, runtime, instruction}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    try do
      # Update last used timestamp
      state = %{state | last_used: DateTime.utc_now() |> DateTime.truncate(:second)}

      # Execute the instruction
      result = case get_cached_result(state, runtime, instruction) do
        {:hit, cached_result} ->
          update_stats(state, :cache_hit)
          cached_result

        :miss ->
          execution_result = execute_instruction_impl(runtime, instruction, state)
          cache_result(state, runtime, instruction, execution_result)
          update_stats(state, :cache_miss)
          execution_result
      end

      duration = System.monotonic_time(:microsecond) - start_time
      new_state = update_execution_stats(state, duration, :success)

      {:reply, result, new_state}
    rescue
      error ->
        duration = System.monotonic_time(:microsecond) - start_time
        new_state = update_execution_stats(state, duration, :error)

        Logger.error("Worker #{state.worker_id} execution failed: #{inspect(error)}")
        {:reply, {:error, error}, new_state}
    end
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> State.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> State.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> State.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_stats, _from, state) do
    stats = Map.merge(state.stats, %{
      worker_id: state.worker_id,
      pool_name: state.pool_name,
      cache_size: map_size(state.instruction_cache),
      runtime_cache_size: map_size(state.runtime_cache),
      last_used: state.last_used,
      warmup_complete: state.warmup_complete,
      memory_usage: get_memory_usage()
    })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:warmup, _from, state) do
    new_state = perform_warmup_operations(state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    new_state = %{state |
      runtime_cache: %{},
      instruction_cache: %{},
      stats: initial_stats()
    }

    {:reply, :ok, new_state}
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result

    iex> State.handle_info(:value, %{})
    result
  """
  def handle_info(:perform_warmup, state) do
    new_state = perform_warmup_operations(state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:cleanup_caches, state) do
    new_state = cleanup_old_cache_entries(state)
    schedule_cache_cleanup()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(message, state) do
    Logger.debug("Worker #{state.worker_id} received unexpected message: #{inspect(message)}")
    {:noreply, state}
  end

  @impl GenServer
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> State.terminate(arg_1, %{})
    result

    iex> State.terminate(arg_2, %{})
    result

    iex> State.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.debug("Worker #{state.worker_id} terminating: #{inspect(reason)}")

    # Clean up resources
    cleanup_resources(state.resource_connections)

    # Report final stats
    ProcessPool.Stats.record_worker_termination(state.pool_name, state.worker_id, state.stats)

    :ok
  end

  # Private Implementation

  defp generate_worker_id do
    "worker_#{System.unique_integer()}_#{:crypto.strong_rand_bytes(4) |> Base.encode64()}"
  end

  defp initial_stats do
    %{
      executions: 0,
      successful_executions: 0,
      failed_executions: 0,
      cache_hits: 0,
      cache_misses: 0,
      total_execution_time_us: 0,
      avg_execution_time_us: 0,
      min_execution_time_us: nil,
      max_execution_time_us: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp get_cached_result(state, runtime, instruction) do
    cache_key = generate_cache_key(runtime, instruction)

    case Map.get(state.instruction_cache, cache_key) do
      nil -> :miss
      result -> {:hit, result}
    end
  end

  defp cache_result(state, runtime, instruction, result) do
    cache_key = generate_cache_key(runtime, instruction)

    # Only cache successful results and limit cache size
    if match?({:ok, _}, result) and map_size(state.instruction_cache) < 1000 do
      new_cache = Map.put(state.instruction_cache, cache_key, result)
      %{state | instruction_cache: new_cache}
    else
      state
    end
  end

  defp generate_cache_key(runtime, instruction) do
    # Create a cache key based on instruction and runtime state
    instruction_hash = :crypto.hash(:sha256, :erlang.term_to_binary(instruction))
    runtime_registers = Runtime.get_registers(runtime)
    runtime_hash = :crypto.hash(:sha256, :erlang.term_to_binary(runtime_registers))

    Base.encode64(instruction_hash <> runtime_hash)
  end

  defp execute_instruction_impl(runtime, instruction, state) do
    # Get or create optimized runtime for this worker
    optimized_runtime = get_optimized_runtime(runtime, state)

    # Execute instruction based on operation type
    case instruction.op do
      :read_data ->
        execute_read_data(optimized_runtime, instruction)

      :transform ->
        execute_transform(optimized_runtime, instruction)

      :write_data ->
        execute_write_data(optimized_runtime, instruction)

      :compute ->
        execute_compute(optimized_runtime, instruction)

      :control_flow ->
        execute_control_flow(optimized_runtime, instruction)

      _ ->
        # Unknown opcode - return error
        Logger.warning("Worker does not support opcode: #{instruction.op}")
        {:error, "Unknown opcode: #{instruction.op}"}
    end
  end

  defp get_optimized_runtime(runtime, _state) do
    # For now, return runtime as-is
    # In real implementation, would optimize runtime for worker execution
    runtime
  end

  # Instruction execution implementations
  # These are optimized versions for worker execution

  defp execute_read_data(runtime, instruction) do
    try do
      # Instruction validation expects :source in args
      # For read_data, we treat :source as data source and store in first output register
      source = Map.get(instruction.args, :source) || Map.get(instruction.args, "source")

      if source && instruction.outputs != [] do
        # Simulate reading from source
        data = %{
          source: source,
          fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
          data: "simulated_data_#{instruction.id}"
        }

        output_register = hd(instruction.outputs)
        updated_runtime = Runtime.set_register(runtime, output_register, data)
        {:ok, updated_runtime}
      else
        {:error, "Invalid read_data arguments"}
      end
    rescue
      error ->
        {:error, "Read data execution failed: #{inspect(error)}"}
    end
  end

  defp execute_transform(runtime, instruction) do
    try do
      # Instruction validation expects :operation in args
      # Use inputs/outputs from instruction struct
      operation = Map.get(instruction.args, :operation) || Map.get(instruction.args, "operation")

      if operation && instruction.inputs != [] && instruction.outputs != [] do
        input_reg = hd(instruction.inputs)
        output_reg = hd(instruction.outputs)

        case Runtime.get_register(runtime, input_reg) do
          {:ok, input_value} ->
            # Apply transformation
            transformed_value = apply_transformation(input_value, operation)
            updated_runtime = Runtime.set_register(runtime, output_reg, transformed_value)
            {:ok, updated_runtime}

          {:error, reason} ->
            {:error, "Input register #{input_reg} not found: #{reason}"}
        end
      else
        {:error, "Invalid transform arguments"}
      end
    rescue
      error ->
        {:error, "Transform execution failed: #{inspect(error)}"}
    end
  end

  defp execute_write_data(runtime, instruction) do
    try do
      # Instruction validation expects :destination in args
      # Use inputs from instruction struct
      destination = Map.get(instruction.args, :destination) || Map.get(instruction.args, "destination")

      if destination && instruction.inputs != [] do
        source_reg = hd(instruction.inputs)

        case Runtime.get_register(runtime, source_reg) do
          {:ok, value} ->
            # Write to external target (simulated)
            Logger.debug("Writing #{inspect(value)} to #{destination}")
            {:ok, runtime}

          {:error, reason} ->
            {:error, "Source register #{source_reg} not found: #{reason}"}
        end
      else
        {:error, "Invalid write_data arguments"}
      end
    rescue
      error ->
        {:error, "Write data execution failed: #{inspect(error)}"}
    end
  end

  defp execute_compute(runtime, instruction) do
    try do
      # Instruction doesn't have specific validation for compute, but we expect :operation
      # Use inputs/outputs from instruction struct
      operation = Map.get(instruction.args, :operation) || Map.get(instruction.args, "operation")

      if operation && instruction.inputs != [] && instruction.outputs != [] do
        # Get input values
        input_values = Enum.map(instruction.inputs, fn input_reg ->
          case Runtime.get_register(runtime, input_reg) do
            {:ok, value} -> value
            {:error, _reason} -> nil
          end
        end)

        output_reg = hd(instruction.outputs)

        # Perform computation
        result = apply_computation(input_values, operation)
        updated_runtime = Runtime.set_register(runtime, output_reg, result)
        {:ok, updated_runtime}
      else
        {:error, "Invalid compute arguments"}
      end
    rescue
      error ->
        {:error, "Compute execution failed: #{inspect(error)}"}
    end
  end

  defp execute_control_flow(runtime, instruction) do
    try do
      # Use atom keys matching Instruction validation
      condition = Map.get(instruction.args, :condition) || Map.get(instruction.args, "condition")
      true_branch = Map.get(instruction.args, :on_true) || Map.get(instruction.args, "on_true")
      false_branch = Map.get(instruction.args, :on_false) || Map.get(instruction.args, "on_false")

      if condition && true_branch && false_branch do
        # For now, condition is a string, not a register lookup
        # In real implementation would evaluate condition
        Logger.debug("Control flow: condition=#{condition}, true=#{true_branch}, false=#{false_branch}")
        {:ok, runtime}
      else
        {:error, "Invalid control_flow arguments"}
      end
    rescue
      error ->
        {:error, "Control flow execution failed: #{inspect(error)}"}
    end
  end

  defp apply_transformation(value, "uppercase") when is_binary(value) do
    String.upcase(value)
  end

  defp apply_transformation(value, "increment") when is_integer(value) do
    value + 1
  end

  defp apply_transformation(value, "double") when is_number(value) do
    value * 2
  end

  defp apply_transformation(value, _transform_fn) do
    # Default: return unchanged
    value
  end

  defp apply_computation(values, "sum") do
    values
    |> Enum.filter(&is_number/1)
    |> Enum.sum()
  end

  defp apply_computation(values, "max") do
    values
    |> Enum.filter(&is_number/1)
    |> Enum.max(fn -> 0 end)
  end

  defp apply_computation(values, "concat") do
    values
    |> Enum.filter(&is_binary/1)
    |> Enum.join("")
  end

  defp apply_computation(_values, _operation) do
    nil
  end

  defp perform_warmup_operations(state) do
    Logger.debug("Warming up worker #{state.worker_id}")

    # Pre-load common resources
    resource_connections = %{
      database: :simulated_db_connection,
      cache: :simulated_cache_connection,
      http: :simulated_http_client
    }

    # Schedule periodic cache cleanup
    schedule_cache_cleanup()

    %{state |
      resource_connections: resource_connections,
      warmup_complete: true
    }
  end

  defp cleanup_old_cache_entries(state) do
    # Remove cache entries older than 5 minutes
    _cutoff_time = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -5, :minute)

    cleaned_instruction_cache = state.instruction_cache
    # In real implementation, would track timestamps and clean based on age

    cleaned_runtime_cache = state.runtime_cache
    # In real implementation, would clean based on usage patterns

    %{state |
      instruction_cache: cleaned_instruction_cache,
      runtime_cache: cleaned_runtime_cache
    }
  end

  defp cleanup_resources(resource_connections) do
    Enum.each(resource_connections, fn {_name, connection} ->
      # In real implementation, would properly close connections
      Logger.debug("Cleaning up resource: #{inspect(connection)}")
    end)
  end

  defp schedule_cache_cleanup do
    Process.send_after(self(), :cleanup_caches, 300_000) # 5 minutes
  end

  defp update_stats(state, stat_type) do
    case stat_type do
      :cache_hit ->
        new_stats = Map.update!(state.stats, :cache_hits, &(&1 + 1))
        %{state | stats: new_stats}

      :cache_miss ->
        new_stats = Map.update!(state.stats, :cache_misses, &(&1 + 1))
        %{state | stats: new_stats}

      _ ->
        state
    end
  end

  defp update_execution_stats(state, duration_us, result_type) do
    old_stats = state.stats
    new_executions = old_stats.executions + 1
    new_total_time = old_stats.total_execution_time_us + duration_us

    new_stats = old_stats
    |> Map.put(:executions, new_executions)
    |> Map.put(:total_execution_time_us, new_total_time)
    |> Map.put(:avg_execution_time_us, new_total_time / new_executions)
    |> Map.put(:min_execution_time_us, min(old_stats.min_execution_time_us || duration_us, duration_us))
    |> Map.put(:max_execution_time_us, max(old_stats.max_execution_time_us, duration_us))

    new_stats = case result_type do
      :success ->
        Map.update!(new_stats, :successful_executions, &(&1 + 1))
      :error ->
        Map.update!(new_stats, :failed_executions, &(&1 + 1))
    end

    %{state | stats: new_stats}
  end

  defp get_memory_usage do
    # Get current process memory usage
    {:memory, memory} = Process.info(self(), :memory)
    memory
  end
end
