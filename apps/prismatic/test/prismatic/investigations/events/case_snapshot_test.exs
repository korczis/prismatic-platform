defmodule Prismatic.Investigations.Events.CaseSnapshotTest do
  use ExUnit.Case, async: true

  alias Prismatic.Investigations.Events.CaseSnapshot

  test "module loaded" do
    assert Code.ensure_loaded?(CaseSnapshot)
  end

  test "exposes snapshot lifecycle API" do
    assert function_exported?(CaseSnapshot, :write, 2)
    assert function_exported?(CaseSnapshot, :load_latest, 1)
    assert function_exported?(CaseSnapshot, :load, 2)
    assert function_exported?(CaseSnapshot, :list, 1)
    assert function_exported?(CaseSnapshot, :should_snapshot?, 1)
    assert function_exported?(CaseSnapshot, :purge_case, 1)
  end
end
