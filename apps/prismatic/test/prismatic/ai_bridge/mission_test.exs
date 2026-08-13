defmodule Prismatic.AIBridge.MissionTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Mission

  doctest Prismatic.AIBridge.Mission

  test "requires a title" do
    assert_raise ArgumentError, fn -> Mission.new([]) end
  end

  test "starts in :created and is not terminal" do
    m = Mission.new(title: "x")
    assert m.status == :created
    refute Mission.terminal?(m)
  end

  test "accepts budget as keyword" do
    m = Mission.new(title: "x", budget: [max_turns: 2])
    assert m.budget.max_turns == 2
  end

  test "terminal statuses are a non-empty subset of all statuses" do
    assert length(Mission.terminal_statuses()) > 0
    assert Enum.all?(Mission.terminal_statuses(), &(&1 in Mission.statuses()))
  end

  test "terminal?/1 agrees with terminal_statuses/0" do
    for status <- Mission.statuses() do
      m = %{Mission.new(title: "x") | status: status}
      assert Mission.terminal?(m) == status in Mission.terminal_statuses()
    end
  end
end
