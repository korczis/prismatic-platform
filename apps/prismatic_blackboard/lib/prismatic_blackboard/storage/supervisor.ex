defmodule PrismaticBlackboard.Storage.Supervisor do
  @moduledoc """
  Storage Supervisor for Blackboard System.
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

  def graceful_shutdown, do: :ok
end
