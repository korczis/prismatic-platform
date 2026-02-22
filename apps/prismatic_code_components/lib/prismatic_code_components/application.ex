defmodule PrismaticCodeComponents.Application do
  @moduledoc """
  The PrismaticCodeComponents Application.

  Provides unified syntax highlighting components that work across
  both static sites (Zola) and dynamic Phoenix LiveView applications.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Add any processes that need to be supervised here
    ]

    opts = [strategy: :one_for_one, name: PrismaticCodeComponents.Supervisor]
    Supervisor.start_link(children, opts)
  end
end