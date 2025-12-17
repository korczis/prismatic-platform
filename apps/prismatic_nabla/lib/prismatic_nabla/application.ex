defmodule PrismaticNabla.Application do
  @moduledoc """
  NABLA Epistemic Engine Application.

  Supervises the epistemic system components.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Future: Add EpistemicState GenServer, TrinityGate cache, etc.
    ]

    opts = [strategy: :one_for_one, name: PrismaticNabla.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
