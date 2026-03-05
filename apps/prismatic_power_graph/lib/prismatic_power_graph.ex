defmodule PrismaticPowerGraph do
  @moduledoc """
  Prismatic Power Graph - Versioned Entity Storage and Graph Analysis System.

  This module provides the main API for managing entities and relationships
  in a Czech and EU public power network with full version history and
  KuzuDB graph synchronization.

  ## Key Features

  - **Versioned Storage**: Every entity has complete version history
  - **Atomic Operations**: Safe file operations with tmp+rename pattern
  - **Graph Synchronization**: Bidirectional sync with KuzuDB
  - **Batch Operations**: Efficient bulk processing
  - **Entity Types**: Support for CZ+EU political and business entities

  ## Entity Management

      # Create a Czech company
      {:ok, company} = Entity.new_czech_company("12345678", %{
        ico: "12345678",
        nazev: "ACME s.r.o.",
        pravni_forma: "s.r.o.",
        sidlo: "Praha"
      })

      # Store the entity
      {:ok, version_id} = PrismaticPowerGraph.put_entity(company.id, company)

      # Retrieve current version
      {:ok, current_company} = PrismaticPowerGraph.get_entity(company.id)

      # Update with new information
      {:ok, {new_version, updated_company}} = PrismaticPowerGraph.update_entity(
        company.id,
        metadata: %{"verified" => true}
      )

  ## Relationship Management

      # Create ownership relationship
      {:ok, ownership} = Relationship.new_ownership(
        person_id,
        company_id,
        %{ownership_percentage: 75.5, acquisition_date: ~D[2023-01-15]}
      )

  ## Statistics and Discovery

      # Get storage statistics
      {:ok, stats} = PrismaticPowerGraph.get_statistics()

      # Discover all entities
      {:ok, discovery} = PrismaticPowerGraph.discover_entities()

      # List entities by type
      {:ok, companies} = PrismaticPowerGraph.list_entities_by_type(:company)
  """

  alias PrismaticPowerGraph.{Entity, VersionedStore}

  # Entity Management API

  @doc """
  Gets the current version of an entity.
  """
  @spec get_entity(Entity.entity_id()) :: {:ok, Entity.entity()} | {:error, term()}
  def get_entity(entity_id) do
    PrismaticPowerGraph.VersionedStore.Coordinator.get_entity(entity_id)
  end

  @doc """
  Stores a new version of an entity.
  """
  @spec put_entity(Entity.entity_id(), Entity.entity()) :: {:ok, String.t()} | {:error, term()}
  def put_entity(entity_id, entity_data) do
    PrismaticPowerGraph.VersionedStore.Coordinator.put_entity(entity_id, entity_data)
  end

  @doc """
  Updates an entity with changes, creating a new version.
  """
  @spec update_entity(Entity.entity_id(), keyword()) ::
          {:ok, {String.t(), Entity.entity()}} | {:error, term()}
  def update_entity(entity_id, updates) do
    PrismaticPowerGraph.VersionedStore.Coordinator.update_entity(entity_id, updates)
  end

  @doc """
  Gets a specific version of an entity.
  """
  @spec get_entity_version(Entity.entity_id(), String.t()) ::
          {:ok, Entity.entity()} | {:error, term()}
  def get_entity_version(entity_id, version_id) do
    VersionedStore.get_version(entity_id, version_id)
  end

  @doc """
  Lists all versions for an entity.
  """
  @spec list_entity_versions(Entity.entity_id()) :: {:ok, [String.t()]} | {:error, term()}
  def list_entity_versions(entity_id) do
    VersionedStore.list_versions(entity_id)
  end

  @doc """
  Compares two versions of an entity.
  """
  @spec compare_entity_versions(Entity.entity_id(), String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  def compare_entity_versions(entity_id, version1, version2) do
    VersionedStore.compare_versions(entity_id, version1, version2)
  end

  # Discovery and Listing API

  @doc """
  Lists all entities of a specific type.
  """
  @spec list_entities_by_type(Entity.entity_type()) ::
          {:ok, [Entity.entity_id()]} | {:error, term()}
  def list_entities_by_type(entity_type) do
    PrismaticPowerGraph.VersionedStore.Coordinator.list_entities_by_type(entity_type)
  end

  @doc """
  Discovers all entities from storage.
  """
  @spec discover_entities() :: {:ok, map()} | {:error, term()}
  def discover_entities do
    PrismaticPowerGraph.VersionedStore.Coordinator.discover_entities()
  end

  # Batch Operations API

  @doc """
  Gets multiple entities in parallel.
  """
  @spec batch_get_entities([Entity.entity_id()]) :: {:ok, map()} | {:error, term()}
  def batch_get_entities(entity_ids) when is_list(entity_ids) do
    PrismaticPowerGraph.VersionedStore.Coordinator.batch_get_entities(entity_ids)
  end

  @doc """
  Stores multiple entities in parallel.
  """
  @spec batch_put_entities(%{Entity.entity_id() => Entity.entity()}) ::
          {:ok, map()} | {:error, term()}
  def batch_put_entities(entities_map) when is_map(entities_map) do
    PrismaticPowerGraph.VersionedStore.Coordinator.batch_put_entities(entities_map)
  end

  # Statistics and Health API

  @doc """
  Gets comprehensive statistics about the power graph system.
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    PrismaticPowerGraph.VersionedStore.Coordinator.get_statistics()
  end

  @doc """
  Gets KuzuDB synchronization status.
  """
  @spec get_sync_status() :: {:ok, map()}
  def get_sync_status do
    PrismaticPowerGraph.KuzuSync.get_status()
  end

  # Synchronization API

  @doc """
  Syncs a single entity to KuzuDB.
  """
  @spec sync_entity_to_kuzu(Entity.entity_id()) :: {:ok, map()} | {:error, term()}
  def sync_entity_to_kuzu(entity_id) do
    PrismaticPowerGraph.KuzuSync.sync_entity(entity_id)
  end

  @doc """
  Syncs multiple entities to KuzuDB.
  """
  @spec sync_entities_to_kuzu([Entity.entity_id()]) :: {:ok, map()} | {:error, term()}
  def sync_entities_to_kuzu(entity_ids) when is_list(entity_ids) do
    PrismaticPowerGraph.KuzuSync.sync_entities(entity_ids)
  end

  @doc """
  Performs full synchronization to KuzuDB.
  """
  @spec full_sync_to_kuzu() :: {:ok, map()} | {:error, term()}
  def full_sync_to_kuzu do
    PrismaticPowerGraph.KuzuSync.full_sync()
  end

  @doc """
  Performs incremental synchronization to KuzuDB.
  """
  @spec incremental_sync_to_kuzu() :: {:ok, map()} | {:error, term()}
  def incremental_sync_to_kuzu do
    PrismaticPowerGraph.KuzuSync.incremental_sync()
  end

  # Utility Functions

  @doc """
  Forces sync of all active stores to disk.
  """
  @spec sync_all_to_disk() :: :ok
  def sync_all_to_disk do
    PrismaticPowerGraph.VersionedStore.Coordinator.sync_all_to_disk()
  end

  @doc """
  Performs cleanup of idle entity stores.
  """
  @spec cleanup_idle_stores() :: :ok
  def cleanup_idle_stores do
    PrismaticPowerGraph.VersionedStore.Coordinator.cleanup_idle_stores()
  end

  # OSINT Ingestion API

  @doc """
  Ingests an OSINT tool result into the Power Graph.

  Accepts a completed OSINT tool result map and automatically extracts
  entities and relationships, storing them in the versioned store and
  syncing to KuzuDB.

  ## Example

      {:ok, stats} = PrismaticPowerGraph.ingest_osint_result(%{
        tool_slug: "czech-ares",
        tool_category: :czech,
        query: "Navigara",
        data: [%{ico: "21893641", nazev: "Navigara s.r.o."}],
        confidence: 0.95,
        retrieved_at: DateTime.utc_now()
      })
  """
  @spec ingest_osint_result(map()) :: {:ok, map()} | {:error, term()}
  def ingest_osint_result(osint_result) do
    PrismaticPowerGraph.OsintIngestion.ingest(osint_result)
  end

  @doc """
  Returns the OSINT ingestion pipeline statistics.
  """
  @spec get_ingestion_stats() :: {:ok, map()}
  def get_ingestion_stats do
    PrismaticPowerGraph.OsintIngestion.get_stats()
  end

  @doc """
  Runs graph analytics: community detection, PageRank, and centrality.
  """
  @spec run_graph_analytics() :: {:ok, map()} | {:error, term()}
  def run_graph_analytics do
    with {:ok, stats} <- PrismaticPowerGraph.GraphAnalytics.graph_statistics(),
         {:ok, communities} <- PrismaticPowerGraph.GraphAnalytics.detect_communities(),
         {:ok, pagerank} <- PrismaticPowerGraph.GraphAnalytics.compute_pagerank() do
      {:ok,
       %{
         statistics: stats,
         communities: communities,
         pagerank: %{
           top_10: Enum.take(pagerank.rankings, 10),
           total_nodes: map_size(pagerank.scores)
         }
       }}
    end
  end

  @doc """
  Finds cross-domain entity correlations for a search query.
  """
  @spec cross_domain_correlations(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def cross_domain_correlations(query, opts \\ []) do
    PrismaticPowerGraph.GraphAnalytics.cross_domain_correlations(query, opts)
  end

  @doc """
  Computes relationship strength between two entities.
  """
  @spec relationship_strength(Entity.entity_id(), Entity.entity_id()) ::
          {:ok, map()} | {:error, term()}
  def relationship_strength(entity_id_1, entity_id_2) do
    PrismaticPowerGraph.GraphAnalytics.relationship_strength(entity_id_1, entity_id_2)
  end

  # DD Cross-Reference API

  @doc """
  Import DD (Due Diligence) entities into the Power Graph.

  Reads from ForbesCz, Parliament, Senate, LocalGov DD sources and
  creates corresponding Power Graph entities.
  """
  @spec import_dd_entities(keyword()) :: {:ok, map()} | {:error, term()}
  def import_dd_entities(opts \\ []) do
    PrismaticPowerGraph.DdCrossReference.import_dd_entities(opts)
  end

  @doc """
  Find a Power Graph entity matching a DD entity.
  """
  @spec find_dd_match(String.t(), atom()) :: {:ok, map()}
  def find_dd_match(identifier, entity_type \\ :company) do
    PrismaticPowerGraph.DdCrossReference.find_power_graph_match(identifier, entity_type)
  end

  @doc """
  Generate a cross-domain correlation report merging DD and Power Graph results.
  """
  @spec dd_correlation_report(String.t()) :: {:ok, map()} | {:error, term()}
  def dd_correlation_report(query) do
    PrismaticPowerGraph.DdCrossReference.correlation_report(query)
  end

  # Convenience Functions for Czech Data

  @doc """
  Creates a Czech company entity from ARES data.
  """
  @spec create_czech_company(String.t(), map(), keyword()) ::
          {:ok, {String.t(), Entity.entity()}} | {:error, term()}
  def create_czech_company(ico, company_data, opts \\ []) do
    with {:ok, entity} <- Entity.new_czech_company(ico, company_data, opts),
         {:ok, version_id} <- put_entity(entity.id, entity) do
      {:ok, {version_id, entity}}
    end
  end

  @doc """
  Creates a Czech person entity.
  """
  @spec create_czech_person(String.t(), map(), keyword()) ::
          {:ok, {String.t(), Entity.entity()}} | {:error, term()}
  def create_czech_person(full_name, person_data, opts \\ []) do
    with {:ok, entity} <- Entity.new_czech_person(full_name, person_data, opts),
         {:ok, version_id} <- put_entity(entity.id, entity) do
      {:ok, {version_id, entity}}
    end
  end

  @doc """
  Creates an EU institution entity.
  """
  @spec create_eu_institution(String.t(), map(), keyword()) ::
          {:ok, {String.t(), Entity.entity()}} | {:error, term()}
  def create_eu_institution(name, institution_data, opts \\ []) do
    with {:ok, entity} <- Entity.new_eu_institution(name, institution_data, opts),
         {:ok, version_id} <- put_entity(entity.id, entity) do
      {:ok, {version_id, entity}}
    end
  end
end
