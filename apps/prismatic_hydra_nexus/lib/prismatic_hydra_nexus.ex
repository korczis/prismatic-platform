defmodule PrismaticHydraNexus do
  @moduledoc """
  Coordination layer between PrismaticHydra (intelligence pipeline) and
  PrismaticNexus (entity resolution).

  PrismaticHydraNexus bridges the gap between continuous intelligence gathering
  and unified entity resolution. It coordinates:

  - Adapter output to entity transformation
  - Entity lifecycle management across pipeline stages
  - Cross-adapter entity correlation and deduplication
  - Pipeline-to-store synchronization

  ## Architecture

  ### Coordination Layer

  - `PrismaticHydraNexus.Coordination.Conductor` - Orchestrates Hydra-to-Nexus data flow
  - `PrismaticHydraNexus.Coordination.EntityEmitter` - Transforms adapter output to entities

  ## Usage

      # Get coordination status
      PrismaticHydraNexus.status()

      # Emit an entity from adapter output
      PrismaticHydraNexus.Coordination.EntityEmitter.emit(adapter_output)

      # Get conductor metrics
      PrismaticHydraNexus.Coordination.Conductor.metrics()
  """

  @doc """
  Returns the version of the HydraNexus coordination layer.
  """
  @spec version() :: String.t()
  def version do
    case Application.spec(:prismatic_hydra_nexus, :vsn) do
      nil -> "0.1.0"
      vsn -> to_string(vsn)
    end
  end

  @doc """
  Returns the overall coordination status.
  """
  @spec status() :: map()
  def status do
    %{
      version: version(),
      hydra_status: PrismaticHydra.status(),
      nexus_status: PrismaticNexus.status(),
      conductor_metrics: PrismaticHydraNexus.Coordination.Conductor.metrics(),
      coordination_state: :active
    }
  end
end
