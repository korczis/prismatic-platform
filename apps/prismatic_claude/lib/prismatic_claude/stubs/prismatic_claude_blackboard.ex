# Stub modules for PrismaticClaude.Blackboard.* to resolve compilation warnings

defmodule PrismaticClaude.Blackboard.QueryOptimizer do
  @moduledoc """
  Stub implementation for PrismaticClaude.Blackboard.QueryOptimizer.
  """

  @compile {:autoload, false}

  @spec optimize(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes optimize.

    iex> PrismaticClaude.Blackboard.QueryExecutor.optimize(arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryExecutor.optimize(arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryExecutor.optimize(arg_3, arg_3)
    result
  """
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
  @doc """
  Executes plan.

    iex> PrismaticClaude.Blackboard.QueryExecutor.plan(arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryExecutor.plan(arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryExecutor.plan(arg_3)
    result
  """
  def plan(query) do
    # Return minimal execution plan
    %{query: query, steps: [], estimated_cost: 0}
  end

  @spec execute(pid(), term(), list()) :: term()
  @doc """
  Executes execute.

    iex> PrismaticClaude.Blackboard.QueryExecutor.execute("id_1", arg_1, arg_1)
    result

    iex> PrismaticClaude.Blackboard.QueryExecutor.execute("id_2", arg_2, arg_2)
    result

    iex> PrismaticClaude.Blackboard.QueryExecutor.execute("id_3", arg_3, arg_3)
    result
  """
  def execute(_blackboard_pid, _execution_plan, _opts \\ []) do
    {:ok, []}
  end
end
