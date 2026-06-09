defmodule PrismaticClaude.Blackboard.QueryOptimizerTest do
  @moduledoc """
  Tests for the `PrismaticClaude.Blackboard.QueryOptimizer` placeholder:
  `optimize/2` is a pass-through that returns the query unchanged in an
  `{:ok, _}` envelope.
  """
  use ExUnit.Case, async: true

  alias PrismaticClaude.Blackboard.QueryOptimizer

  test "optimize/2 passes the query through unchanged" do
    query = %{select: :all, where: %{agent: "x"}}
    assert {:ok, ^query} = QueryOptimizer.optimize(query)
    assert {:ok, ^query} = QueryOptimizer.optimize(query, hint: :none)
  end
end
