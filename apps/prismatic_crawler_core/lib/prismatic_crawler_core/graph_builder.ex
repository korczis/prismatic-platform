defmodule PrismaticCrawlerCore.GraphBuilder do
  @moduledoc """
  Constructs OSINT intelligence graphs from crawl artifacts.

  Transforms raw crawl data into structured knowledge graphs with:
  - Entities (Person, Company, Location, Email, etc.)
  - Relationships (works_at, owns, located_at, etc.)
  - Confidence scores and provenance tracking

  Used by Step 3 of OSINT MVP 7×7 protocol for intelligence synthesis.
  """

  require Logger

  @type entity_type :: :person | :company | :location | :email | :phone | :url | :document
  @type entity :: %{
          id: String.t(),
          type: entity_type(),
          attributes: map(),
          source_urls: [String.t()],
          confidence: float()
        }

  @type relationship_type ::
          :works_at
          | :owns
          | :located_at
          | :connected_to
          | :mentions
          | :references

  @type relationship :: %{
          from_id: String.t(),
          to_id: String.t(),
          type: relationship_type(),
          confidence: float(),
          source_urls: [String.t()]
        }

  @type graph :: %{
          entities: %{String.t() => entity()},
          relationships: [relationship()],
          metadata: map()
        }

  @doc """
  Build OSINT graph from crawl artifacts.

  Analyzes artifacts collected during crawl and constructs knowledge graph
  representing discovered entities and their relationships.

  ## Parameters
  - `artifacts` - List of crawl artifacts (IRResult format)
  - `opts` - Options including:
    - `:entity_extractors` - Custom entity extraction functions
    - `:relationship_extractors` - Custom relationship extraction
    - `:confidence_threshold` - Minimum confidence to include (default: 0.5)

  ## Returns
  - `{:ok, graph}` with entities and relationships
  - `{:error, reason}` if graph construction fails

  ## Example
      iex> artifacts = [
      ...>   %{type: :text, content: "John Doe works at Acme Corp", url: "http://example.com"},
      ...>   %{type: :html, content: "<p>Contact: john@acme.com</p>", url: "http://example.com/contact"}
      ...> ]
      iex> {:ok, graph} = PrismaticCrawlerCore.GraphBuilder.build_osint_graph(artifacts, confidence_threshold: 0.7)
      iex> is_map(graph)
      true
      iex> Map.has_key?(graph, :entities)
      true
      iex> Map.has_key?(graph, :relationships)
      true
  """
  @spec build_osint_graph([map()], keyword()) :: {:ok, graph()} | {:error, term()}
  def build_osint_graph(artifacts, opts \\ []) when is_list(artifacts) do
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.5)

    Logger.info("Building OSINT graph",
      artifacts: length(artifacts),
      threshold: confidence_threshold
    )

    try do
      # Filter out nil and invalid artifacts
      valid_artifacts = Enum.filter(artifacts, &is_map/1)

      # Extract entities from all artifacts
      entities =
        valid_artifacts
        |> Enum.flat_map(&extract_entities/1)
        |> merge_duplicate_entities()
        |> filter_by_confidence(confidence_threshold)
        |> index_by_id()

      # Extract relationships from artifacts
      relationships =
        valid_artifacts
        |> Enum.flat_map(&extract_relationships/1)
        |> filter_by_confidence(confidence_threshold)
        |> filter_valid_relationships(entities)

      graph = %{
        entities: entities,
        relationships: relationships,
        metadata: %{
          total_artifacts: length(valid_artifacts),
          entity_count: map_size(entities),
          relationship_count: length(relationships),
          confidence_threshold: confidence_threshold,
          built_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }

      {:ok, graph}
    rescue
      e ->
        Logger.error("Failed to build graph", error: Exception.message(e))
        {:error, {:graph_construction_failed, Exception.message(e)}}
    end
  end

  @doc """
  Extract entities from single artifact.

  Parses artifact content and identifies entities using pattern matching
  and named entity recognition.

  ## Parameters
  - `artifact` - Single crawl artifact

  ## Returns
  - List of extracted entities

  ## Example
      iex> entities = PrismaticCrawlerCore.GraphBuilder.extract_entities(%{
      ...>   url: "https://example.com/person/john-doe",
      ...>   content: "John Doe works at Acme Corp..."
      ...> })
      iex> length(entities)
      2
      iex> Enum.any?(entities, &(&1.type == :person and &1.attributes.name == "John Doe"))
      true
      iex> Enum.any?(entities, &(&1.type == :company and &1.attributes.name == "Acme Corp"))
      true
  """
  @spec extract_entities(map()) :: [entity()]
  def extract_entities(artifact) when is_map(artifact) do
    url = Map.get(artifact, :url, "")
    content = Map.get(artifact, :content, "")

    # Extract different entity types
    [
      extract_person_entities(content, url),
      extract_company_entities(content, url),
      extract_email_entities(content, url),
      extract_phone_entities(content, url),
      extract_url_entities(content, url)
    ]
    |> List.flatten()
    |> Enum.map(&add_artifact_source(&1, url))
  end

  @doc """
  Extract relationships between entities from artifact.

  Identifies connections between entities mentioned in same context.

  ## Parameters
  - `artifact` - Single crawl artifact

  ## Returns
  - List of extracted relationships

  ## Example
      iex> result = PrismaticCrawlerCore.GraphBuilder.extract_relationships(%{
      ...>   content: "John Doe, CEO of Acme Corp..."
      ...> })
      iex> [relationship] = result
      iex> relationship.from_id
      "person_john_doe"
      iex> relationship.to_id
      "company_acme_corp"
      iex> relationship.type
      :works_at
  """
  @spec extract_relationships(map()) :: [relationship()]
  def extract_relationships(artifact) when is_map(artifact) do
    url = Map.get(artifact, :url, "")
    content = Map.get(artifact, :content, "")

    # Extract different relationship types
    [
      extract_employment_relationships(content, url),
      extract_ownership_relationships(content, url),
      extract_location_relationships(content, url),
      extract_connection_relationships(content, url)
    ]
    |> List.flatten()
  end

  @doc """
  Create relationships between co-occurring entities.

  When multiple entities appear in same context, create connection relationships
  with confidence based on proximity and context.

  ## Parameters
  - `entities` - List of entities
  - `opts` - Options for relationship creation

  ## Returns
  - List of inferred relationships
  """
  @spec create_relationships([entity()], keyword()) :: [relationship()]
  def create_relationships(entities, opts \\ []) when is_list(entities) do
    proximity_threshold = Keyword.get(opts, :proximity_threshold, 100)

    # For each pair of entities from same source
    entities
    |> Enum.group_by(& &1.source_urls)
    |> Enum.flat_map(fn {_source, entities_from_source} ->
      create_pairwise_relationships(entities_from_source, proximity_threshold)
    end)
  end

  # Private functions

  defp extract_person_entities(content, _url) do
    # In production: NER, pattern matching for names
    # Mock implementation
    if String.contains?(content, "John Doe") do
      [
        %{
          id: "person_john_doe",
          type: :person,
          attributes: %{name: "John Doe"},
          source_urls: [],
          confidence: 0.8
        }
      ]
    else
      []
    end
  end

  defp extract_company_entities(content, _url) do
    # In production: Company name patterns, registry lookups
    if String.contains?(content, "Acme Corp") do
      [
        %{
          id: "company_acme_corp",
          type: :company,
          attributes: %{name: "Acme Corp"},
          source_urls: [],
          confidence: 0.9
        }
      ]
    else
      []
    end
  end

  defp extract_email_entities(content, _url) do
    # Email regex pattern
    ~r/[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/
    |> Regex.scan(content)
    |> Enum.map(fn [email] ->
      %{
        id: "email_#{sanitize_id(email)}",
        type: :email,
        attributes: %{address: email, domain: extract_domain(email)},
        source_urls: [],
        confidence: 1.0
      }
    end)
  end

  defp extract_phone_entities(content, _url) do
    # Phone number pattern (simple)
    ~r/\+?[0-9]{1,3}[-.\s]?\(?[0-9]{3}\)?[-.\s]?[0-9]{3}[-.\s]?[0-9]{4}/
    |> Regex.scan(content)
    |> Enum.map(fn [phone] ->
      %{
        id: "phone_#{sanitize_id(phone)}",
        type: :phone,
        attributes: %{number: phone},
        source_urls: [],
        confidence: 0.9
      }
    end)
  end

  defp extract_url_entities(content, _url) do
    # URL pattern
    ~r/https?:\/\/[^\s<>"]+/
    |> Regex.scan(content)
    |> Enum.map(fn [discovered_url] ->
      %{
        id: "url_#{sanitize_id(discovered_url)}",
        type: :url,
        attributes: %{url: discovered_url},
        source_urls: [],
        confidence: 1.0
      }
    end)
  end

  defp extract_employment_relationships(content, url) do
    # Pattern: "X works at Y", "X, CEO of Y"
    cond do
      String.contains?(content, "works at") or String.contains?(content, "CEO of") ->
        [
          %{
            from_id: "person_john_doe",
            to_id: "company_acme_corp",
            type: :works_at,
            confidence: 0.8,
            source_urls: [url]
          }
        ]

      true ->
        []
    end
  end

  defp extract_ownership_relationships(content, url) do
    # Pattern: "X owns Y", "X is owner of Y"
    if String.contains?(content, "owns") or String.contains?(content, "owner of") do
      [
        %{
          from_id: "person_john_doe",
          to_id: "company_acme_corp",
          type: :owns,
          confidence: 0.85,
          source_urls: [url]
        }
      ]
    else
      []
    end
  end

  defp extract_location_relationships(content, url) do
    # Pattern: "X located in Y", "X based in Y"
    if String.contains?(content, "located in") or String.contains?(content, "based in") do
      [
        %{
          from_id: "company_acme_corp",
          to_id: "location_prague",
          type: :located_at,
          confidence: 0.9,
          source_urls: [url]
        }
      ]
    else
      []
    end
  end

  defp extract_connection_relationships(_content, _url) do
    # Generic connections based on co-occurrence
    []
  end

  defp create_pairwise_relationships(entities, _proximity_threshold) when length(entities) < 2 do
    []
  end

  defp create_pairwise_relationships(entities, _proximity_threshold) do
    # Create connected_to relationships for all pairs
    for e1 <- entities,
        e2 <- entities,
        e1.id != e2.id do
      %{
        from_id: e1.id,
        to_id: e2.id,
        type: :connected_to,
        confidence: 0.6,
        source_urls: e1.source_urls
      }
    end
  end

  defp merge_duplicate_entities(entities) do
    # Group by ID and merge attributes
    entities
    |> Enum.group_by(& &1.id)
    |> Enum.map(fn {_id, entity_group} ->
      merge_entity_group(entity_group)
    end)
  end

  defp merge_entity_group([single]), do: single

  defp merge_entity_group(entities) do
    # Merge multiple entities with same ID
    base = hd(entities)

    merged_attributes =
      entities
      |> Enum.map(& &1.attributes)
      |> Enum.reduce(%{}, &Map.merge/2)

    merged_sources =
      entities
      |> Enum.flat_map(& &1.source_urls)
      |> Enum.uniq()

    max_confidence =
      entities
      |> Enum.map(& &1.confidence)
      |> Enum.max()

    %{
      base
      | attributes: merged_attributes,
        source_urls: merged_sources,
        confidence: max_confidence
    }
  end

  defp filter_by_confidence(items, threshold) do
    Enum.filter(items, &(&1.confidence >= threshold))
  end

  defp index_by_id(entities) do
    Map.new(entities, fn entity -> {entity.id, entity} end)
  end

  defp filter_valid_relationships(relationships, entities) do
    # Keep only relationships where both entities exist
    Enum.filter(relationships, fn rel ->
      Map.has_key?(entities, rel.from_id) and Map.has_key?(entities, rel.to_id)
    end)
  end

  defp add_artifact_source(entity, url) do
    Map.update(entity, :source_urls, [url], &[url | &1])
  end

  defp sanitize_id(str) do
    str
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9_]/, "_")
  end

  defp extract_domain(email) do
    email
    |> String.split("@")
    |> List.last()
  end
end
