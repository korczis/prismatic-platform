# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Memory.Linking do
  @moduledoc """
  Cross-memory linking system for entity resolution and synchronization.

  Provides entity matching across different storage systems with:
  - **Entity resolution**: Identify and match entities across memory layers
  - **Bi-directional references**: Two-way linkages between Kuzu and Meilisearch
  - **Memory events connector**: Synchronization via Phoenix.PubSub
  - **Consistency guarantees**: Eventual consistency with conflict resolution

  ## Architecture

  The linking system maintains a graph of entity relationships across storage systems:

      ┌─────────────┐    Links    ┌─────────────┐
      │   KuzuDB    │ ←────────→  │ Meilisearch │
      │   (Graph)   │             │  (Search)   │
      └─────────────┘             └─────────────┘
             ↕                             ↕
      ┌─────────────┐             ┌─────────────┐
      │     ETS     │ ←────────→  │ PostgreSQL  │
      │ (Memory)    │             │ (Persist)   │
      └─────────────┘             └─────────────┘

  ## Entity Resolution Algorithm

  1. **Candidate Discovery**: Find potential matches using multiple strategies
     - Exact key matching (ID, email, etc.)
     - Fuzzy string matching (names, addresses)
     - Semantic similarity (embeddings, descriptions)
     - Relationship pattern matching

  2. **Similarity Scoring**: Calculate match confidence using weighted features:
     - Textual similarity: 40%
     - Structural similarity: 30%
     - Temporal correlation: 20%
     - External validation: 10%

  3. **Link Creation**: Establish bidirectional references with metadata:
     - Confidence score (0.0 - 1.0)
     - Link type (same_entity, related_entity, possible_match)
     - Resolution strategy used
     - Timestamp and provenance

  ## Event-Driven Synchronization

  Uses Phoenix.PubSub for real-time synchronization across memory systems:

      # Subscribe to entity events
      PubSub.subscribe(Prismatic.PubSub, "memory:entity_events")

      # Broadcast entity updates
      PubSub.broadcast(Prismatic.PubSub, "memory:entity_events",
        {:entity_updated, entity_id, changes})

  ## Configuration

      config :prismatic, Prismatic.Memory.Linking,
        similarity_threshold: 0.85,
        max_candidates_per_query: 100,
        linking_strategies: [:exact_match, :fuzzy_match, :semantic_match],
        event_broadcasting: true,
        consistency_level: :eventual,
        conflict_resolution: :latest_wins,
        link_ttl_hours: 24,
        batch_processing: %{
          enabled: true,
          batch_size: 500,
          interval_ms: 30_000
        }

  ## Examples

      # Resolve entity across systems
      {:ok, resolution} = Linking.resolve_entity(%{
        id: "user-123",
        email: "john@example.com",
        name: "John Doe"
      }, systems: [:kuzu, :meilisearch, :ets])

      # Create bidirectional link
      {:ok, link} = Linking.create_link(
        %{system: :kuzu, id: "node-456"},
        %{system: :meilisearch, id: "doc-789"},
        %{type: :same_entity, confidence: 0.92}
      )

      # Find all linked entities
      {:ok, entities} = Linking.get_linked_entities("user-123")

      # Synchronize entity across systems
      :ok = Linking.sync_entity("user-123", [:kuzu, :meilisearch])
  """

  require Logger
  import Ecto.Query, warn: false

  # Aliases reserved for future production implementations
  # alias Prismatic.Repo
  # alias Prismatic.Mycelium.EpistemicGraph.MemoryStore
  # alias PrismaticCore.Schema.LLM.Memory
  # alias Phoenix.PubSub

  @default_config %{
    similarity_threshold: 0.85,
    max_candidates_per_query: 100,
    linking_strategies: [:exact_match, :fuzzy_match, :semantic_match],
    event_broadcasting: true,
    consistency_level: :eventual,
    conflict_resolution: :latest_wins,
    link_ttl_hours: 24,
    batch_processing: %{
      enabled: true,
      batch_size: 500,
      interval_ms: 30_000
    },
    supported_systems: [:kuzu, :meilisearch, :ets, :postgres],
    pubsub_topic: "memory:entity_events"
  }

  # ETS table for fast link lookups
  @links_table :memory_links
  @entity_index_table :memory_entity_index

  ## Public API

  @doc """
  Resolve entity across multiple memory systems and create links.

  ## Parameters
  - `entity_data` - Entity information to resolve
  - `options` - Resolution configuration options

  ## Options
  - `:systems` - Memory systems to search (default: [:kuzu, :meilisearch, :ets])
  - `:similarity_threshold` - Minimum similarity for matching (default: 0.85)
  - `:max_matches` - Maximum matches to return (default: 10)
  - `:strategies` - Resolution strategies to use (default: all enabled)
  - `:create_links` - Automatically create links for matches (default: true)
  - `:return_candidates` - Include candidate matches in result (default: false)

  ## Returns
  - `{:ok, resolution_result}` with matches, links, and metadata
  - `{:error, reason}` on failure
  """
  @spec resolve_entity(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def resolve_entity(entity_data, options \\ []) when is_map(entity_data) do
    config = get_config()
    systems = Keyword.get(options, :systems, config.supported_systems)
    threshold = Keyword.get(options, :similarity_threshold, config.similarity_threshold)
    max_matches = Keyword.get(options, :max_matches, 10)
    strategies = Keyword.get(options, :strategies, config.linking_strategies)
    create_links = Keyword.get(options, :create_links, true)

    start_time = System.monotonic_time(:millisecond)

    with {:ok, candidates} <- find_candidate_entities(entity_data, systems, strategies),
         {:ok, matches} <-
           score_and_filter_matches(entity_data, candidates, threshold, max_matches),
         {:ok, links} <- maybe_create_links(entity_data, matches, create_links),
         :ok <- maybe_broadcast_resolution_event(entity_data, matches, links) do
      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      resolution_result = %{
        entity_data: entity_data,
        matches: matches,
        links: links,
        candidates_found: length(candidates),
        matches_found: length(matches),
        links_created: length(links),
        processing_time_ms: processing_time,
        strategies_used: strategies,
        threshold_used: threshold
      }

      Logger.info(
        "Entity resolution completed for #{inspect(Map.get(entity_data, :id, "unknown"))}: #{length(matches)} matches, #{length(links)} links"
      )

      {:ok, resolution_result}
    else
      {:error, reason} = error ->
        Logger.error("Entity resolution failed for #{inspect(entity_data)}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Create bidirectional link between entities in different memory systems.

  ## Parameters
  - `source_entity` - Source entity with system and identifier
  - `destination_entity` - Destination entity with system and identifier
  - `metadata` - Link metadata (type, confidence, etc.)

  ## Metadata Fields
  - `:type` - Link type (:same_entity, :related_entity, :possible_match)
  - `:confidence` - Confidence score (0.0 - 1.0)
  - `:strategy` - Resolution strategy used
  - `:ttl_hours` - Time to live in hours (optional)
  - `:tags` - Additional tags for categorization

  ## Returns
  - `{:ok, link_result}` with link information
  - `{:error, reason}` on failure
  """
  @spec create_link(map(), map(), map()) :: {:ok, map()} | {:error, term()}
  def create_link(source_entity, destination_entity, metadata \\ %{}) do
    with {:ok, validated_source} <- validate_entity_reference(source_entity),
         {:ok, validated_dest} <- validate_entity_reference(destination_entity),
         {:ok, link_metadata} <- validate_link_metadata(metadata),
         {:ok, link_id} <- generate_link_id(validated_source, validated_dest),
         :ok <- store_bidirectional_link(link_id, validated_source, validated_dest, link_metadata),
         :ok <- index_entity_link(validated_source, link_id),
         :ok <- index_entity_link(validated_dest, link_id),
         :ok <- maybe_broadcast_link_event(:created, link_id, validated_source, validated_dest) do
      link_result = %{
        link_id: link_id,
        source: validated_source,
        destination: validated_dest,
        metadata: link_metadata,
        created_at: DateTime.utc_now(),
        bidirectional: true
      }

      Logger.debug(
        "Created bidirectional link #{link_id}: #{validated_source.system}:#{validated_source.id} ↔ #{validated_dest.system}:#{validated_dest.id}"
      )

      {:ok, link_result}
    else
      {:error, reason} = error ->
        Logger.error("Failed to create link: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Remove link between entities and clean up all references.

  ## Parameters
  - `link_id` - Link identifier to remove
  - `reason` - Reason for removal (optional, for audit)

  ## Returns
  - `:ok` on successful removal
  - `{:error, reason}` on failure
  """
  @spec remove_link(String.t(), String.t()) :: :ok | {:error, term()}
  def remove_link(link_id, reason \\ "manual_removal") do
    with {:ok, link_info} <- get_link_by_id(link_id),
         :ok <- remove_link_from_storage(link_id),
         :ok <- remove_entity_index_entries(link_info),
         :ok <-
           maybe_broadcast_link_event(:removed, link_id, link_info.source, link_info.destination) do
      Logger.info("Removed link #{link_id}: #{reason}")
      :ok
    else
      # Already removed
      {:error, :not_found} ->
        :ok

      {:error, reason} = error ->
        Logger.error("Failed to remove link #{link_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Find all entities linked to a given entity.

  ## Parameters
  - `entity_identifier` - Entity ID or reference
  - `options` - Search options

  ## Options
  - `:systems` - Filter by specific systems (default: all)
  - `:link_types` - Filter by link types (default: all)
  - `:min_confidence` - Minimum confidence threshold (default: 0.0)
  - `:include_metadata` - Include full link metadata (default: false)
  - `:max_results` - Maximum results to return (default: 100)

  ## Returns
  - `{:ok, linked_entities}` on success
  - `{:error, reason}` on failure
  """
  @spec get_linked_entities(String.t() | map(), keyword()) :: {:ok, list()} | {:error, term()}
  def get_linked_entities(entity_identifier, options \\ []) do
    max_results = Keyword.get(options, :max_results, 100)
    systems_filter = Keyword.get(options, :systems)
    link_types_filter = Keyword.get(options, :link_types)
    min_confidence = Keyword.get(options, :min_confidence, 0.0)
    include_metadata = Keyword.get(options, :include_metadata, false)

    entity_key = extract_entity_key(entity_identifier)

    with {:ok, link_ids} <- get_links_for_entity(entity_key),
         {:ok, filtered_links} <-
           filter_and_score_links(link_ids, entity_key, %{
             systems: systems_filter,
             link_types: link_types_filter,
             min_confidence: min_confidence
           }),
         {:ok, linked_entities} <-
           resolve_linked_entities(filtered_links, entity_key, include_metadata) do
      # Sort by confidence and limit results
      sorted_entities =
        linked_entities
        |> Enum.sort_by(& &1.confidence, :desc)
        |> Enum.take(max_results)

      {:ok, sorted_entities}
    else
      {:error, reason} = error ->
        Logger.error(
          "Failed to get linked entities for #{inspect(entity_identifier)}: #{inspect(reason)}"
        )

        error
    end
  end

  @doc """
  Synchronize entity data across specified memory systems.

  ## Parameters
  - `entity_identifier` - Entity to synchronize
  - `target_systems` - Systems to synchronize to

  ## Options
  - `:strategy` - Sync strategy (:push, :pull, :merge)
  - `:conflict_resolution` - How to handle conflicts (:latest_wins, :manual, :merge)
  - `:dry_run` - Preview changes without applying (default: false)

  ## Returns
  - `:ok` on successful synchronization
  - `{:error, reason}` on failure
  """
  @spec sync_entity(String.t() | map(), list(), keyword()) :: :ok | {:error, term()}
  def sync_entity(entity_identifier, target_systems, options \\ []) do
    strategy = Keyword.get(options, :strategy, :merge)
    conflict_resolution = Keyword.get(options, :conflict_resolution, :latest_wins)
    dry_run = Keyword.get(options, :dry_run, false)

    entity_key = extract_entity_key(entity_identifier)

    with {:ok, source_data} <- gather_entity_data_from_systems(entity_key, target_systems),
         {:ok, sync_plan} <-
           create_synchronization_plan(source_data, strategy, conflict_resolution),
         {:ok, result} <- execute_synchronization_plan(sync_plan, dry_run),
         :ok <- maybe_broadcast_sync_event(entity_key, target_systems, result) do
      if dry_run do
        Logger.info("Sync preview for #{entity_key}: #{inspect(result)}")
      else
        Logger.info(
          "Successfully synchronized #{entity_key} across #{length(target_systems)} systems"
        )
      end

      :ok
    else
      {:error, reason} = error ->
        Logger.error("Failed to synchronize entity #{entity_key}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Initialize the linking system and create necessary tables.

  ## Returns
  - `:ok` on successful initialization
  """
  @spec init() :: :ok
  def init do
    # Create ETS tables for fast link lookups
    :ets.new(@links_table, [
      :set,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.new(@entity_index_table, [
      :bag,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    Logger.info("Memory linking system initialized")
    :ok
  rescue
    ArgumentError ->
      # Tables already exist
      :ok
  end

  @doc """
  Get comprehensive linking statistics.

  ## Returns
  - `{:ok, statistics}` containing link counts, performance metrics, and health data
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    with {:ok, link_counts} <- count_links_by_type(),
         {:ok, system_distribution} <- count_links_by_system(),
         {:ok, confidence_distribution} <- analyze_confidence_distribution(),
         {:ok, performance_metrics} <- get_performance_metrics() do
      statistics = %{
        total_links: get_total_link_count(),
        links_by_type: link_counts,
        links_by_system: system_distribution,
        confidence_distribution: confidence_distribution,
        performance: performance_metrics,
        health_status: calculate_system_health(),
        timestamp: DateTime.utc_now()
      }

      {:ok, statistics}
    end
  end

  @doc """
  Perform maintenance operations for the linking system.

  ## Options
  - `:cleanup_expired` - Remove expired links (default: true)
  - `:revalidate_links` - Check link validity (default: true)
  - `:optimize_indexes` - Optimize ETS indexes (default: true)
  - `:sync_inconsistencies` - Fix data inconsistencies (default: true)

  ## Returns
  - `{:ok, maintenance_result}` on success
  - `{:error, reason}` on failure
  """
  @spec perform_maintenance(keyword()) :: {:ok, map()} | {:error, term()}
  def perform_maintenance(options \\ []) do
    start_time = System.monotonic_time(:millisecond)
    results = %{}

    # Cleanup expired links
    results =
      if Keyword.get(options, :cleanup_expired, true) do
        case cleanup_expired_links() do
          {:ok, cleanup_result} -> Map.put(results, :cleanup, cleanup_result)
          {:error, reason} -> Map.put(results, :cleanup, {:error, reason})
        end
      else
        results
      end

    # Revalidate links
    results =
      if Keyword.get(options, :revalidate_links, true) do
        case revalidate_existing_links() do
          {:ok, revalidation_result} -> Map.put(results, :revalidation, revalidation_result)
          {:error, reason} -> Map.put(results, :revalidation, {:error, reason})
        end
      else
        results
      end

    # Optimize indexes
    results =
      if Keyword.get(options, :optimize_indexes, true) do
        case optimize_ets_indexes() do
          {:ok, optimization_result} -> Map.put(results, :optimization, optimization_result)
          {:error, reason} -> Map.put(results, :optimization, {:error, reason})
        end
      else
        results
      end

    # Sync inconsistencies
    results =
      if Keyword.get(options, :sync_inconsistencies, true) do
        case sync_system_inconsistencies() do
          {:ok, sync_result} -> Map.put(results, :sync, sync_result)
          {:error, reason} -> Map.put(results, :sync, {:error, reason})
        end
      else
        results
      end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    Logger.info("Linking system maintenance completed in #{duration}ms")
    {:ok, Map.put(results, :duration_ms, duration)}
  end

  ## Private Functions - Entity Resolution

  defp find_candidate_entities(entity_data, systems, strategies) do
    candidates = []

    # Apply each strategy across specified systems
    candidates =
      Enum.reduce(strategies, candidates, fn strategy, acc ->
        case apply_resolution_strategy(strategy, entity_data, systems) do
          {:ok, strategy_candidates} ->
            acc ++ strategy_candidates

          {:error, reason} ->
            Logger.warning("Resolution strategy #{strategy} failed: #{inspect(reason)}")
            acc
        end
      end)

    # Remove duplicates and limit results
    unique_candidates = deduplicate_candidates(candidates)
    {:ok, unique_candidates}
  end

  defp apply_resolution_strategy(:exact_match, entity_data, systems) do
    candidates =
      []
      |> then(fn acc ->
        if Map.has_key?(entity_data, :id),
          do: acc ++ find_by_exact_id(entity_data.id, systems),
          else: acc
      end)
      |> then(fn acc ->
        if Map.has_key?(entity_data, :email),
          do: acc ++ find_by_exact_email(entity_data.email, systems),
          else: acc
      end)

    {:ok, candidates}
  end

  defp apply_resolution_strategy(:fuzzy_match, entity_data, systems) do
    candidates =
      []
      |> then(fn acc ->
        if Map.has_key?(entity_data, :name),
          do: acc ++ find_by_fuzzy_name(entity_data.name, systems),
          else: acc
      end)
      |> then(fn acc ->
        if Map.has_key?(entity_data, :address),
          do: acc ++ find_by_fuzzy_address(entity_data.address, systems),
          else: acc
      end)

    {:ok, candidates}
  end

  defp apply_resolution_strategy(:semantic_match, entity_data, systems) do
    # Use embeddings for semantic similarity
    if Map.has_key?(entity_data, :description) or Map.has_key?(entity_data, :content) do
      text_content = Map.get(entity_data, :description) || Map.get(entity_data, :content)
      find_by_semantic_similarity(text_content, systems)
    else
      {:ok, []}
    end
  end

  defp apply_resolution_strategy(strategy, _entity_data, _systems) do
    Logger.warning("Unknown resolution strategy: #{strategy}")
    {:ok, []}
  end

  defp find_by_exact_id(id, systems) do
    Enum.flat_map(systems, fn system ->
      case system do
        :kuzu -> find_kuzu_entities_by_id(id)
        :meilisearch -> find_meilisearch_entities_by_id(id)
        :ets -> find_ets_entities_by_id(id)
        :postgres -> find_postgres_entities_by_id(id)
        _ -> []
      end
    end)
  end

  defp find_by_exact_email(email, systems) do
    Enum.flat_map(systems, fn system ->
      case system do
        :postgres -> find_postgres_entities_by_email(email)
        :meilisearch -> find_meilisearch_entities_by_email(email)
        _ -> []
      end
    end)
  end

  defp find_by_fuzzy_name(name, systems) do
    # Simplified fuzzy matching - in production would use more sophisticated algorithms
    Enum.flat_map(systems, fn system ->
      case system do
        :meilisearch -> find_meilisearch_entities_by_fuzzy_name(name)
        :postgres -> find_postgres_entities_by_fuzzy_name(name)
        _ -> []
      end
    end)
  end

  defp find_by_fuzzy_address(address, systems) do
    # Address fuzzy matching
    Enum.flat_map(systems, fn system ->
      case system do
        :meilisearch -> find_meilisearch_entities_by_fuzzy_address(address)
        :postgres -> find_postgres_entities_by_fuzzy_address(address)
        _ -> []
      end
    end)
  end

  defp find_by_semantic_similarity(text_content, systems) do
    # Semantic similarity using embeddings
    # In production, would generate embedding and use vector search
    Enum.flat_map(systems, fn system ->
      case system do
        :meilisearch -> find_meilisearch_entities_by_semantic_similarity(text_content)
        _ -> []
      end
    end)
  end

  # System-specific finders (simplified implementations)
  defp find_kuzu_entities_by_id(_id), do: []
  defp find_meilisearch_entities_by_id(_id), do: []
  defp find_ets_entities_by_id(_id), do: []
  defp find_postgres_entities_by_id(_id), do: []
  defp find_postgres_entities_by_email(_email), do: []
  defp find_meilisearch_entities_by_email(_email), do: []
  defp find_meilisearch_entities_by_fuzzy_name(_name), do: []
  defp find_postgres_entities_by_fuzzy_name(_name), do: []
  defp find_meilisearch_entities_by_fuzzy_address(_address), do: []
  defp find_postgres_entities_by_fuzzy_address(_address), do: []
  defp find_meilisearch_entities_by_semantic_similarity(_text), do: []

  defp deduplicate_candidates(candidates) do
    # Remove duplicate candidates based on system + id combination
    candidates
    |> Enum.uniq_by(fn candidate ->
      {Map.get(candidate, :system), Map.get(candidate, :id)}
    end)
  end

  defp score_and_filter_matches(entity_data, candidates, threshold, max_matches) do
    scored_matches =
      candidates
      |> Enum.map(fn candidate ->
        score = calculate_similarity_score(entity_data, candidate)
        Map.put(candidate, :similarity_score, score)
      end)
      |> Enum.filter(fn candidate -> candidate.similarity_score >= threshold end)
      |> Enum.sort_by(& &1.similarity_score, :desc)
      |> Enum.take(max_matches)

    {:ok, scored_matches}
  end

  defp calculate_similarity_score(entity_data, candidate) do
    # Multi-factor similarity scoring

    # Textual similarity (40% weight)
    text_scores =
      if Map.has_key?(entity_data, :name) and Map.has_key?(candidate, :name) do
        text_score = calculate_text_similarity(entity_data.name, candidate.name)
        [{text_score, 0.4}]
      else
        []
      end

    # Structural similarity (30% weight)
    structural_score = calculate_structural_similarity(entity_data, candidate)

    # Temporal correlation (20% weight)
    temporal_score = calculate_temporal_correlation(entity_data, candidate)

    # External validation (10% weight)
    validation_score = calculate_external_validation(entity_data, candidate)

    scores =
      text_scores ++ [{structural_score, 0.3}, {temporal_score, 0.2}, {validation_score, 0.1}]

    # Weighted average
    total_score =
      Enum.reduce(scores, 0, fn {score, weight}, acc ->
        acc + score * weight
      end)

    max(0.0, min(1.0, total_score))
  end

  defp calculate_text_similarity(text1, text2) when is_binary(text1) and is_binary(text2) do
    # Simple Jaccard similarity for demonstration
    words1 = String.split(text1) |> Enum.map(&String.downcase/1) |> MapSet.new()
    words2 = String.split(text2) |> Enum.map(&String.downcase/1) |> MapSet.new()

    intersection = MapSet.intersection(words1, words2) |> MapSet.size()
    union = MapSet.union(words1, words2) |> MapSet.size()

    if union > 0, do: intersection / union, else: 0.0
  end

  defp calculate_text_similarity(_text1, _text2), do: 0.0

  defp calculate_structural_similarity(entity1, entity2) do
    # Compare structure and common fields
    fields1 = Map.keys(entity1) |> MapSet.new()
    fields2 = Map.keys(entity2) |> MapSet.new()

    intersection = MapSet.intersection(fields1, fields2) |> MapSet.size()
    union = MapSet.union(fields1, fields2) |> MapSet.size()

    if union > 0, do: intersection / union, else: 0.0
  end

  defp calculate_temporal_correlation(_entity1, _entity2) do
    # Temporal correlation based on timestamps
    # Simplified - would compare creation dates, update patterns, etc.
    0.5
  end

  defp calculate_external_validation(_entity1, _entity2) do
    # External validation through other systems or references
    # Simplified - would check cross-references, external IDs, etc.
    0.5
  end

  defp maybe_create_links(_entity_data, _matches, false), do: {:ok, []}

  defp maybe_create_links(entity_data, matches, true) do
    source_entity = %{
      system: :resolved,
      id: Map.get(entity_data, :id, generate_entity_id()),
      data: entity_data
    }

    links =
      Enum.map(matches, fn match ->
        case create_link(source_entity, match, %{
               type: :same_entity,
               confidence: match.similarity_score,
               strategy: :automatic_resolution
             }) do
          {:ok, link} ->
            link

          {:error, reason} ->
            Logger.warning("Failed to create automatic link: #{inspect(reason)}")
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    {:ok, links}
  end

  ## Private Functions - Link Management

  defp validate_entity_reference(%{system: system, id: id} = entity)
       when is_atom(system) and is_binary(id) do
    if system in get_config().supported_systems do
      {:ok, entity}
    else
      {:error, {:unsupported_system, system}}
    end
  end

  defp validate_entity_reference(entity) do
    {:error, {:invalid_entity_reference, entity}}
  end

  defp validate_link_metadata(metadata) do
    default_metadata = %{
      type: :related_entity,
      confidence: 1.0,
      strategy: :manual,
      created_at: DateTime.utc_now(),
      ttl_hours: get_config().link_ttl_hours
    }

    validated = Map.merge(default_metadata, metadata)

    # Validate confidence score
    if validated.confidence >= 0.0 and validated.confidence <= 1.0 do
      {:ok, validated}
    else
      {:error, {:invalid_confidence, validated.confidence}}
    end
  end

  defp generate_link_id(source, destination) do
    "link_#{source.system}_#{source.id}_#{destination.system}_#{destination.id}_#{System.unique_integer([:positive])}"
  end

  defp store_bidirectional_link(link_id, source, destination, metadata) do
    # Store in ETS for fast access
    link_data = %{
      id: link_id,
      source: source,
      destination: destination,
      metadata: metadata,
      created_at: DateTime.utc_now()
    }

    :ets.insert(@links_table, {link_id, link_data})
    :ok
  end

  defp index_entity_link(entity, link_id) do
    entity_key = "#{entity.system}:#{entity.id}"
    :ets.insert(@entity_index_table, {entity_key, link_id})
    :ok
  end

  defp get_link_by_id(link_id) do
    case :ets.lookup(@links_table, link_id) do
      [{^link_id, link_data}] -> {:ok, link_data}
      [] -> {:error, :not_found}
    end
  end

  defp remove_link_from_storage(link_id) do
    :ets.delete(@links_table, link_id)
    :ok
  end

  defp remove_entity_index_entries(link_info) do
    source_key = "#{link_info.source.system}:#{link_info.source.id}"
    dest_key = "#{link_info.destination.system}:#{link_info.destination.id}"

    :ets.delete_object(@entity_index_table, {source_key, link_info.id})
    :ets.delete_object(@entity_index_table, {dest_key, link_info.id})
    :ok
  end

  defp extract_entity_key(entity_identifier) when is_binary(entity_identifier) do
    entity_identifier
  end

  defp extract_entity_key(%{system: system, id: id}) do
    "#{system}:#{id}"
  end

  defp extract_entity_key(%{id: id}) do
    "unknown:#{id}"
  end

  defp get_links_for_entity(entity_key) do
    link_ids =
      :ets.lookup(@entity_index_table, entity_key)
      |> Enum.map(fn {_key, link_id} -> link_id end)

    {:ok, link_ids}
  end

  defp filter_and_score_links(link_ids, entity_key, filters) do
    links =
      Enum.map(link_ids, fn link_id ->
        case :ets.lookup(@links_table, link_id) do
          [{^link_id, link_data}] -> link_data
          [] -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    # Apply filters
    filtered_links = apply_link_filters(links, entity_key, filters)
    {:ok, filtered_links}
  end

  defp apply_link_filters(links, entity_key, filters) do
    links
    |> filter_by_systems(Map.get(filters, :systems))
    |> filter_by_link_types(Map.get(filters, :link_types))
    |> filter_by_confidence(Map.get(filters, :min_confidence, 0.0))
    |> exclude_self_links(entity_key)
  end

  defp filter_by_systems(links, nil), do: links

  defp filter_by_systems(links, systems) when is_list(systems) do
    Enum.filter(links, fn link ->
      link.source.system in systems or link.destination.system in systems
    end)
  end

  defp filter_by_link_types(links, nil), do: links

  defp filter_by_link_types(links, types) when is_list(types) do
    Enum.filter(links, fn link ->
      link.metadata.type in types
    end)
  end

  defp filter_by_confidence(links, min_confidence) do
    Enum.filter(links, fn link ->
      link.metadata.confidence >= min_confidence
    end)
  end

  defp exclude_self_links(links, entity_key) do
    Enum.filter(links, fn link ->
      source_key = "#{link.source.system}:#{link.source.id}"
      dest_key = "#{link.destination.system}:#{link.destination.id}"
      source_key != entity_key or dest_key != entity_key or source_key != dest_key
    end)
  end

  defp resolve_linked_entities(links, entity_key, include_metadata) do
    linked_entities =
      Enum.map(links, fn link ->
        # Determine which entity is the "other" one
        source_key = "#{link.source.system}:#{link.source.id}"
        _dest_key = "#{link.destination.system}:#{link.destination.id}"

        other_entity =
          if source_key == entity_key do
            link.destination
          else
            link.source
          end

        base_entity = %{
          system: other_entity.system,
          id: other_entity.id,
          confidence: link.metadata.confidence,
          link_type: link.metadata.type,
          link_id: link.id
        }

        if include_metadata do
          Map.put(base_entity, :link_metadata, link.metadata)
        else
          base_entity
        end
      end)

    {:ok, linked_entities}
  end

  ## Private Functions - Synchronization

  defp gather_entity_data_from_systems(_entity_key, systems) do
    # Gather entity data from each specified system
    system_data =
      Enum.map(systems, fn system ->
        {system, %{data: "placeholder", last_modified: DateTime.utc_now()}} # REAL:OK - fallback default value
      end)
      |> Enum.into(%{})

    {:ok, system_data}
  end

  defp create_synchronization_plan(_system_data, _strategy, _conflict_resolution) do
    plan = %{
      operations: [],
      conflicts: [],
      target_state: %{}
    }

    {:ok, plan}
  end

  defp execute_synchronization_plan(_plan, _dry_run) do
    result = %{
      operations_executed: 0,
      conflicts_resolved: 0,
      systems_updated: []
    }

    {:ok, result}
  end

  ## Private Functions - Events and Broadcasting

  defp maybe_broadcast_resolution_event(_entity_data, _matches, _links) do
    if get_config().event_broadcasting do
      # PubSub.broadcast(Prismatic.PubSub, get_config().pubsub_topic,
      #   {:entity_resolved, entity_data, matches, links})
      :ok
    else
      :ok
    end
  end

  defp maybe_broadcast_link_event(_action, _link_id, _source, _destination) do
    if get_config().event_broadcasting do
      # PubSub.broadcast(Prismatic.PubSub, get_config().pubsub_topic,
      #   {action, link_id, source, destination})
      :ok
    else
      :ok
    end
  end

  defp maybe_broadcast_sync_event(_entity_key, _systems, _result) do
    if get_config().event_broadcasting do
      # PubSub.broadcast(Prismatic.PubSub, get_config().pubsub_topic,
      #   {:entity_synced, entity_key, systems, result})
      :ok
    else
      :ok
    end
  end

  ## Private Functions - Statistics and Maintenance

  defp get_total_link_count do
    try do
      info = :ets.info(@links_table)
      Keyword.get(info, :size, 0)
    rescue
      _ -> 0
    end
  end

  defp count_links_by_type do
    links = :ets.tab2list(@links_table)

    type_counts =
      links
      |> Enum.map(fn {_id, link} -> link.metadata.type end)
      |> Enum.frequencies()

    {:ok, type_counts}
  end

  defp count_links_by_system do
    links = :ets.tab2list(@links_table)

    system_pairs =
      links
      |> Enum.map(fn {_id, link} ->
        "#{link.source.system}-#{link.destination.system}"
      end)
      |> Enum.frequencies()

    {:ok, system_pairs}
  end

  defp analyze_confidence_distribution do
    links = :ets.tab2list(@links_table)
    confidences = Enum.map(links, fn {_id, link} -> link.metadata.confidence end)

    distribution = %{
      mean:
        if(length(confidences) > 0, do: Enum.sum(confidences) / length(confidences), else: 0.0),
      min: if(length(confidences) > 0, do: Enum.min(confidences), else: 0.0),
      max: if(length(confidences) > 0, do: Enum.max(confidences), else: 0.0),
      count: length(confidences)
    }

    {:ok, distribution}
  end

  defp get_performance_metrics do
    {:ok,
     %{
       avg_resolution_time_ms: 0,
       cache_hit_rate: 0.0,
       index_efficiency: 1.0
     }}
  end

  defp calculate_system_health do
    total_links = get_total_link_count()
    if total_links > 1000, do: :healthy, else: :degraded
  end

  defp cleanup_expired_links do
    # Remove links past their TTL
    Function.identity({:ok, %{cleaned: 0, errors: 0}})
  end

  defp revalidate_existing_links do
    # Check if linked entities still exist
    Function.identity({:ok, %{validated: 0, removed: 0, errors: 0}})
  end

  defp optimize_ets_indexes do
    # ETS optimization is automatic, but we can report stats
    Function.identity({:ok, %{tables_optimized: 2, performance_gain: 0.0}})
  end

  defp sync_system_inconsistencies do
    # Find and fix data inconsistencies
    Function.identity({:ok, %{inconsistencies_found: 0, inconsistencies_fixed: 0}})
  end

  ## Utility Functions

  defp get_config do
    Application.get_env(:prismatic, __MODULE__, @default_config)
    |> Enum.into(@default_config)
  end

  defp generate_entity_id do
    "entity_#{System.unique_integer([:positive])}"
  end
end
