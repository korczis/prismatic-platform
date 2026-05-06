defmodule Prismatic.Blackboard.Projector do
  @moduledoc """
  Pure event-to-state reducer. Given a sequence of events, produces a
  deterministic projection of the board state.

  This module has NO side effects — it does NOT touch the Repo, ETS,
  PubSub, or telemetry. That keeps it trivially testable and replayable.

  Resulting state shape:

      %{
        sequence: integer(),
        last_activity_at: DateTime.t() | nil,
        entry_counts: %{atom() => non_neg_integer()},
        status_counts: %{atom() => non_neg_integer()},
        active_conflicts: non_neg_integer(),
        archived?: boolean(),
        case_id: String.t() | nil,
        actors_seen: MapSet.t(),
        health_score: float()
      }
  """

  alias Prismatic.Blackboard.Event

  @type projection :: %{
          sequence: non_neg_integer(),
          last_activity_at: DateTime.t() | nil,
          entry_counts: map(),
          status_counts: map(),
          active_conflicts: non_neg_integer(),
          archived?: boolean(),
          case_id: String.t() | nil,
          actors_seen: MapSet.t(),
          health_score: float()
        }

  @spec initial_state() :: projection()
  def initial_state do
    %{
      sequence: 0,
      last_activity_at: nil,
      entry_counts: %{},
      status_counts: %{open: 0, resolved: 0, superseded: 0, rejected: 0},
      active_conflicts: 0,
      archived?: false,
      case_id: nil,
      actors_seen: MapSet.new(),
      health_score: 1.0
    }
  end

  @spec project([Event.t()]) :: projection()
  def project(events) when is_list(events) do
    project_from(initial_state(), events)
  end

  @spec project_from(projection(), [Event.t()]) :: projection()
  def project_from(state, events) when is_map(state) and is_list(events) do
    events
    |> Enum.sort_by(& &1.sequence, :asc)
    |> Enum.reduce(state, &apply_event/2)
    |> recompute_health_score()
  end

  defp apply_event(
         %Event{
           type: :board_created,
           payload: payload,
           sequence: seq,
           inserted_at: ts,
           actor: actor
         },
         state
       ) do
    case_id = Map.get(payload, "case_id") || Map.get(payload, :case_id)

    %{state | sequence: max(state.sequence, seq), last_activity_at: ts, case_id: case_id}
    |> note_actor(actor)
  end

  defp apply_event(
         %Event{
           type: :entry_appended,
           payload: payload,
           sequence: seq,
           inserted_at: ts,
           actor: actor
         },
         state
       ) do
    type = parse_payload_type(payload)
    incremented = Map.update(state.entry_counts, type, 1, &(&1 + 1))

    state
    |> Map.put(:sequence, max(state.sequence, seq))
    |> Map.put(:last_activity_at, ts)
    |> Map.put(:entry_counts, incremented)
    |> Map.update(:status_counts, %{open: 1}, fn counts ->
      Map.update(counts, :open, 1, &(&1 + 1))
    end)
    |> note_actor(actor)
  end

  defp apply_event(
         %Event{
           type: :entry_resolved,
           payload: payload,
           sequence: seq,
           inserted_at: ts,
           actor: actor
         },
         state
       ) do
    target_status =
      case Map.get(payload, "status") || Map.get(payload, :status) do
        s when is_binary(s) -> safe_status_atom(s)
        s when is_atom(s) -> s
        _ -> :resolved
      end

    counts =
      state.status_counts
      |> Map.update(:open, 0, fn n -> max(n - 1, 0) end)
      |> Map.update(target_status, 1, &(&1 + 1))

    state
    |> Map.put(:sequence, max(state.sequence, seq))
    |> Map.put(:last_activity_at, ts)
    |> Map.put(:status_counts, counts)
    |> note_actor(actor)
  end

  defp apply_event(
         %Event{type: :entry_updated, sequence: seq, inserted_at: ts, actor: actor},
         state
       ) do
    %{state | sequence: max(state.sequence, seq), last_activity_at: ts}
    |> note_actor(actor)
  end

  defp apply_event(
         %Event{type: :conflict_detected, sequence: seq, inserted_at: ts, actor: actor},
         state
       ) do
    %{
      state
      | sequence: max(state.sequence, seq),
        last_activity_at: ts,
        active_conflicts: state.active_conflicts + 1
    }
    |> note_actor(actor)
  end

  defp apply_event(
         %Event{type: :conflict_resolved, sequence: seq, inserted_at: ts, actor: actor},
         state
       ) do
    %{
      state
      | sequence: max(state.sequence, seq),
        last_activity_at: ts,
        active_conflicts: max(state.active_conflicts - 1, 0)
    }
    |> note_actor(actor)
  end

  defp apply_event(
         %Event{
           type: :board_attached_to_case,
           payload: payload,
           sequence: seq,
           inserted_at: ts,
           actor: actor
         },
         state
       ) do
    case_id = Map.get(payload, "case_id") || Map.get(payload, :case_id)

    %{state | sequence: max(state.sequence, seq), last_activity_at: ts, case_id: case_id}
    |> note_actor(actor)
  end

  defp apply_event(
         %Event{type: :board_archived, sequence: seq, inserted_at: ts, actor: actor},
         state
       ) do
    %{state | sequence: max(state.sequence, seq), last_activity_at: ts, archived?: true}
    |> note_actor(actor)
  end

  defp apply_event(%Event{type: type, sequence: seq, inserted_at: ts}, state)
       when type in [:snapshot_created, :subscription_added] do
    %{state | sequence: max(state.sequence, seq), last_activity_at: ts}
  end

  defp apply_event(%Event{} = _event, state), do: state

  defp parse_payload_type(payload) do
    val = Map.get(payload, "entry_type") || Map.get(payload, :entry_type)

    cond do
      is_atom(val) -> val
      is_binary(val) -> safe_entry_type_atom(val)
      true -> :unknown
    end
  end

  defp safe_entry_type_atom(value) when is_binary(value) do
    case Prismatic.Blackboard.Entry.parse_type(value) do
      {:ok, atom} -> atom
      _ -> :unknown
    end
  end

  defp safe_status_atom(value) when is_binary(value) do
    case Prismatic.Blackboard.Entry.parse_status(value) do
      {:ok, atom} -> atom
      _ -> :resolved
    end
  end

  defp note_actor(state, actor) when is_map(actor) do
    id =
      Map.get(actor, "id") || Map.get(actor, :id) || Map.get(actor, "kind") ||
        Map.get(actor, :kind)

    if is_binary(id), do: %{state | actors_seen: MapSet.put(state.actors_seen, id)}, else: state
  end

  defp note_actor(state, _), do: state

  defp recompute_health_score(state) do
    open_count = Map.get(state.status_counts, :open, 0)
    conflicts = state.active_conflicts

    penalty =
      cond do
        conflicts == 0 -> 0.0
        conflicts >= 5 -> 0.6
        true -> conflicts * 0.1
      end

    overload_penalty =
      cond do
        open_count <= 50 -> 0.0
        open_count > 200 -> 0.3
        true -> (open_count - 50) / 500.0
      end

    score = (1.0 - penalty - overload_penalty) |> max(0.0) |> min(1.0)
    %{state | health_score: Float.round(score, 3)}
  end
end
