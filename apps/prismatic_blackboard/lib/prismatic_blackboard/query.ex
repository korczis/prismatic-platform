defmodule PrismaticBlackboard.Query do
  @moduledoc """
  Query system entry point for the Blackboard.

  Provides the main interface for query operations while delegating
  to the appropriate subsystems (Language, Supervisor, etc.).
  """

  alias PrismaticBlackboard.Query.{Language, Supervisor}

  @doc """
  Execute a query against the blackboard.

  ## Parameters
  - `blackboard` - Blackboard PID or name
  - `query` - Query to execute
  - `opts` - Query options

  ## Returns
  - `{:ok, result}` - Query successful
  - `{:error, reason}` - Query failed
  """
  @spec execute(term(), Ecto.Query.t(), list()) :: term()
  def execute(blackboard, query, opts \\ []) do
    Language.execute(blackboard, query, opts)
  end

  @doc """
  Get query performance metrics.

  ## Parameters
  - `blackboard` - Blackboard PID or name

  ## Returns
  - Performance metrics map
  """
  @spec get_performance_metrics(term()) :: {:ok, term()} | {:error, term()}
  def get_performance_metrics(blackboard) do
    Supervisor.get_performance_metrics(blackboard)
  end
end
