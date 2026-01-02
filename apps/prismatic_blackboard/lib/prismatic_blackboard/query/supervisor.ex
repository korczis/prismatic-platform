defmodule PrismaticBlackboard.Query.Supervisor do
  @moduledoc """
  Query Supervisor for Blackboard System.
  """
  use Supervisor

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given opts.

    iex> PrismaticBlackboard.Query.Supervisor.start_link([])
    result

    iex> PrismaticBlackboard.Query.Supervisor.start_link([])
    result

    iex> PrismaticBlackboard.Query.Supervisor.start_link([])
    result
  """
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticBlackboard.Query.Supervisor.init([])
    result

    iex> PrismaticBlackboard.Query.Supervisor.init([])
    result

    iex> PrismaticBlackboard.Query.Supervisor.init([])
    result
  """
  def init(_opts) do
    children = []
    Supervisor.init(children, strategy: :one_for_one)
  end

  @spec get_performance_metrics(pid()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets performance metrics given  pid.

    iex> PrismaticBlackboard.Query.Supervisor.get_performance_metrics("id_1")
    {:ok, result}

    iex> PrismaticBlackboard.Query.Supervisor.get_performance_metrics("id_2")
    {:ok, result}

    iex> PrismaticBlackboard.Query.Supervisor.get_performance_metrics("id_3")
    {:ok, result}
  """
  def get_performance_metrics(_pid), do: %{}
end
