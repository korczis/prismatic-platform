defmodule PrismaticBlackboard.Query.Supervisor do
  @moduledoc """
  Query Supervisor for Blackboard System.
  """
  use Supervisor

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(_opts) do
    children = []
    Supervisor.init(children, strategy: :one_for_one)
  end

  @spec get_performance_metrics(pid()) :: {:ok, term()} | {:error, term()}
  def get_performance_metrics(_pid), do: %{}
end
