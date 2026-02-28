defmodule PrismaticModalities.Application do
  @moduledoc false

  use Application

  @impl true
  @spec start(atom(), list()) :: term()
  def start(_type, _args) do
    children = [
      {PrismaticModalities.Registry, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticModalities.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
