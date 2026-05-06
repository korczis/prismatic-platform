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

  alias Prismatic.Repo
  alias Prismatic.Blackboard.Schemas

  @impl true
  def create_board(attrs) do
    workspace = stringify_workspace(attrs)
    status = stringify_status(attrs[:status] || attrs["status"] || :open)

    board_attrs = %{
      name: attrs[:name] || attrs["name"],
      workspace: workspace,
      case_id: attrs[:case_id] || attrs["case_id"],
      status: status,
      metadata: attrs[:metadata] || attrs["metadata"] || %{},
      last_event_sequence: 0,
      last_activity_at: utc_now()
    }

    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}

    Repo.transaction(fn ->
      case insert_board(board_attrs) do
        {:ok, board_row} ->
          event_attrs = %{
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
          }

          case insert_event(event_attrs) do
            {:ok, event_row} ->
              {:ok, board_row} =
                Schemas.Board.changeset(board_row, %{last_event_sequence: 1})
                |> Repo.update()

              {Prismatic.Blackboard.Board.from_schema(board_row),
               Prismatic.Blackboard.Event.from_schema(event_row)}

            {:error, reason} ->
              Repo.rollback({:event_insert_failed, reason})
          end

        {:error, %Ecto.Changeset{} = cs} ->
          Repo.rollback(cs)
      end
    end)
    |> case do
      {:ok, {board, event}} -> {:ok, board, event}
      {:error, reason} -> {:error, reason}
    end
  end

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

    case maybe_dedupe(board_id, idempotency_key) do
      {:hit, entry, event} ->
        {:ok, entry, event}

      :miss ->
        Repo.transaction(fn ->
          case Repo.get(Schemas.Board, board_id) do
            nil ->
              Repo.rollback(:not_found)

            board_row ->
              do_append_entry(board_row, attrs, actor, idempotency_key)
          end
        end)
        |> case do
          {:ok, {entry, event}} -> {:ok, entry, event}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp do_append_entry(board_row, attrs, actor, idempotency_key) do
    next_sequence = (board_row.last_event_sequence || 0) + 1
    type_str = entry_type_to_string(attrs)
    status_str = entry_status_to_string(attrs[:status] || attrs["status"] || :open)

    entry_attrs = %{
      board_id: board_row.id,
      type: type_str,
      status: status_str,
      body: attrs[:body] || attrs["body"] || %{},
      confidence: attrs[:confidence] || attrs["confidence"],
      provenance: attrs[:provenance] || attrs["provenance"] || %{},
      parent_entry_id: attrs[:parent_entry_id] || attrs["parent_entry_id"],
      idempotency_key: idempotency_key
    }

    with {:ok, entry_row} <- insert_entry(entry_attrs),
         event_attrs = %{
           board_id: board_row.id,
           entry_id: entry_row.id,
           type: "entry_appended",
           payload: %{
             entry_type: type_str,
             entry_id: entry_row.id,
             body: entry_row.body
           },
           actor: stringify_actor(actor),
           idempotency_key: idempotency_key,
           sequence: next_sequence,
           inserted_at: utc_now()
         },
         {:ok, event_row} <- insert_event(event_attrs),
         {:ok, _} <- bump_board_sequence(board_row.id, next_sequence) do
      {Prismatic.Blackboard.Entry.from_schema(entry_row),
       Prismatic.Blackboard.Event.from_schema(event_row)}
    else
      {:error, %Ecto.Changeset{} = cs} -> Repo.rollback(cs)
      {:error, reason} -> Repo.rollback(reason)
    end
  end

  @impl true
  def update_entry(board_id, entry_id, attrs)
      when is_binary(board_id) and is_binary(entry_id) do
    actor = attrs[:_actor] || attrs["_actor"] || %{kind: :system}

    Repo.transaction(fn ->
      with %Schemas.Entry{} = entry_row <-
             Repo.get_by(Schemas.Entry, id: entry_id, board_id: board_id) || :not_found,
           %Schemas.Board{} = board_row <- Repo.get(Schemas.Board, board_id) do
        guard_status_for_update(entry_row.status)
        |> case do
          :ok ->
            update_attrs = sanitize_update_attrs(attrs)

            case Schemas.Entry.changeset(entry_row, update_attrs) |> Repo.update() do
              {:ok, updated_row} ->
                next_sequence = (board_row.last_event_sequence || 0) + 1

                event_attrs = %{
                  board_id: board_id,
                  entry_id: entry_id,
                  type: "entry_updated",
                  payload: %{
                    fields: Map.keys(update_attrs)
                  },
                  actor: stringify_actor(actor),
                  sequence: next_sequence,
                  inserted_at: utc_now()
                }

                with {:ok, event_row} <- insert_event(event_attrs),
                     {:ok, _} <- bump_board_sequence(board_id, next_sequence) do
                  {Prismatic.Blackboard.Entry.from_schema(updated_row),
                   Prismatic.Blackboard.Event.from_schema(event_row)}
                else
                  {:error, reason} -> Repo.rollback(reason)
                end

              {:error, cs} ->
                Repo.rollback(cs)
            end

          {:error, reason} ->
            Repo.rollback(reason)
        end
      else
        :not_found -> Repo.rollback(:not_found)
        nil -> Repo.rollback(:not_found)
      end
    end)
    |> case do
      {:ok, {entry, event}} -> {:ok, entry, event}
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def resolve_entry(board_id, entry_id, resolution)
      when is_binary(board_id) and is_binary(entry_id) do
    actor = resolution[:_actor] || resolution["_actor"] || %{kind: :system}
    target_status_str = entry_status_to_string(resolution[:status] || resolution["status"])
    reason = resolution[:reason] || resolution["reason"]
    replacement_id = resolution[:replacement_entry_id] || resolution["replacement_entry_id"]

    Repo.transaction(fn ->
      with %Schemas.Entry{} = entry_row <-
             Repo.get_by(Schemas.Entry, id: entry_id, board_id: board_id) || :not_found,
           %Schemas.Board{} = board_row <- Repo.get(Schemas.Board, board_id) do
        guard_status_for_resolve(entry_row.status, target_status_str)
        |> case do
          :ok ->
            resolution_attrs = %{
              status: target_status_str,
              resolved_at: utc_now(),
              resolution: %{
                "reason" => reason,
                "replacement_entry_id" => replacement_id,
                "by" => stringify_actor(actor)
              }
            }

            case Schemas.Entry.changeset(entry_row, resolution_attrs) |> Repo.update() do
              {:ok, updated_row} ->
                next_sequence = (board_row.last_event_sequence || 0) + 1

                event_attrs = %{
                  board_id: board_id,
                  entry_id: entry_id,
                  type: "entry_resolved",
                  payload: %{
                    status: target_status_str,
                    reason: reason,
                    replacement_entry_id: replacement_id
                  },
                  actor: stringify_actor(actor),
                  sequence: next_sequence,
                  inserted_at: utc_now()
                }

                with {:ok, event_row} <- insert_event(event_attrs),
                     {:ok, _} <- bump_board_sequence(board_id, next_sequence) do
                  {Prismatic.Blackboard.Entry.from_schema(updated_row),
                   Prismatic.Blackboard.Event.from_schema(event_row)}
                else
                  {:error, reason} -> Repo.rollback(reason)
                end

              {:error, cs} ->
                Repo.rollback(cs)
            end

          {:error, reason} ->
            Repo.rollback(reason)
        end
      else
        :not_found -> Repo.rollback(:not_found)
        nil -> Repo.rollback(:not_found)
      end
    end)
    |> case do
      {:ok, {entry, event}} -> {:ok, entry, event}
      {:error, reason} -> {:error, reason}
    end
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

    Repo.transaction(fn ->
      case Repo.get(Schemas.Board, board_id) do
        nil ->
          Repo.rollback(:not_found)

        board_row ->
          next_sequence = (board_row.last_event_sequence || 0) + 1
          type_str = event_type_to_string(attrs)

          event_attrs = %{
            board_id: board_id,
            entry_id: attrs[:entry_id] || attrs["entry_id"],
            type: type_str,
            payload: attrs[:payload] || attrs["payload"] || %{},
            actor: stringify_actor(actor),
            idempotency_key: attrs[:idempotency_key] || attrs["idempotency_key"],
            sequence: next_sequence,
            inserted_at: utc_now()
          }

          with {:ok, event_row} <- insert_event(event_attrs),
               {:ok, _} <- bump_board_sequence(board_id, next_sequence) do
            Prismatic.Blackboard.Event.from_schema(event_row)
          else
            {:error, reason} -> Repo.rollback(reason)
          end
      end
    end)
    |> case do
      {:ok, event} -> {:ok, event}
      {:error, reason} -> {:error, reason}
    end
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
    snapshot_attrs = %{
      board_id: board_id,
      sequence: attrs[:sequence] || attrs["sequence"] || 0,
      entry_counts: attrs[:entry_counts] || attrs["entry_counts"] || %{},
      active_conflicts: attrs[:active_conflicts] || attrs["active_conflicts"] || 0,
      last_activity_at: attrs[:last_activity_at] || attrs["last_activity_at"],
      health_score: attrs[:health_score] || attrs["health_score"] || 1.0,
      state: attrs[:state] || attrs["state"] || %{},
      inserted_at: utc_now()
    }

    case Schemas.Snapshot.changeset(%Schemas.Snapshot{}, snapshot_attrs) |> Repo.insert() do
      {:ok, row} -> {:ok, Prismatic.Blackboard.Snapshot.from_schema(row)}
      {:error, cs} -> {:error, cs}
    end
  end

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
