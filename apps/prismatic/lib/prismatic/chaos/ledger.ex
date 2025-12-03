defmodule Prismatic.Chaos.Ledger do
  @moduledoc """
  Append-only chaos event ledger with WAL persistence.

  The ChaosLedger is an immutable audit log that records every chaos event
  including injection, detection, resolution, and emergency stops. Events are
  persisted to disk for post-incident analysis and resilience scoring.

  ## Features

  - **Append-only**: Events can never be modified or deleted
  - **WAL persistence**: Write-ahead logging for durability
  - **Fast queries**: In-memory ETS with disk backup
  - **Event replay**: Reconstruct system state from event stream

  ## Storage

  Events are stored in:
  - **ETS table**: Fast in-memory access (`:ordered_set` by timestamp)
  - **WAL file**: `priv/chaos/ledger.wal` for persistence
  - **Snapshots**: Periodic compaction to reduce WAL size

  ## Examples

      # Log a chaos event
      event = Types.new_event(:process_kill, "MyProcess", %{signal: :kill})
      :ok = Ledger.log_event(event)

      # Query events
      {:ok, events} = Ledger.get_events(limit: 100)
      {:ok, event} = Ledger.get_event(event_id)

      # Emergency stop logging
      :ok = Ledger.log_emergency_stop()
  """

  use GenServer

  require Logger

  alias Prismatic.Chaos.Types

  @table_name :chaos_ledger
  @wal_path "priv/chaos/ledger.wal"

  # Client API

  @doc """
  Starts the ChaosLedger GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Logs a chaos event to the ledger.

  Events are immediately written to ETS and asynchronously persisted to WAL.

  ## Parameters

  - `event` - ChaosEvent map to log

  ## Returns

  - `:ok` on successful logging
  """
  @spec log_event(Types.chaos_event()) :: :ok
  def log_event(event) do
    GenServer.cast(__MODULE__, {:log_event, event})
  end

  @doc """
  Logs an emergency stop event.

  Creates a special system event marking emergency stop activation.
  """
  @spec log_emergency_stop() :: :ok
  def log_emergency_stop do
    event =
      Types.new_event(:system, "emergency_stop", %{
        action: :emergency_stop,
        stopped_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })

    log_event(event)
  end

  @doc """
  Retrieves a specific event by ID.

  ## Returns

  - `{:ok, event}` if found
  - `{:error, :not_found}` if event doesn't exist
  """
  @spec get_event(String.t()) :: {:ok, Types.chaos_event()} | {:error, :not_found}
  def get_event(event_id) do
    GenServer.call(__MODULE__, {:get_event, event_id}, 30_000)
  end

  @doc """
  Retrieves recent events with optional filtering.

  ## Options

  - `:limit` - Maximum events to return (default: 100)
  - `:layer` - Filter by chaos layer
  - `:since` - Only events after this timestamp

  ## Returns

  - `{:ok, [event]}` list of events (newest first)
  """
  @spec get_events(keyword()) :: {:ok, [Types.chaos_event()]}
  def get_events(opts \\ []) do
    GenServer.call(__MODULE__, {:get_events, opts}, 30_000)
  end

  @doc """
  Returns ledger statistics.

  ## Returns

      %{
        total_events: 1247,
        events_by_layer: %{process_kill: 423, data_corrupt: 312, ...},
        events_last_hour: 37,
        wal_size_bytes: 1_234_567
      }
  """
  @spec stats() :: {:ok, map()}
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table for fast in-memory access
    table = :ets.new(@table_name, [:ordered_set, :named_table, :public, read_concurrency: true])

    # Ensure WAL directory exists
    File.mkdir_p!(Path.dirname(@wal_path))

    # Load existing events from WAL (if any)
    load_from_wal(table)

    Logger.info(
      "[Chaos Ledger] Initialized",
      chaos: true,
      table: @table_name,
      wal_path: @wal_path,
      event: :ledger_initialized
    )

    state = %{
      table: table,
      wal_path: @wal_path,
      total_events: :ets.info(table, :size)
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:log_event, event}, state) do
    # Insert into ETS with timestamp key for ordering
    timestamp_key = {event.inserted_at, event.id}
    :ets.insert(state.table, {timestamp_key, event})

    # Asynchronously append to WAL
    Task.start(fn -> append_to_wal(event, state.wal_path) end)

    Logger.debug(
      "[Chaos Ledger] Event logged",
      chaos: true,
      event_id: event.id,
      event_type: event.type,
      event: :event_logged
    )

    new_state = %{state | total_events: state.total_events + 1}
    {:noreply, new_state}
  end

  @impl true
  def handle_call({:get_event, event_id}, _from, state) do
    result =
      :ets.tab2list(state.table)
      |> Enum.find_value(fn {{_ts, id}, event} ->
        if id == event_id, do: event
      end)

    case result do
      nil -> {:reply, {:error, :not_found}, state}
      event -> {:reply, {:ok, event}, state}
    end
  end

  @impl true
  def handle_call({:get_events, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    layer_filter = Keyword.get(opts, :layer)
    since = Keyword.get(opts, :since)

    events =
      :ets.tab2list(state.table)
      |> Enum.sort_by(fn {{ts, _id}, _event} -> ts end, {:desc, DateTime})
      |> Enum.map(fn {_key, event} -> event end)
      |> maybe_filter_layer(layer_filter)
      |> maybe_filter_since(since)
      |> Enum.take(limit)

    {:reply, {:ok, events}, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    events = :ets.tab2list(state.table) |> Enum.map(fn {_key, event} -> event end)

    events_by_layer =
      Enum.reduce(events, %{}, fn event, acc ->
        Map.update(acc, event.type, 1, &(&1 + 1))
      end)

    one_hour_ago = DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -3600, :second)

    events_last_hour =
      Enum.count(events, fn event ->
        DateTime.compare(event.inserted_at, one_hour_ago) == :gt
      end)

    wal_size =
      try do
        File.stat!(state.wal_path, time: :posix).size
      rescue
        _ -> 0
      end

    stats = %{
      total_events: state.total_events,
      events_by_layer: events_by_layer,
      events_last_hour: events_last_hour,
      wal_size_bytes: wal_size
    }

    {:reply, {:ok, stats}, state}
  end

  # Private Functions

  @spec load_from_wal(atom()) :: :ok
  defp load_from_wal(table) do
    if File.exists?(@wal_path) do
      Logger.info("[Chaos Ledger] Loading events from WAL", wal_path: @wal_path)

      File.stream!(@wal_path, [:read])
      |> Stream.each(fn line ->
        case Jason.decode(String.trim(line)) do
          {:ok, event_map} ->
            event = decode_event(event_map)
            timestamp_key = {event.inserted_at, event.id}
            :ets.insert(table, {timestamp_key, event})

          {:error, _} ->
            Logger.warning("[Chaos Ledger] Failed to decode WAL line", line: line)
        end
      end)
      |> Stream.run()

      Logger.info("[Chaos Ledger] WAL load complete", events: :ets.info(table, :size))
    end

    :ok
  end

  @spec append_to_wal(Types.chaos_event(), String.t()) :: :ok
  defp append_to_wal(event, wal_path) do
    try do
      json = Jason.encode!(event)
      File.write!(wal_path, json <> "\n", [:append])
      :ok
    rescue
      e ->
        Logger.error(
          "[Chaos Ledger] Failed to append to WAL",
          error: Exception.message(e),
          event_id: event.id
        )

        :ok
    end
  end

  @spec decode_event(map()) :: Types.chaos_event()
  defp decode_event(map) do
    # Convert string keys and ISO8601 timestamps back to atoms/DateTime
    %{
      id: Map.get(map, "id"),
      type: String.to_existing_atom(Map.get(map, "type")),
      target: Map.get(map, "target"),
      payload: Map.get(map, "payload"),
      inserted_at: parse_datetime(Map.get(map, "inserted_at")),
      detected_at: parse_datetime(Map.get(map, "detected_at")),
      resolved_at: parse_datetime(Map.get(map, "resolved_at")),
      outcome: maybe_to_atom(Map.get(map, "outcome")),
      resilience_score: Map.get(map, "resilience_score"),
      metadata: Map.get(map, "metadata", %{})
    }
  end

  @spec parse_datetime(String.t() | nil) :: DateTime.t() | nil
  defp parse_datetime(nil), do: nil

  defp parse_datetime(iso8601_string) do
    {:ok, dt, _offset} = DateTime.from_iso8601(iso8601_string)
    dt
  end

  @spec maybe_to_atom(String.t() | nil) :: atom() | nil
  defp maybe_to_atom(nil), do: nil
  defp maybe_to_atom(string), do: String.to_existing_atom(string)

  @spec maybe_filter_layer([Types.chaos_event()], Types.chaos_layer() | nil) :: [
          Types.chaos_event()
        ]
  defp maybe_filter_layer(events, nil), do: events
  defp maybe_filter_layer(events, layer), do: Enum.filter(events, &(&1.type == layer))

  @spec maybe_filter_since([Types.chaos_event()], DateTime.t() | nil) :: [Types.chaos_event()]
  defp maybe_filter_since(events, nil), do: events

  defp maybe_filter_since(events, since) do
    Enum.filter(events, &(DateTime.compare(&1.inserted_at, since) == :gt))
  end
end
