defmodule PrismaticMonteCarlo.Application do
  @moduledoc """
  Application module for PrismaticMonteCarlo.

  Starts the Monte Carlo simulation engine with:
  - Streaming simulation supervisor
  - PubSub integration for real-time updates
  """

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

    iex> PrismaticMonteCarlo.Application.start(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Application.start(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    children = [
      # Streaming simulation supervisor
      {DynamicSupervisor, name: PrismaticMonteCarlo.StreamingSupervisor, strategy: :one_for_one}
    ]

    opts = [strategy: :one_for_one, name: PrismaticMonteCarlo.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
