defmodule PrismaticBlackboard.HealthCheck.Server do
  @moduledoc """
  Health Check Server for Blackboard System.
  """
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    {:ok, %{}}
  end

  def perform_startup_checks, do: :ok
end
