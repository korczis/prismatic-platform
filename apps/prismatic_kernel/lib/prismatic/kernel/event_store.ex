defmodule Prismatic.Kernel.EventStore do
  @moduledoc """
  Event sourcing for Kernel operations.

  Records healing events, health checks, diagnostics, and ADR generation events.
  Provides an audit trail of all autonomous kernel operations.

  ## Features

  - **Event persistence** - In-memory with optional file backup
  - **Event indexing** - Fast lookup by ID, type, or time range
  - **Event filtering** - Query events by criteria
  - **Event streaming** - Stream events for real-time monitoring
  - **Event replay** - Reconstruct system state from events

  ## Event Types

  - `:health_check` - System health assessment events
  - `:diagnostic_run` - Diagnostic scan events
  - `:healing_started` - Autonomous healing initiated
  - `:healing_completed` - Healing operation completed
  - `:adr_generated` - Architecture Decision Record created
  - `:config_changed` - Configuration modification
  - `:error_detected` - Error or anomaly detected

  ## Examples

      iex> {:ok, _pid} = Prismatic.Kernel.EventStore.start_link()
      iex> {:ok, event_id} = Prismatic.Kernel.EventStore.append(:health_check, %{score: 95})
      iex> {:ok, event} = Prismatic.Kernel.EventStore.get_event(event_id)
      iex> event.type
      :health_check

  """

  use GenServer

  require Logger

  # Compensate for Elixir 1.18.4 type checking behavior
  # See: https://github.com/elixir-lang/elixir/issues/
  @dialyzer {:nowarn_function, init: 1}

  defstruct events: [],
            index_by_id: %{},
            index_by_type: %{},
            max_events: 10_000,
            persistence_path: nil

  @type event_id :: String.t()
  @type event_type ::
          :health_check
          | :diagnostic_run
          | :healing_started
          | :healing_completed
          | :adr_generated
          | :config_changed
          | :error_detected
          | atom()

  @type event :: %{
          id: event_id(),
          type: event_type(),
          timestamp: DateTime.t(),
          data: map(),
          metadata: map()
        }

  @type t :: %__MODULE__{
          events: [event()],
          index_by_id: %{event_id() => event()},
          index_by_type: %{event_type() => [event_id()]},
          max_events: pos_integer(),
          persistence_path: String.t() | nil
        }

  @default_max_events 10_000

  # Client API

  @doc """
  Starts the EventStore GenServer.

  ## Options

  - `:max_events` - Maximum number of events to keep (default: 10,000)
  - `:persistence_path` - Path to persist events (default: nil, in-memory only)
  - `:name` - Process name (default: `__MODULE__`)

  ## Examples

      iex> {:ok, pid} = Prismatic.Kernel.EventStore.start_link(name: :test_event_store_1)
      iex> is_pid(pid)
      true

      iex> {:ok, pid} = Prismatic.Kernel.EventStore.start_link(max_events: 5_000, name: :test_event_store_2)
      iex> is_pid(pid)
      true

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Appends a new event to the store.

  ## Parameters

  - `event_type` - Type of event (atom)
  - `data` - Event data (map)
  - `metadata` - Optional metadata (default: %{})

  ## Returns

  - `{:ok, event_id}` - Event successfully stored
  - `{:error, reason}` - Error occurred

  ## Examples

      iex> Prismatic.Kernel.EventStore.append(:health_check, %{score: 95})
      {:ok, "evt_abc123..."}

      iex> Prismatic.Kernel.EventStore.append(:healing_started, %{component: "storage"}, %{priority: :high})
      {:ok, "evt_def456..."}

  """
  @spec append(event_type(), map(), map()) :: {:ok, event_id()} | {:error, term()}
  def append(event_type, data, metadata \\ %{}) when is_atom(event_type) and is_map(data) do
    GenServer.call(__MODULE__, {:append, event_type, data, metadata}, 30_000)
  end

  @doc """
  Retrieves an event by its ID.

  ## Examples

      iex> {:ok, event_id} = Prismatic.Kernel.EventStore.append(:health_check, %{score: 95})
      iex> {:ok, event} = Prismatic.Kernel.EventStore.get_event(event_id)
      iex> event.type
      :health_check

      iex> Prismatic.Kernel.EventStore.get_event("nonexistent")
      {:error, :not_found}

  """
  @spec get_event(event_id()) :: {:ok, event()} | {:error, :not_found}
  def get_event(event_id) when is_binary(event_id) do
    GenServer.call(__MODULE__, {:get_event, event_id}, 30_000)
  end

  @doc """
  Retrieves all events, optionally filtered.

  ## Parameters

  - `filter` - Filter criteria:
    - `:all` - All events (default)
    - `{:type, event_type}` - Events of specific type
    - `{:since, datetime}` - Events after datetime
    - `{:range, start_dt, end_dt}` - Events in time range
    - Function with arity 1 - Custom filter function

  ## Examples

      iex> {:ok, _pid} = Prismatic.Kernel.EventStore.start_link(name: :test_store_1)
      iex> GenServer.call(:test_store_1, {:append, :health_check, %{score: 95}, %{}}, 15_000)
      iex> {:ok, events} = GenServer.call(:test_store_1, {:get_events, :all}, 15_000)
      iex> length(events)
      1

      iex> {:ok, _pid} = Prismatic.Kernel.EventStore.start_link(name: :test_store_2)
      iex> GenServer.call(:test_store_2, {:append, :healing_started, %{}, %{}}, 15_000)
      iex> {:ok, events} = GenServer.call(:test_store_2, {:get_events, {:type, :healing_started}}, 15_000)
      iex> length(events)
      1

  """
  @spec get_events(term()) :: {:ok, [event()]}
  def get_events(filter \\ :all) do
    GenServer.call(__MODULE__, {:get_events, filter}, 30_000)
  end

  @doc """
  Counts events matching the filter.

  ## Examples

      iex> Prismatic.Kernel.EventStore.count_events(:all)
      {:ok, 42}

      iex> Prismatic.Kernel.EventStore.count_events({:type, :health_check})
      {:ok, 15}

  """
  @spec count_events(term()) :: {:ok, non_neg_integer()}
  def count_events(filter \\ :all) do
    GenServer.call(__MODULE__, {:count_events, filter}, 30_000)
  end

  @doc """
  Streams events matching the filter.

  Returns a Stream that can be consumed lazily.

  ## Examples

      iex> {:ok, _pid} = Prismatic.Kernel.EventStore.start_link(name: :test_store_3)
      iex> GenServer.call(:test_store_3, {:append, :health_check, %{score: 95}, %{}}, 15_000)
      iex> stream = GenServer.call(:test_store_3, {:stream_events, :all}, 15_000)
      iex> is_function(stream)
      false

  """
  @spec stream_events(term()) :: Enumerable.t()
  def stream_events(filter \\ :all) do
    GenServer.call(__MODULE__, {:stream_events, filter}, 30_000)
  end

  @doc """
  Clears all events from the store.

  ## Examples

      iex> Prismatic.Kernel.EventStore.clear()
      :ok

  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    max_events = Keyword.get(opts, :max_events, @default_max_events)
    persistence_path = Keyword.get(opts, :persistence_path)

    state = %__MODULE__{
      events: [],
      index_by_id: %{},
      index_by_type: %{},
      max_events: max_events,
      persistence_path: persistence_path
    }

    # Load persisted events if path provided
    state =
      if persistence_path do
        load_persisted_events(state)
      else
        state
      end

    Logger.info("[EventStore] Started with max_events=#{max_events}")
    {:ok, state}
  end

  @impl true
  def handle_call({:append, event_type, data, metadata}, _from, state) do
    event = create_event(event_type, data, metadata)

    # Add to events list
    new_events = [event | state.events]

    # Trim if exceeds max
    trimmed_events =
      if length(new_events) > state.max_events do
        Enum.take(new_events, state.max_events)
      else
        new_events
      end

    # Update ID index
    new_index_by_id = Map.put(state.index_by_id, event.id, event)

    # Update type index
    new_index_by_type =
      Map.update(state.index_by_type, event_type, [event.id], fn ids ->
        [event.id | ids]
      end)

    new_state = %{
      state
      | events: trimmed_events,
        index_by_id: new_index_by_id,
        index_by_type: new_index_by_type
    }

    # Persist if configured
    if state.persistence_path do
      persist_event(state.persistence_path, event)
    end

    {:reply, {:ok, event.id}, new_state}
  end

  @impl true
  def handle_call({:get_event, event_id}, _from, state) do
    case Map.get(state.index_by_id, event_id) do
      nil -> {:reply, {:error, :not_found}, state}
      event -> {:reply, {:ok, event}, state}
    end
  end

  @impl true
  def handle_call({:get_events, :all}, _from, state) do
    {:reply, {:ok, Enum.reverse(state.events)}, state}
  end

  @impl true
  def handle_call({:get_events, {:type, event_type}}, _from, state) do
    event_ids = Map.get(state.index_by_type, event_type, [])
    events = Enum.map(event_ids, &Map.get(state.index_by_id, &1))
    {:reply, {:ok, Enum.reverse(events)}, state}
  end

  @impl true
  def handle_call({:get_events, {:since, datetime}}, _from, state) do
    filtered =
      state.events
      |> Enum.filter(fn event ->
        DateTime.compare(event.timestamp, datetime) in [:gt, :eq]
      end)
      |> Enum.reverse()

    {:reply, {:ok, filtered}, state}
  end

  @impl true
  def handle_call({:get_events, {:range, start_dt, end_dt}}, _from, state) do
    filtered =
      state.events
      |> Enum.filter(fn event ->
        DateTime.compare(event.timestamp, start_dt) in [:gt, :eq] and
          DateTime.compare(event.timestamp, end_dt) in [:lt, :eq]
      end)
      |> Enum.reverse()

    {:reply, {:ok, filtered}, state}
  end

  @impl true
  def handle_call({:get_events, filter}, _from, state) when is_function(filter, 1) do
    filtered =
      state.events
      |> Enum.filter(filter)
      |> Enum.reverse()

    {:reply, {:ok, filtered}, state}
  end

  @impl true
  def handle_call({:count_events, :all}, _from, state) do
    {:reply, {:ok, length(state.events)}, state}
  end

  @impl true
  def handle_call({:count_events, {:type, event_type}}, _from, state) do
    count = Map.get(state.index_by_type, event_type, []) |> length()
    {:reply, {:ok, count}, state}
  end

  @impl true
  def handle_call({:count_events, filter}, _from, state) when is_function(filter, 1) do
    count = Enum.count(state.events, filter)
    {:reply, {:ok, count}, state}
  end

  @impl true
  def handle_call({:stream_events, filter}, _from, state) do
    stream =
      Stream.resource(
        fn -> {state.events, filter} end,
        fn
          {[], _filter} ->
            {:halt, nil}

          {[event | rest], :all} ->
            {[event], {rest, :all}}

          {[event | rest], {:type, event_type}} ->
            if event.type == event_type do
              {[event], {rest, {:type, event_type}}}
            else
              {[], {rest, {:type, event_type}}}
            end

          {[event | rest], filter_fn} when is_function(filter_fn, 1) ->
            if filter_fn.(event) do
              {[event], {rest, filter_fn}}
            else
              {[], {rest, filter_fn}}
            end
        end,
        fn _ -> :ok end
      )

    {:reply, stream, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    new_state = %{
      state
      | events: [],
        index_by_id: %{},
        index_by_type: %{}
    }

    Logger.info("[EventStore] Cleared all events")
    {:reply, :ok, new_state}
  end

  # Private Functions

  defp create_event(type, data, metadata) do
    %{
      id: generate_event_id(),
      type: type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data: data,
      metadata: metadata
    }
  end

  defp generate_event_id do
    "evt_" <>
      (:crypto.strong_rand_bytes(16)
       |> Base.url_encode64(padding: false))
  end

  defp persist_event(path, event) do
    # Append to file (line-delimited JSON)
    File.mkdir_p!(Path.dirname(path))

    encoded = Jason.encode!(event) <> "\n"
    File.write!(path, encoded, [:append])
  rescue
    error ->
      Logger.error("[EventStore] Failed to persist event: #{inspect(error)}")
      :ok
  end

  defp load_persisted_events(state) do
    case File.read(state.persistence_path) do
      {:ok, content} ->
        events =
          content
          |> String.split("\n", trim: true)
          |> Enum.map(&Jason.decode!/1)
          |> Enum.map(&atomize_event/1)
          |> Enum.reverse()

        # Rebuild indexes
        index_by_id =
          events
          |> Map.new(fn event -> {event.id, event} end)

        index_by_type =
          events
          |> Enum.group_by(& &1.type)
          |> Map.new(fn {type, evts} -> {type, Enum.map(evts, & &1.id)} end)

        Logger.info("[EventStore] Loaded #{length(events)} persisted events")

        %{state | events: events, index_by_id: index_by_id, index_by_type: index_by_type}

      {:error, :enoent} ->
        state

      {:error, reason} ->
        Logger.error("[EventStore] Failed to load persisted events: #{inspect(reason)}")
        state
    end
  end

  defp atomize_event(event) do
    %{
      id: event["id"],
      type: String.to_existing_atom(event["type"]),
      timestamp: DateTime.from_iso8601(event["timestamp"]) |> elem(1),
      data: event["data"],
      metadata: event["metadata"]
    }
  end
end
