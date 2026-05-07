defmodule Prismatic.Blackboard.Store.ETS do
  @moduledoc """
  In-process ETS implementation of `Prismatic.Blackboard.Store` for tests
  and dev environments where setting up a Postgres dependency is unnecessary.

  NOT recommended for production: data is lost on process restart, no
  cross-node synchronization, no advanced query support. The Ecto store
  remains canonical.

  Tables (auto-created on first use):
    :blackboard_ets_boards   {board_id, %{board_row}}
    :blackboard_ets_entries  {{board_id, entry_id}, %{entry_row}}
    :blackboard_ets_events   {{board_id, sequence}, %{event_row}}
    :blackboard_ets_snapshots {{board_id, sequence}, %{snapshot_row}}
  """

  @behaviour Prismatic.Blackboard.Store

  alias Prismatic.Blackboard.{Board, Entry, Event, MapUtils, Snapshot}

  @boards_table :blackboard_ets_boards
  @entries_table :blackboard_ets_entries
  @events_table :blackboard_ets_events
  @snapshots_table :blackboard_ets_snapshots
  @lock_table :blackboard_ets_locks

  @doc "Idempotently create the in-memory tables. Safe to call multiple times."
  def init_tables do
    Enum.each(
      [@boards_table, @entries_table, @events_table, @snapshots_table, @lock_table],
      fn table ->
        case :ets.info(table) do
          :undefined ->
            :ets.new(table, [
              :set,
              :public,
              :named_table,
              read_concurrency: true,
              write_concurrency: true
            ])

          _ ->
            :ok
        end
      end
    )

    :ok
  end

  @doc "Wipe all in-memory state. Used in test setup/teardown."
  def reset! do
    init_tables()
    :ets.delete_all_objects(@boards_table)
    :ets.delete_all_objects(@entries_table)
    :ets.delete_all_objects(@events_table)
    :ets.delete_all_objects(@snapshots_table)
    :ets.delete_all_objects(@lock_table)
    :ok
  end

  @impl true
  def create_board(attrs) do
    init_tables()
    name = attrs[:name] || attrs["name"]

    if is_binary(name) and name != "" do
      do_create_board(attrs, name)
    else
      {:error, :invalid_attrs}
    end
  end

  defp do_create_board(attrs, name) do
    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}
    board_id = Ecto.UUID.generate()
    now = DateTime.utc_now()
    workspace = parse_workspace_or_default(attrs)
    status = parse_status_or_default(attrs)

    board = %Board{
      id: board_id,
      name: name,
      case_id: attrs[:case_id] || attrs["case_id"],
      workspace: workspace,
      status: status,
      metadata: attrs[:metadata] || attrs["metadata"] || %{},
      last_event_sequence: 1,
      last_activity_at: now,
      inserted_at: now,
      updated_at: now
    }

    event = build_board_created_event(board, name, workspace, actor, now)

    :ets.insert(@boards_table, {board_id, board})
    :ets.insert(@events_table, {{board_id, 1}, event})

    {:ok, board, event}
  end

  defp parse_workspace_or_default(attrs) do
    case Board.parse_workspace(attrs[:workspace] || attrs["workspace"] || :general) do
      {:ok, ws} -> ws
      _ -> :general
    end
  end

  defp parse_status_or_default(attrs) do
    case Board.parse_status(attrs[:status] || attrs["status"] || :open) do
      {:ok, st} -> st
      _ -> :open
    end
  end

  defp build_board_created_event(board, name, workspace, actor, now) do
    %Event{
      id: Ecto.UUID.generate(),
      board_id: board.id,
      entry_id: nil,
      type: :board_created,
      payload: %{
        "name" => name,
        "workspace" => Atom.to_string(workspace),
        "case_id" => board.case_id
      },
      actor: normalize_actor(actor),
      idempotency_key: nil,
      sequence: 1,
      inserted_at: now
    }
  end

  @impl true
  def get_board(board_id) do
    init_tables()

    case :ets.lookup(@boards_table, board_id) do
      [{^board_id, board}] -> {:ok, board}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  def list_boards(filters, opts) do
    init_tables()
    limit = clamp(opts[:limit] || 25, 1, 200)
    offset = max(opts[:offset] || 0, 0)

    boards =
      @boards_table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, board} -> board end)
      |> Enum.filter(&matches_board_filters?(&1, filters))
      |> Enum.sort_by(& &1.updated_at, {:desc, DateTime})

    total = length(boards)
    paged = boards |> Enum.drop(offset) |> Enum.take(limit + 1)

    {result, has_more} =
      if length(paged) > limit, do: {Enum.take(paged, limit), true}, else: {paged, false}

    {:ok, result, %{has_more: has_more, next_cursor: nil, total: total}}
  end

  @impl true
  def update_board(board_id, attrs) do
    init_tables()

    with_lock(board_id, fn ->
      case :ets.lookup(@boards_table, board_id) do
        [{^board_id, board}] ->
          updated =
            board
            |> maybe_update(:case_id, attrs[:case_id] || attrs["case_id"])
            |> maybe_update(:metadata, attrs[:metadata] || attrs["metadata"])
            |> apply_status(attrs)
            |> Map.put(:updated_at, DateTime.utc_now())

          :ets.insert(@boards_table, {board_id, updated})
          {:ok, updated}

        [] ->
          {:error, :not_found}
      end
    end)
  end

  @impl true
  def append_entry(board_id, attrs) do
    init_tables()
    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}
    idempotency_key = attrs[:idempotency_key] || attrs["idempotency_key"]

    with_lock(board_id, fn ->
      append_entry_with_dedupe(board_id, attrs, actor, idempotency_key)
    end)
  end

  defp append_entry_with_dedupe(board_id, attrs, actor, idempotency_key) do
    case dedupe_check(board_id, idempotency_key) do
      {:hit, entry, event} -> {:ok, entry, event}
      :miss -> append_entry_to_board(board_id, attrs, actor, idempotency_key)
    end
  end

  defp append_entry_to_board(board_id, attrs, actor, idempotency_key) do
    case :ets.lookup(@boards_table, board_id) do
      [{^board_id, board}] -> do_append_entry(board, attrs, actor, idempotency_key)
      [] -> {:error, :not_found}
    end
  end

  defp do_append_entry(board, attrs, actor, idempotency_key) do
    case parse_entry_type(attrs) do
      {:ok, type} -> insert_entry_and_event(board, attrs, actor, idempotency_key, type)
      :error -> {:error, :invalid_type}
    end
  end

  defp parse_entry_type(attrs) do
    case Entry.parse_type(attrs[:type] || attrs["type"]) do
      {:ok, t} -> {:ok, t}
      _ -> :error
    end
  end

  defp insert_entry_and_event(board, attrs, actor, idempotency_key, type) do
    next_sequence = board.last_event_sequence + 1
    entry_id = Ecto.UUID.generate()
    now = DateTime.utc_now()
    entry = build_entry_struct(board.id, entry_id, type, attrs, idempotency_key, now)

    event =
      build_entry_appended_event(board.id, entry, actor, idempotency_key, next_sequence, now)

    :ets.insert(@entries_table, {{board.id, entry_id}, entry})
    :ets.insert(@events_table, {{board.id, next_sequence}, event})
    bump_board(board, next_sequence, now)

    {:ok, entry, event}
  end

  defp build_entry_struct(board_id, entry_id, type, attrs, idempotency_key, now) do
    %Entry{
      id: entry_id,
      board_id: board_id,
      type: type,
      status: :open,
      body: attrs[:body] || attrs["body"] || %{},
      confidence: attrs[:confidence] || attrs["confidence"],
      provenance: attrs[:provenance] || attrs["provenance"] || %{},
      parent_entry_id: attrs[:parent_entry_id] || attrs["parent_entry_id"],
      idempotency_key: idempotency_key,
      resolved_at: nil,
      resolution: nil,
      inserted_at: now,
      updated_at: now
    }
  end

  defp build_entry_appended_event(board_id, entry, actor, idempotency_key, sequence, now) do
    %Event{
      id: Ecto.UUID.generate(),
      board_id: board_id,
      entry_id: entry.id,
      type: :entry_appended,
      payload: %{
        "entry_type" => Atom.to_string(entry.type),
        "entry_id" => entry.id,
        "body" => entry.body
      },
      actor: normalize_actor(actor),
      idempotency_key: idempotency_key,
      sequence: sequence,
      inserted_at: now
    }
  end

  defp bump_board(board, next_sequence, now) do
    updated_board = %{
      board
      | last_event_sequence: next_sequence,
        last_activity_at: now,
        updated_at: now
    }

    :ets.insert(@boards_table, {board.id, updated_board})
    updated_board
  end

  @impl true
  def update_entry(board_id, entry_id, attrs) do
    init_tables()
    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}

    with_lock(board_id, fn -> do_update_entry(board_id, entry_id, attrs, actor) end)
  end

  defp do_update_entry(board_id, entry_id, attrs, actor) do
    with [{_, entry}] when entry.status == :open <-
           :ets.lookup(@entries_table, {board_id, entry_id}),
         [{_, board}] <- :ets.lookup(@boards_table, board_id) do
      apply_entry_update(board, entry, board_id, entry_id, attrs, actor)
    else
      [{_, _entry}] -> {:error, :entry_not_open}
      [] -> {:error, :not_found}
    end
  end

  defp apply_entry_update(board, entry, board_id, entry_id, attrs, actor) do
    now = DateTime.utc_now()

    updated_entry =
      entry
      |> maybe_update(:body, attrs[:body] || attrs["body"])
      |> maybe_update(:confidence, attrs[:confidence] || attrs["confidence"])
      |> maybe_update(:provenance, attrs[:provenance] || attrs["provenance"])
      |> Map.put(:updated_at, now)

    next_sequence = board.last_event_sequence + 1

    event = build_entry_updated_event(board_id, entry_id, attrs, actor, next_sequence, now)

    :ets.insert(@entries_table, {{board_id, entry_id}, updated_entry})
    :ets.insert(@events_table, {{board_id, next_sequence}, event})
    bump_board(board, next_sequence, now)

    {:ok, updated_entry, event}
  end

  defp build_entry_updated_event(board_id, entry_id, attrs, actor, sequence, now) do
    %Event{
      id: Ecto.UUID.generate(),
      board_id: board_id,
      entry_id: entry_id,
      type: :entry_updated,
      payload: %{"fields" => Enum.map(Map.keys(attrs), &to_string/1)},
      actor: normalize_actor(actor),
      idempotency_key: nil,
      sequence: sequence,
      inserted_at: now
    }
  end

  @impl true
  def resolve_entry(board_id, entry_id, resolution) do
    init_tables()

    case parse_target_status(resolution) do
      nil ->
        {:error, :invalid_status_transition}

      target ->
        with_lock(board_id, fn -> do_resolve_entry(board_id, entry_id, resolution, target) end)
    end
  end

  defp parse_target_status(resolution) do
    case Entry.parse_status(resolution[:status] || resolution["status"]) do
      {:ok, s} when s in [:resolved, :superseded, :rejected] -> s
      _ -> nil
    end
  end

  defp do_resolve_entry(board_id, entry_id, resolution, target_status) do
    with [{_, entry}] when entry.status == :open <-
           :ets.lookup(@entries_table, {board_id, entry_id}),
         [{_, board}] <- :ets.lookup(@boards_table, board_id) do
      apply_entry_resolution(board, entry, board_id, entry_id, resolution, target_status)
    else
      [{_, _}] -> {:error, :invalid_status_transition}
      [] -> {:error, :not_found}
    end
  end

  defp apply_entry_resolution(board, entry, board_id, entry_id, resolution, target_status) do
    actor = resolution[:_actor] || resolution["_actor"] || %{kind: :system}
    now = DateTime.utc_now()
    updated_entry = build_resolved_entry(entry, target_status, resolution, actor, now)
    next_sequence = board.last_event_sequence + 1

    event =
      build_entry_resolved_event(
        board_id,
        entry_id,
        target_status,
        resolution,
        actor,
        next_sequence,
        now
      )

    :ets.insert(@entries_table, {{board_id, entry_id}, updated_entry})
    :ets.insert(@events_table, {{board_id, next_sequence}, event})
    bump_board(board, next_sequence, now)

    {:ok, updated_entry, event}
  end

  defp build_resolved_entry(entry, target_status, resolution, actor, now) do
    %{
      entry
      | status: target_status,
        resolved_at: now,
        resolution: %{
          "reason" => resolution[:reason] || resolution["reason"],
          "replacement_entry_id" =>
            resolution[:replacement_entry_id] || resolution["replacement_entry_id"],
          "by" => normalize_actor(actor)
        },
        updated_at: now
    }
  end

  defp build_entry_resolved_event(
         board_id,
         entry_id,
         target_status,
         resolution,
         actor,
         sequence,
         now
       ) do
    %Event{
      id: Ecto.UUID.generate(),
      board_id: board_id,
      entry_id: entry_id,
      type: :entry_resolved,
      payload: %{
        "status" => Atom.to_string(target_status),
        "reason" => resolution[:reason] || resolution["reason"]
      },
      actor: normalize_actor(actor),
      idempotency_key: nil,
      sequence: sequence,
      inserted_at: now
    }
  end

  @impl true
  def get_entry(board_id, entry_id) do
    init_tables()

    case :ets.lookup(@entries_table, {board_id, entry_id}) do
      [{_, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  def list_entries(board_id, filters, opts) do
    init_tables()
    limit = clamp(opts[:limit] || 50, 1, 500)
    offset = max(opts[:offset] || 0, 0)

    entries =
      @entries_table
      |> :ets.match_object({{board_id, :_}, :_})
      |> Enum.map(fn {_, e} -> e end)
      |> Enum.filter(&matches_entry_filters?(&1, filters))
      |> Enum.sort_by(& &1.inserted_at, {:desc, DateTime})

    paged = entries |> Enum.drop(offset) |> Enum.take(limit + 1)

    {result, has_more} =
      if length(paged) > limit, do: {Enum.take(paged, limit), true}, else: {paged, false}

    {:ok, result, %{has_more: has_more, next_cursor: nil, total: length(entries)}}
  end

  @impl true
  def find_entry_by_idempotency(board_id, key) do
    init_tables()

    @entries_table
    |> :ets.match_object({{board_id, :_}, :_})
    |> Enum.find(fn {_, e} -> e.idempotency_key == key end)
    |> case do
      nil -> {:error, :not_found}
      {_, entry} -> {:ok, entry}
    end
  end

  @impl true
  def append_event(board_id, attrs) do
    init_tables()
    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}
    with_lock(board_id, fn -> do_append_event(board_id, attrs, actor) end)
  end

  defp do_append_event(board_id, attrs, actor) do
    case :ets.lookup(@boards_table, board_id) do
      [{_, board}] -> append_event_to_board(board, board_id, attrs, actor)
      [] -> {:error, :not_found}
    end
  end

  defp append_event_to_board(board, board_id, attrs, actor) do
    case parse_event_type(attrs) do
      {:ok, type} -> insert_raw_event(board, board_id, attrs, actor, type)
      :error -> {:error, :invalid_type}
    end
  end

  defp parse_event_type(attrs) do
    case Event.parse_type(attrs[:type] || attrs["type"]) do
      {:ok, t} -> {:ok, t}
      _ -> :error
    end
  end

  defp insert_raw_event(board, board_id, attrs, actor, type) do
    next_sequence = board.last_event_sequence + 1
    now = DateTime.utc_now()
    event = build_raw_event(board_id, attrs, actor, type, next_sequence, now)

    :ets.insert(@events_table, {{board_id, next_sequence}, event})
    bump_board(board, next_sequence, now)

    {:ok, event}
  end

  defp build_raw_event(board_id, attrs, actor, type, sequence, now) do
    %Event{
      id: Ecto.UUID.generate(),
      board_id: board_id,
      entry_id: attrs[:entry_id] || attrs["entry_id"],
      type: type,
      payload: attrs[:payload] || attrs["payload"] || %{},
      actor: normalize_actor(actor),
      idempotency_key: attrs[:idempotency_key] || attrs["idempotency_key"],
      sequence: sequence,
      inserted_at: now
    }
  end

  @impl true
  def list_events(board_id, filters, opts) do
    init_tables()
    limit = clamp(opts[:limit] || 100, 1, 1000)
    offset = max(opts[:offset] || 0, 0)

    events =
      @events_table
      |> :ets.match_object({{board_id, :_}, :_})
      |> Enum.map(fn {_, e} -> e end)
      |> Enum.filter(&matches_event_filters?(&1, filters))
      |> Enum.sort_by(& &1.sequence, :asc)

    paged = events |> Enum.drop(offset) |> Enum.take(limit + 1)

    {result, has_more} =
      if length(paged) > limit, do: {Enum.take(paged, limit), true}, else: {paged, false}

    {:ok, result, %{has_more: has_more, next_cursor: nil, total: length(events)}}
  end

  @impl true
  def last_event_sequence(board_id) do
    init_tables()

    case :ets.lookup(@boards_table, board_id) do
      [{_, board}] -> {:ok, board.last_event_sequence}
      [] -> {:error, :not_found}
    end
  end

  @impl true
  def create_snapshot(board_id, attrs) do
    init_tables()
    snapshot = build_snapshot_struct(board_id, attrs)
    :ets.insert(@snapshots_table, {{board_id, snapshot.sequence}, snapshot})
    {:ok, snapshot}
  end

  defp build_snapshot_struct(board_id, attrs) do
    %Snapshot{
      id: Ecto.UUID.generate(),
      board_id: board_id,
      sequence: fetch_attr(attrs, :sequence, 0),
      entry_counts: fetch_attr(attrs, :entry_counts, %{}),
      active_conflicts: fetch_attr(attrs, :active_conflicts, 0),
      last_activity_at: fetch_attr(attrs, :last_activity_at, nil),
      health_score: fetch_attr(attrs, :health_score, 1.0),
      state: fetch_attr(attrs, :state, %{}),
      inserted_at: DateTime.utc_now()
    }
  end

  defp fetch_attr(attrs, key, default), do: MapUtils.fetch_attr(attrs, key, default)

  @impl true
  def latest_snapshot(board_id) do
    init_tables()

    @snapshots_table
    |> :ets.match_object({{board_id, :_}, :_})
    |> Enum.map(fn {_, s} -> s end)
    |> Enum.sort_by(& &1.sequence, :desc)
    |> case do
      [] ->
        if :ets.member(@boards_table, board_id), do: {:ok, nil}, else: {:error, :not_found}

      [latest | _] ->
        {:ok, latest}
    end
  end

  # ----------------------------------------------------------------------------
  # internal helpers
  # ----------------------------------------------------------------------------

  defp dedupe_check(_board_id, nil), do: :miss
  defp dedupe_check(_board_id, ""), do: :miss

  defp dedupe_check(board_id, key) when is_binary(key) do
    @entries_table
    |> :ets.match_object({{board_id, :_}, :_})
    |> Enum.find(fn {_, e} -> e.idempotency_key == key end)
    |> case do
      nil ->
        :miss

      {_, entry} ->
        @events_table
        |> :ets.match_object({{board_id, :_}, :_})
        |> Enum.find(fn {_, e} -> e.entry_id == entry.id and e.type == :entry_appended end)
        |> case do
          nil -> :miss
          {_, event} -> {:hit, entry, event}
        end
    end
  end

  defp matches_board_filters?(_board, filters) when filters == %{}, do: true

  defp matches_board_filters?(board, filters) do
    Enum.all?(filters, fn
      {:case_id, val} ->
        board.case_id == val

      {:workspace, val} ->
        case Board.parse_workspace(val) do
          {:ok, ws} -> board.workspace == ws
          _ -> true
        end

      {:status, val} ->
        case Board.parse_status(val) do
          {:ok, st} -> board.status == st
          _ -> true
        end

      {:name_prefix, prefix} when is_binary(prefix) ->
        is_binary(board.name) and
          String.starts_with?(String.downcase(board.name), String.downcase(prefix))

      _ ->
        true
    end)
  end

  defp matches_entry_filters?(_entry, filters) when filters == %{}, do: true

  defp matches_entry_filters?(entry, filters) do
    Enum.all?(filters, fn
      {:type, val} ->
        case Entry.parse_type(val) do
          {:ok, t} -> entry.type == t
          _ -> true
        end

      {:status, val} ->
        case Entry.parse_status(val) do
          {:ok, s} -> entry.status == s
          _ -> true
        end

      {:parent_entry_id, val} ->
        entry.parent_entry_id == val

      {:since, %DateTime{} = ts} ->
        DateTime.compare(entry.inserted_at, ts) != :lt

      {:until, %DateTime{} = ts} ->
        DateTime.compare(entry.inserted_at, ts) != :gt

      _ ->
        true
    end)
  end

  defp matches_event_filters?(_event, filters) when filters == %{}, do: true

  defp matches_event_filters?(event, filters) do
    Enum.all?(filters, fn
      {:type, val} ->
        case Event.parse_type(val) do
          {:ok, t} -> event.type == t
          _ -> true
        end

      {:since_sequence, n} when is_integer(n) ->
        event.sequence > n

      {:until_sequence, n} when is_integer(n) ->
        event.sequence <= n

      _ ->
        true
    end)
  end

  defp maybe_update(struct, _key, nil), do: struct
  defp maybe_update(struct, key, value), do: Map.put(struct, key, value)

  defp apply_status(board, attrs) do
    val = attrs[:status] || attrs["status"]

    case Board.parse_status(val) do
      {:ok, st} -> %{board | status: st}
      _ -> board
    end
  end

  defp normalize_actor(actor) when is_map(actor) do
    Map.new(actor, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), normalize_atom(v)}
      {k, v} when is_binary(k) -> {k, normalize_atom(v)}
    end)
  end

  defp normalize_actor(_), do: %{"kind" => "system"}

  defp normalize_atom(v) when is_atom(v) and not is_nil(v) and not is_boolean(v),
    do: Atom.to_string(v)

  defp normalize_atom(v), do: v

  defp clamp(v, low, high) when is_integer(v), do: v |> Kernel.max(low) |> Kernel.min(high)
  defp clamp(_, low, _), do: low

  defp with_lock(board_id, fun) do
    init_tables()

    locked? =
      :ets.insert_new(@lock_table, {{:lock, board_id}, self()})

    if locked? do
      try do
        fun.()
      after
        :ets.delete(@lock_table, {:lock, board_id})
      end
    else
      Process.sleep(1)
      with_lock(board_id, fun)
    end
  end
end
