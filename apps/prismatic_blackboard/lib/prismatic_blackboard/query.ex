defmodule PrismaticBlackboard.Query do
  @moduledoc """
  Query system entry point for the Blackboard.

  Provides the main interface for query operations while delegating
  to the appropriate subsystems (Language, Supervisor, etc.).
  """

  alias PrismaticBlackboard.Query.{Language, Supervisor}

  @spec execute(term(), Ecto.Query.t(), list()) :: term()
  @doc """
  Executes execute.

    iex> PrismaticBlackboard.Query.execute(arg_1, arg_1, arg_1)
    result

    iex> PrismaticBlackboard.Query.execute(arg_2, arg_2, arg_2)
    result

    iex> PrismaticBlackboard.Query.execute(arg_3, arg_3, arg_3)
    result
  """
  def execute(blackboard, query, opts \\ []) do
    Language.execute(blackboard, query, opts)
  end

  @spec get_performance_metrics(term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets performance metrics given blackboard.

    iex> PrismaticBlackboard.Query.get_performance_metrics(arg_1)
    {:ok, result}

    iex> PrismaticBlackboard.Query.get_performance_metrics(arg_2)
    {:ok, result}

    iex> PrismaticBlackboard.Query.get_performance_metrics(arg_3)
    {:ok, result}
  """
  def get_performance_metrics(blackboard) do
    Supervisor.get_performance_metrics(blackboard)
  end
end
