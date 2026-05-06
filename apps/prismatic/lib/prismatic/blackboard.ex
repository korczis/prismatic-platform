defmodule Prismatic.Blackboard do
  @moduledoc """
  Public facade for the Blackboard subsystem — event-sourced coordination
  substrate for DD case workflows, agent reasoning, decision pipelines, and
  OSINT analysis.

  See:
    docs/blackboard/BLACKBOARD_ARCHITECTURE.md
    docs/blackboard/BLACKBOARD_API_CONTRACT.md

  All functions return `{:ok, value}` or `{:error, reason}`. Errors are atoms
  drawn from a bounded vocabulary (`:not_found`, `:invalid_attrs`, `:unauthorized`,
  `:stale_sequence`, `:store_unavailable`, `:idempotency_mismatch`,
  `:invalid_status_transition`) or `Ecto.Changeset` values for validation
  failures.

  Side effects per public mutation:
  1. Atomic Repo transaction (entry/event pair, board sequence bump).
  2. Conflict detection (entry mutations only).
  3. Telemetry emission.
  4. PubSub broadcast on the board topic and (where appropriate) the lobby
     and case topics.
  5. Optional search index hook.
  """

  alias Prismatic.Blackboard.{
    Board,
    ConflictDetector,
    Entry,
    Event,
    Policy,
    Projector,
    PubSub,
    Search,
    Snapshot,
    Store,
    Telemetry
  }

  @snapshot_interval 50

  # ----------------------------------------------------------------------------
  # boards
  # ----------------------------------------------------------------------------

  @spec create_board(map(), keyword()) :: {:ok, Board.t()} | {:error, term()}
  def create_board(attrs, opts \\ []) when is_map(attrs) and is_list(opts) do
    actor = Policy.normalize(opts[:actor])

    with :ok <- Policy.authorize(actor, :create_board),
         attrs = Map.put(attrs, :_actor, actor),
         {:ok, board, event} <- Store.impl().create_board(attrs) do
      Telemetry.board_created(%{count: 1}, %{
        board_id: board.id,
        actor_kind: Map.get(actor, :kind),
        workspace: board.workspace,
        case_id: board.case_id
      })

      Telemetry.event_appended(%{count: 1}, %{
        board_id: board.id,
        event_type: :board_created,
        actor_kind: Map.get(actor, :kind)
      })

      PubSub.broadcast_lobby({:board_created, board})
      PubSub.broadcast(board.id, {:board_created, board})

      if board.case_id do
        PubSub.broadcast_case(board.case_id, {:board_attached_to_case, board})
      end

      _ = event
      {:ok, board}
    end
  end

  @spec get_board(Ecto.UUID.t(), keyword()) ::
          {:ok, %{board: Board.t(), snapshot: Snapshot.t() | nil}} | {:error, :not_found}
  def get_board(board_id, opts \\ []) when is_binary(board_id) do
    with {:ok, board} <- Store.impl().get_board(board_id),
         {:ok, snapshot} <- maybe_load_snapshot(board_id, opts) do
      {:ok, %{board: board, snapshot: snapshot}}
    end
  end

  @spec list_boards(map(), keyword()) ::
          {:ok, [Board.t()], Store.list_meta()}
  def list_boards(filters \\ %{}, opts \\ []) when is_map(filters) and is_list(opts) do
    Store.impl().list_boards(filters, opts)
  end

  @spec attach_to_case(Ecto.UUID.t(), String.t(), keyword()) ::
          {:ok, Board.t()} | {:error, term()}
  def attach_to_case(board_id, case_id, opts \\ [])
      when is_binary(board_id) and is_binary(case_id) do
    actor = Policy.normalize(opts[:actor])

    with :ok <- Policy.authorize(actor, :attach_case),
         {:ok, _board} <- Store.impl().get_board(board_id),
         {:ok, board} <- Store.impl().update_board(board_id, %{case_id: case_id}),
         {:ok, _event} <-
           write_event(board_id, %{
             type: :board_attached_to_case,
             payload: %{"case_id" => case_id},
             actor: actor
           }) do
      Telemetry.board_attached_to_case(%{count: 1}, %{
        board_id: board.id,
        case_id: case_id,
        actor_kind: Map.get(actor, :kind)
      })

      PubSub.broadcast(board.id, {:board_attached_to_case, board})
      PubSub.broadcast_case(case_id, {:board_attached_to_case, board})
      {:ok, board}
    end
  end

  @spec archive(Ecto.UUID.t(), keyword()) :: {:ok, Board.t()} | {:error, term()}
  def archive(board_id, opts \\ []) when is_binary(board_id) do
    actor = Policy.normalize(opts[:actor])

    with :ok <- Policy.authorize(actor, :archive_board),
         {:ok, _board} <- Store.impl().get_board(board_id),
         {:ok, board} <- Store.impl().update_board(board_id, %{status: :archived}),
         {:ok, _event} <-
           write_event(board_id, %{
             type: :board_archived,
             payload: %{},
             actor: actor
           }),
         {:ok, snapshot} <- snapshot(board_id, opts) do
      Telemetry.board_archived(%{count: 1}, %{
        board_id: board.id,
        actor_kind: Map.get(actor, :kind)
      })

      PubSub.broadcast(board.id, {:board_archived, board, snapshot})
      PubSub.broadcast_lobby({:board_archived, board})

      if board.case_id, do: PubSub.broadcast_case(board.case_id, {:board_archived, board})

      {:ok, board}
    end
  end

  @spec ensure_board_for_case(String.t(), keyword()) :: {:ok, Board.t()} | {:error, term()}
  def ensure_board_for_case(case_id, opts \\ []) when is_binary(case_id) do
    actor = Policy.normalize(opts[:actor])

    case list_boards(%{case_id: case_id}, limit: 1) do
      {:ok, [%Board{} = board | _], _meta} ->
        {:ok, board}

      {:ok, [], _meta} ->
        attrs = %{
          name: opts[:name] || "Blackboard for case #{case_id}",
          workspace: opts[:workspace] || :dd,
          case_id: case_id
        }

        create_board(attrs, actor: actor)
    end
  end

  # ----------------------------------------------------------------------------
  # entries
  # ----------------------------------------------------------------------------

  @spec append_entry(Ecto.UUID.t(), map(), keyword()) ::
          {:ok, Entry.t()} | {:error, term() | Ecto.Changeset.t()}
  def append_entry(board_id, attrs, opts \\ []) when is_binary(board_id) and is_map(attrs) do
    actor = Policy.normalize(opts[:actor])

    with :ok <- Policy.authorize(actor, :append_entry),
         {:ok, type_atom} <- parse_type(attrs),
         body = Map.get(attrs, :body, Map.get(attrs, "body", %{})),
         :ok <- Entry.validate_body(type_atom, body),
         :ok <- check_expected_sequence(board_id, opts[:expected_sequence]),
         enriched_attrs = enrich_entry_attrs(attrs, type_atom, body, actor, opts),
         {:ok, entry, event} <- Store.impl().append_entry(board_id, enriched_attrs) do
      detect_conflicts? = Keyword.get(opts, :detect_conflicts, true)

      if detect_conflicts? do
        spawn_conflict_scan(board_id, entry, actor)
      end

      Telemetry.entry_appended(
        %{count: 1, body_bytes: estimate_size(body)},
        %{
          board_id: entry.board_id,
          entry_id: entry.id,
          entry_type: entry.type,
          actor_kind: Map.get(actor, :kind)
        }
      )

      Telemetry.event_appended(%{count: 1}, %{
        board_id: entry.board_id,
        event_type: :entry_appended,
        actor_kind: Map.get(actor, :kind)
      })

      Search.index_entry(entry)
      PubSub.broadcast(board_id, {:entry_appended, entry})
      maybe_snapshot(board_id, event.sequence)
      {:ok, entry}
    else
      {:error, errors} when is_list(errors) -> {:error, {:invalid_body, errors}}
      other -> other
    end
  end

  @spec update_entry(Ecto.UUID.t(), Ecto.UUID.t(), map(), keyword()) ::
          {:ok, Entry.t()} | {:error, term() | Ecto.Changeset.t()}
  def update_entry(board_id, entry_id, attrs, opts \\ [])
      when is_binary(board_id) and is_binary(entry_id) and is_map(attrs) do
    actor = Policy.normalize(opts[:actor])

    with :ok <- Policy.authorize(actor, :update_entry),
         enriched = Map.put(attrs, :_actor, actor),
         {:ok, entry, _event} <- Store.impl().update_entry(board_id, entry_id, enriched) do
      Telemetry.entry_updated(%{count: 1}, %{
        board_id: board_id,
        entry_id: entry_id,
        entry_type: entry.type
      })

      Search.index_entry(entry)
      PubSub.broadcast(board_id, {:entry_updated, entry})
      {:ok, entry}
    end
  end

  @spec resolve_entry(Ecto.UUID.t(), Ecto.UUID.t(), map(), keyword()) ::
          {:ok, Entry.t()} | {:error, term()}
  def resolve_entry(board_id, entry_id, resolution, opts \\ [])
      when is_binary(board_id) and is_binary(entry_id) and is_map(resolution) do
    actor = Policy.normalize(opts[:actor])

    with :ok <- Policy.authorize(actor, :resolve_entry),
         enriched = Map.put(resolution, :_actor, actor),
         {:ok, entry, _event} <- Store.impl().resolve_entry(board_id, entry_id, enriched) do
      Telemetry.entry_resolved(%{count: 1}, %{
        board_id: board_id,
        entry_id: entry_id,
        resolution_status: entry.status
      })

      if entry.type == :conflict do
        Telemetry.conflict_resolved(%{count: 1}, %{
          board_id: board_id,
          conflict_entry_id: entry_id
        })
      end

      Search.index_entry(entry)
      PubSub.broadcast(board_id, {:entry_resolved, entry})
      {:ok, entry}
    end
  end

  @spec list_entries(Ecto.UUID.t(), map(), keyword()) ::
          {:ok, [Entry.t()], Store.list_meta()}
  def list_entries(board_id, filters \\ %{}, opts \\ [])
      when is_binary(board_id) and is_map(filters) and is_list(opts) do
    Store.impl().list_entries(board_id, filters, opts)
  end

  # ----------------------------------------------------------------------------
  # events
  # ----------------------------------------------------------------------------

  @spec append_event(Ecto.UUID.t(), map(), keyword()) :: {:ok, Event.t()} | {:error, term()}
  def append_event(board_id, attrs, opts \\ [])
      when is_binary(board_id) and is_map(attrs) do
    actor = Policy.normalize(opts[:actor])

    with :ok <- Policy.authorize(actor, :append_event) do
      write_event(board_id, Map.put(attrs, :actor, actor))
    end
  end

  @spec list_events(Ecto.UUID.t(), map(), keyword()) ::
          {:ok, [Event.t()], Store.list_meta()}
  def list_events(board_id, filters \\ %{}, opts \\ [])
      when is_binary(board_id) and is_map(filters) and is_list(opts) do
    Store.impl().list_events(board_id, filters, opts)
  end

  # ----------------------------------------------------------------------------
  # snapshots
  # ----------------------------------------------------------------------------

  @spec snapshot(Ecto.UUID.t(), keyword()) :: {:ok, Snapshot.t()} | {:error, :not_found}
  def snapshot(board_id, _opts \\ []) when is_binary(board_id) do
    with {:ok, board} <- Store.impl().get_board(board_id),
         {:ok, events, _meta} <- list_events(board_id, %{}, limit: 10_000) do
      projection = Projector.project(events)

      attrs = %{
        sequence: projection.sequence,
        entry_counts: stringify_counts(projection.entry_counts),
        active_conflicts: projection.active_conflicts,
        last_activity_at: projection.last_activity_at,
        health_score: projection.health_score,
        state: %{
          "status_counts" => stringify_counts(projection.status_counts),
          "actors_seen" => MapSet.to_list(projection.actors_seen),
          "archived?" => projection.archived?,
          "case_id" => projection.case_id
        }
      }

      with {:ok, snapshot} <- Store.impl().create_snapshot(board_id, attrs) do
        Telemetry.snapshot_created(%{count: 1, sequence: snapshot.sequence}, %{
          board_id: board.id,
          health_score: snapshot.health_score
        })

        PubSub.broadcast(board_id, {:snapshot_created, snapshot})
        {:ok, snapshot}
      end
    end
  end

  # ----------------------------------------------------------------------------
  # conflict detection
  # ----------------------------------------------------------------------------

  @spec detect_conflicts(Ecto.UUID.t(), keyword()) ::
          {:ok, [Entry.t()]} | {:error, :not_found}
  def detect_conflicts(board_id, opts \\ []) when is_binary(board_id) do
    actor = Policy.normalize(opts[:actor])

    with :ok <- Policy.authorize(actor, :detect_conflicts),
         {:ok, _board} <- Store.impl().get_board(board_id),
         {:ok, entries, _meta} <- list_entries(board_id, %{status: :open}, limit: 500) do
      detections = ConflictDetector.scan(entries)
      created = Enum.flat_map(detections, &create_conflict_entry(board_id, &1, actor))

      if created != [] do
        Telemetry.conflict_detected(%{count: length(created)}, %{
          board_id: board_id,
          between_count: created |> Enum.map(& &1.id) |> length()
        })
      end

      {:ok, created}
    end
  end

  # ----------------------------------------------------------------------------
  # subscriptions (PubSub helpers)
  # ----------------------------------------------------------------------------

  @spec subscribe(Ecto.UUID.t()) :: :ok | {:error, term()}
  def subscribe(board_id) when is_binary(board_id), do: PubSub.subscribe(board_id)

  @spec unsubscribe(Ecto.UUID.t()) :: :ok
  def unsubscribe(board_id) when is_binary(board_id), do: PubSub.unsubscribe(board_id)

  # ----------------------------------------------------------------------------
  # debugging
  # ----------------------------------------------------------------------------

  @spec replay(Ecto.UUID.t()) :: {:ok, Projector.projection()} | {:error, :not_found}
  def replay(board_id) when is_binary(board_id) do
    with {:ok, _board} <- Store.impl().get_board(board_id),
         {:ok, events, _meta} <- list_events(board_id, %{}, limit: 100_000) do
      {:ok, Projector.project(events)}
    end
  end

  # ----------------------------------------------------------------------------
  # internal helpers
  # ----------------------------------------------------------------------------

  defp parse_type(attrs) do
    val = Map.get(attrs, :type, Map.get(attrs, "type"))

    case Entry.parse_type(val) do
      {:ok, atom} -> {:ok, atom}
      {:error, _} -> {:error, :invalid_type}
    end
  end

  defp enrich_entry_attrs(attrs, type_atom, body, actor, opts) do
    attrs
    |> Map.put(:type, type_atom)
    |> Map.put(:body, body)
    |> Map.put_new(:idempotency_key, opts[:idempotency_key])
    |> Map.put(:_actor, actor)
  end

  defp check_expected_sequence(_, nil), do: :ok

  defp check_expected_sequence(board_id, expected) when is_integer(expected) do
    case Store.impl().last_event_sequence(board_id) do
      {:ok, current} when current == expected -> :ok
      {:ok, _other} -> {:error, :stale_sequence}
      {:error, _} = err -> err
    end
  end

  defp write_event(board_id, attrs) do
    case Store.impl().append_event(board_id, attrs) do
      {:ok, event} ->
        Telemetry.event_appended(%{count: 1}, %{
          board_id: board_id,
          event_type: event.type,
          actor_kind: get_in(event.actor, ["kind"]) || get_in(event.actor, [:kind])
        })

        {:ok, event}

      {:error, _} = err ->
        err
    end
  end

  defp create_conflict_entry(board_id, detection, actor) do
    body = %{
      "between" => detection.between,
      "reason" => detection.reason,
      "kind" => Atom.to_string(detection.kind),
      "suggested_resolution" => detection.suggested_resolution
    }

    case append_entry(
           board_id,
           %{type: :conflict, body: body, provenance: %{"source" => "ConflictDetector"}},
           actor: actor,
           detect_conflicts: false
         ) do
      {:ok, entry} -> [entry]
      {:error, _} -> []
    end
  end

  defp spawn_conflict_scan(board_id, %Entry{type: type} = _entry, _actor)
       when type not in [:claim, :task, :decision] do
    :ok
  end

  defp spawn_conflict_scan(board_id, _entry, actor) do
    Task.start(fn -> detect_conflicts(board_id, actor: actor) end)
    :ok
  end

  defp maybe_load_snapshot(board_id, opts) do
    if Keyword.get(opts, :include_snapshot, true) do
      case Store.impl().latest_snapshot(board_id) do
        {:ok, snapshot} -> {:ok, snapshot}
        {:error, _} -> {:ok, nil}
      end
    else
      {:ok, nil}
    end
  end

  defp maybe_snapshot(_board_id, sequence) when not is_integer(sequence), do: :ok

  defp maybe_snapshot(board_id, sequence) when is_integer(sequence) do
    if rem(sequence, @snapshot_interval) == 0 do
      Task.start(fn -> snapshot(board_id) end)
    end

    :ok
  end

  defp estimate_size(map) when is_map(map) do
    map |> :erlang.term_to_binary() |> byte_size()
  end

  defp estimate_size(_), do: 0

  defp stringify_counts(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp stringify_counts(_), do: %{}

  # ----------------------------------------------------------------------------
  # legacy compatibility shims
  # ----------------------------------------------------------------------------
  # The previous `Prismatic.Blackboard` implementation was a GenServer-backed
  # frame KV store; it was removed in commit d024f8be4c. The new event-sourced
  # facade exposes a different API surface, but several legacy call sites
  # (health.ex, analytics.ex, cortex/registry.ex, application_registry.ex,
  # mix tasks) still reference the old function names. To keep those callers
  # compiling and not crashing at runtime, the following thin compat shims
  # exist. They are NOT part of the documented v1 contract — `create_board/2`
  # and friends are.
  # ----------------------------------------------------------------------------

  require Logger

  @doc false
  def start_link(_opts \\ []) do
    Logger.debug(
      "Prismatic.Blackboard.start_link/1 called — facade is stateless, returning :ignore"
    )

    :ignore
  end

  @doc false
  def ping, do: :ok

  @doc false
  def post_frame(_frame), do: :ok

  @doc false
  def update_frame(_key, _frame), do: :ok

  @doc false
  def get_stats do
    board_count =
      case list_boards(%{}, limit: 1) do
        {:ok, _, %{total: t}} when is_integer(t) -> t
        _ -> 0
      end

    {:ok,
     %{
       board_count: board_count,
       total_frames: 0,
       active_frames: 0,
       last_activity: nil
     }}
  end

  @doc false
  def get_frame(_key), do: {:error, :not_found}

  @doc false
  def get_all_frames, do: []

  @doc false
  def search_frames(_filter), do: []
end
