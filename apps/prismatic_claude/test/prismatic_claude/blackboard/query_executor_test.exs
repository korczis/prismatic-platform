defmodule PrismaticClaude.Blackboard.QueryExecutorTest do
  @moduledoc """
  Tests for the `PrismaticClaude.Blackboard.QueryExecutor` placeholder:
  `plan/1` and `execute/3` return graceful `{:ok, map()}` envelopes so callers
  degrade safely until the real executor is implemented.
  """
  use ExUnit.Case, async: true

  alias PrismaticClaude.Blackboard.QueryExecutor

  test "plan/1 returns an {:ok, map} execution plan" do
    assert {:ok, plan} = QueryExecutor.plan(%{where: %{}})
    assert is_map(plan)
  end

  test "execute/3 returns an {:ok, map} result" do
    {:ok, plan} = QueryExecutor.plan(%{})
    assert {:ok, result} = QueryExecutor.execute(self(), plan)
    assert is_map(result)
  end
end
