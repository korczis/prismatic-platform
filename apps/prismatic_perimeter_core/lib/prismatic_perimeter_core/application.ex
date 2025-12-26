defmodule PrismaticPerimeterCore.Application do
  @moduledoc """
  OTP Application for Prismatic Perimeter Core.

  Provides perimeter security and validation capabilities.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Add child specs here as needed
    ]

    opts = [strategy: :one_for_one, name: PrismaticPerimeterCore.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
