defmodule PrismaticCore do
  @moduledoc """
  PrismaticCore provides shared functionality for all Prismatic Platform applications.

  This is the foundational core that contains:
  - Common schemas and data structures
  - Shared utilities and helpers
  - Core behaviors and protocols
  - Shared types and configurations
  - Common telemetry and logging patterns

  ## Key Components

  ### Schemas
  - `PrismaticCore.Schema.LLM` - LLM-related schemas
  - `PrismaticCore.Schema.Storage` - Storage-related schemas
  - `PrismaticCore.Schema.Agent` - Agent coordination schemas

  ### Utilities
  - `PrismaticCore.Utils.UUID` - Deterministic UUID generation
  - `PrismaticCore.Utils.Logging` - Structured logging helpers
  - `PrismaticCore.Utils.Config` - Configuration management

  ### Behaviors
  - `PrismaticCore.Behaviour.Storage` - Storage adapter behavior
  - `PrismaticCore.Behaviour.LLM` - LLM provider behavior
  - `PrismaticCore.Behaviour.Agent` - Agent behavior

  ### Types
  - `PrismaticCore.Types` - Common type definitions
  - `PrismaticCore.Types.Storage` - Storage-specific types
  - `PrismaticCore.Types.LLM` - LLM-specific types

  ## Usage

      # In any prismatic_* app's mix.exs
      defp deps do
        [
          {:prismatic_core, in_umbrella: true},
          # other deps...
        ]
      end

      # In your modules
      alias PrismaticCore.Utils.UUID
      alias PrismaticCore.Schema.LLM.Agent

  """

  @doc """
  Returns the version of PrismaticCore.
  """
  @spec version() :: String.t()
  def version do
    Application.spec(:prismatic_core, :vsn) |> to_string()
  end

  @doc """
  Returns metadata about the core components.
  """
  @spec info() :: map()
  def info do
    %{
      version: version(),
      schemas: schemas(),
      behaviors: behaviors(),
      utilities: utilities()
    }
  end

  @doc """
  Lists all available schemas.
  """
  @spec schemas() :: [module()]
  def schemas do
    [
      PrismaticCore.Schema.LLM.Agent,
      PrismaticCore.Schema.LLM.Memory,
      PrismaticCore.Schema.LLM.Prompt,
      PrismaticCore.Schema.Storage.Adapter,
      PrismaticCore.Schema.Agent.Registry,
      PrismaticCore.Schema.Agent.Execution
    ]
  end

  @doc """
  Lists all available behaviors.
  """
  @spec behaviors() :: [module()]
  def behaviors do
    [
      PrismaticCore.Behaviour.Storage,
      PrismaticCore.Behaviour.LLM,
      PrismaticCore.Behaviour.Agent
    ]
  end

  @doc """
  Lists all available utilities.
  """
  @spec utilities() :: [module()]
  def utilities do
    [
      PrismaticCore.Utils.UUID,
      PrismaticCore.Utils.Logging,
      PrismaticCore.Utils.Config,
      PrismaticCore.Utils.Telemetry
    ]
  end
end
