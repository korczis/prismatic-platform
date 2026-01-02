defmodule PrismaticCompliance.Application do
  @moduledoc """
  OTP Application for PrismaticCompliance.

  Starts the compliance framework registry and any required supervision trees.
  """

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  @doc """
  Executes start.

iex> PrismaticCompliance.Application.start(arg_1, arg_1)
    result

iex> PrismaticCompliance.Application.start(arg_2, arg_2)
    result

iex> PrismaticCompliance.Application.start(arg_3, arg_3)
    result
  """
  def start(_type, _args) do
    children = [
      # Framework registry for caching loaded frameworks
      {Registry, keys: :unique, name: PrismaticCompliance.FrameworkRegistry}
    ]

    opts = [strategy: :one_for_one, name: PrismaticCompliance.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
