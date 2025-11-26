defmodule Prismatic.Runtime.ReplayManager do
  @moduledoc """
  # Replay Manager - Event Sourcing and Time Travel

  Append-only event log with replay capability for debugging, analysis, and
  training. Captures all prismatic:* events and allows replay at various speeds
  with filtering and control.

  ## Core Capabilities

  1. **Event Capture**: Append-only log of all runtime events
  2. **Replay Control**: Pause, resume, stop, speed adjustment (1x to 100x)
  3. **Filtering**: By run_id, agent_id, time range, event type
  4. **Persistence**: ETS + optional Blackboard for durability
  5. **Analysis**: Query historical events for debugging and optimization

  ## Usage

      # Start capturing events
      {:ok, capture_id} = ReplayManager.start_capture()

      # Stop capture and start replay
      {:ok, replay_id} = ReplayManager.start_replay(capture_id, speed: 10.0)

      # Control replay
      :ok = ReplayManager.pause_replay(replay_id)
      :ok = ReplayManager.resume_replay(replay_id)
      :ok = ReplayManager.set_speed(replay_id, 100.0)
      :ok = ReplayManager.stop_replay(replay_id)

      # Query events
      events = ReplayManager.query_events(
        run_id: "run-123",
        from: ~U[2025-10-31 00:00:00Z],
        to: ~U[2025-10-31 23:59:59Z]
      )

  ## Replay Modes

  - **Live Replay**: Re-publishes events to PubSub (for debugging)
  - **Silent Replay**: Returns events without publishing (for analysis)
  - **Fast Forward**: Skip to specific timestamp or event

  ## Storage

  Events stored in ETS table with structure:
  ```
  {event_id, %{
    timestamp: DateTime.t(),
    topic: String.t(),
    payload: map(),
    metadata: map()
  }}
  ```

  Optional Blackboard persistence for durability across restarts.
  """

  use GenServer
  require Logger

  alias Prismatic.Runtime.Topics

  # ETS table for event storage
  @events_table :prismatic_runtime_events
  @captures_table :prismatic_runtime_captures
  @replays_table :prismatic_runtime_replays

  # Configuration
  # Rotate after this many events
  @max_events_in_memory 100_000
  @archive_batch_size 10_000
  @pubsub Application.compile_env(:prismatic, :pubsub, Prismatic.PubSub)

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Start capturing events to an append-only log.

  Returns capture_id for later replay or analysis.
  """
  @spec start_capture(term()) :: {:ok, pid()} | {:error, term()}
  def start_capture(opts \\ []) do
    GenServer.call(__MODULE__, {:start_capture, opts})
  end

  @doc """
  Stop capturing events and finalize the capture.
  """
  @spec stop_capture(term()) :: :ok
  def stop_capture(capture_id) do
    GenServer.call(__MODULE__, {:stop_capture, capture_id})
  end

  @doc """
  Start replaying captured events.

  Options:
  - `:speed` - Replay speed multiplier (default: 1.0)
  - `:mode` - :live (republish) or :silent (analysis only)
  - `:filter` - Event filters (run_id, agent_id, event_type)
  - `:from` - Start timestamp (DateTime)
  - `:to` - End timestamp (DateTime)
  """
  @spec start_replay(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_replay(capture_id, opts \\ []) do
    GenServer.call(__MODULE__, {:start_replay, capture_id, opts})
  end

  @doc "Pause active replay"
  @spec pause_replay(term()) :: term()
  def pause_replay(replay_id) do
    GenServer.call(__MODULE__, {:pause_replay, replay_id})
  end

  @doc "Resume paused replay"
  @spec resume_replay(term()) :: term()
  def resume_replay(replay_id) do
    GenServer.call(__MODULE__, {:resume_replay, replay_id})
  end

  @doc "Stop replay and cleanup"
  @spec stop_replay(term()) :: :ok
  def stop_replay(replay_id) do
    GenServer.call(__MODULE__, {:stop_replay, replay_id})
  end

  @doc "Change replay speed (1x to 100x)"
  @spec set_speed(term(), term()) :: term()
  def set_speed(replay_id, speed) when speed > 0 and speed <= 100 do
    GenServer.call(__MODULE__, {:set_speed, replay_id, speed})
  end

  @doc "Fast forward to specific timestamp"
  @spec fast_forward(term(), term()) :: term()
  def fast_forward(replay_id, target_timestamp) do
    GenServer.call(__MODULE__, {:fast_forward, replay_id, target_timestamp})
  end

  @doc """
  Query historical events with filters.

  Filters:
  - `:run_id` - Filter by run ID
  - `:agent_id` - Filter by agent ID
  - `:event_type` - Filter by event type (:run, :step, :heartbeat)
  - `:from` - Start timestamp
  - `:to` - End timestamp
  - `:limit` - Maximum events to return
  """
  @spec query_events(term()) :: term()
  def query_events(filters \\ []) do
    GenServer.call(__MODULE__, {:query_events, filters}, 30_000)
  end

  @doc "Get capture statistics"
  @spec get_capture_stats(term()) :: {:ok, term()} | {:error, term()}
  def get_capture_stats(capture_id) do
    GenServer.call(__MODULE__, {:get_capture_stats, capture_id})
  end

  @doc "Get active replay status"
  @spec get_replay_status(term()) :: {:ok, term()} | {:error, term()}
  def get_replay_status(replay_id) do
    GenServer.call(__MODULE__, {:get_replay_status, replay_id})
  end

  @doc "List all captures"
  @spec list_captures() :: list()
  def list_captures do
    GenServer.call(__MODULE__, :list_captures)
  end

  @doc "List active replays"
  @spec list_replays() :: list()
  def list_replays do
    GenServer.call(__MODULE__, :list_replays)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl GenServer
  def init(_opts) do
    # Create ETS tables
    :ets.new(@events_table, [:named_table, :ordered_set, :public, read_concurrency: true])
    :ets.new(@captures_table, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(@replays_table, [:named_table, :set, :public, read_concurrency: true])

    # Subscribe to all runtime events for automatic capture
    subscribe_to_all_events()

    state = %{
      # capture_id => capture_state
      captures: %{},
      # replay_id => replay_state
      replays: %{},
      event_count: 0,
      # Automatically capture all events
      auto_capture: true
    }

    Logger.info("🎬 Replay Manager started - Event sourcing enabled")

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl GenServer
  def handle_call({:start_capture, opts}, _from, state) do
    capture_id = generate_id("capture")

    capture = %{
      id: capture_id,
      started_at: DateTime.utc_now(),
      stopped_at: nil,
      event_count: 0,
      filters: Keyword.get(opts, :filters, []),
      status: :active
    }

    :ets.insert(@captures_table, {capture_id, capture})

    new_state = put_in(state, [:captures, capture_id], capture)

    Logger.info("🎬 Capture started: #{capture_id}")

    {:reply, {:ok, capture_id}, new_state}
  end

  @impl GenServer
  def handle_call({:stop_capture, capture_id}, _from, state) do
    case Map.get(state.captures, capture_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      capture ->
        updated_capture = %{capture | stopped_at: DateTime.utc_now(), status: :stopped}

        :ets.insert(@captures_table, {capture_id, updated_capture})

        new_state = put_in(state, [:captures, capture_id], updated_capture)

        Logger.info("🎬 Capture stopped: #{capture_id} (#{updated_capture.event_count} events)")

        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_call({:start_replay, capture_id, opts}, _from, state) do
    case :ets.lookup(@captures_table, capture_id) do
      [] ->
        {:reply, {:error, :capture_not_found}, state}

      [{^capture_id, capture}] ->
        replay_id = generate_id("replay")

        # Get events for this capture
        events = get_capture_events(capture)
        filtered_events = apply_filters(events, Keyword.get(opts, :filter, []))

        replay = %{
          id: replay_id,
          capture_id: capture_id,
          started_at: DateTime.utc_now(),
          status: :running,
          speed: Keyword.get(opts, :speed, 1.0),
          mode: Keyword.get(opts, :mode, :live),
          events: filtered_events,
          current_index: 0,
          total_events: length(filtered_events)
        }

        :ets.insert(@replays_table, {replay_id, replay})

        new_state = put_in(state, [:replays, replay_id], replay)

        # Start replay process
        schedule_replay_tick(replay_id)

        Logger.info(
          "▶️ Replay started: #{replay_id} (#{replay.total_events} events, #{replay.speed}x speed)"
        )

        {:reply, {:ok, replay_id}, new_state}
    end
  end

  @impl GenServer
  def handle_call({:pause_replay, replay_id}, _from, state) do
    case Map.get(state.replays, replay_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      replay ->
        updated_replay = %{replay | status: :paused}
        :ets.insert(@replays_table, {replay_id, updated_replay})

        new_state = put_in(state, [:replays, replay_id], updated_replay)

        Logger.info("⏸️ Replay paused: #{replay_id}")

        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_call({:resume_replay, replay_id}, _from, state) do
    case Map.get(state.replays, replay_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      replay when replay.status == :paused ->
        updated_replay = %{replay | status: :running}
        :ets.insert(@replays_table, {replay_id, updated_replay})

        new_state = put_in(state, [:replays, replay_id], updated_replay)

        schedule_replay_tick(replay_id)

        Logger.info("▶️ Replay resumed: #{replay_id}")

        {:reply, :ok, new_state}

      _ ->
        {:reply, {:error, :not_paused}, state}
    end
  end

  @impl GenServer
  def handle_call({:stop_replay, replay_id}, _from, state) do
    case Map.pop(state.replays, replay_id) do
      {nil, _} ->
        {:reply, {:error, :not_found}, state}

      {_replay, new_replays} ->
        :ets.delete(@replays_table, replay_id)

        Logger.info("⏹️ Replay stopped: #{replay_id}")

        {:reply, :ok, %{state | replays: new_replays}}
    end
  end

  @impl GenServer
  def handle_call({:set_speed, replay_id, speed}, _from, state) do
    case Map.get(state.replays, replay_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      replay ->
        updated_replay = %{replay | speed: speed}
        :ets.insert(@replays_table, {replay_id, updated_replay})

        new_state = put_in(state, [:replays, replay_id], updated_replay)

        Logger.info("⏩ Replay speed changed: #{replay_id} → #{speed}x")

        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_call({:query_events, filters}, _from, state) do
    events = query_events_internal(filters)
    {:reply, events, state}
  end

  @impl GenServer
  def handle_call({:get_capture_stats, capture_id}, _from, state) do
    case :ets.lookup(@captures_table, capture_id) do
      [] -> {:reply, {:error, :not_found}, state}
      [{^capture_id, capture}] -> {:reply, {:ok, capture}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_replay_status, replay_id}, _from, state) do
    case Map.get(state.replays, replay_id) do
      nil -> {:reply, {:error, :not_found}, state}
      replay -> {:reply, {:ok, replay}, state}
    end
  end

  @impl GenServer
  def handle_call(:list_captures, _from, state) do
    captures =
      :ets.tab2list(@captures_table)
      |> Enum.map(fn {_id, capture} -> capture end)

    {:reply, captures, state}
  end

  @impl GenServer
  def handle_call(:list_replays, _from, state) do
    replays =
      Map.values(state.replays)
      |> Enum.map(fn replay ->
        Map.take(replay, [:id, :capture_id, :status, :speed, :current_index, :total_events])
      end)

    {:reply, replays, state}
  end

  ## Handle PubSub Events (Auto-Capture)

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl GenServer
  def handle_info({:prismatic, topic, payload}, state) do
    if state.auto_capture do
      event = %{
        id: generate_id("event"),
        timestamp: DateTime.utc_now(),
        topic: topic,
        payload: payload,
        metadata: extract_metadata(payload)
      }

      # Store event
      :ets.insert(@events_table, {event.id, event})

      # Update active captures
      new_captures =
        Enum.reduce(state.captures, state.captures, fn {cap_id, capture}, acc ->
          if capture.status == :active and matches_filters?(event, capture.filters) do
            updated = %{capture | event_count: capture.event_count + 1}
            :ets.insert(@captures_table, {cap_id, updated})
            Map.put(acc, cap_id, updated)
          else
            acc
          end
        end)

      new_state = %{state | captures: new_captures, event_count: state.event_count + 1}

      # Rotate if too many events
      new_state = maybe_rotate_events(new_state)

      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info({:replay_tick, replay_id}, state) do
    case Map.get(state.replays, replay_id) do
      nil ->
        {:noreply, state}

      replay when replay.status != :running ->
        {:noreply, state}

      replay ->
        # Process next event(s) based on speed
        events_to_process = calculate_batch_size(replay.speed)
        {new_replay, _events_processed} = process_replay_events(replay, events_to_process)

        if new_replay.current_index >= new_replay.total_events do
          # Replay complete
          Logger.info("✅ Replay complete: #{replay_id}")

          :ets.delete(@replays_table, replay_id)
          new_state = %{state | replays: Map.delete(state.replays, replay_id)}

          {:noreply, new_state}
        else
          # Schedule next tick
          :ets.insert(@replays_table, {replay_id, new_replay})
          new_state = put_in(state, [:replays, replay_id], new_replay)

          schedule_replay_tick(replay_id)

          {:noreply, new_state}
        end
    end
  end

  # Catch-all for unexpected messages
  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("ReplayManager received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Functions

  defp subscribe_to_all_events do
    Topics.all_topics()
    |> Enum.each(&Phoenix.PubSub.subscribe(@pubsub, &1))
  end

  defp generate_id(prefix) do
    "#{prefix}-#{System.unique_integer([:positive, :monotonic])}"
  end

  defp extract_metadata(payload) do
    %{
      version: payload["v"],
      run_id: payload["run_id"],
      step_id: payload["step_id"],
      agent: payload["agent"]
    }
  end

  defp matches_filters?(_event, []), do: true

  defp matches_filters?(event, filters) do
    Enum.all?(filters, fn {key, value} ->
      case key do
        :run_id -> get_in(event.payload, ["run_id"]) == value
        :agent_id -> get_in(event.payload, ["agent", "id"]) == value
        :event_type -> Topics.extract_event(event.topic) |> elem(0) == value
        _ -> true
      end
    end)
  end

  defp get_capture_events(capture) do
    :ets.tab2list(@events_table)
    |> Enum.map(fn {_id, event} -> event end)
    |> Enum.filter(fn event ->
      DateTime.compare(event.timestamp, capture.started_at) != :lt and
        (capture.stopped_at == nil or DateTime.compare(event.timestamp, capture.stopped_at) != :gt)
    end)
    |> Enum.sort_by(& &1.timestamp, DateTime)
  end

  defp apply_filters(events, []), do: events

  defp apply_filters(events, filters) do
    Enum.filter(events, fn event ->
      matches_filters?(event, filters)
    end)
  end

  defp schedule_replay_tick(replay_id) do
    # Base tick every 10ms, adjust with speed multiplier
    Process.send_after(self(), {:replay_tick, replay_id}, 10)
  end

  defp calculate_batch_size(speed) do
    # At 1x speed, process 1 event per tick
    # At higher speeds, process more events per tick
    max(1, round(speed))
  end

  defp process_replay_events(replay, batch_size) do
    events_to_replay = Enum.slice(replay.events, replay.current_index, batch_size)

    Enum.each(events_to_replay, fn event ->
      if replay.mode == :live do
        # Republish event to PubSub
        Phoenix.PubSub.broadcast(@pubsub, event.topic, {:prismatic, event.topic, event.payload})
      end
    end)

    new_replay = %{replay | current_index: replay.current_index + length(events_to_replay)}
    {new_replay, length(events_to_replay)}
  end

  defp query_events_internal(filters) do
    limit = Keyword.get(filters, :limit, 1000)

    :ets.tab2list(@events_table)
    |> Enum.map(fn {_id, event} -> event end)
    |> apply_time_filters(filters)
    |> apply_filters(
      Keyword.delete(filters, :from)
      |> Keyword.delete(:to)
      |> Keyword.delete(:limit)
    )
    |> Enum.take(limit)
  end

  defp apply_time_filters(events, filters) do
    from = Keyword.get(filters, :from)
    to = Keyword.get(filters, :to)

    events
    |> then(fn events ->
      if from,
        do: Enum.filter(events, &(DateTime.compare(&1.timestamp, from) != :lt)),
        else: events
    end)
    |> then(fn events ->
      if to, do: Enum.filter(events, &(DateTime.compare(&1.timestamp, to) != :gt)), else: events
    end)
  end

  defp maybe_rotate_events(state) when state.event_count > @max_events_in_memory do
    # Keep only recent events, persist old ones to Blackboard if available
    Logger.info("🔄 Rotating event log (#{state.event_count} events)")

    # Get all events sorted by timestamp (oldest first)
    all_events = :ets.tab2list(@events_table)
    sorted_events = Enum.sort_by(all_events, fn {_id, event} -> event.timestamp end, DateTime)

    # Archive oldest batch to Blackboard (if available)
    {to_archive, to_keep} = Enum.split(sorted_events, @archive_batch_size)

    # Persist to Blackboard or log warning
    archive_count = persist_events_to_blackboard(to_archive)

    # Delete archived events from ETS
    Enum.each(to_archive, fn {id, _event} -> :ets.delete(@events_table, id) end)

    Logger.info(
      "🔄 Rotation complete: archived #{archive_count} events, keeping #{length(to_keep)} in memory"
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :runtime, :replay, :rotation],
      %{archived: archive_count, remaining: length(to_keep)},
      %{}
    )

    %{state | event_count: length(to_keep)}
  end

  defp maybe_rotate_events(state), do: state

  defp persist_events_to_blackboard(events) do
    # Archive to Blackboard for durability
    key = "replay_archive:#{DateTime.utc_now() |> DateTime.to_unix()}"

    frame_data = %{
      type: :replay_archive,
      events: events,
      count: length(events),
      archived_at: DateTime.utc_now()
    }

    case Prismatic.Blackboard.write_frame(key, frame_data) do
      {:ok, _frame_id} ->
        Logger.info("✅ Archived #{length(events)} events to Blackboard: #{key}")
        length(events)

      {:error, reason} ->
        Logger.error("❌ Failed to archive events to Blackboard: #{inspect(reason)}")
        0
    end
  rescue
    e ->
      Logger.warning("⚠️  Blackboard not available for archival, events lost: #{inspect(e)}")

      0
  end
end
