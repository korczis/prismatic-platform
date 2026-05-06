defmodule PrismaticWeb.API.BlackboardController do
  @moduledoc """
  REST API for the event-sourced Blackboard.

  Endpoints:
    GET    /api/v1/blackboards
    POST   /api/v1/blackboards
    GET    /api/v1/blackboards/:id
    GET    /api/v1/blackboards/:id/entries
    POST   /api/v1/blackboards/:id/entries
    GET    /api/v1/blackboards/:id/events
    POST   /api/v1/blackboards/:id/conflicts/:conflict_entry_id/resolve
    POST   /api/v1/blackboards/:id/archive

  Auth: bearer plug applied at router level. Actor is built from `conn.assigns`.
  Errors return JSON with `:error` envelope and stable error codes.
  """

  use PrismaticWeb, :controller

  alias Prismatic.Blackboard
  alias Prismatic.Blackboard.{Board, Entry, Event, Snapshot}

  action_fallback PrismaticWeb.API.FallbackController

  def index(conn, params) do
    filters =
      %{}
      |> maybe_put(:case_id, params["case_id"])
      |> maybe_put(:workspace, params["workspace"])
      |> maybe_put(:status, params["status"])

    opts = [limit: parse_int(params["limit"], 25, 1, 200), offset: parse_int(params["offset"], 0, 0, 10_000)]

    {:ok, boards, meta} = Blackboard.list_boards(filters, opts)

    json(conn, %{
      data: Enum.map(boards, &serialize_board/1),
      meta: meta(meta, conn)
    })
  end

  def create(conn, params) do
    actor = build_actor(conn)
    attrs = Map.take(params, ~w(name workspace case_id metadata))

    case Blackboard.create_board(attrs, actor: actor) do
      {:ok, %Board{} = board} ->
        conn
        |> put_status(:created)
        |> json(%{data: serialize_board(board), meta: meta(%{}, conn)})

      {:error, %Ecto.Changeset{} = cs} ->
        send_changeset_error(conn, cs)

      {:error, reason} ->
        send_error(conn, :unprocessable_entity, "creation_failed", inspect(reason))
    end
  end

  def show(conn, %{"id" => board_id}) do
    case Blackboard.get_board(board_id) do
      {:ok, %{board: board, snapshot: snapshot}} ->
        json(conn, %{
          data: serialize_board(board, snapshot),
          meta: meta(%{}, conn)
        })

      {:error, :not_found} ->
        send_error(conn, :not_found, "not_found", "board does not exist")
    end
  end

  def list_entries(conn, %{"id" => board_id} = params) do
    filters =
      %{}
      |> maybe_put(:type, params["type"])
      |> maybe_put(:status, params["status"])

    opts = [limit: parse_int(params["limit"], 50, 1, 500), offset: parse_int(params["offset"], 0, 0, 10_000)]

    case Blackboard.list_entries(board_id, filters, opts) do
      {:ok, entries, m} ->
        json(conn, %{data: Enum.map(entries, &serialize_entry/1), meta: meta(m, conn)})
    end
  end

  def append_entry(conn, %{"id" => board_id} = params) do
    actor = build_actor(conn)

    attrs = %{
      type: params["type"],
      body: params["body"] || %{},
      confidence: params["confidence"],
      provenance: params["provenance"] || %{},
      parent_entry_id: params["parent_entry_id"]
    }

    opts = [actor: actor, idempotency_key: params["idempotency_key"]]

    case Blackboard.append_entry(board_id, attrs, opts) do
      {:ok, entry} ->
        conn
        |> put_status(:created)
        |> json(%{data: serialize_entry(entry), meta: meta(%{}, conn)})

      {:error, :invalid_type} ->
        send_error(conn, :bad_request, "invalid_type", "type is required and must be valid")

      {:error, {:invalid_body, errors}} ->
        send_error(conn, :unprocessable_entity, "invalid_body", Enum.join(errors, "; "))

      {:error, %Ecto.Changeset{} = cs} ->
        send_changeset_error(conn, cs)

      {:error, reason} ->
        send_error(conn, :unprocessable_entity, "append_failed", inspect(reason))
    end
  end

  def list_events(conn, %{"id" => board_id} = params) do
    filters =
      %{}
      |> maybe_put(:type, params["type"])

    opts = [limit: parse_int(params["limit"], 100, 1, 1000), offset: parse_int(params["offset"], 0, 0, 10_000)]

    case Blackboard.list_events(board_id, filters, opts) do
      {:ok, events, m} ->
        json(conn, %{data: Enum.map(events, &serialize_event/1), meta: meta(m, conn)})
    end
  end

  def resolve_conflict(conn, %{"id" => board_id, "conflict_entry_id" => entry_id} = params) do
    actor = build_actor(conn)

    resolution = %{
      status: params["status"] || "resolved",
      reason: params["reason"] || "API resolve",
      replacement_entry_id: params["replacement_entry_id"]
    }

    case Blackboard.resolve_entry(board_id, entry_id, resolution, actor: actor) do
      {:ok, entry} ->
        json(conn, %{data: serialize_entry(entry), meta: meta(%{}, conn)})

      {:error, reason} ->
        send_error(conn, :unprocessable_entity, "resolve_failed", inspect(reason))
    end
  end

  def archive(conn, %{"id" => board_id}) do
    actor = build_actor(conn)

    case Blackboard.archive(board_id, actor: actor) do
      {:ok, board} ->
        json(conn, %{data: serialize_board(board), meta: meta(%{}, conn)})

      {:error, reason} ->
        send_error(conn, :unprocessable_entity, "archive_failed", inspect(reason))
    end
  end

  # ----------------------------------------------------------------------------
  # serialization
  # ----------------------------------------------------------------------------

  defp serialize_board(%Board{} = b, snapshot \\ nil) do
    %{
      id: b.id,
      name: b.name,
      workspace: Atom.to_string(b.workspace),
      status: Atom.to_string(b.status),
      case_id: b.case_id,
      metadata: b.metadata,
      last_event_sequence: b.last_event_sequence,
      last_activity_at: iso(b.last_activity_at),
      inserted_at: iso(b.inserted_at),
      updated_at: iso(b.updated_at),
      snapshot: snapshot && serialize_snapshot(snapshot)
    }
  end

  defp serialize_entry(%Entry{} = e) do
    %{
      id: e.id,
      board_id: e.board_id,
      type: Atom.to_string(e.type),
      status: Atom.to_string(e.status),
      body: e.body,
      confidence: e.confidence,
      provenance: e.provenance,
      parent_entry_id: e.parent_entry_id,
      idempotency_key: e.idempotency_key,
      resolved_at: iso(e.resolved_at),
      resolution: e.resolution,
      inserted_at: iso(e.inserted_at),
      updated_at: iso(e.updated_at)
    }
  end

  defp serialize_event(%Event{} = ev) do
    %{
      id: ev.id,
      board_id: ev.board_id,
      entry_id: ev.entry_id,
      type: Atom.to_string(ev.type),
      payload: ev.payload,
      actor: ev.actor,
      sequence: ev.sequence,
      idempotency_key: ev.idempotency_key,
      inserted_at: iso(ev.inserted_at)
    }
  end

  defp serialize_snapshot(%Snapshot{} = s) do
    %{
      id: s.id,
      sequence: s.sequence,
      entry_counts: s.entry_counts,
      active_conflicts: s.active_conflicts,
      health_score: s.health_score,
      last_activity_at: iso(s.last_activity_at),
      inserted_at: iso(s.inserted_at),
      state: s.state
    }
  end

  defp iso(nil), do: nil
  defp iso(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp iso(other), do: other

  # ----------------------------------------------------------------------------
  # internal helpers
  # ----------------------------------------------------------------------------

  defp build_actor(conn) do
    user = conn.assigns[:current_user]
    role = (user && Map.get(user, :role)) || :analyst

    %{
      kind: :human,
      id: (user && Map.get(user, :id)) || "anonymous",
      role: role
    }
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, _key, ""), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp parse_int(nil, default, _min, _max), do: default

  defp parse_int(val, default, min, max) when is_binary(val) do
    case Integer.parse(val) do
      {n, _} -> n |> max(min) |> Kernel.min(max)
      :error -> default
    end
  end

  defp parse_int(val, _default, min, max) when is_integer(val), do: val |> max(min) |> Kernel.min(max)
  defp parse_int(_, default, _, _), do: default

  defp meta(payload, conn) when is_map(payload) do
    Map.merge(payload, %{
      request_id: List.first(Plug.Conn.get_resp_header(conn, "x-request-id")) || "",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    })
  end

  defp send_error(conn, status, code, message) do
    conn
    |> put_status(status)
    |> json(%{error: %{code: code, message: message}, meta: meta(%{}, conn)})
  end

  defp send_changeset_error(conn, %Ecto.Changeset{} = cs) do
    errors =
      Ecto.Changeset.traverse_errors(cs, fn {msg, opts} ->
        Enum.reduce(opts, msg, fn {k, v}, acc ->
          String.replace(acc, "%{#{k}}", to_string(v))
        end)
      end)

    conn
    |> put_status(:unprocessable_entity)
    |> json(%{
      error: %{code: "validation_failed", message: "validation failed", details: errors},
      meta: meta(%{}, conn)
    })
  end
end
