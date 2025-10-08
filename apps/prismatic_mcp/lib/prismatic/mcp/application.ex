defmodule Prismatic.MCP.Application do
  @moduledoc """
  Minimal stub for Prismatic.MCP.Application.
  Replace with actual application supervision tree as needed.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Add workers, supervisors, etc. here
    ]

    opts = [strategy: :one_for_one, name: Prismatic.MCP.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
