defmodule Mix.Tasks.Prismatic.Memory.SnapshotTest do
  @moduledoc """
  Smoke tests for the `mix prismatic.memory.snapshot` task.

  The task captures a one-shot snapshot of BEAM memory state to JSON
  for post-incident analysis.
  """

  use ExUnit.Case, async: true

  test "task module loads and exposes run/1 callback" do
    assert Code.ensure_loaded?(Mix.Tasks.Prismatic.Memory.Snapshot)
    assert function_exported?(Mix.Tasks.Prismatic.Memory.Snapshot, :run, 1)
  end

  test "task module declares Mix.Task behaviour" do
    behaviours =
      :attributes
      |> Mix.Tasks.Prismatic.Memory.Snapshot.__info__()
      |> Keyword.get_values(:behaviour)
      |> List.flatten()

    assert Mix.Task in behaviours
  end
end
