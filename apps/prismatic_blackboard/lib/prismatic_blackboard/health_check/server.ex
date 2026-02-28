defmodule PrismaticBlackboard.HealthCheck.Server do
  @moduledoc """
  Health Check Server for Blackboard System.
  """
  use GenServer

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(_opts) do
    {:ok, %{}}
  end

  def perform_startup_checks, do: :ok
end
