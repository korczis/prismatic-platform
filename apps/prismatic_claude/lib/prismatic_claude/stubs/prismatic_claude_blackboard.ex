# Stub modules for PrismaticClaude.Blackboard.* to resolve compilation warnings

defmodule PrismaticClaude.Blackboard.QueryOptimizer do
  @moduledoc """
  Stub implementation for PrismaticClaude.Blackboard.QueryOptimizer.
  """

  @compile {:autoload, false}

  def optimize(query, _opts \\ []) do
    # Return query unchanged
    query
  end
end

defmodule PrismaticClaude.Blackboard.QueryExecutor do
  @moduledoc """
  Stub implementation for PrismaticClaude.Blackboard.QueryExecutor.
  """

  @compile {:autoload, false}

  def plan(query) do
    # Return minimal execution plan
    %{query: query, steps: [], estimated_cost: 0}
  end

  def execute(_blackboard_pid, _execution_plan, _opts \\ []) do
    {:ok, []}
  end
end
