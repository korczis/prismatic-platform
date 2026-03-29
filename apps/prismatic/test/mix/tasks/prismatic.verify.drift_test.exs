defmodule Mix.Tasks.Prismatic.Verify.DriftTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.Prismatic.Verify.Drift)
  end
end
