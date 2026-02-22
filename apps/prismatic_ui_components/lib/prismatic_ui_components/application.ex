defmodule PrismaticUiComponents.Application do
  @moduledoc """
  The PrismaticUiComponents Application.

  This application provides production-ready React, Vue, and Web Components
  for building intelligence dashboards with security ratings, OSINT data
  visualization, and risk assessment capabilities.
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PrismaticUiComponents.ComponentRegistry,
      PrismaticUiComponents.CodeGenerator,
      PrismaticUiComponents.AssetManager
    ]

    opts = [strategy: :one_for_one, name: PrismaticUiComponents.Supervisor]
    Supervisor.start_link(children, opts)
  end
end