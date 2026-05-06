defmodule Prismatic.Blackboard.Telemetry do
  @moduledoc """
  Standardized telemetry helpers for `Prismatic.Blackboard`.

  All events live under `[:prismatic, :blackboard, ...]` namespace per the
  API contract (`docs/blackboard/BLACKBOARD_API_CONTRACT.md`).

  Event matrix:
    [:prismatic, :blackboard, :board, :created]
    [:prismatic, :blackboard, :board, :archived]
    [:prismatic, :blackboard, :board, :attached_to_case]
    [:prismatic, :blackboard, :entry, :appended]
    [:prismatic, :blackboard, :entry, :updated]
    [:prismatic, :blackboard, :entry, :resolved]
    [:prismatic, :blackboard, :event, :appended]
    [:prismatic, :blackboard, :snapshot, :created]
    [:prismatic, :blackboard, :conflict, :detected]
    [:prismatic, :blackboard, :conflict, :resolved]
    [:prismatic, :blackboard, :store, :error]
  """

  @prefix [:prismatic, :blackboard]

  @doc "Emit a telemetry event under the blackboard prefix."
  @spec emit([atom()], map(), map()) :: :ok
  def emit(suffix, measurements \\ %{}, metadata \\ %{})
      when is_list(suffix) and is_map(measurements) and is_map(metadata) do
    :telemetry.execute(@prefix ++ suffix, measurements, metadata)
    :ok
  end

  @spec board_created(map(), map()) :: :ok
  def board_created(measurements, metadata),
    do: emit([:board, :created], measurements, metadata)

  @spec board_archived(map(), map()) :: :ok
  def board_archived(measurements, metadata),
    do: emit([:board, :archived], measurements, metadata)

  @spec board_attached_to_case(map(), map()) :: :ok
  def board_attached_to_case(measurements, metadata),
    do: emit([:board, :attached_to_case], measurements, metadata)

  @spec entry_appended(map(), map()) :: :ok
  def entry_appended(measurements, metadata),
    do: emit([:entry, :appended], measurements, metadata)

  @spec entry_updated(map(), map()) :: :ok
  def entry_updated(measurements, metadata),
    do: emit([:entry, :updated], measurements, metadata)

  @spec entry_resolved(map(), map()) :: :ok
  def entry_resolved(measurements, metadata),
    do: emit([:entry, :resolved], measurements, metadata)

  @spec event_appended(map(), map()) :: :ok
  def event_appended(measurements, metadata),
    do: emit([:event, :appended], measurements, metadata)

  @spec snapshot_created(map(), map()) :: :ok
  def snapshot_created(measurements, metadata),
    do: emit([:snapshot, :created], measurements, metadata)

  @spec conflict_detected(map(), map()) :: :ok
  def conflict_detected(measurements, metadata),
    do: emit([:conflict, :detected], measurements, metadata)

  @spec conflict_resolved(map(), map()) :: :ok
  def conflict_resolved(measurements, metadata),
    do: emit([:conflict, :resolved], measurements, metadata)

  @spec store_error(map(), map()) :: :ok
  def store_error(measurements, metadata),
    do: emit([:store, :error], measurements, metadata)
end
