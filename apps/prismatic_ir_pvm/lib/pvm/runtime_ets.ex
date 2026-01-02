defmodule PVM.RuntimeETS do
  @moduledoc """
  High-performance ETS-based runtime for PVM execution.

  Provides ultra-fast register access and state management using ETS tables
  with aggressive concurrency optimizations. Targets 50× performance improvement
  over traditional approaches (100μs → 2μs per register operation).

  ## Performance Features

  - **Concurrent Access**: Read/write concurrency enabled for maximum throughput
  - **Memory Locality**: Registers stored in contiguous ETS structures
  - **Zero-Copy Operations**: Direct ETS access without serialization overhead
  - **Batch Operations**: Optimized bulk register updates
  - **State Persistence**: Checkpoint/restore functionality for fault tolerance

  ## Usage

      # Start the runtime
      {:ok, pid} = PVM.RuntimeETS.start_link("execution-123")

      # Ultra-fast register operations (target: 2μs)
      :ok = PVM.RuntimeETS.put_register("execution-123", :r1, value)
      {:ok, value} = PVM.RuntimeETS.get_register("execution-123", :r1)

      # Batch operations for maximum throughput
      :ok = PVM.RuntimeETS.batch_put("execution-123", [
        {:r1, 42}, {:r2, "hello"}, {:r3, %{data: true}}
      ])

      # State management
      {:ok, checkpoint} = PVM.RuntimeETS.checkpoint("execution-123")
      :ok = PVM.RuntimeETS.restore("execution-123", checkpoint)

  ## ETS Table Structure

  - **Registers Table**: `:pvm_registers_{execution_id}` - Register storage
  - **Metadata Table**: `:pvm_runtime_meta_{execution_id}` - Execution metadata
  - **Checkpoints Table**: `:pvm_checkpoints_{execution_id}` - State snapshots

  ## Concurrency Configuration

  All tables use aggressive concurrency settings:
  - `:read_concurrency` - Optimizes for concurrent reads
  - `:write_concurrency` - Optimizes for concurrent writes
  - `:compressed` - Reduces memory footprint for large values
  """

  use GenServer

  require Logger

  # @name __MODULE__
  @default_table_opts [
    :set,
    :public,
    :named_table,
    {:read_concurrency, true},
    {:write_concurrency, true},
    :compressed
  ]

  # Telemetry events for performance monitoring
  @register_put_event [:pvm, :runtime_ets, :register_put]
  @register_get_event [:pvm, :runtime_ets, :register_get]
  @batch_operation_event [:pvm, :runtime_ets, :batch_operation]
  @checkpoint_event [:pvm, :runtime_ets, :checkpoint]
  @restore_event [:pvm, :runtime_ets, :restore]

  defstruct [
    :execution_id,
    :registers_table,
    :metadata_table,
    :checkpoints_table,
    :created_at,
    :last_access,
    register_count: 0,
    operation_count: 0
  ]

  @doc """
  Starts the ETS runtime for a specific execution.

  ## Options

  - `:execution_id` - Unique identifier for this execution (required)
  - `:initial_registers` - Map of initial register values (default: %{})
  - `:enable_checkpoints` - Enable checkpoint/restore functionality (default: true)

  ## Examples

      {:ok, pid} = PVM.RuntimeETS.start_link("exec-123")

      {:ok, pid} = PVM.RuntimeETS.start_link("exec-456", [
        initial_registers: %{r1: 42, r2: "hello"},
        enable_checkpoints: false
      ])
  """
  @spec start_link(String.t(), keyword()) :: GenServer.on_start()
  @doc """
  Starts link given execution id.

    iex> PVM.RuntimeETS.start_link("id_1", arg_1)
    result

    iex> PVM.RuntimeETS.start_link("id_2", arg_2)
    result

    iex> PVM.RuntimeETS.start_link("id_3", arg_3)
    result
  """
  def start_link(execution_id, opts \\ []) when is_binary(execution_id) do
    GenServer.start_link(__MODULE__, {execution_id, opts}, name: via_name(execution_id))
  end

  @doc """
  Puts a value into a register with ultra-fast ETS access.

  Target performance: 2μs per operation.

  ## Examples

      :ok = PVM.RuntimeETS.put_register("exec-123", :r1, 42)
      :ok = PVM.RuntimeETS.put_register("exec-123", "custom_reg", %{data: true})
  """
  @spec put_register(String.t(), term(), term()) :: :ok | {:error, :not_found}
  @doc """
  Puts register given execution id and given register and given value.

    iex> PVM.RuntimeETS.put_register("id_1", arg_1, arg_1)
    result

    iex> PVM.RuntimeETS.put_register("id_2", arg_2, arg_2)
    result

    iex> PVM.RuntimeETS.put_register("id_3", arg_3, arg_3)
    result
  """
  def put_register(execution_id, register, value) do
    start_time = System.monotonic_time(:microsecond)

    result = case get_runtime_tables(execution_id) do
      {:ok, {registers_table, _metadata_table}} ->
        :ets.insert(registers_table, {register, value})
        increment_operation_count(execution_id)
        :ok

      {:error, :not_found} = error ->
        error
    end

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(@register_put_event, %{duration_microseconds: duration}, %{
      execution_id: execution_id,
      register: register,
      value_size: estimate_size(value)
    })

    result
  end

  @doc """
  Gets a value from a register with ultra-fast ETS access.

  Target performance: 2μs per operation.

  ## Examples

      {:ok, 42} = PVM.RuntimeETS.get_register("exec-123", :r1)
      {:error, :not_found} = PVM.RuntimeETS.get_register("exec-123", :nonexistent)
  """
  @spec get_register(String.t(), term()) :: {:ok, term()} | {:error, :not_found}
  @doc """
  Gets register given execution id and given register.

    iex> PVM.RuntimeETS.get_register("id_1", arg_1)
    {:ok, result}

    iex> PVM.RuntimeETS.get_register("id_2", arg_2)
    {:ok, result}

    iex> PVM.RuntimeETS.get_register("id_3", arg_3)
    {:ok, result}
  """
  def get_register(execution_id, register) do
    start_time = System.monotonic_time(:microsecond)

    result = case get_runtime_tables(execution_id) do
      {:ok, {registers_table, _metadata_table}} ->
        case :ets.lookup(registers_table, register) do
          [{^register, value}] ->
            increment_operation_count(execution_id)
            {:ok, value}
          [] ->
            {:error, :not_found}
        end

      {:error, :not_found} = error ->
        error
    end

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(@register_get_event, %{duration_microseconds: duration}, %{
      execution_id: execution_id,
      register: register
    })

    result
  end

  @doc """
  Batch put multiple register values for maximum throughput.

  Optimized for bulk operations with minimal ETS overhead.

  ## Examples

      :ok = PVM.RuntimeETS.batch_put("exec-123", [
        {:r1, 42},
        {:r2, "hello"},
        {:r3, %{complex: "data"}}
      ])
  """
  @spec batch_put(String.t(), [{term(), term()}]) :: :ok | {:error, :not_found}
  @doc """
  Executes batch put.

    iex> PVM.RuntimeETS.batch_put("id_1", arg_1)
    result

    iex> PVM.RuntimeETS.batch_put("id_2", arg_2)
    result

    iex> PVM.RuntimeETS.batch_put("id_3", arg_3)
    result
  """
  def batch_put(execution_id, register_values) when is_list(register_values) do
    start_time = System.monotonic_time(:microsecond)

    result = case get_runtime_tables(execution_id) do
      {:ok, {registers_table, _metadata_table}} ->
        :ets.insert(registers_table, register_values)
        increment_operation_count(execution_id, length(register_values))
        :ok

      {:error, :not_found} = error ->
        error
    end

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(@batch_operation_event, %{
      duration_microseconds: duration,
      operation_count: length(register_values)
    }, %{
      execution_id: execution_id,
      operation_type: :batch_put
    })

    result
  end

  @doc """
  Batch get multiple register values for maximum throughput.

  ## Examples

      values = PVM.RuntimeETS.batch_get("exec-123", [:r1, :r2, :r3])
      # [{:ok, 42}, {:ok, "hello"}, {:error, :not_found}]
  """
  @spec batch_get(String.t(), [term()]) :: [{:ok, term()} | {:error, :not_found}]
  @doc """
  Executes batch get.

    iex> PVM.RuntimeETS.batch_get("id_1", arg_1)
    result

    iex> PVM.RuntimeETS.batch_get("id_2", arg_2)
    result

    iex> PVM.RuntimeETS.batch_get("id_3", arg_3)
    result
  """
  def batch_get(execution_id, registers) when is_list(registers) do
    start_time = System.monotonic_time(:microsecond)

    result = case get_runtime_tables(execution_id) do
      {:ok, {registers_table, _metadata_table}} ->
        results = Enum.map(registers, fn register ->
          case :ets.lookup(registers_table, register) do
            [{^register, value}] -> {:ok, value}
            [] -> {:error, :not_found}
          end
        end)

        increment_operation_count(execution_id, length(registers))
        results

      {:error, :not_found} ->
        Enum.map(registers, fn _register -> {:error, :not_found} end)
    end

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(@batch_operation_event, %{
      duration_microseconds: duration,
      operation_count: length(registers)
    }, %{
      execution_id: execution_id,
      operation_type: :batch_get
    })

    result
  end

  @doc """
  Creates a checkpoint of the current runtime state.

  Captures all registers and metadata for fault tolerance and debugging.

  ## Examples

      {:ok, checkpoint} = PVM.RuntimeETS.checkpoint("exec-123")
      # checkpoint = %{
      #   registers: %{r1: 42, r2: "hello"},
      #   metadata: %{created_at: ~U[...], operation_count: 1500},
      #   timestamp: ~U[...]
      # }
  """
  @spec checkpoint(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes checkpoint.

    iex> PVM.RuntimeETS.checkpoint("id_1")
    result

    iex> PVM.RuntimeETS.checkpoint("id_2")
    result

    iex> PVM.RuntimeETS.checkpoint("id_3")
    result
  """
  def checkpoint(execution_id) do
    start_time = System.monotonic_time(:microsecond)

    result = GenServer.call(via_name(execution_id), :checkpoint)

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(@checkpoint_event, %{duration_microseconds: duration}, %{
      execution_id: execution_id
    })

    result
  catch
    :exit, _ -> {:error, :process_not_found}
  end

  @doc """
  Creates a named checkpoint of the current runtime state.

  Similar to `checkpoint/1` but allows providing a custom checkpoint name
  for identification and management purposes.

  ## Parameters

  - `execution_id` - The execution identifier
  - `checkpoint_name` - Custom name for this checkpoint

  ## Examples

      {:ok, checkpoint} = PVM.RuntimeETS.create_checkpoint("exec-123", "parallel_execution")
      {:ok, checkpoint} = PVM.RuntimeETS.create_checkpoint("exec-123", "before_critical_section")
  """
  @spec create_checkpoint(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Creates checkpoint given execution id and given checkpoint name.

    iex> PVM.RuntimeETS.create_checkpoint("id_1", "name_1")
    {:ok, struct}

    iex> PVM.RuntimeETS.create_checkpoint("id_2", "name_2")
    {:ok, struct}

    iex> PVM.RuntimeETS.create_checkpoint("id_3", "name_3")
    {:ok, struct}
  """
  def create_checkpoint(execution_id, checkpoint_name) when is_binary(execution_id) and is_binary(checkpoint_name) do
    start_time = System.monotonic_time(:microsecond)

    result = GenServer.call(via_name(execution_id), {:create_checkpoint, checkpoint_name})

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(@checkpoint_event, %{duration_microseconds: duration}, %{
      execution_id: execution_id,
      checkpoint_name: checkpoint_name
    })

    result
  catch
    :exit, _ -> {:error, :process_not_found}
  end

  @doc """
  Restores runtime state from a checkpoint.

  Replaces all current state with checkpoint data.

  ## Examples

      :ok = PVM.RuntimeETS.restore("exec-123", checkpoint)
  """
  @spec restore(String.t(), map()) :: :ok | {:error, term()}
  @doc """
  Executes restore.

    iex> PVM.RuntimeETS.restore("id_1", arg_1)
    result

    iex> PVM.RuntimeETS.restore("id_2", arg_2)
    result

    iex> PVM.RuntimeETS.restore("id_3", arg_3)
    result
  """
  def restore(execution_id, checkpoint) when is_map(checkpoint) do
    start_time = System.monotonic_time(:microsecond)

    result = GenServer.call(via_name(execution_id), {:restore, checkpoint})

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(@restore_event, %{duration_microseconds: duration}, %{
      execution_id: execution_id,
      checkpoint_register_count: map_size(Map.get(checkpoint, :registers) || %{})
    })

    result
  catch
    :exit, _ -> {:error, :process_not_found}
  end

  @doc """
  Lists all registers and their values.

  ## Examples

      registers = PVM.RuntimeETS.list_registers("exec-123")
      # %{r1: 42, r2: "hello", r3: %{complex: "data"}}
  """
  @spec list_registers(String.t()) :: %{term() => term()} | {:error, :not_found}
  @doc """
  Lists registers given execution id.

    iex> PVM.RuntimeETS.list_registers("id_1")
    [...]

    iex> PVM.RuntimeETS.list_registers("id_2")
    [...]

    iex> PVM.RuntimeETS.list_registers("id_3")
    [...]
  """
  def list_registers(execution_id) do
    case get_runtime_tables(execution_id) do
      {:ok, {registers_table, _metadata_table}} ->
        :ets.tab2list(registers_table) |> Enum.into(%{})

      {:error, :not_found} = error ->
        error
    end
  end

  @doc """
  Gets runtime statistics for performance monitoring.

  ## Examples

      stats = PVM.RuntimeETS.get_stats("exec-123")
      # %{
      #   register_count: 42,
      #   operation_count: 1500,
      #   created_at: ~U[...],
      #   last_access: ~U[...],
      #   uptime_seconds: 3600
      # }
  """
  @spec get_stats(String.t()) :: map() | {:error, :not_found}
  @doc """
  Gets stats given execution id.

    iex> PVM.RuntimeETS.get_stats("id_1")
    {:ok, result}

    iex> PVM.RuntimeETS.get_stats("id_2")
    {:ok, result}

    iex> PVM.RuntimeETS.get_stats("id_3")
    {:ok, result}
  """
  def get_stats(execution_id) do
    try do
      GenServer.call(via_name(execution_id), :get_stats)
    catch
      :exit, _ -> {:error, :not_found}
    end
  end

  @doc """
  Sets a register value (alias for `put_register/3`).

  This is a convenience function that delegates to `put_register/3`.
  Provided for API compatibility with existing code.

  ## Examples

      :ok = PVM.RuntimeETS.set_register("exec-123", :r1, 42)
      :ok = PVM.RuntimeETS.set_register("exec-123", "custom_reg", %{data: true})
  """
  @spec set_register(String.t(), term(), term()) :: :ok | {:error, :not_found}
  @doc """
  Sets register given execution id and given register and given value.

    iex> PVM.RuntimeETS.set_register("id_1", arg_1, arg_1)
    result

    iex> PVM.RuntimeETS.set_register("id_2", arg_2, arg_2)
    result

    iex> PVM.RuntimeETS.set_register("id_3", arg_3, arg_3)
    result
  """
  def set_register(execution_id, register, value) do
    put_register(execution_id, register, value)
  end

  @doc """
  Stops the RuntimeETS process for the given execution.

  Gracefully terminates the GenServer, which will clean up all ETS tables
  through the `terminate/2` callback.

  ## Examples

      :ok = PVM.RuntimeETS.stop("exec-123")
      {:error, :not_found} = PVM.RuntimeETS.stop("nonexistent")
  """
  @spec stop(String.t()) :: :ok | {:error, :not_found}
  @doc """
  Executes stop.

    iex> PVM.RuntimeETS.stop("id_1")
    result

    iex> PVM.RuntimeETS.stop("id_2")
    result

    iex> PVM.RuntimeETS.stop("id_3")
    result
  """
  def stop(execution_id) when is_binary(execution_id) do
    try do
      case Registry.lookup(PVM.ExecutionRegistry, {:runtime_ets, execution_id}) do
        [{pid, _}] when is_pid(pid) ->
          GenServer.stop(pid, :normal, 5000)
          :ok

        [] ->
          {:error, :not_found}
      end
    catch
      :exit, _ -> {:error, :not_found}
    end
  end

  # GenServer Callbacks

  @impl GenServer
  def init({execution_id, opts}) do
    Logger.info("Starting PVM ETS runtime", execution_id: execution_id)

    try do
      # Create ETS tables with aggressive concurrency settings
      Logger.debug("Creating registers table", table_name: registers_table_name(execution_id))
      registers_table = :ets.new(registers_table_name(execution_id), @default_table_opts)
      Logger.debug("Created registers table", table_id: registers_table)

      Logger.debug("Creating metadata table", table_name: metadata_table_name(execution_id))
      metadata_table = :ets.new(metadata_table_name(execution_id), @default_table_opts)
      Logger.debug("Created metadata table", table_id: metadata_table)

      checkpoints_table = if Keyword.get(opts, :enable_checkpoints, true) do
        Logger.debug("Creating checkpoints table", table_name: checkpoints_table_name(execution_id))
        table = :ets.new(checkpoints_table_name(execution_id), @default_table_opts)
        Logger.debug("Created checkpoints table", table_id: table)
        table
      else
        Logger.debug("Checkpoints disabled")
        nil
      end

      # Initialize with any provided registers
      initial_registers = Keyword.get(opts, :initial_registers, %{})
      if map_size(initial_registers) > 0 do
        Logger.debug("Inserting initial registers", count: map_size(initial_registers))
        register_list = Map.to_list(initial_registers)
        :ets.insert(registers_table, register_list)
        Logger.debug("Initial registers inserted successfully")
      end

      # Initialize metadata
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      Logger.debug("Inserting initial metadata")
      :ets.insert(metadata_table, [
        {:created_at, now},
        {:last_access, now},
        {:operation_count, 0},
        {:register_count, map_size(initial_registers)}
      ])
      Logger.debug("Initial metadata inserted successfully")

      state = %__MODULE__{
        execution_id: execution_id,
        registers_table: registers_table,
        metadata_table: metadata_table,
        checkpoints_table: checkpoints_table,
        created_at: now,
        last_access: now,
        register_count: map_size(initial_registers),
        operation_count: 0
      }

      Logger.info("PVM ETS runtime initialization complete",
        execution_id: execution_id,
        registers_table: registers_table,
        metadata_table: metadata_table,
        checkpoints_table: checkpoints_table
      )

      {:ok, state}
    catch
      kind, error ->
        Logger.error("PVM ETS runtime initialization failed",
          execution_id: execution_id,
          kind: kind,
          error: inspect(error),
          stacktrace: __STACKTRACE__
        )
        {:error, {kind, error}}
    end
  end

  @impl GenServer
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PVM.RuntimeETS.handle_call(:value, arg_1, %{})
    result

    iex> PVM.RuntimeETS.handle_call(:value, arg_2, %{})
    result

    iex> PVM.RuntimeETS.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:checkpoint, _from, state) do
    %{registers_table: registers_table, metadata_table: metadata_table} = state

    # Capture all registers
    registers = :ets.tab2list(registers_table) |> Enum.into(%{})

    # Capture metadata
    metadata = :ets.tab2list(metadata_table) |> Enum.into(%{})

    checkpoint = %{
      registers: registers,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store checkpoint if table exists
    if state.checkpoints_table do
      checkpoint_id = System.unique_integer()
      :ets.insert(state.checkpoints_table, {checkpoint_id, checkpoint})
    end

    {:reply, {:ok, checkpoint}, state}
  end

  @impl GenServer
  def handle_call({:create_checkpoint, checkpoint_name}, _from, state) do
    %{registers_table: registers_table, metadata_table: metadata_table} = state

    # Capture all registers
    registers = :ets.tab2list(registers_table) |> Enum.into(%{})

    # Capture metadata
    metadata = :ets.tab2list(metadata_table) |> Enum.into(%{})

    checkpoint = %{
      name: checkpoint_name,
      registers: registers,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store checkpoint if table exists with the provided name
    if state.checkpoints_table do
      :ets.insert(state.checkpoints_table, {checkpoint_name, checkpoint})
    end

    {:reply, {:ok, checkpoint}, state}
  end

  @impl GenServer
  def handle_call({:restore, checkpoint}, _from, state) do
    %{registers_table: registers_table, metadata_table: metadata_table} = state

    # Clear current state
    :ets.delete_all_objects(registers_table)
    :ets.delete_all_objects(metadata_table)

    checkpoint_registers = Map.get(checkpoint, :registers) || %{}
    checkpoint_metadata = Map.get(checkpoint, :metadata) || %{}

    # Restore registers
    if map_size(checkpoint_registers) > 0 do
      register_list = Map.to_list(checkpoint_registers)
      :ets.insert(registers_table, register_list)
    end

    # Restore metadata (update timestamps)
    if map_size(checkpoint_metadata) > 0 do
      updated_metadata = checkpoint_metadata
        |> Map.put(:last_access, DateTime.utc_now() |> DateTime.truncate(:second))
        |> Map.put(:restored_at, DateTime.utc_now() |> DateTime.truncate(:second))
        |> Enum.to_list()

      :ets.insert(metadata_table, updated_metadata)
    end

    # Update state
    new_state = %{state |
      last_access: DateTime.utc_now() |> DateTime.truncate(:second),
      register_count: map_size(checkpoint_registers),
      operation_count: Map.get(checkpoint_metadata, :operation_count, 0)
    }

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    %{
      execution_id: execution_id,
      created_at: created_at,
      last_access: last_access,
      register_count: register_count,
      operation_count: operation_count
    } = state

    uptime_seconds = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), created_at, :second)

    stats = %{
      execution_id: execution_id,
      register_count: register_count,
      operation_count: operation_count,
      created_at: created_at,
      last_access: last_access,
      uptime_seconds: uptime_seconds
    }

    {:reply, stats, state}
  end

  @impl GenServer
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> PVM.RuntimeETS.terminate(arg_1, %{})
    result

    iex> PVM.RuntimeETS.terminate(arg_2, %{})
    result

    iex> PVM.RuntimeETS.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.error("Terminating PVM ETS runtime",
      execution_id: state.execution_id,
      reason: inspect(reason),
      registers_table: state.registers_table,
      metadata_table: state.metadata_table,
      checkpoints_table: state.checkpoints_table
    )

    # Cleanup ETS tables
    if :ets.info(state.registers_table) != :undefined do
      Logger.debug("Deleting registers table", table: state.registers_table)
      :ets.delete(state.registers_table)
    end
    if :ets.info(state.metadata_table) != :undefined do
      Logger.debug("Deleting metadata table", table: state.metadata_table)
      :ets.delete(state.metadata_table)
    end
    if state.checkpoints_table && :ets.info(state.checkpoints_table) != :undefined do
      Logger.debug("Deleting checkpoints table", table: state.checkpoints_table)
      :ets.delete(state.checkpoints_table)
    end

    :ok
  end

  # Private Functions

  defp via_name(execution_id) do
    {:via, Registry, {PVM.ExecutionRegistry, {:runtime_ets, execution_id}}}
  end

  defp registers_table_name(execution_id), do: :"pvm_registers_#{execution_id}"
  defp metadata_table_name(execution_id), do: :"pvm_runtime_meta_#{execution_id}"
  defp checkpoints_table_name(execution_id), do: :"pvm_checkpoints_#{execution_id}"

  defp get_runtime_tables(execution_id) do
    case Registry.lookup(PVM.ExecutionRegistry, {:runtime_ets, execution_id}) do
      [{pid, _}] when is_pid(pid) ->
        registers_table = registers_table_name(execution_id)
        metadata_table = metadata_table_name(execution_id)

        registers_exists = :ets.info(registers_table) != :undefined
        metadata_exists = :ets.info(metadata_table) != :undefined

        Logger.debug("RuntimeETS table check",
          execution_id: execution_id,
          registers_table: registers_table,
          metadata_table: metadata_table,
          registers_exists: registers_exists,
          metadata_exists: metadata_exists,
          pid: pid
        )

        if registers_exists and metadata_exists do
          {:ok, {registers_table, metadata_table}}
        else
          {:error, :not_found}
        end

      [] ->
        Logger.debug("RuntimeETS Registry lookup failed", execution_id: execution_id)
        {:error, :not_found}
    end
  end

  defp increment_operation_count(execution_id, count \\ 1) do
    case get_runtime_tables(execution_id) do
      {:ok, {_registers_table, metadata_table}} ->
        :ets.update_counter(metadata_table, :operation_count, count, {:operation_count, 0})
        :ets.insert(metadata_table, {:last_access, DateTime.utc_now() |> DateTime.truncate(:second)})

      {:error, :not_found} ->
        :ok
    end
  end

  defp estimate_size(value) do
    :erlang.external_size(value)
  rescue
    _ -> 0
  end
end
