defmodule PrismaticMetaRegistry do
  @moduledoc """
  Unified meta-registry facade for the Prismatic Platform.

  Provides a single query interface across all 700+ registered entities:
  - 157+ OSINT tools (PrismaticOsintCore)
  - 20 Academy topics (PrismaticAcademy)
  - 4+ DD sources (PrismaticDd)

  All public functions are auto-discovered by PrismaticAPI at /api/v1/meta_registry/*.

  ## Examples

      # Get all entities
      {:ok, entities} = PrismaticMetaRegistry.get_all_entities()

      # Find by capability
      {:ok, enrichers} = PrismaticMetaRegistry.find_by_capability(:data_enrichment)

      # Cross-system search
      {:ok, results} = PrismaticMetaRegistry.search("czech registry")

      # Build a pipeline
      {:ok, pipeline} = PrismaticMetaRegistry.create_pipeline([:czech_registry, :due_diligence])
  """

  alias PrismaticMetaRegistry.MetaRegistry

  @doc """
  Returns all registered entities across all systems.

  Accepts optional `type:` filter to scope to a single entity type.
  """
  @spec get_all_entities(keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_all_entities(opts \\ []) do
    MetaRegistry.get_all_entities(opts)
  end

  @doc """
  Returns a single entity by type and slug.
  """
  @spec get_entity(atom(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_entity(type, slug) do
    MetaRegistry.get_entity(type, slug)
  end

  @doc """
  Finds all entities that expose the requested capability.

  Example capabilities: :data_enrichment, :czech_registry, :learning,
  :due_diligence, :sanctions_screening
  """
  @spec find_by_capability(atom()) :: {:ok, [map()]} | {:error, term()}
  def find_by_capability(capability) do
    MetaRegistry.find_by_capability(capability)
  end

  @doc """
  Finds all entities tagged with the given string.
  """
  @spec find_by_tag(String.t()) :: {:ok, [map()]} | {:error, term()}
  def find_by_tag(tag) do
    MetaRegistry.find_by_tag(tag)
  end

  @doc """
  Full-text search across entity names, descriptions, and tags.
  """
  @spec search(String.t()) :: {:ok, [map()]} | {:error, term()}
  def search(query) do
    MetaRegistry.search_entities(query)
  end

  @doc """
  Resolves all dependencies for an entity identified by slug.
  """
  @spec resolve_dependencies(String.t()) :: {:ok, [map()]} | {:error, term()}
  def resolve_dependencies(slug) do
    MetaRegistry.resolve_dependencies(slug)
  end

  @doc """
  Creates a minimal pipeline of entities that together cover all requested capability types.
  Returns one representative entity per capability.
  """
  @spec create_pipeline([atom()]) :: {:ok, [map()]} | {:error, term()}
  def create_pipeline(capability_types) do
    MetaRegistry.create_pipeline(capability_types)
  end

  @doc """
  Returns aggregate statistics across all registries.
  """
  @spec get_statistics() :: {:ok, map()} | {:error, term()}
  def get_statistics do
    MetaRegistry.get_statistics()
  end

  @doc """
  Triggers immediate re-discovery from all child registries.
  Use after deploying new adapters without restart.
  """
  @spec refresh() :: :ok
  def refresh do
    MetaRegistry.refresh()
  end

  @doc """
  Health check for the meta registry system.
  """
  @spec health_check() :: {:ok, map()}
  def health_check do
    {:ok, stats} = MetaRegistry.get_statistics()
    {:ok, Map.put(stats, :status, :healthy)}
  end
end
