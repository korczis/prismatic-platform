defmodule PrismaticBlackboard.Query do
  @moduledoc """
  Query system entry point for the Blackboard.

  Provides the main interface for query operations while delegating
  to the appropriate subsystems (Language, Supervisor, etc.).
  """

  alias PrismaticBlackboard.Query.{Language, Supervisor}

  @spec execute(term(), Ecto.Query.t(), list()) :: term()
  def execute(blackboard, query, opts \\ []) do
    Language.execute(blackboard, query, opts)
  end

  @spec get_performance_metrics(term()) :: {:ok, term()} | {:error, term()}
  def get_performance_metrics(blackboard) do
    Supervisor.get_performance_metrics(blackboard)
  end
end
