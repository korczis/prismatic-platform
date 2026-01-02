defmodule PrismaticCompliance.Application do
  @moduledoc """
  OTP Application for PrismaticCompliance.

  Starts the compliance framework registry and any required supervision trees.
  """

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    children = [
      # Framework registry for caching loaded frameworks
      {Registry, keys: :unique, name: PrismaticCompliance.FrameworkRegistry}
    ]

    opts = [strategy: :one_for_one, name: PrismaticCompliance.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
