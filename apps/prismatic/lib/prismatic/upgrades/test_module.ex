defmodule Prismatic.Upgrades.TestModule do
  @moduledoc """
  Trivial GenServer for testing hot code upgrade functionality.

  This module demonstrates:
  - Version management with @vsn
  - State migration via code_change/3
  - Multiple upgrade paths (v1.0.0 → v1.1.0 → v1.2.0)

  ## Versions

  - **v1.0.0**: Simple counter (initial)
    ```
    state = %{count: integer()}
    ```

  - **v1.1.0**: Counter with history tracking
    ```
    state = %{count: integer(), history: [integer()]}
    ```

  - **v1.2.0**: Restructured with metadata
    ```
    state = %{
      counter: %{current: integer(), history: [integer()]},
      metadata: %{created_at: DateTime.t(), version: string()}
    }
    ```

  ## Usage

      # Start counter
      {:ok, _pid} = Prismatic.Upgrades.TestModule.start_link([])

      # Increment counter
      Prismatic.Upgrades.TestModule.increment()
      # => 1

      # Get current state
      Prismatic.Upgrades.TestModule.get_state()
      # => %{count: 1}

      # Simulate hot-swap (in IEx)
      :sys.suspend(Prismatic.Upgrades.TestModule)
      :sys.change_code(Prismatic.Upgrades.TestModule, Prismatic.Upgrades.TestModule, "1.1.0", [])
      :sys.resume(Prismatic.Upgrades.TestModule)
  """

  use GenServer

  @vsn "1.0.0"

  require Logger

  ## Client API

  @doc """
  Start the test counter GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(_opts \\ []) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @doc """
  Increment the counter.
  """
  @spec increment() :: term()
  def increment do
    GenServer.call(__MODULE__, :increment, 30_000)
  end

  @doc """
  Decrement the counter.
  """
  @spec decrement() :: term()
  def decrement do
    GenServer.call(__MODULE__, :decrement, 30_000)
  end

  @doc """
  Reset the counter to zero.
  """
  @spec reset() :: term()
  def reset do
    GenServer.call(__MODULE__, :reset, 30_000)
  end

  @doc """
  Get current state.
  """
  @spec get_state() :: {:ok, term()} | {:error, term()}
  def get_state do
    GenServer.call(__MODULE__, :get_state, 30_000)
  end

  @doc """
  Get current version.
  """
  @spec get_version() :: {:ok, term()} | {:error, term()}
  def get_version do
    case __MODULE__.module_info(:attributes) |> Keyword.get(:vsn, []) |> List.first() do
      nil -> :no_version
      vsn when is_binary(vsn) -> vsn
      vsn -> inspect(vsn)
    end
  end

  ## GenServer Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("TestModule starting with version #{get_version()}")

    initial_state = %{
      count: 0
    }

    {:ok, initial_state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:increment, _from, state) do
    new_count = state.count + 1
    new_state = %{state | count: new_count}

    {:reply, new_count, new_state}
  end

  @impl true
  def handle_call(:decrement, _from, state) do
    new_count = state.count - 1
    new_state = %{state | count: new_count}

    {:reply, new_count, new_state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    new_state = %{state | count: 0}

    {:reply, 0, new_state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  ## Hot-Swap: code_change/3 Callbacks

  @impl true
  @spec code_change(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  @impl true
  def code_change("1.0.0", state, _extra) do
    # Migration from v1.0.0 to current (no changes)
    Logger.info("code_change called: v1.0.0 → current (no migration needed)")
    {:ok, state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change("1.1.0", old_state, _extra) do
    # Migration v1.0.0 → v1.1.0: Add history tracking
    Logger.info("code_change called: v1.0.0 → v1.1.0 (adding history)")

    new_state =
      old_state
      |> Map.put_new(:history, [old_state.count])

    Logger.info("Migration complete: #{inspect(old_state)} → #{inspect(new_state)}")

    {:ok, new_state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change("1.2.0", old_state, _extra) do
    # Migration v1.1.0 → v1.2.0: Restructure with metadata
    Logger.info("code_change called: v1.1.0 → v1.2.0 (restructuring)")

    # Extract counter data
    current_count = Map.get(old_state, :count, 0)
    history = Map.get(old_state, :history, [])

    # Build new structure
    new_state = %{
      counter: %{
        current: current_count,
        history: history
      },
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        version: "1.2.0",
        migrated_from: "1.1.0"
      }
    }

    Logger.info("Migration complete: #{inspect(old_state)} → #{inspect(new_state)}")

    {:ok, new_state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change(old_vsn, state, _extra) do
    # Unknown version: log warning and keep state
    Logger.warning("code_change called with unknown version: #{inspect(old_vsn)}")
    Logger.warning("Keeping state as-is: #{inspect(state)}")

    {:ok, state}
  end
end
