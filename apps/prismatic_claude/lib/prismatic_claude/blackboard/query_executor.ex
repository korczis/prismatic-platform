defmodule PrismaticClaude.Blackboard.QueryExecutor do
  @moduledoc """
  Null-object query executor for the Blackboard query language.

  `PrismaticClaude.Blackboard.QueryLanguage` builds an execution plan from an
  optimized query and then runs it against the Blackboard's tiered memory. This module provides
  the planner/executor surface with a no-op backend.

  Each function returns a well-formed, empty result structure so the query
  pipeline (`compile -> optimize -> plan -> execute`) stays functional in
  deployments where the tiered-memory backend is not wired in. The shapes match what
  `QueryLanguage.execute/3` and `QueryLanguage.explain/2` consume.
  """

  @doc """
  Build an execution plan from an optimized query.

  No-op implementation: returns an empty plan carrying the keys the caller
  inspects (`memory_tiers`, `conditions`, `aggregations`).

  ## Examples

      iex> {:ok, plan} = PrismaticClaude.Blackboard.QueryExecutor.plan(%{})
      iex> plan.memory_tiers
      []
  """
  @spec plan(map()) :: {:ok, map()}
  def plan(_query) do
    {:ok, %{memory_tiers: [], conditions: [], aggregations: %{}}}
  end

  @doc """
  Execute an execution plan against the Blackboard.

  No-op implementation: returns an empty result set in the shape
  `QueryLanguage.execute/3` consumes (`frames`, `total_count`, `memory_tiers`,
  `stats`, `aggregations`). The `blackboard_pid`, `execution_plan`, and `opts`
  are accepted for API compatibility but ignored.

  ## Examples

      iex> {:ok, result} = PrismaticClaude.Blackboard.QueryExecutor.execute(self(), %{}, [])
      iex> result.frames
      []
  """
  @spec execute(pid(), map(), keyword()) :: {:ok, map()}
  def execute(_blackboard_pid, _execution_plan, _opts \\ []) do
    {:ok,
     %{
       frames: [],
       total_count: 0,
       memory_tiers: [],
       stats: %{},
       aggregations: %{}
     }}
  end
end
