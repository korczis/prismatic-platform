defmodule PrismaticHydra do
  @moduledoc """
  Continuous Intelligence Pipeline for the Prismatic Platform.

  PrismaticHydra provides the infrastructure for continuous, scheduled
  intelligence gathering across 127+ OSINT adapters. It bridges the gap
  between raw adapter capabilities and the unified entity model in PrismaticNexus.

  ## Core Concepts

  - **Adapter Registry**: Auto-discovers all OSINT adapters at boot time
  - **Schedule Policy**: Per-category scheduling rules (rate, priority, TTL)
  - **Pipeline**: Orchestrates adapter execution, transformation, and entity emission
  - **Bridge**: Connects adapters to the Nexus entity resolution system

  ## Architecture

  ### Bridge Layer

  - `PrismaticHydra.Bridge.AdapterRegistry` - Discovers and catalogs all 127+ adapters
  - `PrismaticHydra.Bridge.AdapterSpec` - Adapter metadata and capability description

  ### Schedule Layer

  - `PrismaticHydra.Schedule.Policy` - Scheduling rules per adapter category

  ### Pipeline Layer (Phase 2)

  - `PrismaticHydra.Pipeline.Orchestrator` - Execution orchestration
  - `PrismaticHydra.Pipeline.Transformer` - Data transformation

  ## Usage

      # Get adapter registry status
      PrismaticHydra.Bridge.AdapterRegistry.status()

      # List all discovered adapters
      PrismaticHydra.Bridge.AdapterRegistry.list_all()

      # Get adapters by category
      PrismaticHydra.Bridge.AdapterRegistry.list_by_category(:czech)

      # Get scheduling policy
      PrismaticHydra.Schedule.Policy.for_category(:czech)
  """

  @doc """
  Returns the version of the Hydra application.
  """
  @spec version() :: String.t()
  def version do
    case Application.spec(:prismatic_hydra, :vsn) do
      nil -> "0.1.0"
      vsn -> to_string(vsn)
    end
  end

  @doc """
  Returns a summary of the continuous intelligence pipeline status.
  """
  @spec status() :: map()
  def status do
    registry_status = PrismaticHydra.Bridge.AdapterRegistry.status()

    %{
      version: version(),
      adapter_registry: registry_status,
      schedule_policies: Map.keys(PrismaticHydra.Schedule.Policy.all_policies()),
      pipeline_status: :ready
    }
  end
end
