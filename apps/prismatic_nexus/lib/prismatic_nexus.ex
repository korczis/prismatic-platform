defmodule PrismaticNexus do
  @moduledoc """
  Unified Entity Resolution engine for the Prismatic Platform.

  PrismaticNexus provides a canonical entity model with full provenance tracking,
  deterministic identity generation, and evidence chain management. It serves as
  the single source of truth for all entities discovered across 127+ OSINT adapters.

  ## Core Concepts

  - **Canonical Entity**: A unified representation merging data from multiple sources
  - **Evidence Chain**: Complete provenance trail for every piece of entity data
  - **Deterministic Identity**: Reproducible entity IDs based on type + key identifiers
  - **Entity Resolution**: Merging and deduplicating entities from heterogeneous sources

  ## Architecture

  ### Entity Model

  The entity model is built on three pillars:

  - `PrismaticNexus.Entity.Canonical` - The unified entity struct
  - `PrismaticNexus.Entity.Evidence` - Provenance and evidence chain
  - `PrismaticNexus.Entity.Identity` - Deterministic ID generation

  ### Resolution Pipeline

  - `PrismaticNexus.Resolution.Deduplicator` - Entity deduplication (Phase 2)
  - `PrismaticNexus.Resolution.Merger` - Multi-source entity merging (Phase 2)

  ## Usage

      # Create a canonical entity
      {:ok, entity} = PrismaticNexus.Entity.Canonical.new(:company, "Navigara AI s.r.o.", %{
        ico: "21893641",
        country: "CZ"
      })

      # Add evidence
      evidence = PrismaticNexus.Entity.Evidence.new(
        source_adapter: "czech_ares",
        source_category: :czech,
        retrieved_at: DateTime.utc_now(),
        confidence: 0.98,
        raw_data: %{nazev: "Navigara AI s.r.o.", ico: "21893641"}
      )

      # Generate deterministic ID
      id = PrismaticNexus.Entity.Identity.generate(:company, %{ico: "21893641", country: "CZ"})
  """

  @doc """
  Returns the version of the Nexus application.
  """
  @spec version() :: String.t()
  def version do
    case Application.spec(:prismatic_nexus, :vsn) do
      nil -> "0.1.0"
      vsn -> to_string(vsn)
    end
  end

  @doc """
  Returns a summary of the entity resolution system status.
  """
  @spec status() :: map()
  def status do
    %{
      version: version(),
      entity_types: PrismaticNexus.Entity.Canonical.supported_types(),
      evidence_sources: PrismaticNexus.Entity.Evidence.supported_categories(),
      identity_algorithm: PrismaticNexus.Entity.Identity.algorithm()
    }
  end
end
