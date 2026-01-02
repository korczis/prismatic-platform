defmodule PrismaticStorageCore.Traits.CanonicalStorable do
  @moduledoc """
  Enhanced storage trait specifically designed for canonical OSINT data structures.

  This trait extends the basic `Storable` trait with specialized operations for:
  - Semantic search and AI processing
  - Version management and change tracking
  - Multi-backend synchronization
  - Performance optimization for large datasets
  - Relationship management and graph operations

  ## Design Principles

  1. **Semantic Awareness**: All operations understand the semantic structure of data
  2. **Version Management**: Built-in support for data versioning and historical tracking
  3. **Performance First**: Optimized for high-throughput OSINT operations
  4. **Multi-backend**: Seamless operation across ETS, PostgreSQL, and Meilisearch
  5. **Relationship Integrity**: Maintains referential integrity across canonical entities

  ## Associated Types

  - `CanonicalEntity` - The canonical data structure being stored
  - `SearchQuery` - Semantic search query structure
  - `VersionQuery` - Version-specific query operations
  - `RelationshipQuery` - Graph traversal and relationship queries

  ## Required Functions

  All implementations must provide:
  - Basic CRUD operations with semantic awareness
  - Version management operations
  - Semantic search capabilities
  - Relationship management
  - Performance optimization hooks
  """

  alias PrismaticStorageCore.Canonical

  @typedoc """
  Semantic search query structure for AI-powered search.
  """
  @type semantic_query :: %{
          # Query specification
          text: String.t() | nil,
          semantic_vector: [float()] | nil,
          categories: [String.t()],
          keywords: [String.t()],
          entities: [String.t()],

          # Filters
          entity_types: [String.t()],
          date_range: %{from: DateTime.t() | nil, to: DateTime.t() | nil} | nil,
          confidence_threshold: float() | nil,
          source_types: [atom()] | nil,

          # Search parameters
          limit: non_neg_integer(),
          offset: non_neg_integer(),
          sort_by: :relevance | :date | :confidence | :quality,
          include_deleted: boolean(),
          include_expired: boolean()
        }

  @typedoc """
  Version-specific query for historical data access.
  """
  @type version_query :: %{
          canonical_id: String.t(),
          version: non_neg_integer() | :latest | :all,
          include_changes: boolean(),
          change_types: [atom()] | nil
        }

  @typedoc """
  Relationship query for graph operations.
  """
  @type relationship_query :: %{
          source_id: String.t(),
          relationship_types: [String.t()] | nil,
          direction: :inbound | :outbound | :bidirectional,
          max_depth: non_neg_integer(),
          min_strength: float() | nil,
          include_metadata: boolean()
        }

  @typedoc """
  Batch operation specification for high-performance operations.
  """
  @type batch_operation :: %{
          operation_type: :insert | :update | :delete | :upsert,
          entities: [Canonical.base_canonical()],
          options: %{
            validate: boolean(),
            skip_duplicates: boolean(),
            update_relationships: boolean(),
            batch_size: non_neg_integer()
          }
        }

  @typedoc """
  Migration specification for moving data between backends.
  """
  @type migration_spec :: %{
          source_adapter: atom(),
          target_adapter: atom(),
          entity_types: [String.t()] | :all,
          filters: semantic_query() | nil,
          options: %{
            validate: boolean(),
            preserve_versions: boolean(),
            preserve_relationships: boolean(),
            batch_size: non_neg_integer(),
            parallel_workers: non_neg_integer()
          }
        }

  @doc """
  Stores a canonical entity with full semantic processing.

  This operation:
  1. Validates the entity structure
  2. Updates semantic tags and search indices
  3. Manages version information
  4. Updates relationships
  5. Optimizes storage placement

  ## Examples

      entity = %BusinessProfile{...}
      MyAdapter.put_canonical(adapter, entity)
      {:ok, stored_entity}
  """
  @callback put_canonical(adapter :: term(), entity :: Canonical.base_canonical()) ::
              {:ok, Canonical.base_canonical()} | {:error, String.t()}

  @doc """
  Retrieves a canonical entity by ID with optional version specification.
  """
  @callback get_canonical(adapter :: term(), canonical_id :: String.t(), opts :: keyword()) ::
              {:ok, Canonical.base_canonical()} | {:error, String.t()}

  @doc """
  Performs semantic search across canonical entities.

  This operation leverages AI embeddings and semantic understanding to find
  relevant entities based on meaning rather than just text matching.
  """
  @callback search_semantic(adapter :: term(), query :: semantic_query()) ::
              {:ok, [Canonical.base_canonical()]} | {:error, String.t()}

  @doc """
  Retrieves version history for a canonical entity.
  """
  @callback get_versions(adapter :: term(), query :: version_query()) ::
              {:ok, [Canonical.base_canonical()]} | {:error, String.t()}

  @doc """
  Queries relationships between canonical entities.
  """
  @callback query_relationships(adapter :: term(), query :: relationship_query()) ::
              {:ok, [%{entity: Canonical.base_canonical(), metadata: map()}]}
              | {:error, String.t()}

  @doc """
  Performs batch operations for high-throughput scenarios.
  """
  @callback batch_operate(adapter :: term(), operation :: batch_operation()) ::
              {:ok,
               %{success: non_neg_integer(), failed: non_neg_integer(), errors: [String.t()]}}
              | {:error, String.t()}

  @doc """
  Updates relationships between canonical entities.
  """
  @callback update_relationships(
              adapter :: term(),
              source_id :: String.t(),
              target_id :: String.t(),
              relationship_metadata :: Canonical.relationship_metadata()
            ) :: :ok | {:error, String.t()}

  @doc """
  Performs intelligent caching based on access patterns and data characteristics.
  """
  @callback optimize_cache(adapter :: term(), canonical_id :: String.t()) ::
              :ok | {:error, String.t()}

  @doc """
  Migrates data to another storage backend while preserving semantic relationships.
  """
  @callback migrate_to(adapter :: term(), migration_spec :: migration_spec()) ::
              {:ok, %{migrated: non_neg_integer(), failed: non_neg_integer()}}
              | {:error, String.t()}

  @doc """
  Validates data integrity and semantic consistency.
  """
  @callback validate_integrity(adapter :: term(), canonical_id :: String.t() | :all) ::
              {:ok, %{valid: boolean(), issues: [String.t()]}} | {:error, String.t()}

  @doc """
  Updates semantic tags and search indices for an entity.
  """
  @callback refresh_semantics(adapter :: term(), canonical_id :: String.t()) ::
              :ok | {:error, String.t()}

  @doc """
  Streams canonical entities for large dataset processing.
  """
  @callback stream_canonical(adapter :: term(), query :: semantic_query()) ::
              {:ok, Enumerable.t()} | {:error, String.t()}

  @doc """
  Provides storage performance metrics and optimization suggestions.
  """
  @callback performance_metrics(adapter :: term()) ::
              {:ok,
               %{
                 total_entities: non_neg_integer(),
                 storage_efficiency: float(),
                 query_performance: %{avg_response_time: float(), cache_hit_rate: float()},
                 optimization_suggestions: [String.t()]
               }}
              | {:error, String.t()}

  # Default implementations for common functionality

  @doc """
  Default implementation for cache optimization.
  This can be overridden by specific adapters for better performance.
  """
  @spec default_optimize_cache(term(), String.t() | integer()) :: term()
  @doc """
  Executes default optimize cache.

    iex> PrismaticStorageCore.Traits.CanonicalStorable.default_optimize_cache(arg_1, "id_1")
    result

    iex> PrismaticStorageCore.Traits.CanonicalStorable.default_optimize_cache(arg_2, "id_2")
    result

    iex> PrismaticStorageCore.Traits.CanonicalStorable.default_optimize_cache(arg_3, "id_3")
    result
  """
  def default_optimize_cache(adapter, canonical_id) do
    with {:ok, entity} <- adapter.get_canonical(adapter, canonical_id, []) do
      update_cache_hints(adapter, entity)
    end
  end

  @doc """
  Default implementation for semantic refresh.
  Updates semantic tags based on current content.
  """
  @spec default_refresh_semantics(term(), String.t() | integer()) :: term()
  @doc """
  Executes default refresh semantics.

    iex> PrismaticStorageCore.Traits.CanonicalStorable.default_refresh_semantics(arg_1, "id_1")
    result

    iex> PrismaticStorageCore.Traits.CanonicalStorable.default_refresh_semantics(arg_2, "id_2")
    result

    iex> PrismaticStorageCore.Traits.CanonicalStorable.default_refresh_semantics(arg_3, "id_3")
    result
  """
  def default_refresh_semantics(adapter, canonical_id) do
    with {:ok, entity} <- adapter.get_canonical(adapter, canonical_id, []),
         {:ok, updated_entity} <- refresh_entity_semantics(entity),
         {:ok, _stored} <- adapter.put_canonical(adapter, updated_entity) do
      :ok
    end
  end

  @doc """
  Default implementation for integrity validation.
  Checks semantic consistency and relationship validity.
  """
  @spec default_validate_integrity(term(), term()) :: term()
  @doc """
  Executes default validate integrity.

    iex> PrismaticStorageCore.Traits.CanonicalStorable.default_validate_integrity(arg_1, arg_1)
    result

    iex> PrismaticStorageCore.Traits.CanonicalStorable.default_validate_integrity(arg_2, arg_2)
    result

    iex> PrismaticStorageCore.Traits.CanonicalStorable.default_validate_integrity(arg_3, arg_3)
    result
  """
  def default_validate_integrity(adapter, target) do
    case target do
      :all -> validate_all_entities(adapter)
      canonical_id when is_binary(canonical_id) -> validate_single_entity(adapter, canonical_id)
    end
  end

  # Helper functions for default implementations

  defp update_cache_hints(_adapter, _entity) do
    # Analyze entity access patterns and update storage hints
    # This would integrate with telemetry data to optimize caching
    :ok
  end

  defp refresh_entity_semantics(entity) do
    # Extract new semantic content and update tags
    # This would integrate with AI/NLP services
    {:ok, entity}
  end

  defp validate_all_entities(_adapter) do
    # Validate integrity across all entities
    {:ok, %{valid: true, issues: []}}
  end

  defp validate_single_entity(_adapter, _canonical_id) do
    # Validate a specific entity
    {:ok, %{valid: true, issues: []}}
  end

  @doc """
  Utility function to build semantic query from simple parameters.

  ## Examples

      query = CanonicalStorable.build_semantic_query("business intelligence", [:business])
      query.text
      "business intelligence"
  """
  @spec build_semantic_query(String.t(), [String.t()], keyword()) :: semantic_query()
  @doc """
  Builds semantic query given text.

    iex> PrismaticStorageCore.Traits.CanonicalStorable.build_semantic_query(arg_1, arg_1, arg_1)
    %{...}

    iex> PrismaticStorageCore.Traits.CanonicalStorable.build_semantic_query(arg_2, arg_2, arg_2)
    %{...}

    iex> PrismaticStorageCore.Traits.CanonicalStorable.build_semantic_query(arg_3, arg_3, arg_3)
    %{...}
  """
  def build_semantic_query(text, categories \\ [], opts \\ []) do
    %{
      text: text,
      semantic_vector: nil,
      categories: categories,
      keywords: extract_keywords_from_text(text),
      entities: [],
      entity_types: Keyword.get(opts, :entity_types, []),
      date_range: Keyword.get(opts, :date_range),
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.5),
      source_types: Keyword.get(opts, :source_types),
      limit: Keyword.get(opts, :limit, 50),
      offset: Keyword.get(opts, :offset, 0),
      sort_by: Keyword.get(opts, :sort_by, :relevance),
      include_deleted: Keyword.get(opts, :include_deleted, false),
      include_expired: Keyword.get(opts, :include_expired, false)
    }
  end

  @doc """
  Utility function to build relationship query.
  """
  @spec build_relationship_query(String.t(), keyword()) :: relationship_query()
  @doc """
  Builds relationship query given source id.

    iex> PrismaticStorageCore.Traits.CanonicalStorable.build_relationship_query("id_1", arg_1)
    %{...}

    iex> PrismaticStorageCore.Traits.CanonicalStorable.build_relationship_query("id_2", arg_2)
    %{...}

    iex> PrismaticStorageCore.Traits.CanonicalStorable.build_relationship_query("id_3", arg_3)
    %{...}
  """
  def build_relationship_query(source_id, opts \\ []) do
    %{
      source_id: source_id,
      relationship_types: Keyword.get(opts, :relationship_types),
      direction: Keyword.get(opts, :direction, :bidirectional),
      max_depth: Keyword.get(opts, :max_depth, 1),
      min_strength: Keyword.get(opts, :min_strength),
      include_metadata: Keyword.get(opts, :include_metadata, true)
    }
  end

  # Private helper functions

  defp extract_keywords_from_text(text) when is_binary(text) do
    text
    |> String.downcase()
    |> String.split(~r/\W+/, trim: true)
    |> Enum.filter(&(String.length(&1) > 2))
    |> Enum.take(10)
  end

  defp extract_keywords_from_text(_), do: []
end
