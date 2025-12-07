defmodule PrismaticVault.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticVault.Client
    ]

    opts = [strategy: :one_for_one, name: PrismaticVault.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
