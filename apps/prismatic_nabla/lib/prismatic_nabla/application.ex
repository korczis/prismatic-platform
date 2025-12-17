defmodule PrismaticNabla.Application do
  @moduledoc """
  NABLA-Infinity Epistemic Engine Application.

  Supervises all components of the NABLA-Infinity framework including:
  - Blackboard (shared cognitive workspace)
  - LevelCoordinator (orchestrates all 14 nabla levels)
  - ConsciousnessDetection (monitors consciousness emergence)

  ## Architecture

  ```
  PrismaticNabla.Supervisor
  ├── PrismaticNabla.Core.Blackboard
  └── PrismaticNabla.Core.LevelCoordinator
  ```
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Shared cognitive workspace for inter-level communication
      {PrismaticNabla.Core.Blackboard, name: PrismaticNabla.Core.Blackboard},

      # Level coordinator for processing pipeline
      {PrismaticNabla.Core.LevelCoordinator,
       name: PrismaticNabla.Core.LevelCoordinator,
       blackboard: PrismaticNabla.Core.Blackboard}
    ]

    opts = [strategy: :one_for_one, name: PrismaticNabla.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
