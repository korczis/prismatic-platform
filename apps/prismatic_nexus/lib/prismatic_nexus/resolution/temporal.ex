defmodule PrismaticNexus.Resolution.Temporal do
  @moduledoc """
  Temporal entity tracking for entity state changes over time.

  Tracks how entities evolve by maintaining a timeline of snapshots.
  Each snapshot captures the entity state at a point in time, enabling:

  - Change history browsing
  - Drift detection between snapshots
  - Attribute change tracking
  - Confidence evolution monitoring
  - Entity lifecycle analysis (creation, updates, staleness)

  ## Architecture

  Uses an ETS table for high-performance temporal lookups. Each entry is
  keyed by `{entity_id, timestamp}` for efficient range queries.

  ## Snapshot Structure

  Each snapshot records:
  - Entity state at the time
  - What changed from the previous snapshot
  - Source that triggered the change
  - Confidence delta
  """

  use GenServer

  @type snapshot :: %{
          entity_id: String.t(),
          timestamp: DateTime.t(),
          entity_state: map(),
          changes: [%{field: atom(), old_value: term(), new_value: term()}],
          trigger_source: String.t(),
          confidence_delta: float(),
          metadata: map()
        }

  @type timeline :: [snapshot()]

  @table_name :prismatic_nexus_temporal
  @max_snapshots_per_entity 100

  # -- Public API --

  @doc """
  Starts the temporal tracking GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a new snapshot for an entity.

  Compares the new state with the previous snapshot to compute changes.
  """
  @spec record_snapshot(String.t(), map(), String.t(), map()) :: {:ok, snapshot()}
  def record_snapshot(entity_id, entity_state, trigger_source, metadata \\ %{})
      when is_binary(entity_id) and is_map(entity_state) and is_binary(trigger_source) do
    GenServer.call(__MODULE__, {:record, entity_id, entity_state, trigger_source, metadata}, 15_000)
  end

  @doc """
  Returns the complete timeline for an entity.
  """
  @spec timeline(String.t()) :: timeline()
  def timeline(entity_id) when is_binary(entity_id) do
    GenServer.call(__MODULE__, {:timeline, entity_id}, 15_000)
  end

  @doc """
  Returns the most recent snapshot for an entity.
  """
  @spec latest_snapshot(String.t()) :: {:ok, snapshot()} | {:error, :no_history}
  def latest_snapshot(entity_id) when is_binary(entity_id) do
    case timeline(entity_id) do
      [latest | _rest] -> {:ok, latest}
      [] -> {:error, :no_history}
    end
  end

  @doc """
  Returns snapshots within a time range.
  """
  @spec snapshots_between(String.t(), DateTime.t(), DateTime.t()) :: timeline()
  def snapshots_between(entity_id, start_time, end_time) when is_binary(entity_id) do
    timeline(entity_id)
    |> Enum.filter(fn snapshot ->
      DateTime.compare(snapshot.timestamp, start_time) in [:gt, :eq] and
        DateTime.compare(snapshot.timestamp, end_time) in [:lt, :eq]
    end)
  end

  @doc """
  Detects drift: significant changes in entity attributes over time.

  Returns fields that changed more than `threshold` times in the given window.
  """
  @spec detect_drift(String.t(), non_neg_integer(), non_neg_integer()) :: [
          %{field: atom(), change_count: non_neg_integer(), latest_change: DateTime.t()}
        ]
  def detect_drift(entity_id, window_seconds \\ 604_800, threshold \\ 3) do
    cutoff = DateTime.add(DateTime.utc_now(), -window_seconds, :second)

    timeline(entity_id)
    |> Enum.filter(fn s -> DateTime.after?(s.timestamp, cutoff) end)
    |> Enum.flat_map(fn s -> s.changes end)
    |> Enum.group_by(fn change -> change.field end)
    |> Enum.filter(fn {_field, changes} -> length(changes) >= threshold end)
    |> Enum.map(fn {field, changes} ->
      %{
        field: field,
        change_count: length(changes),
        latest_change:
          Enum.max_by(changes, fn c -> Map.get(c, :timestamp, DateTime.utc_now()) end)
          |> Map.get(:timestamp, DateTime.utc_now())
      }
    end)
  end

  @doc """
  Returns temporal statistics for the tracking system.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  @doc """
  Clears all temporal data.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 15_000)
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table =
      :ets.new(@table_name, [
        :named_table,
        :ordered_set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    emit_telemetry(:temporal_started, %{table: table})
    {:ok, %{table: table, snapshot_count: 0}}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call({:record, entity_id, entity_state, trigger_source, metadata}, _from, state) do
    previous = get_latest_snapshot_internal(entity_id)
    now = DateTime.utc_now()

    changes = compute_changes(previous, entity_state)
    prev_confidence = if previous, do: Map.get(previous.entity_state, :confidence, 0.0), else: 0.0
    new_confidence = Map.get(entity_state, :confidence, 0.0)

    snapshot = %{
      entity_id: entity_id,
      timestamp: now,
      entity_state: entity_state,
      changes: changes,
      trigger_source: trigger_source,
      confidence_delta: Float.round(new_confidence - prev_confidence, 4),
      metadata: metadata
    }

    # Store with composite key for ordered retrieval
    key = {entity_id, DateTime.to_unix(now, :microsecond)}
    :ets.insert(@table_name, {key, snapshot})

    # Enforce max snapshots per entity
    enforce_snapshot_limit(entity_id)

    new_state = %{state | snapshot_count: state.snapshot_count + 1}

    emit_telemetry(:snapshot_recorded, %{
      entity_id: entity_id,
      change_count: length(changes),
      trigger_source: trigger_source
    })

    {:reply, {:ok, snapshot}, new_state}
  end

  def handle_call({:timeline, entity_id}, _from, state) do
    snapshots = get_entity_snapshots(entity_id)
    {:reply, snapshots, state}
  end

  def handle_call(:stats, _from, state) do
    ets_info = :ets.info(@table_name)
    size = Keyword.get(ets_info, :size, 0)
    memory = Keyword.get(ets_info, :memory, 0) * :erlang.system_info(:wordsize)

    stats = %{
      total_snapshots: size,
      lifetime_snapshots: state.snapshot_count,
      memory_bytes: memory,
      max_per_entity: @max_snapshots_per_entity
    }

    {:reply, stats, state}
  end

  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@table_name)
    {:reply, :ok, %{state | snapshot_count: 0}}
  end

  # -- Private Functions --

  @spec get_entity_snapshots(String.t()) :: timeline()
  defp get_entity_snapshots(entity_id) do
    # Match all entries for this entity_id
    match_spec = [
      {{{entity_id, :_}, :"$1"}, [], [:"$1"]}
    ]

    @table_name
    |> :ets.select(match_spec)
    |> Enum.sort_by(fn s -> s.timestamp end, {:desc, DateTime})
  end

  @spec get_latest_snapshot_internal(String.t()) :: snapshot() | nil
  defp get_latest_snapshot_internal(entity_id) do
    case get_entity_snapshots(entity_id) do
      [latest | _] -> latest
      [] -> nil
    end
  end

  @spec compute_changes(snapshot() | nil, map()) :: [map()]
  defp compute_changes(nil, _new_state), do: []

  defp compute_changes(previous, new_state) do
    prev_state = previous.entity_state
    prev_attrs = Map.get(prev_state, :attributes, %{})
    new_attrs = Map.get(new_state, :attributes, %{})
    prev_ids = Map.get(prev_state, :identifiers, %{})
    new_ids = Map.get(new_state, :identifiers, %{})

    attr_changes = compute_field_changes(prev_attrs, new_attrs)
    id_changes = compute_field_changes(prev_ids, new_ids)

    top_level_fields = [:canonical_name, :normalized_name, :type, :confidence]

    top_changes =
      Enum.flat_map(top_level_fields, fn field ->
        old_val = Map.get(prev_state, field)
        new_val = Map.get(new_state, field)

        if old_val != nil and new_val != nil and old_val != new_val do
          [%{field: field, old_value: old_val, new_value: new_val}]
        else
          []
        end
      end)

    attr_changes ++ id_changes ++ top_changes
  end

  @spec compute_field_changes(map(), map()) :: [map()]
  defp compute_field_changes(old_map, new_map) do
    all_keys = MapSet.union(MapSet.new(Map.keys(old_map)), MapSet.new(Map.keys(new_map)))

    all_keys
    |> Enum.flat_map(fn key ->
      old_val = Map.get(old_map, key)
      new_val = Map.get(new_map, key)

      cond do
        old_val == new_val -> []
        old_val == nil -> [%{field: key, old_value: nil, new_value: new_val}]
        new_val == nil -> [%{field: key, old_value: old_val, new_value: nil}]
        true -> [%{field: key, old_value: old_val, new_value: new_val}]
      end
    end)
  end

  @spec enforce_snapshot_limit(String.t()) :: :ok
  defp enforce_snapshot_limit(entity_id) do
    snapshots = get_entity_snapshots(entity_id)

    if length(snapshots) > @max_snapshots_per_entity do
      # Remove oldest snapshots beyond limit
      to_remove = Enum.drop(snapshots, @max_snapshots_per_entity)

      Enum.each(to_remove, fn snapshot ->
        key = {entity_id, DateTime.to_unix(snapshot.timestamp, :microsecond)}
        :ets.delete(@table_name, key)
      end)
    end

    :ok
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_nexus, :temporal, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
