defmodule Prismatic.Blackboard.Store.Ecto do
  @moduledoc """
  Ecto-backed implementation of `Prismatic.Blackboard.Store`. Uses
  `Prismatic.Repo` (Postgres). Default production store.

  Transaction semantics: every append-entry / append-event pair is committed
  inside a single `Repo.transaction/2`. The board's `last_event_sequence` is
  bumped via `update_all` with explicit numeric increment to avoid lost
  updates under concurrent writers — Postgres serializes the row update at
  the storage engine level.
  """

  @behaviour Prismatic.Blackboard.Store

  import Ecto.Query, warn: false

  alias Prismatic.Blackboard.MapUtils
  alias Prismatic.Blackboard.Schemas
  alias Prismatic.Repo

  @impl true
  def create_board(attrs) do
    board_attrs = build_board_attrs(attrs)
    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}

    Repo.transaction(fn -> do_create_board(board_attrs, actor) end)
    |> unwrap_create_board()
  end

  defp build_board_attrs(attrs) do
    %{
      name: attrs[:name] || attrs["name"],
      workspace: stringify_workspace(attrs),
      case_id: attrs[:case_id] || attrs["case_id"],
      status: stringify_status(attrs[:status] || attrs["status"] || :open),
      metadata: attrs[:metadata] || attrs["metadata"] || %{},
      last_event_sequence: 0,
      last_activity_at: utc_now()
    }
  end

  defp do_create_board(board_attrs, actor) do
    with {:ok, board_row} <- insert_board(board_attrs),
         {:ok, event_row} <- insert_initial_event(board_row, actor),
         {:ok, board_row} <- bump_to_initial_sequence(board_row) do
      {Prismatic.Blackboard.Board.from_schema(board_row),
       Prismatic.Blackboard.Event.from_schema(event_row)}
    else
      {:error, %Ecto.Changeset{} = cs} -> Repo.rollback(cs)
      {:error, reason} -> Repo.rollback({:event_insert_failed, reason})
    end
  end

  defp insert_initial_event(board_row, actor) do
    insert_event(%{
      board_id: board_row.id,
      type: "board_created",
      payload: %{
        name: board_row.name,
        workspace: board_row.workspace,
        case_id: board_row.case_id
      },
      actor: stringify_actor(actor),
      sequence: 1,
      inserted_at: utc_now()
    })
  end

  defp bump_to_initial_sequence(board_row) do
    board_row
    |> Schemas.Board.changeset(%{last_event_sequence: 1})
    |> Repo.update()
  end

  defp unwrap_create_board({:ok, {board, event}}), do: {:ok, board, event}
  defp unwrap_create_board({:error, reason}), do: {:error, reason}

  @impl true
  def get_board(board_id) when is_binary(board_id) do
    case Repo.get(Schemas.Board, board_id) do
      nil -> {:error, :not_found}
      row -> {:ok, Prismatic.Blackboard.Board.from_schema(row)}
    end
  end

  @impl true
  def list_boards(filters, opts) do
    limit = clamp(opts[:limit] || 25, 1, 200)
    offset = max(opts[:offset] || 0, 0)
    order_by = opts[:order_by] || :updated_at

    base = Schemas.Board

    base
    |> filter_boards(filters)
    |> order_by_field(order_by)
    |> limit(^(limit + 1))
    |> offset(^offset)
    |> Repo.all()
    |> case do
      rows ->
        {result, has_more} =
          if length(rows) > limit do
            {Enum.take(rows, limit), true}
          else
            {rows, false}
          end

        boards = Enum.map(result, &Prismatic.Blackboard.Board.from_schema/1)
        meta = %{has_more: has_more, next_cursor: nil, total: nil}
        {:ok, boards, meta}
    end
  end

  @impl true
  def update_board(board_id, attrs) when is_binary(board_id) do
    case Repo.get(Schemas.Board, board_id) do
      nil ->
        {:error, :not_found}

      row ->
        row
        |> Schemas.Board.changeset(attrs)
        |> Repo.update()
        |> case do
          {:ok, updated} -> {:ok, Prismatic.Blackboard.Board.from_schema(updated)}
          {:error, cs} -> {:error, cs}
        end
    end
  end

  @impl true
  def append_entry(board_id, attrs) when is_binary(board_id) do
    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}
    idempotency_key = attrs[:idempotency_key] || attrs["idempotency_key"]

    with :miss <- maybe_dedupe(board_id, idempotency_key) do
      do_append_entry_transaction(board_id, attrs, actor, idempotency_key)
    else
      {:hit, entry, event} -> {:ok, entry, event}
    end
  end

  defp do_append_entry_transaction(board_id, attrs, actor, idempotency_key) do
    Repo.transaction(fn ->
      case Repo.get(Schemas.Board, board_id) do
        nil -> Repo.rollback(:not_found)
        board_row -> do_append_entry(board_row, attrs, actor, idempotency_key)
      end
    end)
    |> unwrap_create_board()
  end

  defp do_append_entry(board_row, attrs, actor, idempotency_key) do
    next_sequence = (board_row.last_event_sequence || 0) + 1
    entry_attrs = build_entry_attrs(board_row.id, attrs, idempotency_key)

    with {:ok, entry_row} <- insert_entry(entry_attrs),
         event_attrs =
           build_entry_appended_event(
             board_row.id,
             entry_row,
             actor,
             idempotency_key,
             next_sequence
           ),
         {:ok, event_row} <- insert_event(event_attrs),
         {:ok, _} <- bump_board_sequence(board_row.id, next_sequence) do
      {Prismatic.Blackboard.Entry.from_schema(entry_row),
       Prismatic.Blackboard.Event.from_schema(event_row)}
    else
      {:error, %Ecto.Changeset{} = cs} -> Repo.rollback(cs)
      {:error, reason} -> Repo.rollback(reason)
    end
  end

  defp build_entry_attrs(board_id, attrs, idempotency_key) do
    %{
      board_id: board_id,
      type: entry_type_to_string(attrs),
      status: entry_status_to_string(attrs[:status] || attrs["status"] || :open),
      body: attrs[:body] || attrs["body"] || %{},
      confidence: attrs[:confidence] || attrs["confidence"],
      provenance: attrs[:provenance] || attrs["provenance"] || %{},
      parent_entry_id: attrs[:parent_entry_id] || attrs["parent_entry_id"],
      idempotency_key: idempotency_key
    }
  end

  defp build_entry_appended_event(board_id, entry_row, actor, idempotency_key, sequence) do
    %{
      board_id: board_id,
      entry_id: entry_row.id,
      type: "entry_appended",
      payload: %{
        entry_type: entry_row.type,
        entry_id: entry_row.id,
        body: entry_row.body
      },
      actor: stringify_actor(actor),
      idempotency_key: idempotency_key,
      sequence: sequence,
      inserted_at: utc_now()
    }
  end

  @impl true
  def update_entry(board_id, entry_id, attrs)
      when is_binary(board_id) and is_binary(entry_id) do
    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}

    Repo.transaction(fn -> do_update_entry(board_id, entry_id, attrs, actor) end)
    |> unwrap_create_board()
  end

  defp do_update_entry(board_id, entry_id, attrs, actor) do
    with {:ok, entry_row, board_row} <- fetch_entry_and_board(board_id, entry_id),
         :ok <- guard_status_for_update(entry_row.status),
         update_attrs = sanitize_update_attrs(attrs),
         {:ok, updated_row} <-
           entry_row |> Schemas.Entry.changeset(update_attrs) |> Repo.update(),
         next_sequence = (board_row.last_event_sequence || 0) + 1,
         {:ok, event_row} <-
           insert_event(
             build_entry_updated_event(board_id, entry_id, update_attrs, actor, next_sequence)
           ),
         {:ok, _} <- bump_board_sequence(board_id, next_sequence) do
      {Prismatic.Blackboard.Entry.from_schema(updated_row),
       Prismatic.Blackboard.Event.from_schema(event_row)}
    else
      {:error, %Ecto.Changeset{} = cs} -> Repo.rollback(cs)
      {:error, reason} -> Repo.rollback(reason)
    end
  end

  defp fetch_entry_and_board(board_id, entry_id) do
    with %Schemas.Entry{} = entry_row <-
           Repo.get_by(Schemas.Entry, id: entry_id, board_id: board_id) || :not_found,
         %Schemas.Board{} = board_row <- Repo.get(Schemas.Board, board_id) || :not_found do
      {:ok, entry_row, board_row}
    else
      :not_found -> {:error, :not_found}
      nil -> {:error, :not_found}
    end
  end

  defp build_entry_updated_event(board_id, entry_id, update_attrs, actor, sequence) do
    %{
      board_id: board_id,
      entry_id: entry_id,
      type: "entry_updated",
      payload: %{fields: Map.keys(update_attrs)},
      actor: stringify_actor(actor),
      sequence: sequence,
      inserted_at: utc_now()
    }
  end

  @impl true
  def resolve_entry(board_id, entry_id, resolution)
      when is_binary(board_id) and is_binary(entry_id) do
    actor = resolution[:_actor] || resolution["_actor"] || %{kind: :system}
    target_status_str = entry_status_to_string(resolution[:status] || resolution["status"])
    reason = resolution[:reason] || resolution["reason"]
    replacement_id = resolution[:replacement_entry_id] || resolution["replacement_entry_id"]

    Repo.transaction(fn ->
      do_resolve_entry(board_id, entry_id, actor, target_status_str, reason, replacement_id)
    end)
    |> unwrap_create_board()
  end

  defp do_resolve_entry(board_id, entry_id, actor, target_status_str, reason, replacement_id) do
    with {:ok, entry_row, board_row} <- fetch_entry_and_board(board_id, entry_id),
         :ok <- guard_status_for_resolve(entry_row.status, target_status_str),
         resolution_attrs =
           build_resolution_attrs(target_status_str, reason, replacement_id, actor),
         {:ok, updated_row} <-
           entry_row |> Schemas.Entry.changeset(resolution_attrs) |> Repo.update(),
         next_sequence = (board_row.last_event_sequence || 0) + 1,
         event_attrs =
           build_entry_resolved_event(
             board_id,
             entry_id,
             target_status_str,
             reason,
             replacement_id,
             actor,
             next_sequence
           ),
         {:ok, event_row} <- insert_event(event_attrs),
         {:ok, _} <- bump_board_sequence(board_id, next_sequence) do
      {Prismatic.Blackboard.Entry.from_schema(updated_row),
       Prismatic.Blackboard.Event.from_schema(event_row)}
    else
      {:error, %Ecto.Changeset{} = cs} -> Repo.rollback(cs)
      {:error, reason} -> Repo.rollback(reason)
    end
  end

  defp build_resolution_attrs(status_str, reason, replacement_id, actor) do
    %{
      status: status_str,
      resolved_at: utc_now(),
      resolution: %{
        "reason" => reason,
        "replacement_entry_id" => replacement_id,
        "by" => stringify_actor(actor)
      }
    }
  end

  defp build_entry_resolved_event(
         board_id,
         entry_id,
         status_str,
         reason,
         replacement_id,
         actor,
         sequence
       ) do
    %{
      board_id: board_id,
      entry_id: entry_id,
      type: "entry_resolved",
      payload: %{
        status: status_str,
        reason: reason,
        replacement_entry_id: replacement_id
      },
      actor: stringify_actor(actor),
      sequence: sequence,
      inserted_at: utc_now()
    }
  end

  @impl true
  def get_entry(board_id, entry_id) when is_binary(board_id) and is_binary(entry_id) do
    case Repo.get_by(Schemas.Entry, id: entry_id, board_id: board_id) do
      nil -> {:error, :not_found}
      row -> {:ok, Prismatic.Blackboard.Entry.from_schema(row)}
    end
  end

  @impl true
  def list_entries(board_id, filters, opts) when is_binary(board_id) do
    limit = clamp(opts[:limit] || 50, 1, 500)
    offset = max(opts[:offset] || 0, 0)
    order_by = opts[:order_by] || {:inserted_at, :desc}

    Schemas.Entry
    |> where([e], e.board_id == ^board_id)
    |> filter_entries(filters)
    |> order_entries(order_by)
    |> limit(^(limit + 1))
    |> offset(^offset)
    |> Repo.all()
    |> case do
      rows ->
        {result, has_more} =
          if length(rows) > limit do
            {Enum.take(rows, limit), true}
          else
            {rows, false}
          end

        entries = Enum.map(result, &Prismatic.Blackboard.Entry.from_schema/1)
        {:ok, entries, %{has_more: has_more, next_cursor: nil, total: nil}}
    end
  end

  @impl true
  def find_entry_by_idempotency(board_id, key) when is_binary(board_id) and is_binary(key) do
    case Repo.get_by(Schemas.Entry, board_id: board_id, idempotency_key: key) do
      nil -> {:error, :not_found}
      row -> {:ok, Prismatic.Blackboard.Entry.from_schema(row)}
    end
  end

  @impl true
  def append_event(board_id, attrs) when is_binary(board_id) do
    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}
    Repo.transaction(fn -> do_append_event(board_id, attrs, actor) end)
  end

  defp do_append_event(board_id, attrs, actor) do
    case Repo.get(Schemas.Board, board_id) do
      nil -> Repo.rollback(:not_found)
      board_row -> insert_raw_event(board_row, attrs, actor)
    end
  end

  defp insert_raw_event(board_row, attrs, actor) do
    next_sequence = (board_row.last_event_sequence || 0) + 1
    event_attrs = build_raw_event_attrs(board_row.id, attrs, actor, next_sequence)

    with {:ok, event_row} <- insert_event(event_attrs),
         {:ok, _} <- bump_board_sequence(board_row.id, next_sequence) do
      Prismatic.Blackboard.Event.from_schema(event_row)
    else
      {:error, reason} -> Repo.rollback(reason)
    end
  end

  defp build_raw_event_attrs(board_id, attrs, actor, sequence) do
    %{
      board_id: board_id,
      entry_id: attrs[:entry_id] || attrs["entry_id"],
      type: event_type_to_string(attrs),
      payload: attrs[:payload] || attrs["payload"] || %{},
      actor: stringify_actor(actor),
      idempotency_key: attrs[:idempotency_key] || attrs["idempotency_key"],
      sequence: sequence,
      inserted_at: utc_now()
    }
  end

  @impl true
  def list_events(board_id, filters, opts) when is_binary(board_id) do
    limit = clamp(opts[:limit] || 100, 1, 1000)
    offset = max(opts[:offset] || 0, 0)
    order = opts[:order_by] || {:sequence, :asc}

    Schemas.Event
    |> where([e], e.board_id == ^board_id)
    |> filter_events(filters)
    |> order_events(order)
    |> limit(^(limit + 1))
    |> offset(^offset)
    |> Repo.all()
    |> case do
      rows ->
        {result, has_more} =
          if length(rows) > limit do
            {Enum.take(rows, limit), true}
          else
            {rows, false}
          end

        events = Enum.map(result, &Prismatic.Blackboard.Event.from_schema/1)
        {:ok, events, %{has_more: has_more, next_cursor: nil, total: nil}}
    end
  end

  @impl true
  def last_event_sequence(board_id) when is_binary(board_id) do
    case Repo.get(Schemas.Board, board_id) do
      nil -> {:error, :not_found}
      row -> {:ok, row.last_event_sequence || 0}
    end
  end

  @impl true
  def create_snapshot(board_id, attrs) when is_binary(board_id) do
    snapshot_attrs = build_snapshot_attrs(board_id, attrs)

    %Schemas.Snapshot{}
    |> Schemas.Snapshot.changeset(snapshot_attrs)
    |> Repo.insert()
    |> case do
      {:ok, row} -> {:ok, Prismatic.Blackboard.Snapshot.from_schema(row)}
      {:error, cs} -> {:error, cs}
    end
  end

  defp build_snapshot_attrs(board_id, attrs) do
    %{
      board_id: board_id,
      sequence: fetch_attr(attrs, :sequence, 0),
      entry_counts: fetch_attr(attrs, :entry_counts, %{}),
      active_conflicts: fetch_attr(attrs, :active_conflicts, 0),
      last_activity_at: fetch_attr(attrs, :last_activity_at, nil),
      health_score: fetch_attr(attrs, :health_score, 1.0),
      state: fetch_attr(attrs, :state, %{}),
      inserted_at: utc_now()
    }
  end

  defp fetch_attr(attrs, key, default), do: MapUtils.fetch_attr(attrs, key, default)

  @impl true
  def latest_snapshot(board_id) when is_binary(board_id) do
    case Repo.get(Schemas.Board, board_id) do
      nil ->
        {:error, :not_found}

      _board_row ->
        Schemas.Snapshot
        |> where([s], s.board_id == ^board_id)
        |> order_by([s], desc: s.sequence)
        |> limit(1)
        |> Repo.one()
        |> case do
          nil -> {:ok, nil}
          row -> {:ok, Prismatic.Blackboard.Snapshot.from_schema(row)}
        end
    end
  end

  # ----------------------------------------------------------------------------
  # internal helpers
  # ----------------------------------------------------------------------------

  defp insert_board(attrs) do
    %Schemas.Board{}
    |> Schemas.Board.changeset(attrs)
    |> Repo.insert()
  end

  defp insert_entry(attrs) do
    %Schemas.Entry{}
    |> Schemas.Entry.changeset(attrs)
    |> Repo.insert()
  end

  defp insert_event(attrs) do
    %Schemas.Event{}
    |> Schemas.Event.changeset(attrs)
    |> Repo.insert()
  end

  defp bump_board_sequence(board_id, sequence) do
    {count, _} =
      from(b in Schemas.Board,
        where: b.id == ^board_id and b.last_event_sequence < ^sequence,
        update: [
          set: [
            last_event_sequence: ^sequence,
            last_activity_at: ^utc_now(),
            updated_at: ^utc_now()
          ]
        ]
      )
      |> Repo.update_all([])

    if count >= 1, do: {:ok, sequence}, else: {:error, :sequence_collision}
  end

  defp maybe_dedupe(_board_id, nil), do: :miss
  defp maybe_dedupe(_board_id, ""), do: :miss

  defp maybe_dedupe(board_id, key) when is_binary(key) do
    case Repo.get_by(Schemas.Entry, board_id: board_id, idempotency_key: key) do
      nil ->
        :miss

      entry_row ->
        case Repo.get_by(Schemas.Event,
               board_id: board_id,
               entry_id: entry_row.id,
               type: "entry_appended"
             ) do
          nil ->
            :miss

          event_row ->
            {:hit, Prismatic.Blackboard.Entry.from_schema(entry_row),
             Prismatic.Blackboard.Event.from_schema(event_row)}
        end
    end
  end

  defp guard_status_for_update("open"), do: :ok
  defp guard_status_for_update(_), do: {:error, :entry_not_open}

  defp guard_status_for_resolve("open", target)
       when target in ["resolved", "superseded", "rejected"],
       do: :ok

  defp guard_status_for_resolve(_, _), do: {:error, :invalid_status_transition}

  defp sanitize_update_attrs(attrs) do
    attrs
    |> Map.new(fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
    |> Map.take(["body", "confidence", "provenance"])
    |> Enum.reduce(%{}, fn {k, v}, acc ->
      cond do
        k == "body" and is_map(v) -> Map.put(acc, :body, v)
        k == "confidence" and (is_float(v) or is_nil(v)) -> Map.put(acc, :confidence, v)
        k == "provenance" and is_map(v) -> Map.put(acc, :provenance, v)
        true -> acc
      end
    end)
  end

  defp stringify_workspace(attrs) do
    val = attrs[:workspace] || attrs["workspace"] || :general

    case Prismatic.Blackboard.Board.parse_workspace(val) do
      {:ok, atom} -> Prismatic.Blackboard.Board.workspace_to_string(atom)
      {:error, _} -> "general"
    end
  end

  defp stringify_status(val) do
    case Prismatic.Blackboard.Board.parse_status(val) do
      {:ok, atom} -> Prismatic.Blackboard.Board.status_to_string(atom)
      {:error, _} -> "open"
    end
  end

  defp entry_type_to_string(attrs) do
    val = attrs[:type] || attrs["type"]

    case Prismatic.Blackboard.Entry.parse_type(val) do
      {:ok, atom} -> Prismatic.Blackboard.Entry.type_to_string(atom)
      {:error, _} -> raise ArgumentError, "invalid entry type: #{inspect(val)}"
    end
  end

  defp entry_status_to_string(val) do
    case Prismatic.Blackboard.Entry.parse_status(val) do
      {:ok, atom} -> Prismatic.Blackboard.Entry.status_to_string(atom)
      {:error, _} -> "open"
    end
  end

  defp event_type_to_string(attrs) do
    val = attrs[:type] || attrs["type"]

    case Prismatic.Blackboard.Event.parse_type(val) do
      {:ok, atom} -> Prismatic.Blackboard.Event.type_to_string(atom)
      {:error, _} -> raise ArgumentError, "invalid event type: #{inspect(val)}"
    end
  end

  defp stringify_actor(actor) when is_map(actor) do
    Map.new(actor, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), stringify_atom_value(v)}
      {k, v} when is_binary(k) -> {k, stringify_atom_value(v)}
    end)
  end

  defp stringify_actor(_), do: %{"kind" => "system"}

  defp stringify_atom_value(v) when is_atom(v) and not is_nil(v) and not is_boolean(v),
    do: Atom.to_string(v)

  defp stringify_atom_value(v), do: v

  defp filter_boards(query, %{} = filters) do
    Enum.reduce(filters, query, fn
      {:case_id, val}, q ->
        where(q, [b], b.case_id == ^val)

      {:workspace, val}, q ->
        case Prismatic.Blackboard.Board.parse_workspace(val) do
          {:ok, atom} ->
            where(q, [b], b.workspace == ^Prismatic.Blackboard.Board.workspace_to_string(atom))

          _ ->
            q
        end

      {:status, val}, q ->
        case Prismatic.Blackboard.Board.parse_status(val) do
          {:ok, atom} ->
            where(q, [b], b.status == ^Prismatic.Blackboard.Board.status_to_string(atom))

          _ ->
            q
        end

      {:name_prefix, prefix}, q when is_binary(prefix) ->
        like = prefix <> "%"
        where(q, [b], ilike(b.name, ^like))

      _, q ->
        q
    end)
  end

  defp filter_boards(query, _), do: query

  defp filter_entries(query, %{} = filters) do
    Enum.reduce(filters, query, fn
      {:type, val}, q ->
        case Prismatic.Blackboard.Entry.parse_type(val) do
          {:ok, atom} -> where(q, [e], e.type == ^Prismatic.Blackboard.Entry.type_to_string(atom))
          _ -> q
        end

      {:status, val}, q ->
        case Prismatic.Blackboard.Entry.parse_status(val) do
          {:ok, atom} ->
            where(q, [e], e.status == ^Prismatic.Blackboard.Entry.status_to_string(atom))

          _ ->
            q
        end

      {:parent_entry_id, val}, q ->
        where(q, [e], e.parent_entry_id == ^val)

      {:since, %DateTime{} = ts}, q ->
        where(q, [e], e.inserted_at >= ^ts)

      {:until, %DateTime{} = ts}, q ->
        where(q, [e], e.inserted_at <= ^ts)

      _, q ->
        q
    end)
  end

  defp filter_entries(query, _), do: query

  defp filter_events(query, %{} = filters) do
    Enum.reduce(filters, query, fn
      {:type, val}, q ->
        case Prismatic.Blackboard.Event.parse_type(val) do
          {:ok, atom} -> where(q, [e], e.type == ^Prismatic.Blackboard.Event.type_to_string(atom))
          _ -> q
        end

      {:since_sequence, n}, q when is_integer(n) ->
        where(q, [e], e.sequence > ^n)

      {:until_sequence, n}, q when is_integer(n) ->
        where(q, [e], e.sequence <= ^n)

      _, q ->
        q
    end)
  end

  defp filter_events(query, _), do: query

  defp order_by_field(query, field) when field in [:updated_at, :inserted_at] do
    order_by(query, [b], desc: field(b, ^field))
  end

  defp order_by_field(query, _), do: order_by(query, [b], desc: b.updated_at)

  defp order_entries(query, {field, dir})
       when field in [:inserted_at, :updated_at] and dir in [:asc, :desc] do
    order_by(query, [e], [{^dir, field(e, ^field)}])
  end

  defp order_entries(query, _), do: order_by(query, [e], desc: e.inserted_at)

  defp order_events(query, {field, dir})
       when field in [:sequence, :inserted_at] and dir in [:asc, :desc] do
    order_by(query, [e], [{^dir, field(e, ^field)}])
  end

  defp order_events(query, _), do: order_by(query, [e], asc: e.sequence)

  defp clamp(value, min, max) when is_integer(value) do
    value |> max(min) |> min(max)
  end

  defp clamp(_, min, _), do: min

  defp utc_now, do: DateTime.utc_now()
end
