defmodule PrismaticHydra do
  @moduledoc """
  Continuous Intelligence Pipeline for the Prismatic Platform.

  PrismaticHydra provides the infrastructure for continuous, scheduled
  intelligence gathering across 127+ OSINT adapters. It bridges the gap
  between raw adapter capabilities and the unified entity model in PrismaticNexus.

  ## Core Concepts

  - **Adapter Registry**: Auto-discovers all OSINT adapters at boot time
  - **Schedule Policy**: Per-category scheduling rules (rate, priority, TTL)
  - **Pipeline**: Broadway streaming pipelines for adapter execution
  - **Change Detection**: Content-addressable hashing and diff classification
  - **Flow Control**: Backpressure, circuit breakers, dead letter queues
  - **Event Emission**: PubSub real-time change notifications

  ## Architecture

  ### Bridge Layer

  - `PrismaticHydra.Bridge.AdapterRegistry` - Discovers and catalogs all 127+ adapters
  - `PrismaticHydra.Bridge.AdapterSpec` - Adapter metadata and capability description

  ### Schedule Layer

  - `PrismaticHydra.Schedule.Policy` - Scheduling rules per adapter category

  ### Pipeline Layer

  - `PrismaticHydra.Pipeline.CzechPipeline` - Broadway: 34 Czech adapters
  - `PrismaticHydra.Pipeline.GlobalPipeline` - Broadway: 85 global adapters
  - `PrismaticHydra.Pipeline.SanctionsPipeline` - Broadway: 6 sanctions/compliance
  - `PrismaticHydra.Pipeline.Producer` - Schedule-driven message generation
  - `PrismaticHydra.Pipeline.Processor` - Adapter invocation with error handling

  ### Change Detection Layer

  - `PrismaticHydra.Change.Fingerprint` - Content-addressable hashing
  - `PrismaticHydra.Change.Detector` - Diff engine and classification

  ### Flow Control Layer

  - `PrismaticHydra.Flow.Backpressure` - Dynamic demand management
  - `PrismaticHydra.Flow.DeadLetter` - Failed operation recovery

  ### Event Emission Layer

  - `PrismaticHydra.Emit.EventBus` - PubSub change event broadcasting

  ## Usage

      # Get pipeline status
      PrismaticHydra.status()

      # List all discovered adapters
      PrismaticHydra.Bridge.AdapterRegistry.list_all()

      # Get adapters by category
      PrismaticHydra.Bridge.AdapterRegistry.list_by_category(:czech)

      # Get scheduling policy
      PrismaticHydra.Schedule.Policy.for_category(:czech)

      # Subscribe to change events
      PrismaticHydra.Emit.EventBus.subscribe("hydra:changes")

      # Check dead letter queue
      PrismaticHydra.Flow.DeadLetter.stats()
  """

  @doc """
  Returns the version of the Hydra application.
  """
  @spec version() :: String.t()
  def version do
    case Application.spec(:prismatic_hydra, :vsn) do
      nil -> "0.2.0"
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
      pipeline_status: :ready,
      change_detector: PrismaticHydra.Change.Detector.stats(),
      dead_letter: PrismaticHydra.Flow.DeadLetter.stats(),
      backpressure: PrismaticHydra.Flow.Backpressure.status()
    }
  end
end
