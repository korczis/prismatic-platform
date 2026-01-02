defmodule PrismaticStorageCore.Canonical do
  @moduledoc """
  Canonical data structures for OSINT and crawler system.

  This module defines unified data schemas that can handle all types of crawled data
  including business information, OSINT intelligence, social profiles, etc.

  ## Design Principles

  - **Semantic Structure**: Structured for semantic search and AI processing
  - **Versioning**: Built-in support for data versioning and change tracking
  - **Multi-backend**: Compatible with ETS, PostgreSQL, and Meilisearch simultaneously
  - **Performance**: Optimized for fast refreshes, offloads, and high-performance queries
  - **Extensibility**: Schema evolution without breaking existing data

  ## Core Types

  All canonical data structures share common traits:
  - Unique identifiers with type information
  - Timestamps for creation, modification, and versions
  - Source attribution and confidence scoring
  - Relationship mapping capabilities
  - Semantic tagging for AI processing
  """

  @typedoc """
  Universal timestamp with timezone information for accurate temporal tracking.
  """
  @type timestamp :: %{
          utc: DateTime.t(),
          timezone: String.t(),
          precision: :second | :millisecond | :microsecond
        }

  @typedoc """
  Source attribution for data provenance and confidence scoring.
  """
  @type source_attribution :: %{
          source_type: :crawler | :osint | :manual | :api | :enrichment,
          source_id: String.t(),
          source_url: String.t() | nil,
          confidence_score: float(),
          reliability_score: float(),
          collection_method: String.t(),
          timestamp: timestamp()
        }

  @typedoc """
  Semantic tags for AI processing and search optimization.
  """
  @type semantic_tags :: %{
          categories: [String.t()],
          keywords: [String.t()],
          entities: [String.t()],
          sentiment: :positive | :negative | :neutral | nil,
          topics: [String.t()],
          relevance_score: float()
        }

  @typedoc """
  Version information for change tracking and historical analysis.
  """
  @type version_info :: %{
          version: non_neg_integer(),
          previous_version: non_neg_integer() | nil,
          change_type: :create | :update | :delete | :merge,
          change_summary: String.t() | nil,
          changed_fields: [String.t()],
          timestamp: timestamp()
        }

  @typedoc """
  Relationship metadata for connecting canonical entities.
  """
  @type relationship_metadata :: %{
          relationship_type: String.t(),
          direction: :bidirectional | :outbound | :inbound,
          strength: float(),
          confidence: float(),
          context: String.t() | nil,
          discovered_at: timestamp()
        }

  @typedoc """
  Base canonical entity structure that all OSINT data types inherit.
  """
  @type base_canonical :: %{
          # Identity
          canonical_id: String.t(),
          canonical_type: String.t(),
          primary_key: String.t(),
          alternate_keys: [String.t()],

          # Temporal tracking
          created_at: timestamp(),
          updated_at: timestamp(),
          expires_at: timestamp() | nil,
          last_validated_at: timestamp() | nil,

          # Versioning
          version_info: version_info(),

          # Attribution
          sources: [source_attribution()],

          # Semantic processing
          semantic_tags: semantic_tags(),

          # Relationships
          relationships: %{String.t() => [relationship_metadata()]},

          # Storage optimization
          storage_hints: %{
            hot_data: boolean(),
            cache_ttl: non_neg_integer() | nil,
            search_priority: :high | :medium | :low,
            compression_level: :none | :light | :heavy
          },

          # Quality metrics
          quality_metrics: %{
            completeness: float(),
            accuracy: float(),
            freshness: float(),
            consistency: float()
          }
        }

  @doc """
  Generates a canonical ID for any entity type.

  ## Examples

      iex> id = PrismaticStorageCore.Canonical.generate_canonical_id("business", "123456789")
      iex> String.starts_with?(id, "canonical:business:")
      true

      iex> id = PrismaticStorageCore.Canonical.generate_canonical_id("email", "user@example.com")
      iex> String.starts_with?(id, "canonical:email:")
      true
  """
  @spec generate_canonical_id(String.t(), String.t()) :: String.t()
  def generate_canonical_id(entity_type, primary_key) do
    # Use content-based hashing for stable IDs
    hash =
      :crypto.hash(:sha256, primary_key) |> Base.encode16(case: :lower) |> String.slice(0, 16)

    "canonical:#{entity_type}:#{hash}"
  end

  @doc """
  Creates a new timestamp with current UTC time.
  """
  @spec new_timestamp(atom()) :: timestamp()
  @doc """
  Creates new timestamp.

    iex> PrismaticStorageCore.Canonical.new_timestamp(arg_1)
    %{...}

    iex> PrismaticStorageCore.Canonical.new_timestamp(arg_2)
    %{...}

    iex> PrismaticStorageCore.Canonical.new_timestamp(arg_3)
    %{...}
  """
  def new_timestamp(precision \\ :millisecond) do
    %{
      utc: DateTime.utc_now() |> DateTime.truncate(:second),
      timezone: "UTC",
      precision: precision
    }
  end

  @doc """
  Creates a new version info structure.
  """
  @spec new_version_info(non_neg_integer(), atom(), String.t() | nil, [String.t()]) ::
          version_info()
  def new_version_info(version, change_type, summary \\ nil, changed_fields \\ []) do
    %{
      version: version,
      previous_version: if(version > 1, do: version - 1, else: nil),
      change_type: change_type,
      change_summary: summary,
      changed_fields: changed_fields,
      timestamp: new_timestamp()
    }
  end

  @doc """
  Creates semantic tags from raw content.
  """
  @spec generate_semantic_tags(String.t(), [String.t()]) :: semantic_tags()
  @doc """
  Executes generate semantic tags.

    iex> PrismaticStorageCore.Canonical.generate_semantic_tags(arg_1, arg_1)
    result

    iex> PrismaticStorageCore.Canonical.generate_semantic_tags(arg_2, arg_2)
    result

    iex> PrismaticStorageCore.Canonical.generate_semantic_tags(arg_3, arg_3)
    result
  """
  def generate_semantic_tags(content, predefined_categories \\ []) do
    # This would integrate with AI/NLP services for real semantic analysis
    # For now, provide a basic structure
    %{
      categories: predefined_categories,
      keywords: extract_keywords(content),
      entities: [],
      sentiment: nil,
      topics: [],
      relevance_score: 1.0
    }
  end

  # Private helper functions

  @spec extract_keywords(term()) :: [String.t()]
  defp extract_keywords(content) when is_binary(content) do
    content
    |> String.downcase()
    |> String.split(~r/\W+/, trim: true)
    |> Enum.filter(&(String.length(&1) > 3))
    |> Enum.take(20)
  end

  defp extract_keywords(_), do: []
end
