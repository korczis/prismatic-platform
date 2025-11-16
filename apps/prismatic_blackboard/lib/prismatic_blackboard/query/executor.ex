defmodule PrismaticBlackboard.Query.Executor do
  @moduledoc """
  Query Executor for Blackboard System.
  """

  def plan(query), do: {:ok, %{memory_tiers: [:hot], conditions: [], aggregations: %{}}}
  def execute(_pid, _plan, _opts), do: {:ok, %{frames: [], total_count: 0, memory_tiers: [:hot], stats: %{}}}
end