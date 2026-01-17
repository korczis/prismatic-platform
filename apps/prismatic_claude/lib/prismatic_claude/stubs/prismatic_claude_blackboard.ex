# Stub modules for PrismaticClaude.Blackboard.* to resolve compilation warnings

defmodule PrismaticClaude.Blackboard.QueryOptimizer do
  @moduledoc """
  Stub implementation for PrismaticClaude.Blackboard.QueryOptimizer.
  """

  @compile {:autoload, false}

  @spec optimize(Ecto.Query.t(), list()) :: term()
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

  @spec plan(Ecto.Query.t()) :: term()
  def plan(query) do
    # Return minimal execution plan
    %{query: query, steps: [], estimated_cost: 0}
  end

  @spec execute(pid(), term(), list()) :: term()
  def execute(_blackboard_pid, _execution_plan, _opts \\ []) do
    {:ok, []}
  end
end
