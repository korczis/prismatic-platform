defmodule Prismatic.Blackboard.Test.MockAdapter do
  @moduledoc """
  Mock storage adapter for testing blackboard persistence layer.

  Implements `PrismaticStorage.Adapter` behaviour with configurable success/failure modes,
  operation tracking, and latency simulation for comprehensive testing scenarios.

  ## Features

  - **Configurable Modes**: Success, failure, timeout, intermittent failure
  - **Operation Tracking**: Records all operations for verification
  - **Latency Simulation**: Simulate slow storage backends
  - **Error Injection**: Trigger specific error scenarios
  - **In-Memory Storage**: ETS-backed for test isolation

  ## Usage

      # Basic mock with default success mode
      {:ok, adapter} = MockAdapter.start_link(name: :test_adapter)

      # Mock with failure mode
      {:ok, adapter} = MockAdapter.start_link(name: :failing_adapter, mode: :failure)

      # Mock with latency simulation
      {:ok, adapter} = MockAdapter.start_link(
        name: :slow_adapter,
        mode: :success,
        latency_ms: 100
      )

      # Verify operations
      operations = MockAdapter.get_operations(:test_adapter)
      assert {:put, "frame-123", _data, _opts} in operations

      # Switch modes dynamically
      MockAdapter.set_mode(:test_adapter, :failure)

  ## Configuration Options

  - `:name` - Adapter name (required)
  - `:mode` - Operation mode (`:success`, `:failure`, `:timeout`, `:intermittent`)
  - `:latency_ms` - Simulated latency in milliseconds (default: 0)
  - `:failure_rate` - Failure rate for intermittent mode (default: 0.3)
  - `:timeout_ms` - Timeout duration for timeout mode (default: 5000)
  """

  use GenServer
  require Logger

  @behaviour PrismaticStorageCore.Traits.Storable

  # Trait system integration - required by PrismaticStorage
  def __adapter_traits__, do: [PrismaticStorageCore.Traits.Storable]

  @type mode :: :success | :failure | :timeout | :intermittent
  @type adapter_config :: %{
          name: atom(),
          mode: mode(),
          latency_ms: non_neg_integer(),
          failure_rate: float(),
          timeout_ms: pos_integer()
        }

  defstruct [
    :name,
    :ets_table,
    :operations,
    mode: :success,
    latency_ms: 0,
    failure_rate: 0.3,
    timeout_ms: 5000,
    call_count: 0
  ]

  ## Client API

  @doc """
  Starts a mock adapter with the given configuration.

  ## Options

  - `:name` - Adapter name (required, must be atom)
  - `:mode` - Operation mode (default: `:success`)
  - `:latency_ms` - Simulated latency (default: 0)
  - `:failure_rate` - Intermittent failure rate (default: 0.3)
  - `:timeout_ms` - Timeout duration (default: 5000)

  ## Examples

      {:ok, pid} = MockAdapter.start_link(name: :test_adapter)
      {:ok, pid} = MockAdapter.start_link(name: :slow_adapter, latency_ms: 200)
  """
  def start_link(opts) do
    name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Changes the adapter's operating mode dynamically.

  ## Examples

      MockAdapter.set_mode(:test_adapter, :failure)
      MockAdapter.set_mode(:test_adapter, :success)
  """
  def set_mode(adapter, mode) when mode in [:success, :failure, :timeout, :intermittent] do
    GenServer.call(adapter, {:set_mode, mode}, 30_000)
  end

  @doc """
  Sets the simulated latency in milliseconds.

  ## Examples

      MockAdapter.set_latency(:test_adapter, 100)
  """
  def set_latency(adapter, latency_ms) when is_integer(latency_ms) and latency_ms >= 0 do
    GenServer.call(adapter, {:set_latency, latency_ms}, 30_000)
  end

  @doc """
  Retrieves all recorded operations for verification.

  ## Examples

      operations = MockAdapter.get_operations(:test_adapter)
      assert {:put, "frame-123", %{}, []} in operations
  """
  def get_operations(adapter) do
    GenServer.call(adapter, :get_operations, 30_000)
  end

  @doc """
  Clears all recorded operations and ETS data.

  ## Examples

      :ok = MockAdapter.clear(:test_adapter)
  """
  def clear(adapter) do
    GenServer.call(adapter, :clear, 30_000)
  end

  @impl true
  def clear(adapter, opts) do
    GenServer.call(get_pid(adapter), {:clear_storage, opts}, 5_000)
  end

  @doc """
  Gets the current call count for the adapter.

  ## Examples

      count = MockAdapter.get_call_count(:test_adapter)
  """
  def get_call_count(adapter) do
    GenServer.call(adapter, :get_call_count, 30_000)
  end

  ## PrismaticStorageCore.Traits.Storable Callbacks

  # Helper to extract PID from adapter (handles both PID and struct wrapper)
  defp get_pid(%{pid: pid}) when is_pid(pid), do: pid
  defp get_pid(adapter) when is_pid(adapter), do: adapter
  defp get_pid(adapter_name) when is_atom(adapter_name), do: Process.whereis(adapter_name)

  @impl true
  def get(adapter, key, opts \\ []) do
    GenServer.call(get_pid(adapter), {:get, key, opts}, 5_000)
  end

  @impl true
  def put(adapter, key, value, opts \\ []) do
    GenServer.call(get_pid(adapter), {:put, key, value, opts}, 5_000)
  end

  @impl true
  def delete(adapter, key, opts \\ []) do
    GenServer.call(get_pid(adapter), {:delete, key, opts}, 5_000)
  end

  @impl true
  def get_batch(adapter, keys, opts \\ []) do
    GenServer.call(get_pid(adapter), {:get_batch, keys, opts}, 5_000)
  end

  @impl true
  def put_batch(adapter, items, opts \\ []) do
    GenServer.call(get_pid(adapter), {:put_batch, items, opts}, 5_000)
  end

  @impl true
  def delete_batch(adapter, keys, opts \\ []) do
    GenServer.call(get_pid(adapter), {:delete_batch, keys, opts}, 5_000)
  end

  @impl true
  def exists?(adapter, key, opts \\ []) do
    GenServer.call(get_pid(adapter), {:exists?, key, opts}, 5_000)
  end

  @impl true
  def list_keys(adapter, opts \\ []) do
    GenServer.call(get_pid(adapter), {:list_keys, opts}, 5_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    name = Keyword.fetch!(opts, :name)
    mode = Keyword.get(opts, :mode, :success)
    latency_ms = Keyword.get(opts, :latency_ms, 0)
    failure_rate = Keyword.get(opts, :failure_rate, 0.3)
    timeout_ms = Keyword.get(opts, :timeout_ms, 5000)

    # Create ETS table for storage
    ets_table = :ets.new(:"#{name}_storage", [:set, :private])

    state = %__MODULE__{
      name: name,
      ets_table: ets_table,
      operations: [],
      mode: mode,
      latency_ms: latency_ms,
      failure_rate: failure_rate,
      timeout_ms: timeout_ms,
      call_count: 0
    }

    Logger.debug("MockAdapter #{name} initialized in #{mode} mode")
    {:ok, state}
  end

  @impl true
  def handle_call({:set_mode, mode}, _from, state) do
    Logger.debug("MockAdapter #{state.name} switching to #{mode} mode")
    {:reply, :ok, %{state | mode: mode}}
  end

  def handle_call({:set_latency, latency_ms}, _from, state) do
    {:reply, :ok, %{state | latency_ms: latency_ms}}
  end

  def handle_call(:get_operations, _from, state) do
    {:reply, Enum.reverse(state.operations), state}
  end

  def handle_call(:get_call_count, _from, state) do
    {:reply, state.call_count, state}
  end

  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(state.ets_table)
    {:reply, :ok, %{state | operations: [], call_count: 0}}
  end

  def handle_call({:get, key, opts}, _from, state) do
    state = record_operation(state, {:get, key, opts})

    result =
      execute_with_mode(state, fn ->
        case :ets.lookup(state.ets_table, key) do
          [{^key, value}] -> {:ok, value}
          [] -> {:error, :not_found}
        end
      end)

    {:reply, result, state}
  end

  def handle_call({:put, key, value, opts}, _from, state) do
    state = record_operation(state, {:put, key, value, opts})

    result =
      execute_with_mode(state, fn ->
        :ets.insert(state.ets_table, {key, value})
        :ok
      end)

    {:reply, result, state}
  end

  def handle_call({:delete, key, opts}, _from, state) do
    state = record_operation(state, {:delete, key, opts})

    result =
      execute_with_mode(state, fn ->
        :ets.delete(state.ets_table, key)
        :ok
      end)

    {:reply, result, state}
  end

  def handle_call({:get_batch, keys, opts}, _from, state) do
    state = record_operation(state, {:get_batch, keys, opts})

    result =
      execute_with_mode(state, fn ->
        results =
          Enum.map(keys, fn key ->
            case :ets.lookup(state.ets_table, key) do
              [{^key, value}] -> {key, {:ok, value}}
              [] -> {key, {:error, :not_found}}
            end
          end)

        {:ok, results}
      end)

    {:reply, result, state}
  end

  def handle_call({:put_batch, items, opts}, _from, state) do
    state = record_operation(state, {:put_batch, items, opts})

    result =
      execute_with_mode(state, fn ->
        Enum.each(items, fn {key, value} ->
          :ets.insert(state.ets_table, {key, value})
        end)

        :ok
      end)

    {:reply, result, state}
  end

  def handle_call({:delete_batch, keys, opts}, _from, state) do
    state = record_operation(state, {:delete_batch, keys, opts})

    result =
      execute_with_mode(state, fn ->
        Enum.each(keys, fn key ->
          :ets.delete(state.ets_table, key)
        end)

        :ok
      end)

    {:reply, result, state}
  end

  def handle_call({:exists?, key, opts}, _from, state) do
    state = record_operation(state, {:exists?, key, opts})

    result =
      execute_with_mode(state, fn ->
        :ets.member(state.ets_table, key)
      end)

    {:reply, result, state}
  end

  def handle_call({:list_keys, opts}, _from, state) do
    state = record_operation(state, {:list_keys, opts})

    result =
      execute_with_mode(state, fn ->
        keys = :ets.foldl(fn {key, _value}, acc -> [key | acc] end, [], state.ets_table)
        {:ok, keys}
      end)

    {:reply, result, state}
  end

  def handle_call({:clear_storage, opts}, _from, state) do
    state = record_operation(state, {:clear_storage, opts})

    result =
      execute_with_mode(state, fn ->
        :ets.delete_all_objects(state.ets_table)
        :ok
      end)

    {:reply, result, state}
  end

  ## Private Helpers

  defp record_operation(state, operation) do
    %{state | operations: [operation | state.operations], call_count: state.call_count + 1}
  end

  defp execute_with_mode(state, operation_fn) do
    # Simulate latency if configured
    if state.latency_ms > 0 do
      Process.sleep(state.latency_ms)
    end

    # Execute based on mode
    case state.mode do
      :success ->
        operation_fn.()

      :failure ->
        {:error, :mock_adapter_failure}

      :timeout ->
        Process.sleep(state.timeout_ms)
        {:error, :timeout}

      :intermittent ->
        if :rand.uniform() < state.failure_rate do
          {:error, :mock_adapter_intermittent_failure}
        else
          operation_fn.()
        end
    end
  end
end
