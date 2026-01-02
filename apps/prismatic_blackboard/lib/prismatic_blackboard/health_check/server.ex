defmodule PrismaticBlackboard.HealthCheck.Server do
  @moduledoc """
  Health Check Server for Blackboard System.
  """
  use GenServer

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link given opts.

    iex> PrismaticBlackboard.HealthCheck.Server.start_link([])
    result

    iex> PrismaticBlackboard.HealthCheck.Server.start_link([])
    result

    iex> PrismaticBlackboard.HealthCheck.Server.start_link([])
    result
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticBlackboard.HealthCheck.Server.init([])
    result

    iex> PrismaticBlackboard.HealthCheck.Server.init([])
    result

    iex> PrismaticBlackboard.HealthCheck.Server.init([])
    result
  """
  def init(_opts) do
    {:ok, %{}}
  end

  def perform_startup_checks, do: :ok
end
