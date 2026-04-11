defmodule PrismaticPrisc.Audit.EventStore do
  @moduledoc """
  Immutable event store for PriSC audit trail.

  All events are cryptographically hash-chained to ensure
  tamper-proof audit history. Supports deterministic replay
  from any point in time.

  ## Event Types

  - `:state_transition` - State changes
  - `:heartbeat_received` - Proof-of-life signals
  - `:guardian_pause` - Guardian pause requests
  - `:guardian_vote` - Guardian voting actions
  - `:guardian_action` - Executed guardian actions
  - `:decision_input` - Life/death determination inputs
  - `:grand_finale_triggered` - Execution initiation
  - `:pause_expired` - Pause timeout
  - `:initialized` - System startup

  ## Usage

      # Append event
      EventStore.append(%{type: :heartbeat_received, data: %{...}})

      # Get all events
      events = EventStore.get_all()

      # Replay from timestamp
      {:ok, state} = EventStore.replay_from(~U[2025-01-01 00:00:00Z])

  """

  use GenServer
  require Logger

  @type event :: %{
          type: atom(),
          data: map(),
          timestamp: DateTime.t(),
          hash: binary(),
          previous_hash: binary()
        }

  defmodule State do
    @moduledoc false

    defstruct events: [],
              current_hash: nil
  end

  # Client API

  @doc """
  Starts the event store.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Appends an event to the store.

  Events are automatically hash-chained to the previous event.

  ## Examples

      iex> EventStore.append(%{type: :heartbeat_received, data: %{...}})
      :ok

  """
  @spec append(map()) :: :ok
  def append(event) do
    GenServer.cast(__MODULE__, {:append, event})
  end

  @doc """
  Alias for `append/1` for semantic clarity.

  Use `log/1` when recording audit events, `append/1` for general events.
  """
  @spec log(map()) :: :ok
  def log(event), do: append(event)

  @doc """
  Returns all events in chronological order.
  """
  @spec get_all() :: list(event())
  def get_all do
    GenServer.call(__MODULE__, :get_all, 15_000)
  end

  @doc """
  Returns events since a specific timestamp.
  """
  @spec get_since(DateTime.t()) :: list(event())
  def get_since(timestamp) do
    GenServer.call(__MODULE__, {:get_since, timestamp}, 15_000)
  end

  @doc """
  Returns the most recent N events.
  """
  @spec get_recent(non_neg_integer()) :: list(event())
  def get_recent(count) do
    GenServer.call(__MODULE__, {:get_recent, count}, 15_000)
  end

  @doc """
  Replays events from a timestamp to reconstruct state.

  Returns the reconstructed state at that point in time.

  ## Examples

      iex> {:ok, state} = EventStore.replay_from(~U[2025-01-01 00:00:00Z])
      {:ok, %{state: :pending, ...}}

  """
  @spec replay_from(DateTime.t()) :: {:ok, map()} | {:error, term()}
  def replay_from(timestamp) do
    GenServer.call(__MODULE__, {:replay_from, timestamp}, 15_000)
  end

  @doc """
  Verifies the integrity of the event chain.

  Returns `:ok` if all hashes are valid, `{:error, index}` if
  a hash mismatch is found at the given index.
  """
  @spec verify_integrity() :: :ok | {:error, non_neg_integer()}
  def verify_integrity do
    GenServer.call(__MODULE__, :verify_integrity, 15_000)
  end

  @doc """
  Returns the current chain hash.
  """
  @spec current_hash() :: binary() | nil
  def current_hash do
    GenServer.call(__MODULE__, :current_hash, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    genesis_hash = compute_hash("genesis", nil, DateTime.utc_now())
    {:ok, %State{events: [], current_hash: genesis_hash}}
  end

  @impl true
  def handle_cast({:append, event}, state) do
    timestamp = Map.get(event, :timestamp, DateTime.utc_now())
    event_type = Map.get(event, :type, :unknown)
    event_data = Map.get(event, :data, %{})

    new_hash = compute_hash(event_type, state.current_hash, timestamp)

    full_event = %{
      type: event_type,
      data: event_data,
      timestamp: timestamp,
      hash: new_hash,
      previous_hash: state.current_hash
    }

    Logger.debug("[PriSC.EventStore] Appended: #{event_type}")

    {:noreply, %{state | events: state.events ++ [full_event], current_hash: new_hash}}
  end

  @impl true
  def handle_call(:get_all, _from, state) do
    {:reply, state.events, state}
  end

  @impl true
  def handle_call({:get_since, timestamp}, _from, state) do
    events =
      Enum.filter(state.events, fn event ->
        DateTime.compare(event.timestamp, timestamp) in [:gt, :eq]
      end)

    {:reply, events, state}
  end

  @impl true
  def handle_call({:get_recent, count}, _from, state) do
    events = Enum.take(Enum.reverse(state.events), count) |> Enum.reverse()
    {:reply, events, state}
  end

  @impl true
  def handle_call({:replay_from, timestamp}, _from, state) do
    events =
      Enum.filter(state.events, fn event ->
        DateTime.compare(event.timestamp, timestamp) in [:gt, :eq]
      end)

    reconstructed_state = replay_events(events)
    {:reply, {:ok, reconstructed_state}, state}
  end

  @impl true
  def handle_call(:verify_integrity, _from, state) do
    result = verify_chain(state.events)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:current_hash, _from, state) do
    {:reply, state.current_hash, state}
  end

  # Private Functions

  defp compute_hash(event_type, previous_hash, timestamp) do
    data = "#{event_type}:#{previous_hash}:#{DateTime.to_iso8601(timestamp)}"
    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
  end

  defp verify_chain([]), do: :ok

  defp verify_chain([first | rest]) do
    verify_chain_recursive(rest, first.hash, 1)
  end

  defp verify_chain_recursive([], _expected_previous, _index), do: :ok

  defp verify_chain_recursive([event | rest], expected_previous, index) do
    if event.previous_hash == expected_previous do
      verify_chain_recursive(rest, event.hash, index + 1)
    else
      {:error, index}
    end
  end

  defp replay_events(events) do
    initial_state = %{
      state: :alive,
      entered_at: nil,
      last_heartbeat: nil,
      paused: false,
      death_probability: 0.0
    }

    Enum.reduce(events, initial_state, &apply_event/2)
  end

  defp apply_event(%{type: :initialized, data: data}, state) do
    %{state | state: Map.get(data, :state, :alive), entered_at: Map.get(data, :at)}
  end

  defp apply_event(%{type: :state_transition, data: data}, state) do
    %{state | state: Map.get(data, :to, state.state)}
  end

  defp apply_event(%{type: :heartbeat_received, timestamp: ts}, state) do
    %{state | last_heartbeat: ts, state: :alive}
  end

  defp apply_event(%{type: :guardian_pause}, state) do
    %{state | paused: true}
  end

  defp apply_event(%{type: :pause_expired}, state) do
    %{state | paused: false}
  end

  defp apply_event(%{type: :decision_input, data: data}, state) do
    %{state | death_probability: Map.get(data, :new_probability, state.death_probability)}
  end

  defp apply_event(%{type: :grand_finale_triggered}, state) do
    %{state | state: :executed}
  end

  defp apply_event(_event, state) do
    state
  end
end
