defmodule PrismaticFlatzone.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticFlatzone.Cache
    ]

    opts = [strategy: :one_for_one, name: PrismaticFlatzone.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
