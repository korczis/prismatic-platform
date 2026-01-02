defmodule PVM.RuntimeRegistry do
  @moduledoc """
  Process registry for PVM runtime execution tracking.

  Manages registration and lookup of PVM execution processes,
  providing fast access to runtime state and execution metadata.
  Built on Elixir's Registry for high-performance process discovery.

  ## Features

  - **Fast Lookup**: O(1) process discovery by execution ID
  - **Metadata Storage**: Store execution context with registrations
  - **Automatic Cleanup**: Dead processes automatically removed
  - **Concurrent Access**: Supports thousands of concurrent registrations
  - **ETS Monitoring**: Optional ETS table for extended metadata

  ## Usage

      # Register PVM execution
      :ok = PVM.RuntimeRegistry.register("exec-123", %{
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        program_id: "osint-email-investigation"
      })

      # Find execution process
      {:ok, pid} = PVM.RuntimeRegistry.lookup("exec-123")

      # Get execution metadata
      {:ok, metadata} = PVM.RuntimeRegistry.get_metadata("exec-123")

  ## Registry Schema

  - **Key**: Execution ID (string)
  - **Value**: PID of execution process
  - **Metadata**: Execution context and status information

  """

  use GenServer

  require Logger

  @name __MODULE__
  @registry_name PVM.ExecutionRegistry
  @ets_table :pvm_execution_metadata

  # Telemetry events
  @register_event [:pvm, :runtime_registry, :register]
  @unregister_event [:pvm, :runtime_registry, :unregister]
  @lookup_event [:pvm, :runtime_registry, :lookup]

  @doc """
  Starts the runtime registry.

  Initializes the underlying Registry and optional ETS table for metadata storage.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PVM.RuntimeRegistry.start_link(arg_1)
    result

    iex> PVM.RuntimeRegistry.start_link(arg_2)
    result

    iex> PVM.RuntimeRegistry.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: @name)
  end

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.RuntimeRegistry.init([])
    result

    iex> PVM.RuntimeRegistry.init([])
    result

    iex> PVM.RuntimeRegistry.init([])
    result
  """
  def init(opts) do
    Logger.info("Starting PVM runtime registry")

    # Use dynamic registry name based on supervisor for testing
    registry_name = Keyword.get(opts, :registry_name, @registry_name)
    ets_table = Keyword.get(opts, :ets_table, @ets_table)

    # Start the Registry if not already started
    registry_result = case Registry.start_link(keys: :unique, name: registry_name) do
      {:ok, registry_pid} ->
        Logger.info("Started PVM execution registry", registry_pid: registry_pid)
        {:ok, registry_pid}

      {:error, {:already_started, registry_pid}} ->
        Logger.info("PVM execution registry already running", registry_pid: registry_pid)
        {:ok, registry_pid}

      {:error, reason} ->
        Logger.error("Failed to start PVM execution registry", reason: reason)
        {:error, reason}
    end

    case registry_result do
      {:ok, registry_pid} ->
        # Create ETS table for extended metadata
        ets_result = try do
          case :ets.new(ets_table, [:set, :protected, :named_table, {:read_concurrency, true}]) do
            ^ets_table ->
              Logger.info("Created PVM metadata ETS table")
              {:ok, ets_table}
            _ ->
              {:error, :ets_creation_failed}
          end
        rescue
          ArgumentError ->
            # Table already exists
            Logger.info("PVM metadata ETS table already exists")
            {:ok, ets_table}
        end

        case ets_result do
          {:ok, _ets_table} ->
            :telemetry.execute([:pvm, :runtime_registry, :start], %{system_time: System.system_time()}, %{})

            {:ok, %{
              registry_pid: registry_pid,
              registry_name: registry_name,
              ets_table: ets_table
            }}

          {:error, reason} ->
            Logger.error("Failed to create PVM metadata ETS table", reason: reason)
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Registers a PVM execution process.

  ## Parameters

  - `execution_id` - Unique identifier for the execution
  - `metadata` - Optional metadata map (default: empty map)

  ## Examples

      # Basic registration
      :ok = PVM.RuntimeRegistry.register("exec-123")

      # Registration with metadata
      :ok = PVM.RuntimeRegistry.register("exec-456", %{
        program_id: "email-investigation",
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        priority: :high
      })

  """
  @spec register(String.t(), map()) :: :ok | {:error, term()}
  @doc """
  Executes register.

    iex> PVM.RuntimeRegistry.register("id_1", arg_1)
    result

    iex> PVM.RuntimeRegistry.register("id_2", arg_2)
    result

    iex> PVM.RuntimeRegistry.register("id_3", arg_3)
    result
  """
  def register(execution_id, metadata \\ %{}) do
    GenServer.call(@name, {:register, execution_id, metadata})
  end

  @doc """
  Unregisters a PVM execution process.

  ## Parameters

  - `execution_id` - Execution identifier to unregister

  """
  @spec unregister(String.t()) :: :ok
  @doc """
  Executes unregister.

    iex> PVM.RuntimeRegistry.unregister("id_1")
    result

    iex> PVM.RuntimeRegistry.unregister("id_2")
    result

    iex> PVM.RuntimeRegistry.unregister("id_3")
    result
  """
  def unregister(execution_id) do
    GenServer.call(@name, {:unregister, execution_id})
  end

  @doc """
  Looks up a PVM execution process by ID.

  Returns the PID of the process handling the execution.

  ## Examples

      {:ok, pid} = PVM.RuntimeRegistry.lookup("exec-123")
      {:error, :not_found} = PVM.RuntimeRegistry.lookup("nonexistent")

  """
  @spec lookup(String.t()) :: {:ok, pid()} | {:error, :not_found}
  @doc """
  Executes lookup.

    iex> PVM.RuntimeRegistry.lookup("id_1")
    result

    iex> PVM.RuntimeRegistry.lookup("id_2")
    result

    iex> PVM.RuntimeRegistry.lookup("id_3")
    result
  """
  def lookup(execution_id) do
    GenServer.call(@name, {:lookup, execution_id})
  end

  @doc """
  Gets metadata for a PVM execution.

  Returns metadata stored during registration.

  ## Examples

      {:ok, metadata} = PVM.RuntimeRegistry.get_metadata("exec-123")
      # %{program_id: "email-investigation", started_at: ~U[...]}

  """
  @spec get_metadata(String.t()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets metadata given execution id.

    iex> PVM.RuntimeRegistry.get_metadata("id_1")
    {:ok, result}

    iex> PVM.RuntimeRegistry.get_metadata("id_2")
    {:ok, result}

    iex> PVM.RuntimeRegistry.get_metadata("id_3")
    {:ok, result}
  """
  def get_metadata(execution_id) do
    GenServer.call(@name, {:get_metadata, execution_id})
  end

  @doc """
  Lists all registered executions.

  Returns list of execution IDs with their PIDs and metadata.

  ## Examples

      executions = PVM.RuntimeRegistry.list_executions()
      # [
      #   %{id: "exec-123", pid: #PID<0.456.0>, metadata: %{...}},
      #   %{id: "exec-456", pid: #PID<0.789.0>, metadata: %{...}}
      # ]

  """
  @spec list_executions() :: [%{id: String.t(), pid: pid(), metadata: map()}]
  def list_executions do
    GenServer.call(@name, :list_executions)
  end

  @doc """
  Counts the number of registered executions.

  ## Examples

      count = PVM.RuntimeRegistry.count()
      # 42

  """
  @spec count() :: non_neg_integer()
  def count do
    GenServer.call(@name, :count)
  end

  @doc """
  Gets health status of the runtime registry.

  ## Examples

      health = PVM.RuntimeRegistry.health_check()
      # %{
      #   status: :healthy,
      #   registry_pid: #PID<0.123.0>,
      #   executions: 5,
      #   ets_size: 5
      # }

  """
  @spec health_check() :: %{
          status: :healthy | :unhealthy,
          registry_pid: pid() | nil,
          executions: non_neg_integer(),
          ets_size: non_neg_integer()
        }
  def health_check do
    try do
      GenServer.call(@name, :health_check)
    catch
      :exit, _ -> %{
        status: :unhealthy,
        registry_pid: nil,
        executions: 0,
        ets_size: 0
      }
    end
  end

  # GenServer callbacks

  @impl GenServer
  def handle_call({:register, execution_id, metadata}, {from_pid, _tag}, state) do
    %{registry_name: registry_name, ets_table: ets_table} = state

    # Registry.register automatically uses from_pid as value
    case Registry.register(registry_name, execution_id, metadata) do
      {:ok, _owner} ->
        # Store extended metadata in ETS
        :ets.insert(ets_table, {execution_id, metadata})

        :telemetry.execute(@register_event, %{count: 1}, %{
          execution_id: execution_id,
          metadata_keys: Map.keys(metadata)
        })

        Logger.debug("Registered PVM execution",
          execution_id: execution_id,
          pid: from_pid,
          metadata: metadata
        )
        {:reply, :ok, state}

      {:error, {:already_registered, _pid}} = error ->
        Logger.warning("PVM execution already registered", execution_id: execution_id)
        {:reply, error, state}

      {:error, reason} = error ->
        Logger.error("Failed to register PVM execution",
          execution_id: execution_id,
          reason: reason
        )
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:unregister, execution_id}, {from_pid, _tag}, state) do
    %{registry_name: registry_name, ets_table: ets_table} = state

    Registry.unregister(registry_name, execution_id)

    # Remove metadata from ETS
    :ets.delete(ets_table, execution_id)

    :telemetry.execute(@unregister_event, %{count: 1}, %{execution_id: execution_id})

    Logger.debug("Unregistered PVM execution", execution_id: execution_id, pid: from_pid)
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call({:lookup, execution_id}, _from, state) do
    %{registry_name: registry_name} = state

    :telemetry.execute(@lookup_event, %{count: 1}, %{execution_id: execution_id})

    result = case Registry.lookup(registry_name, execution_id) do
      [{pid, _metadata}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end

    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:get_metadata, execution_id}, _from, state) do
    %{ets_table: ets_table} = state

    result = case :ets.lookup(ets_table, execution_id) do
      [{^execution_id, metadata}] -> {:ok, metadata}
      [] -> {:error, :not_found}
    end

    {:reply, result, state}
  end

  @impl GenServer
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given state.

    iex> PVM.RuntimeRegistry.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> PVM.RuntimeRegistry.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> PVM.RuntimeRegistry.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:list_executions, _from, state) do
    %{registry_name: registry_name, ets_table: ets_table} = state

    executions = Registry.select(registry_name, [{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
    |> Enum.map(fn {execution_id, pid, registry_metadata} ->
      # Get extended metadata from ETS
      extended_metadata = case :ets.lookup(ets_table, execution_id) do
        [{^execution_id, metadata}] -> metadata
        [] -> %{}
      end

      # Merge registry metadata with extended metadata
      full_metadata = Map.merge(registry_metadata, extended_metadata)

      %{id: execution_id, pid: pid, metadata: full_metadata}
    end)

    {:reply, executions, state}
  end

  @impl GenServer
  def handle_call(:count, _from, state) do
    %{registry_name: registry_name} = state
    count = Registry.count(registry_name)
    {:reply, count, state}
  end

  @impl GenServer
  def handle_call(:health_check, _from, state) do
    %{registry_name: registry_name, registry_pid: registry_pid, ets_table: ets_table} = state

    executions = Registry.count(registry_name)

    ets_info = try do
      :ets.info(ets_table, :size)
    rescue
      ArgumentError -> 0
    end

    status = if Process.alive?(registry_pid) && executions >= 0 && ets_info >= 0 do
      :healthy
    else
      :unhealthy
    end

    health = %{
      status: status,
      registry_pid: registry_pid,
      executions: executions,
      ets_size: ets_info || 0
    }

    {:reply, health, state}
  end
end
