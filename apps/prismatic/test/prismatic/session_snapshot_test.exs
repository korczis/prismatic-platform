defmodule Prismatic.SessionSnapshotTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Prismatic.SessionSnapshot)
  end
end
