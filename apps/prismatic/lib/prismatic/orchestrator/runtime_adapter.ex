defmodule Prismatic.Orchestrator.RuntimeAdapter do
  @moduledoc """
  ETS wrapper and runtime adapter for orchestrator infrastructure.

  Provides standardized interfaces for runtime operations including ETS table
  management, process operations, and system utilities needed by orchestrator
  components.

  ## Features

  - ETS table creation and management
  - Process utilities and monitoring
  - System state queries
  - Runtime configuration access
  - Error handling and logging

  ## Usage

      # Create ETS table for session storage
      table = RuntimeAdapter.create_ets_table(:sessions, [:set, :protected, :named_table])

      # Get current system time
      timestamp = RuntimeAdapter.system_time()

      # Check if process is alive
      is_alive = RuntimeAdapter.process_alive?(pid)

  """

  require Logger

  @doc """
  Create ETS table with standard options.

  ## Parameters

    * `table_name` - Name for the ETS table (atom)
    * `options` - ETS options list (default: [:set, :protected, :named_table])

  ## Returns

  ETS table reference or table name if named_table option used

  ## Examples

      iex> RuntimeAdapter.create_ets_table(:test_table, [:set, :protected, :named_table])
      :test_table

      iex> RuntimeAdapter.create_ets_table(:unnamed_table, [:set, :protected])
      #Reference<0.1234567890.1234567.123456>

  """
  @spec create_ets_table(atom(), list()) :: :ets.table() | atom()
  def create_ets_table(table_name, options \\ [:set, :protected, :named_table]) do
    Logger.debug("Creating ETS table #{table_name} with options: #{inspect(options)}")

    try do
      table_ref = :ets.new(table_name, options)

      Logger.info("Created ETS table: #{table_name}")
      table_ref
    rescue
      error in ArgumentError ->
        Logger.error("Failed to create ETS table #{table_name}: #{inspect(error)}")
        reraise error, __STACKTRACE__
    end
  end

  @doc """
  Delete ETS table safely.

  ## Parameters

    * `table` - ETS table reference or name

  ## Returns

  `:ok` if successful, `{:error, reason}` if failed

  ## Examples

      iex> RuntimeAdapter.delete_ets_table(:test_table)
      :ok

      iex> RuntimeAdapter.delete_ets_table(:nonexistent_table)
      {:error, :badarg}

  """
  @spec delete_ets_table(:ets.table()) :: :ok | {:error, term()}
  def delete_ets_table(table) do
    try do
      :ets.delete(table)
      Logger.info("Deleted ETS table: #{inspect(table)}")
      :ok
    catch
      :error, :badarg ->
        Logger.warning("Attempted to delete non-existent ETS table: #{inspect(table)}")
        {:error, :badarg}
    end
  end

  @doc """
  Check if ETS table exists.

  ## Parameters

    * `table` - ETS table reference or name

  ## Returns

  `true` if table exists, `false` otherwise

  ## Examples

      iex> RuntimeAdapter.ets_table_exists?(:existing_table)
      true

      iex> RuntimeAdapter.ets_table_exists?(:nonexistent_table)
      false

  """
  @spec ets_table_exists?(:ets.table()) :: boolean()
  def ets_table_exists?(table) do
    try do
      :ets.info(table, :name)
      true
    catch
      :error, :badarg -> false
    end
  end

  @doc """
  Get current system time in various units.

  ## Parameters

    * `unit` - Time unit (default: :millisecond)

  ## Returns

  Current system time as integer

  ## Examples

      iex> RuntimeAdapter.system_time()
      1701234567890

      iex> RuntimeAdapter.system_time(:second)
      1701234567

  """
  @spec system_time(:second | :millisecond | :microsecond | :nanosecond) :: integer()
  def system_time(unit \\ :millisecond) do
    System.system_time(unit)
  end

  @doc """
  Get current monotonic time for measuring durations.

  ## Parameters

    * `unit` - Time unit (default: :millisecond)

  ## Returns

  Monotonic time as integer

  ## Examples

      iex> start_time = RuntimeAdapter.monotonic_time()
      iex> # ... some operation ...
      iex> end_time = RuntimeAdapter.monotonic_time()
      iex> duration = end_time - start_time

  """
  @spec monotonic_time(:second | :millisecond | :microsecond | :nanosecond) :: integer()
  def monotonic_time(unit \\ :millisecond) do
    System.monotonic_time(unit)
  end

  @doc """
  Check if process is alive.

  ## Parameters

    * `pid` - Process identifier

  ## Returns

  `true` if process is alive, `false` otherwise

  ## Examples

      iex> RuntimeAdapter.process_alive?(self())
      true

      iex> RuntimeAdapter.process_alive?(spawn(fn -> :ok end))
      false  # Process exits immediately

  """
  @spec process_alive?(pid()) :: boolean()
  def process_alive?(pid) when is_pid(pid) do
    Process.alive?(pid)
  end

  @doc """
  Get process information.

  ## Parameters

    * `pid` - Process identifier
    * `item` - Information item to retrieve (default: :status)

  ## Returns

  Process information or `nil` if process doesn't exist

  ## Examples

      iex> RuntimeAdapter.process_info(self(), :status)
      :running

      iex> RuntimeAdapter.process_info(self(), :message_queue_len)
      0

  """
  @spec process_info(pid(), atom()) :: term() | nil
  def process_info(pid, item \\ :status) when is_pid(pid) do
    Process.info(pid, item)
  end

  @doc """
  Get unique integer for identifiers.

  ## Parameters

    * `modifiers` - List of modifiers (optional)

  ## Returns

  Unique positive integer

  ## Examples

      iex> RuntimeAdapter.unique_integer()
      123456789

      iex> RuntimeAdapter.unique_integer([:positive])
      987654321

  """
  @spec unique_integer(list()) :: integer()
  def unique_integer(modifiers \\ []) do
    System.unique_integer(modifiers)
  end

  @doc """
  Send message to process after delay.

  ## Parameters

    * `pid` - Target process identifier
    * `message` - Message to send
    * `time_ms` - Delay in milliseconds

  ## Returns

  Timer reference

  ## Examples

      iex> timer_ref = RuntimeAdapter.send_after(self(), :timeout, 5000)
      iex> # Message :timeout will be received after 5 seconds

  """
  @spec send_after(pid(), term(), non_neg_integer()) :: reference()
  def send_after(pid, message, time_ms) do
    Process.send_after(pid, message, time_ms)
  end

  @doc """
  Cancel timer.

  ## Parameters

    * `timer_ref` - Timer reference from send_after

  ## Returns

  Time remaining in milliseconds or `false` if timer already expired

  ## Examples

      iex> timer_ref = RuntimeAdapter.send_after(self(), :timeout, 5000)
      iex> RuntimeAdapter.cancel_timer(timer_ref)
      4950  # Approximately 4950ms remaining

  """
  @spec cancel_timer(reference()) :: non_neg_integer() | false
  def cancel_timer(timer_ref) do
    Process.cancel_timer(timer_ref)
  end

  @doc """
  Get application environment variable.

  ## Parameters

    * `app` - Application name (atom)
    * `key` - Configuration key
    * `default` - Default value if not found

  ## Returns

  Configuration value or default

  ## Examples

      iex> RuntimeAdapter.get_env(:prismatic, :orchestrator_config, %{})
      %{timeout: 30_000, max_retries: 3}

  """
  @spec get_env(atom(), atom(), term()) :: term()
  def get_env(app, key, default \\ nil) do
    Application.get_env(app, key, default)
  end

  @doc """
  Get current node name.

  ## Returns

  Current node name as atom

  ## Examples

      iex> RuntimeAdapter.node_name()
      :nonode@nohost

  """
  @spec node_name() :: atom()
  def node_name do
    node()
  end

  @doc """
  Get list of connected nodes.

  ## Returns

  List of connected node names

  ## Examples

      iex> RuntimeAdapter.connected_nodes()
      [:node1@host1, :node2@host2]

  """
  @spec connected_nodes() :: [atom()]
  def connected_nodes do
    Node.list()
  end

  @doc """
  Get system statistics.

  ## Returns

  Map containing various system statistics

  ## Examples

      iex> stats = RuntimeAdapter.system_stats()
      iex> Map.get(stats, :process_count)
      1234

  """
  @spec system_stats() :: map()
  def system_stats do
    %{
      process_count: length(Process.list()),
      memory_usage: :erlang.memory(),
      system_info: %{
        otp_release: :erlang.system_info(:otp_release),
        version: :erlang.system_info(:version),
        system_version: :erlang.system_info(:system_version)
      },
      scheduler_info: %{
        schedulers: :erlang.system_info(:schedulers),
        schedulers_online: :erlang.system_info(:schedulers_online)
      }
    }
  end

  @doc """
  Generate secure random bytes.

  ## Parameters

    * `size` - Number of bytes to generate

  ## Returns

  Binary with random bytes

  ## Examples

      iex> random_bytes = RuntimeAdapter.random_bytes(16)
      iex> byte_size(random_bytes)
      16

  """
  @spec random_bytes(non_neg_integer()) :: binary()
  def random_bytes(size) when is_integer(size) and size >= 0 do
    :crypto.strong_rand_bytes(size)
  end

  @doc """
  Create directory if it doesn't exist.

  ## Parameters

    * `path` - Directory path

  ## Returns

  `:ok` if successful, `{:error, reason}` if failed

  ## Examples

      iex> RuntimeAdapter.ensure_dir("logs/orchestrator")
      :ok

  """
  @spec ensure_dir(Path.t()) :: :ok | {:error, term()}
  def ensure_dir(path) do
    case File.mkdir_p(path) do
      :ok ->
        Logger.debug("Ensured directory exists: #{path}")
        :ok

      {:error, reason} = error ->
        Logger.error("Failed to create directory #{path}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Check if file exists.

  ## Parameters

    * `path` - File path

  ## Returns

  `true` if file exists, `false` otherwise

  ## Examples

      iex> RuntimeAdapter.file_exists?("config/config.exs")
      true

  """
  @spec file_exists?(Path.t()) :: boolean()
  def file_exists?(path) do
    File.exists?(path)
  end

  @doc """
  Get current working directory.

  ## Returns

  Current working directory path or error

  ## Examples

      iex> {:ok, cwd} = RuntimeAdapter.current_dir()
      iex> is_binary(cwd)
      true

  """
  @spec current_dir() :: {:ok, String.t()} | {:error, term()}
  def current_dir do
    File.cwd()
  end

  @doc """
  Execute function with timeout.

  ## Parameters

    * `fun` - Function to execute
    * `timeout_ms` - Timeout in milliseconds

  ## Returns

  Function result or `:timeout` error

  ## Examples

      iex> RuntimeAdapter.execute_with_timeout(fn -> :ok end, 5000)
      {:ok, :ok}

      iex> RuntimeAdapter.execute_with_timeout(fn -> Process.sleep(10_000) end, 1000)
      {:error, :timeout}

  """
  @spec execute_with_timeout(function(), non_neg_integer()) ::
          {:ok, term()} | {:error, :timeout}
  def execute_with_timeout(fun, timeout_ms) when is_function(fun, 0) do
    task = Task.async(fun)

    case Task.yield(task, timeout_ms) do
      {:ok, result} ->
        {:ok, result}

      nil ->
        Task.shutdown(task, :brutal_kill)
        {:error, :timeout}
    end
  end

  @doc """
  Create GenServer child specification.

  ## Parameters

    * `module` - GenServer module
    * `args` - Initialization arguments
    * `opts` - Child specification options

  ## Returns

  Child specification map

  ## Examples

      iex> spec = RuntimeAdapter.child_spec(MyGenServer, [], name: MyGenServer)
      iex> spec.id
      MyGenServer

  """
  @spec child_spec(module(), list(), keyword()) :: Supervisor.child_spec()
  def child_spec(module, args, opts \\ []) do
    %{
      id: Keyword.get(opts, :id, module),
      start: {module, :start_link, [args]},
      restart: Keyword.get(opts, :restart, :permanent),
      shutdown: Keyword.get(opts, :shutdown, 5000),
      type: Keyword.get(opts, :type, :worker)
    }
  end

  @doc """
  Insert entry into ETS table.

  ## Parameters

    * `table` - ETS table reference or name
    * `entry` - Entry to insert (tuple)

  ## Returns

  `true` on success

  ## Examples

      iex> RuntimeAdapter.ets_insert(:sessions, {"session-123", %{status: :active}})
      true

  """
  @spec ets_insert(:ets.table(), tuple()) :: true
  def ets_insert(table, entry) do
    :ets.insert(table, entry)
  end

  @doc """
  Lookup entries in ETS table.

  ## Parameters

    * `table` - ETS table reference or name
    * `key` - Key to lookup

  ## Returns

  List of matching entries

  ## Examples

      iex> RuntimeAdapter.ets_lookup(:sessions, "session-123")
      [{"session-123", %{status: :active}}]

  """
  @spec ets_lookup(:ets.table(), term()) :: [tuple()]
  def ets_lookup(table, key) do
    :ets.lookup(table, key)
  end

  @doc """
  Convert ETS table to list.

  ## Parameters

    * `table` - ETS table reference or name

  ## Returns

  List of all entries

  ## Examples

      iex> RuntimeAdapter.ets_tab2list(:sessions)
      [{"session-123", %{...}}, {"session-456", %{...}}]

  """
  @spec ets_tab2list(:ets.table()) :: [tuple()]
  def ets_tab2list(table) do
    :ets.tab2list(table)
  end

  @doc """
  Delete entry from ETS table.

  ## Parameters

    * `table` - ETS table reference or name
    * `key` - Key to delete

  ## Returns

  `true` on success

  ## Examples

      iex> RuntimeAdapter.ets_delete(:sessions, "session-123")
      true

  """
  @spec ets_delete(:ets.table(), term()) :: true
  def ets_delete(table, key) do
    :ets.delete(table, key)
  end
end
