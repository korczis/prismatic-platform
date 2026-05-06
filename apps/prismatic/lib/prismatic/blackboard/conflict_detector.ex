defmodule Prismatic.Blackboard.ConflictDetector do
  @moduledoc """
  Type-aware conflict detection.

  Heuristics implemented:
  - Contradictory `:claim` entries with identical `body.statement` (case-insensitive,
    trimmed) within the same board.
  - Duplicate `:task` entries with the same `body.title` (case-insensitive, trimmed)
    in `:open` status.
  - Stale `:decision` entries: when a new `:decision` references a hypothesis
    (`body.replaces_decision_id` or `parent_entry_id`) that already has a
    resolved decision in the board.

  Detection is deterministic and pure (modulo the input list of entries).
  """

  alias Prismatic.Blackboard.Entry

  @type detection :: %{
          kind: :contradictory_claim | :duplicate_task | :stale_decision,
          between: [Ecto.UUID.t()],
          reason: String.t(),
          suggested_resolution: String.t() | nil
        }

  @doc """
  Scan a list of entries for conflicts. Returns a list of detection records
  describing newly suspected conflicts. Caller is responsible for inserting
  conflict entries via `Prismatic.Blackboard.append_entry/3`.
  """
  @spec scan([Entry.t()]) :: [detection()]
  def scan(entries) when is_list(entries) do
    open_entries = Enum.filter(entries, &(&1.status == :open))

    [
      detect_contradictory_claims(open_entries),
      detect_duplicate_tasks(open_entries),
      detect_stale_decisions(entries)
    ]
    |> List.flatten()
    |> Enum.uniq_by(&{&1.kind, Enum.sort(&1.between)})
  end

  @doc """
  Convenience to scan a single new entry against an existing list. Returns
  detections that involve the new entry.
  """
  @spec scan_against_new(Entry.t(), [Entry.t()]) :: [detection()]
  def scan_against_new(%Entry{} = new_entry, existing) when is_list(existing) do
    scan([new_entry | existing])
    |> Enum.filter(fn d -> Enum.member?(d.between, new_entry.id) end)
  end

  defp detect_contradictory_claims(entries) do
    claims = Enum.filter(entries, &(&1.type == :claim))

    claims
    |> Enum.group_by(fn entry -> normalized_body_key(entry, :statement, "statement") end)
    |> Enum.flat_map(&claim_group_to_detections/1)
  end

  defp claim_group_to_detections({nil, _}), do: []
  defp claim_group_to_detections({_key, [_single]}), do: []

  defp claim_group_to_detections({key, group}) do
    case maybe_partition_by_polarity(group) do
      {[_ | _] = supporting, [_ | _] = opposing} ->
        [contradictory_polarity_detection(key, supporting ++ opposing)]

      _ ->
        same_statement_detection(key, group)
    end
  end

  defp contradictory_polarity_detection(key, entries) do
    %{
      kind: :contradictory_claim,
      between: Enum.map(entries, & &1.id),
      reason: "two or more claims with statement '#{key}' express contradictory positions",
      suggested_resolution: "review evidence supporting each claim and resolve one"
    }
  end

  defp same_statement_detection(_key, group) when length(group) <= 1, do: []

  defp same_statement_detection(key, group) do
    [
      %{
        kind: :contradictory_claim,
        between: Enum.map(group, & &1.id),
        reason: "multiple open claims share the same statement '#{key}'",
        suggested_resolution: "merge duplicates or resolve the older entry"
      }
    ]
  end

  defp detect_duplicate_tasks(entries) do
    tasks = Enum.filter(entries, &(&1.type == :task))

    tasks
    |> Enum.group_by(fn entry -> normalized_body_key(entry, :title, "title") end)
    |> Enum.flat_map(fn
      {nil, _} ->
        []

      {_, [_]} ->
        []

      {key, group} ->
        [
          %{
            kind: :duplicate_task,
            between: Enum.map(group, & &1.id),
            reason: "duplicate open tasks share title '#{key}'",
            suggested_resolution: "supersede the older duplicates"
          }
        ]
    end)
  end

  defp detect_stale_decisions(entries) do
    decisions = Enum.filter(entries, &(&1.type == :decision))

    by_parent =
      Enum.group_by(decisions, fn d ->
        d.parent_entry_id ||
          Map.get(d.body, "replaces_decision_id") ||
          Map.get(d.body, :replaces_decision_id)
      end)

    by_parent
    |> Enum.flat_map(fn
      {nil, _} ->
        []

      {_parent_id, decisions_for_parent} when length(decisions_for_parent) <= 1 ->
        []

      {parent_id, decisions_for_parent} ->
        sorted = Enum.sort_by(decisions_for_parent, & &1.inserted_at, {:asc, DateTime})
        [_oldest | rest] = sorted

        case rest do
          [] ->
            []

          [_ | _] = newer ->
            [
              %{
                kind: :stale_decision,
                between: Enum.map(decisions_for_parent, & &1.id),
                reason: "multiple decisions reference the same parent #{parent_id}",
                suggested_resolution:
                  "supersede earlier decision(s) and keep #{List.last(newer).id}"
              }
            ]
        end
    end)
  end

  defp normalized_body_key(entry, atom_key, string_key) do
    case Map.get(entry.body, string_key) || Map.get(entry.body, atom_key) do
      v when is_binary(v) ->
        v
        |> String.trim()
        |> String.downcase()
        |> case do
          "" -> nil
          k -> k
        end

      _ ->
        nil
    end
  end

  # Polarity heuristic: claims may carry an optional `:polarity` body key
  # (`"affirmative"` | `"negative"`). When at least one of each is present,
  # we declare contradiction.
  defp maybe_partition_by_polarity(claims) do
    Enum.split_with(claims, fn claim ->
      polarity = Map.get(claim.body, "polarity") || Map.get(claim.body, :polarity)
      polarity in ["affirmative", :affirmative, nil]
    end)
  end
end
