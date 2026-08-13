defmodule Prismatic.AIBridge.GateResultTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.GateResult

  doctest Prismatic.AIBridge.GateResult

  test "blocks_merge? only for required, non-passed gates" do
    assert GateResult.blocks_merge?(GateResult.new("g", :failed, required: true))
    refute GateResult.blocks_merge?(GateResult.new("g", :passed, required: true))
    refute GateResult.blocks_merge?(GateResult.new("g", :failed, required: false))
  end

  test "passed?/1 is true only for the passed status" do
    assert GateResult.passed?(GateResult.new("g", :passed))
    refute GateResult.passed?(GateResult.new("g", :failed))
  end
end
