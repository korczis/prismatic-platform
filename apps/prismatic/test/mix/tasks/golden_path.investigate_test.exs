defmodule Mix.Tasks.GoldenPath.InvestigateTest do
  use ExUnit.Case, async: true

  test "module loaded" do
    assert Code.ensure_loaded?(Mix.Tasks.GoldenPath.Investigate)
  end

  test "implements Mix.Task callback run/1" do
    assert function_exported?(Mix.Tasks.GoldenPath.Investigate, :run, 1)
  end
end
