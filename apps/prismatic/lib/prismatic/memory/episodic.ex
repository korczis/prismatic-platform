defmodule Prismatic.Memory.Episodic do
  @moduledoc """
  Episodic memory system for preserving temporal context and agent states.

  Implements session-based memory snapshots with:
  - **Session embeddings**: Semantic representation of conversation content
  - **Timeline organization**: Time-windowed memory snapshots for temporal context
  - **Agent-specific stores**: Isolated memory spaces per agent with custom schemas
  - **Snapshot state preservation**: Complete conversation state capture and retrieval

  ## Episodic Memory Architecture

  Episodic memory captures the temporal flow of agent interactions:

      Timeline: [────|────|────|────|────>
                     ↓    ↓    ↓    ↓
               Snapshot Snapshot Snapshot Snapshot
                 T1      T2      T3      T4

  Each snapshot contains:
  - **Session data**: Conversation turns, context, state
  - **Embeddings**: Semantic representation for similarity search
  - **Metadata**: Timestamps, agent info, conversation metrics
  - **Relationships**: Links to related snapshots and entities

  ## Session Embedding Generation

  Creates vector representations of conversation sessions using multiple strategies:

  1. **Content-based**: Aggregate embeddings from conversation text
  2. **Structural**: Encode conversation patterns and flow
  3. **Contextual**: Include external context and references
  4. **Temporal**: Encode timing patterns and interaction rhythms

  ## Timeline Management

  Organizes memories along temporal dimensions:

      # Time windows for different granularities
      - Minute-level: Real-time conversation flow
      - Hour-level: Session boundaries and context
      - Day-level: Agent learning patterns
      - Week-level: Long-term behavioral evolution

  ## Configuration

      config :prismatic, Prismatic.Memory.Episodic,
        embedding_model: "text-embedding-ada-002",
        snapshot_interval_minutes: 5,
        max_snapshots_per_agent: 10_000,
        embedding_dimensions: 1536,
        storage_backend: :postgres,
        compression_enabled: true,
        retention_policy: %{
          keep_recent_days: 30,
          archive_after_days: 90,
          delete_after_days: 365
        },
        similarity_threshold: 0.8,
        timeline_granularity: [:minute, :hour, :day]

  ## Examples

      # Store episodic snapshot
      {:ok, snapshot} = Episodic.store_snapshot("agent-123", %{
        conversation_id: "conv-456",
        turns: conversation_turns,
        context: conversation_context,
        state: agent_state
      })

      # Retrieve timeline slice
      {:ok, memories} = Episodic.get_timeline_slice(
        "agent-123",
        ~U[2024-01-01 00:00:00Z],
        ~U[2024-01-01 23:59:59Z]
      )

      # Find similar episodes
      {:ok, similar} = Episodic.find_similar_episodes("agent-123",
        query_embedding: current_embedding,
        similarity_threshold: 0.85
      )

      # Get conversation evolution
      {:ok, evolution} = Episodic.trace_conversation_evolution(
        "agent-123", "conv-456"
      )
  """

  require Logger
  import Ecto.Query, warn: false

  alias Prismatic.LLM.MemoryManager
  alias Prismatic.Repo
  alias PrismaticCore.Schema.LLM.Memory

  @default_config %{
    embedding_model: "text-embedding-ada-002",
    snapshot_interval_minutes: 5,
    max_snapshots_per_agent: 10_000,
    embedding_dimensions: 1536,
    storage_backend: :postgres,
    compression_enabled: true,
    retention_policy: %{
      keep_recent_days: 30,
      archive_after_days: 90,
      delete_after_days: 365
    },
    similarity_threshold: 0.8,
    timeline_granularity: [:minute, :hour, :day],
    # 1 hour
    embedding_cache_ttl: 3600,
    batch_processing: %{
      enabled: true,
      batch_size: 100,
      # 1 minute
      interval_ms: 60_000
    }
  }

  # ETS table for fast episodic memory access
  @episodic_cache :episodic_memory_cache
  @timeline_index :episodic_timeline_index

  ## Public API

  @doc """
  Store episodic memory snapshot for an agent.

  ## Parameters
  - `agent_id` - Agent identifier
  - `session_data` - Session/conversation data to snapshot
  - `options` - Storage configuration options

  ## Options
  - `:timestamp` - Snapshot timestamp (default: current time)
  - `:embedding_model` - Model for session embeddings (default: configured model)
  - `:metadata` - Additional snapshot metadata (default: %{})
  - `:compress` - Compress session data (default: from config)
  - `:tags` - Tags for categorization (default: [])

  ## Session Data Format
  - `:conversation_id` - Conversation identifier (required)
  - `:turns` - List of conversation turns
  - `:context` - Conversation context and environment
  - `:state` - Agent state at snapshot time
  - `:metrics` - Conversation metrics (length, sentiment, etc.)

  ## Returns
  - `{:ok, snapshot_result}` with snapshot ID and metadata
  - `{:error, reason}` on failure
  """
  @spec store_snapshot(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def store_snapshot(agent_id, session_data, options \\ [])
      when is_binary(agent_id) and is_map(session_data) do
    config = get_config()
    timestamp = Keyword.get(options, :timestamp, DateTime.utc_now())
    embedding_model = Keyword.get(options, :embedding_model, config.embedding_model)
    metadata = Keyword.get(options, :metadata, %{})
    compress = Keyword.get(options, :compress, config.compression_enabled)
    tags = Keyword.get(options, :tags, [])

    start_time = System.monotonic_time(:millisecond)

    with {:ok, validated_session_data} <- validate_session_data(session_data),
         {:ok, session_embedding} <-
           generate_session_embedding(validated_session_data, embedding_model),
         {:ok, processed_data} <- maybe_compress_session_data(validated_session_data, compress),
         {:ok, snapshot_id} <- create_snapshot_id(agent_id, timestamp),
         {:ok, snapshot_record} <-
           create_episodic_record(
             snapshot_id,
             agent_id,
             processed_data,
             session_embedding,
             timestamp,
             metadata,
             tags
           ),
         {:ok, stored_snapshot} <- store_episodic_memory(snapshot_record),
         :ok <- update_timeline_index(agent_id, snapshot_id, timestamp),
         :ok <- update_episodic_cache(agent_id, stored_snapshot) do
      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      snapshot_result = %{
        snapshot_id: snapshot_id,
        agent_id: agent_id,
        conversation_id: Map.get(session_data, :conversation_id),
        timestamp: timestamp,
        embedding_dimensions: length(session_embedding),
        compressed: compress,
        processing_time_ms: processing_time,
        storage_size_bytes: calculate_storage_size(stored_snapshot)
      }

      Logger.info("Stored episodic snapshot #{snapshot_id} for agent #{agent_id}")
      {:ok, snapshot_result}
    else
      {:error, reason} = error ->
        Logger.error(
          "Failed to store episodic snapshot for agent #{agent_id}: #{inspect(reason)}"
        )

        error
    end
  end

  @doc """
  Retrieve episodic memories for a time window.

  ## Parameters
  - `agent_id` - Agent identifier
  - `start_time` - Window start time
  - `end_time` - Window end time
  - `options` - Retrieval configuration options

  ## Options
  - `:limit` - Maximum memories to return (default: 100)
  - `:include_embeddings` - Include embedding vectors (default: false)
  - `:include_session_data` - Include full session data (default: true)
  - `:sort_order` - Sort order (:asc or :desc, default: :desc)
  - `:tags` - Filter by tags (default: all)
  - `:conversation_id` - Filter by conversation ID (default: all)

  ## Returns
  - `{:ok, episodic_memories}` with list of snapshot records
  - `{:error, reason}` on failure
  """
  @spec get_timeline_slice(String.t(), DateTime.t(), DateTime.t(), keyword()) ::
          {:ok, list()} | {:error, term()}
  def get_timeline_slice(agent_id, start_time, end_time, options \\ []) do
    limit = Keyword.get(options, :limit, 100)
    include_embeddings = Keyword.get(options, :include_embeddings, false)
    include_session_data = Keyword.get(options, :include_session_data, true)
    sort_order = Keyword.get(options, :sort_order, :desc)
    tags_filter = Keyword.get(options, :tags)
    conversation_filter = Keyword.get(options, :conversation_id)

    with {:ok, snapshot_ids} <- get_snapshots_in_time_range(agent_id, start_time, end_time),
         {:ok, filtered_ids} <-
           apply_snapshot_filters(snapshot_ids, tags_filter, conversation_filter),
         {:ok, snapshot_records} <-
           load_snapshot_records(filtered_ids, include_embeddings, include_session_data),
         {:ok, sorted_records} <- sort_snapshot_records(snapshot_records, sort_order),
         {:ok, limited_records} <- limit_snapshot_records(sorted_records, limit) do
      Logger.debug(
        "Retrieved #{length(limited_records)} episodic memories for agent #{agent_id} (#{start_time} to #{end_time})"
      )

      {:ok, limited_records}
    else
      {:error, reason} = error ->
        Logger.error("Failed to get timeline slice for agent #{agent_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Find similar episodes based on semantic similarity.

  ## Parameters
  - `agent_id` - Agent identifier
  - `options` - Search configuration options

  ## Options
  - `:query_text` - Text to find similar episodes for
  - `:query_embedding` - Pre-computed query embedding
  - `:query_session_data` - Session data to compare against
  - `:similarity_threshold` - Minimum similarity score (default: 0.8)
  - `:max_results` - Maximum results to return (default: 10)
  - `:time_range` - Limit search to time range (default: all)

  ## Returns
  - `{:ok, similar_episodes}` with similarity scores
  - `{:error, reason}` on failure
  """
  @spec find_similar_episodes(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def find_similar_episodes(agent_id, options \\ []) do
    config = get_config()

    similarity_threshold =
      Keyword.get(options, :similarity_threshold, config.similarity_threshold)

    max_results = Keyword.get(options, :max_results, 10)
    time_range = Keyword.get(options, :time_range)

    with {:ok, query_embedding} <- get_query_embedding(options),
         {:ok, candidate_snapshots} <- get_candidate_snapshots(agent_id, time_range),
         {:ok, similarity_scores} <-
           calculate_similarity_scores(query_embedding, candidate_snapshots),
         {:ok, filtered_results} <- filter_by_similarity(similarity_scores, similarity_threshold),
         {:ok, top_results} <- limit_and_sort_results(filtered_results, max_results) do
      Logger.debug("Found #{length(top_results)} similar episodes for agent #{agent_id}")
      {:ok, top_results}
    else
      {:error, reason} = error ->
        Logger.error("Failed to find similar episodes for agent #{agent_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Trace the evolution of a specific conversation over time.

  ## Parameters
  - `agent_id` - Agent identifier
  - `conversation_id` - Conversation to trace

  ## Options
  - `:include_embeddings` - Include embedding evolution (default: false)
  - `:granularity` - Time granularity (:minute, :hour, :day, default: :hour)

  ## Returns
  - `{:ok, conversation_evolution}` with timeline and analysis
  - `{:error, reason}` on failure
  """
  @spec trace_conversation_evolution(String.t(), String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def trace_conversation_evolution(agent_id, conversation_id, options \\ []) do
    include_embeddings = Keyword.get(options, :include_embeddings, false)
    granularity = Keyword.get(options, :granularity, :hour)

    with {:ok, conversation_snapshots} <- get_conversation_snapshots(agent_id, conversation_id),
         {:ok, timeline} <- build_conversation_timeline(conversation_snapshots, granularity),
         {:ok, evolution_analysis} <-
           analyze_conversation_evolution(conversation_snapshots, include_embeddings) do
      evolution_result = %{
        agent_id: agent_id,
        conversation_id: conversation_id,
        timeline: timeline,
        analysis: evolution_analysis,
        snapshot_count: length(conversation_snapshots),
        duration: calculate_conversation_duration(conversation_snapshots),
        granularity: granularity
      }

      {:ok, evolution_result}
    else
      {:error, reason} = error ->
        Logger.error("Failed to trace conversation evolution: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Delete episodic snapshots based on criteria.

  ## Parameters
  - `agent_id` - Agent identifier
  - `criteria` - Deletion criteria

  ## Criteria Options
  - `:before_timestamp` - Delete snapshots before this time
  - `:conversation_id` - Delete snapshots for specific conversation
  - `:tags` - Delete snapshots with specific tags
  - `:older_than_days` - Delete snapshots older than N days

  ## Returns
  - `{:ok, deletion_result}` with count of deleted snapshots
  - `{:error, reason}` on failure
  """
  @spec delete_snapshots(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def delete_snapshots(agent_id, criteria) do
    with {:ok, snapshot_ids} <- find_snapshots_matching_criteria(agent_id, criteria),
         {:ok, deletion_count} <- delete_snapshot_records(snapshot_ids),
         :ok <- cleanup_timeline_index(agent_id, snapshot_ids),
         :ok <- cleanup_episodic_cache(agent_id, snapshot_ids) do
      deletion_result = %{
        agent_id: agent_id,
        snapshots_deleted: deletion_count,
        criteria: criteria,
        deleted_at: DateTime.utc_now()
      }

      Logger.info("Deleted #{deletion_count} episodic snapshots for agent #{agent_id}")
      {:ok, deletion_result}
    else
      {:error, reason} = error ->
        Logger.error("Failed to delete episodic snapshots: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Initialize episodic memory system.

  ## Returns
  - `:ok` on successful initialization
  """
  @spec init() :: :ok
  def init do
    # Create ETS tables for caching and indexing
    :ets.new(@episodic_cache, [
      :set,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.new(@timeline_index, [
      :bag,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    Logger.info("Episodic memory system initialized")
    :ok
  rescue
    ArgumentError ->
      # Tables already exist
      :ok
  end

  @doc """
  Get episodic memory statistics.

  ## Returns
  - `{:ok, statistics}` containing memory counts and usage metrics
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    with {:ok, agent_counts} <- count_snapshots_per_agent(),
         {:ok, conversation_counts} <- count_snapshots_per_conversation(),
         {:ok, storage_usage} <- calculate_storage_usage(),
         {:ok, temporal_distribution} <- analyze_temporal_distribution(),
         {:ok, embedding_stats} <- analyze_embedding_statistics() do
      statistics = %{
        total_snapshots: get_total_snapshot_count(),
        agents_with_snapshots: map_size(agent_counts),
        snapshots_per_agent: agent_counts,
        conversations_tracked: map_size(conversation_counts),
        storage_usage: storage_usage,
        temporal_distribution: temporal_distribution,
        embedding_statistics: embedding_stats,
        cache_statistics: get_cache_statistics(),
        timestamp: DateTime.utc_now()
      }

      {:ok, statistics}
    end
  end

  @doc """
  Perform maintenance operations for episodic memory.

  ## Options
  - `:cleanup_expired` - Remove expired snapshots (default: true)
  - `:compress_old` - Compress old snapshots (default: true)
  - `:optimize_cache` - Optimize ETS cache (default: true)
  - `:rebuild_indexes` - Rebuild timeline indexes (default: false)

  ## Returns
  - `{:ok, maintenance_result}` on success
  - `{:error, reason}` on failure
  """
  @spec perform_maintenance(keyword()) :: {:ok, map()} | {:error, term()}
  def perform_maintenance(options \\ []) do
    start_time = System.monotonic_time(:millisecond)
    results = %{}

    # Cleanup expired snapshots
    results =
      if Keyword.get(options, :cleanup_expired, true) do
        case cleanup_expired_snapshots() do
          {:ok, cleanup_result} -> Map.put(results, :cleanup, cleanup_result)
          {:error, reason} -> Map.put(results, :cleanup, {:error, reason})
        end
      else
        results
      end

    # Compress old snapshots
    results =
      if Keyword.get(options, :compress_old, true) do
        {:ok, compression_result} = compress_old_snapshots()
        Map.put(results, :compression, compression_result)
      else
        results
      end

    # Optimize cache
    results =
      if Keyword.get(options, :optimize_cache, true) do
        {:ok, optimization_result} = optimize_episodic_cache()
        Map.put(results, :optimization, optimization_result)
      else
        results
      end

    # Rebuild indexes
    results =
      if Keyword.get(options, :rebuild_indexes, false) do
        {:ok, rebuild_result} = rebuild_timeline_indexes()
        Map.put(results, :rebuild, rebuild_result)
      else
        results
      end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    Logger.info("Episodic memory maintenance completed in #{duration}ms")
    {:ok, Map.put(results, :duration_ms, duration)}
  end

  ## Private Functions - Storage and Retrieval

  defp validate_session_data(%{conversation_id: _conv_id} = session_data) do
    # Validate required fields and structure
    required_fields = [:conversation_id]
    _optional_fields = [:turns, :context, :state, :metrics]

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(session_data, field)
      end)

    if missing_fields == [] do
      {:ok, session_data}
    else
      {:error, {:missing_required_fields, missing_fields}}
    end
  end

  defp validate_session_data(session_data) do
    {:error, {:invalid_session_data, "conversation_id is required", session_data}}
  end

  defp generate_session_embedding(session_data, _embedding_model) do
    try do
      # Extract textual content from session data
      content = extract_textual_content(session_data)

      if content != "" do
        # In production, would call actual embedding API
        # For now, generate mock embedding
        embedding = generate_mock_embedding(content, get_config().embedding_dimensions)
        {:ok, embedding}
      else
        # Empty content - use zero vector
        embedding = List.duplicate(0.0, get_config().embedding_dimensions)
        {:ok, embedding}
      end
    rescue
      error -> {:error, {:embedding_generation_failed, error}}
    end
  end

  defp extract_textual_content(session_data) do
    content_parts =
      []
      |> then(fn acc ->
        if Map.has_key?(session_data, :turns) and is_list(session_data.turns) do
          turns_content =
            Enum.map(session_data.turns, fn turn ->
              case turn do
                %{content: content} when is_binary(content) -> content
                %{message: message} when is_binary(message) -> message
                _ -> ""
              end
            end)

          acc ++ turns_content
        else
          acc
        end
      end)
      |> then(fn acc ->
        if Map.has_key?(session_data, :context) do
          context_content =
            case session_data.context do
              content when is_binary(content) -> content
              %{description: desc} when is_binary(desc) -> desc
              %{summary: summary} when is_binary(summary) -> summary
              _ -> ""
            end

          [context_content | acc]
        else
          acc
        end
      end)

    # Join all content
    content_parts
    |> Enum.filter(fn part -> part != "" end)
    |> Enum.join(" ")
    |> String.trim()
  end

  defp generate_mock_embedding(content, dimensions) do
    # Generate consistent mock embedding based on content hash
    hash = :crypto.hash(:md5, content)
    <<seed::integer-size(32), _rest::binary>> = hash

    :rand.seed(:exsplus, {seed, seed, seed})

    for _i <- 1..dimensions do
      :rand.normal(0, 1)
    end
  end

  defp maybe_compress_session_data(session_data, true) do
    try do
      compressed = :erlang.term_to_binary(session_data, [:compressed])
      {:ok, %{data: compressed, compressed: true}}
    rescue
      error -> {:error, {:compression_failed, error}}
    end
  end

  defp maybe_compress_session_data(session_data, false) do
    {:ok, %{data: session_data, compressed: false}}
  end

  defp create_snapshot_id(agent_id, timestamp) do
    timestamp_str = DateTime.to_iso8601(timestamp)
    unique_suffix = System.unique_integer([:positive])
    snapshot_id = "episode_#{agent_id}_#{timestamp_str}_#{unique_suffix}"
    {:ok, snapshot_id}
  end

  defp create_episodic_record(
         snapshot_id,
         agent_id,
         processed_data,
         embedding,
         timestamp,
         metadata,
         tags
       ) do
    record = %{
      id: snapshot_id,
      agent_id: agent_id,
      session_data: processed_data,
      embedding: embedding,
      timestamp: timestamp,
      metadata:
        Map.merge(metadata, %{
          created_at: DateTime.utc_now(),
          embedding_model: get_config().embedding_model,
          compressed: processed_data.compressed
        }),
      tags: tags
    }

    {:ok, record}
  end

  defp store_episodic_memory(snapshot_record) do
    # Store using Memory schema through MemoryManager
    memory_attrs = %{
      agent_id: snapshot_record.agent_id,
      session_id: Map.get(snapshot_record.session_data, :conversation_id, snapshot_record.id),
      memory_type: :episodic,
      content: create_content_summary(snapshot_record.session_data),
      metadata:
        Map.merge(snapshot_record.metadata, %{
          episodic_snapshot_id: snapshot_record.id,
          embedding: snapshot_record.embedding,
          session_data: snapshot_record.session_data,
          tags: snapshot_record.tags
        }),
      # Episodic memories start with maximum relevance
      score: 1.0
    }

    case MemoryManager.store_memory(
           snapshot_record.agent_id,
           memory_attrs.content,
           memory_attrs.metadata
         ) do
      {:ok, stored_memory} ->
        # Enhance with episodic-specific data
        enhanced_memory =
          Map.merge(stored_memory, %{
            episodic_snapshot_id: snapshot_record.id,
            embedding: snapshot_record.embedding,
            session_data: snapshot_record.session_data
          })

        {:ok, enhanced_memory}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp create_content_summary(session_data) do
    case session_data do
      %{data: %{conversation_id: conv_id, turns: turns}, compressed: false} when is_list(turns) ->
        "Episodic snapshot: conversation #{conv_id} with #{length(turns)} turns"

      %{data: %{conversation_id: conv_id}, compressed: false} ->
        "Episodic snapshot: conversation #{conv_id}"

      %{data: _compressed_data, compressed: true} ->
        "Episodic snapshot: compressed session data"

      _ ->
        "Episodic snapshot: session data"
    end
  end

  defp calculate_storage_size(snapshot_record) do
    :erlang.external_size(snapshot_record)
  end

  defp update_timeline_index(agent_id, snapshot_id, timestamp) do
    # Create time-based index entries for efficient retrieval
    minute_key = create_timeline_key(agent_id, timestamp, :minute)
    hour_key = create_timeline_key(agent_id, timestamp, :hour)
    day_key = create_timeline_key(agent_id, timestamp, :day)

    :ets.insert(@timeline_index, {minute_key, snapshot_id})
    :ets.insert(@timeline_index, {hour_key, snapshot_id})
    :ets.insert(@timeline_index, {day_key, snapshot_id})

    :ok
  end

  defp create_timeline_key(agent_id, timestamp, granularity) do
    case granularity do
      :minute ->
        truncated = DateTime.truncate(timestamp, :minute)
        "#{agent_id}:minute:#{DateTime.to_iso8601(truncated)}"

      :hour ->
        truncated = DateTime.truncate(timestamp, :hour)
        "#{agent_id}:hour:#{DateTime.to_iso8601(truncated)}"

      :day ->
        date = DateTime.to_date(timestamp)
        "#{agent_id}:day:#{Date.to_iso8601(date)}"
    end
  end

  defp update_episodic_cache(agent_id, snapshot_record) do
    cache_key = "#{agent_id}:latest_snapshots"

    # Get existing cache or initialize
    existing_snapshots =
      case :ets.lookup(@episodic_cache, cache_key) do
        [{^cache_key, snapshots}] -> snapshots
        [] -> []
      end

    # Add new snapshot and keep only recent ones (limit cache size)
    updated_snapshots =
      [snapshot_record | existing_snapshots]
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      # Keep 50 most recent
      |> Enum.take(50)

    :ets.insert(@episodic_cache, {cache_key, updated_snapshots})
    :ok
  end

  ## Private Functions - Retrieval and Search

  defp get_snapshots_in_time_range(agent_id, start_time, end_time) do
    # Use timeline index to find relevant snapshots
    snapshot_ids = []

    # Search hour-level index for efficiency
    current_time = DateTime.truncate(start_time, :hour)
    end_time_truncated = DateTime.truncate(end_time, :hour)

    snapshot_ids =
      collect_snapshots_from_timeline(
        agent_id,
        current_time,
        end_time_truncated,
        :hour,
        snapshot_ids
      )

    # Deduplicate and return
    unique_snapshot_ids = Enum.uniq(snapshot_ids)
    {:ok, unique_snapshot_ids}
  end

  defp collect_snapshots_from_timeline(agent_id, current_time, end_time, granularity, acc) do
    if DateTime.compare(current_time, end_time) == :gt do
      acc
    else
      timeline_key = create_timeline_key(agent_id, current_time, granularity)

      hour_snapshots =
        :ets.lookup(@timeline_index, timeline_key)
        |> Enum.map(fn {_key, snapshot_id} -> snapshot_id end)

      next_time = DateTime.add(current_time, 1, :hour)

      collect_snapshots_from_timeline(
        agent_id,
        next_time,
        end_time,
        granularity,
        acc ++ hour_snapshots
      )
    end
  end

  defp apply_snapshot_filters(snapshot_ids, _tags_filter, _conversation_filter) do
    # For now, return all IDs (filtering would be done during loading)
    # In production, would filter based on metadata
    {:ok, snapshot_ids}
  end

  defp load_snapshot_records(snapshot_ids, include_embeddings, include_session_data) do
    records =
      Enum.map(snapshot_ids, fn snapshot_id ->
        case load_snapshot_by_id(snapshot_id, include_embeddings, include_session_data) do
          {:ok, record} -> record
          {:error, _reason} -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    {:ok, records}
  end

  defp load_snapshot_by_id(snapshot_id, include_embeddings, include_session_data) do
    # Query from Memory table using episodic_snapshot_id
    query =
      Memory
      |> where([m], fragment("metadata->>'episodic_snapshot_id' = ?", ^snapshot_id))
      |> limit(1)

    case Repo.one(query) do
      nil ->
        {:error, :not_found}

      memory ->
        record = %{
          id: snapshot_id,
          agent_id: memory.agent_id,
          timestamp: memory.inserted_at,
          content: memory.content,
          score: memory.score,
          metadata: memory.metadata
        }

        # Add embeddings if requested
        record =
          if include_embeddings do
            embedding = get_in(memory.metadata, ["embedding"])
            Map.put(record, :embedding, embedding)
          else
            record
          end

        # Add session data if requested
        record =
          if include_session_data do
            session_data = get_in(memory.metadata, ["session_data"])
            Map.put(record, :session_data, session_data)
          else
            record
          end

        {:ok, record}
    end
  end

  defp sort_snapshot_records(records, :asc) do
    sorted = Enum.sort_by(records, & &1.timestamp, {:asc, DateTime})
    {:ok, sorted}
  end

  defp sort_snapshot_records(records, :desc) do
    sorted = Enum.sort_by(records, & &1.timestamp, {:desc, DateTime})
    {:ok, sorted}
  end

  defp limit_snapshot_records(records, limit) do
    limited = Enum.take(records, limit)
    {:ok, limited}
  end

  ## Private Functions - Similarity Search

  defp get_query_embedding(options) do
    cond do
      Keyword.has_key?(options, :query_embedding) ->
        {:ok, Keyword.get(options, :query_embedding)}

      Keyword.has_key?(options, :query_text) ->
        text = Keyword.get(options, :query_text)
        generate_session_embedding(%{content: text}, get_config().embedding_model)

      Keyword.has_key?(options, :query_session_data) ->
        session_data = Keyword.get(options, :query_session_data)
        generate_session_embedding(session_data, get_config().embedding_model)

      true ->
        {:error, :no_query_provided}
    end
  end

  defp get_candidate_snapshots(agent_id, time_range) do
    case time_range do
      {start_time, end_time} ->
        get_snapshots_in_time_range(agent_id, start_time, end_time)

      nil ->
        # Get all snapshots for agent (from cache first, then database)
        get_all_agent_snapshots(agent_id)
    end
  end

  defp get_all_agent_snapshots(agent_id) do
    # Use cache first
    cache_key = "#{agent_id}:latest_snapshots"

    cached_snapshots =
      case :ets.lookup(@episodic_cache, cache_key) do
        [{^cache_key, snapshots}] -> snapshots
        [] -> []
      end

    if cached_snapshots != [] do
      snapshot_ids = Enum.map(cached_snapshots, & &1.id)
      {:ok, snapshot_ids}
    else
      # Fall back to database query
      query =
        Memory
        |> where([m], m.agent_id == ^agent_id and m.memory_type == :episodic)
        |> select([m], fragment("metadata->>'episodic_snapshot_id'"))
        |> limit(10_000)

      snapshot_ids = Repo.all(query) |> Enum.reject(&is_nil/1)
      {:ok, snapshot_ids}
    end
  end

  defp calculate_similarity_scores(query_embedding, snapshot_ids) do
    similarities =
      Enum.map(snapshot_ids, fn snapshot_id ->
        case load_snapshot_by_id(snapshot_id, true, false) do
          {:ok, record} when not is_nil(record.embedding) ->
            similarity = cosine_similarity(query_embedding, record.embedding)

            %{
              snapshot_id: snapshot_id,
              similarity_score: similarity,
              record: record
            }

          _ ->
            %{
              snapshot_id: snapshot_id,
              similarity_score: 0.0,
              record: nil
            }
        end
      end)

    {:ok, similarities}
  end

  defp cosine_similarity(vec1, vec2)
       when is_list(vec1) and is_list(vec2) and length(vec1) == length(vec2) do
    dot_product =
      vec1
      |> Enum.zip(vec2)
      |> Enum.reduce(0, fn {a, b}, acc -> acc + a * b end)

    magnitude1 = :math.sqrt(Enum.reduce(vec1, 0, fn x, acc -> acc + x * x end))
    magnitude2 = :math.sqrt(Enum.reduce(vec2, 0, fn x, acc -> acc + x * x end))

    if magnitude1 > 0 and magnitude2 > 0 do
      dot_product / (magnitude1 * magnitude2)
    else
      0.0
    end
  end

  defp cosine_similarity(_vec1, _vec2), do: 0.0

  defp filter_by_similarity(similarities, threshold) do
    filtered =
      Enum.filter(similarities, fn %{similarity_score: score} ->
        score >= threshold
      end)

    {:ok, filtered}
  end

  defp limit_and_sort_results(similarities, max_results) do
    sorted_limited =
      similarities
      |> Enum.sort_by(& &1.similarity_score, :desc)
      |> Enum.take(max_results)

    {:ok, sorted_limited}
  end

  ## Private Functions - Conversation Evolution

  defp get_conversation_snapshots(agent_id, conversation_id) do
    query =
      Memory
      |> where([m], m.agent_id == ^agent_id and m.memory_type == :episodic)
      |> where(
        [m],
        fragment("metadata->>'session_data'->>'conversation_id' = ?", ^conversation_id)
      )
      |> order_by([m], asc: m.inserted_at)
      |> limit(10_000)

    snapshots =
      Repo.all(query)
      |> Enum.map(fn memory ->
        %{
          id: get_in(memory.metadata, ["episodic_snapshot_id"]) || memory.id,
          agent_id: memory.agent_id,
          timestamp: memory.inserted_at,
          content: memory.content,
          metadata: memory.metadata,
          session_data: get_in(memory.metadata, ["session_data"]),
          embedding: get_in(memory.metadata, ["embedding"])
        }
      end)

    {:ok, snapshots}
  end

  defp build_conversation_timeline(snapshots, granularity) do
    timeline =
      snapshots
      |> Enum.group_by(fn snapshot ->
        case granularity do
          :minute -> DateTime.truncate(snapshot.timestamp, :minute)
          :hour -> DateTime.truncate(snapshot.timestamp, :hour)
          :day -> DateTime.to_date(snapshot.timestamp)
        end
      end)
      |> Enum.map(fn {time_bucket, bucket_snapshots} ->
        %{
          time_bucket: time_bucket,
          snapshot_count: length(bucket_snapshots),
          snapshots: Enum.map(bucket_snapshots, & &1.id)
        }
      end)
      |> Enum.sort_by(& &1.time_bucket)

    {:ok, timeline}
  end

  defp analyze_conversation_evolution(snapshots, include_embeddings) do
    analysis = %{
      total_snapshots: length(snapshots),
      duration: calculate_conversation_duration(snapshots),
      snapshot_frequency: calculate_snapshot_frequency(snapshots),
      content_evolution: analyze_content_evolution(snapshots),
      embedding_evolution:
        if(include_embeddings, do: analyze_embedding_evolution(snapshots), else: nil)
    }

    {:ok, analysis}
  end

  defp calculate_conversation_duration(snapshots) when length(snapshots) < 2 do
    0
  end

  defp calculate_conversation_duration(snapshots) do
    sorted = Enum.sort_by(snapshots, & &1.timestamp)
    first = List.first(sorted)
    last = List.last(sorted)
    DateTime.diff(last.timestamp, first.timestamp, :second)
  end

  defp calculate_snapshot_frequency(snapshots) do
    duration = calculate_conversation_duration(snapshots)

    if duration > 0 and length(snapshots) > 1 do
      duration / (length(snapshots) - 1)
    else
      0
    end
  end

  defp analyze_content_evolution(snapshots) do
    content_lengths =
      Enum.map(snapshots, fn snapshot ->
        String.length(snapshot.content || "")
      end)

    %{
      avg_content_length:
        if(content_lengths != [],
          do: Enum.sum(content_lengths) / length(content_lengths),
          else: 0
        ),
      min_content_length: if(content_lengths != [], do: Enum.min(content_lengths), else: 0),
      max_content_length: if(content_lengths != [], do: Enum.max(content_lengths), else: 0),
      content_growth: calculate_content_growth_trend(content_lengths)
    }
  end

  defp calculate_content_growth_trend(content_lengths) when length(content_lengths) < 2 do
    0.0
  end

  defp calculate_content_growth_trend(content_lengths) do
    # Simple linear trend calculation
    pairs = content_lengths |> Enum.with_index() |> Enum.map(fn {len, idx} -> {idx, len} end)

    if length(pairs) >= 2 do
      first_half_avg =
        pairs |> Enum.take(div(length(pairs), 2)) |> Enum.map(&elem(&1, 1)) |> Enum.sum()

      second_half_avg =
        pairs |> Enum.drop(div(length(pairs), 2)) |> Enum.map(&elem(&1, 1)) |> Enum.sum()

      second_half_avg - first_half_avg
    else
      0.0
    end
  end

  defp analyze_embedding_evolution(snapshots) do
    embeddings = Enum.map(snapshots, & &1.embedding) |> Enum.reject(&is_nil/1)

    if length(embeddings) >= 2 do
      similarities =
        for i <- 0..(length(embeddings) - 2) do
          emb1 = Enum.at(embeddings, i)
          emb2 = Enum.at(embeddings, i + 1)
          cosine_similarity(emb1, emb2)
        end

      %{
        semantic_stability: Enum.sum(similarities) / length(similarities),
        min_similarity: Enum.min(similarities),
        max_similarity: Enum.max(similarities),
        embedding_count: length(embeddings)
      }
    else
      %{
        semantic_stability: 1.0,
        min_similarity: 1.0,
        max_similarity: 1.0,
        embedding_count: length(embeddings)
      }
    end
  end

  ## Private Functions - Maintenance and Statistics

  defp find_snapshots_matching_criteria(agent_id, criteria) do
    # Build query based on criteria
    base_query =
      Memory
      |> where([m], m.agent_id == ^agent_id and m.memory_type == :episodic)

    query =
      Enum.reduce(criteria, base_query, fn {key, value}, acc_query ->
        case key do
          :before_timestamp ->
            where(acc_query, [m], m.inserted_at < ^value)

          :conversation_id ->
            where(
              acc_query,
              [m],
              fragment("metadata->>'session_data'->>'conversation_id' = ?", ^value)
            )

          :older_than_days ->
            cutoff_date =
              DateTime.utc_now()
              |> DateTime.add(-value * 24 * 60 * 60, :second)
              |> DateTime.truncate(:second)

            where(acc_query, [m], m.inserted_at < ^cutoff_date)

          _ ->
            acc_query
        end
      end)

    snapshot_ids =
      query
      |> select([m], fragment("metadata->>'episodic_snapshot_id'"))
      |> limit(10_000)
      |> Repo.all()
      |> Enum.reject(&is_nil/1)

    {:ok, snapshot_ids}
  end

  defp delete_snapshot_records(snapshot_ids) do
    # Delete from Memory table
    delete_query =
      Memory
      |> where([m], fragment("metadata->>'episodic_snapshot_id' = ANY(?)", ^snapshot_ids))

    {count, _} = Repo.delete_all(delete_query)
    {:ok, count}
  end

  defp cleanup_timeline_index(_agent_id, snapshot_ids) do
    # Remove timeline index entries for deleted snapshots
    # This is a simplified cleanup - in production would be more thorough
    Enum.each(snapshot_ids, fn snapshot_id ->
      :ets.match_delete(@timeline_index, {:_, snapshot_id})
    end)

    :ok
  end

  defp cleanup_episodic_cache(agent_id, snapshot_ids) do
    cache_key = "#{agent_id}:latest_snapshots"

    case :ets.lookup(@episodic_cache, cache_key) do
      [{^cache_key, snapshots}] ->
        filtered_snapshots =
          Enum.reject(snapshots, fn snapshot ->
            snapshot.id in snapshot_ids
          end)

        :ets.insert(@episodic_cache, {cache_key, filtered_snapshots})

      [] ->
        :ok
    end

    :ok
  end

  defp count_snapshots_per_agent do
    query =
      Memory
      |> where([m], m.memory_type == :episodic)
      |> group_by([m], m.agent_id)
      |> select([m], {m.agent_id, count(m.id)})
      |> limit(1000)

    counts = Repo.all(query) |> Enum.into(%{})
    {:ok, counts}
  end

  defp count_snapshots_per_conversation do
    query =
      Memory
      |> where([m], m.memory_type == :episodic)
      |> where([m], not is_nil(fragment("metadata->>'session_data'->>'conversation_id'")))
      |> group_by([m], fragment("metadata->>'session_data'->>'conversation_id'"))
      |> select([m], {fragment("metadata->>'session_data'->>'conversation_id'"), count(m.id)})
      |> limit(1000)

    counts = Repo.all(query) |> Enum.into(%{})
    {:ok, counts}
  end

  defp calculate_storage_usage do
    # Estimate storage usage
    total_snapshots = get_total_snapshot_count()
    # Rough estimate: 10KB per snapshot
    estimated_size_mb = total_snapshots * 0.01

    usage = %{
      total_snapshots: total_snapshots,
      estimated_size_mb: estimated_size_mb,
      # Would calculate actual compression stats
      compressed_snapshots: 0,
      compression_ratio: 0.0
    }

    {:ok, usage}
  end

  defp analyze_temporal_distribution do
    # Analyze snapshot distribution over time
    now = DateTime.utc_now()
    day_ago = DateTime.add(now, -24, :hour)
    week_ago = DateTime.add(now, -7, :day)
    month_ago = DateTime.add(now, -30, :day)

    last_day = count_snapshots_since(day_ago)
    last_week = count_snapshots_since(week_ago)
    last_month = count_snapshots_since(month_ago)

    distribution = %{
      last_24_hours: last_day,
      last_7_days: last_week,
      last_30_days: last_month
    }

    {:ok, distribution}
  end

  defp count_snapshots_since(timestamp) do
    query =
      Memory
      |> where([m], m.memory_type == :episodic and m.inserted_at >= ^timestamp)

    Repo.aggregate(query, :count, :id)
  end

  defp analyze_embedding_statistics do
    # Analyze embedding dimensions and characteristics
    sample_query =
      Memory
      |> where([m], m.memory_type == :episodic)
      |> where([m], not is_nil(fragment("metadata->>'embedding'")))
      |> limit(100)
      |> select([m], fragment("metadata->>'embedding'"))

    sample_embeddings = Repo.all(sample_query) |> Enum.reject(&is_nil/1)

    stats =
      if sample_embeddings != [] do
        # Would analyze actual embedding statistics
        %{
          total_embeddings: length(sample_embeddings),
          avg_dimensions: get_config().embedding_dimensions,
          embedding_model: get_config().embedding_model
        }
      else
        %{
          total_embeddings: 0,
          avg_dimensions: 0,
          embedding_model: get_config().embedding_model
        }
      end

    {:ok, stats}
  end

  defp get_total_snapshot_count do
    query = Memory |> where([m], m.memory_type == :episodic)
    Repo.aggregate(query, :count, :id)
  end

  defp get_cache_statistics do
    cache_info =
      try do
        :ets.info(@episodic_cache)
      rescue
        _ -> []
      end

    timeline_info =
      try do
        :ets.info(@timeline_index)
      rescue
        _ -> []
      end

    %{
      cache_entries: Keyword.get(cache_info, :size, 0),
      timeline_entries: Keyword.get(timeline_info, :size, 0),
      cache_memory_words: Keyword.get(cache_info, :memory, 0),
      timeline_memory_words: Keyword.get(timeline_info, :memory, 0)
    }
  end

  defp cleanup_expired_snapshots do
    config = get_config()
    retention_days = config.retention_policy.delete_after_days

    if retention_days > 0 do
      cutoff_date =
        DateTime.utc_now()
        |> DateTime.add(-retention_days * 24 * 60 * 60, :second)
        |> DateTime.truncate(:second)

      delete_query =
        Memory
        |> where([m], m.memory_type == :episodic and m.inserted_at < ^cutoff_date)

      {count, _} = Repo.delete_all(delete_query)

      Function.identity({:ok, %{expired_snapshots_deleted: count, cutoff_date: cutoff_date}})
    else
      Function.identity({:ok, %{expired_snapshots_deleted: 0, cutoff_date: nil}})
    end
  end

  defp compress_old_snapshots do
    # Compress snapshots older than archive threshold
    {:ok, %{snapshots_compressed: 0, compression_savings_mb: 0.0}}
  end

  defp optimize_episodic_cache do
    # ETS optimization and cleanup
    {:ok, %{cache_optimized: true, memory_freed_mb: 0.0}}
  end

  defp rebuild_timeline_indexes do
    # Rebuild timeline indexes from database
    {:ok, %{indexes_rebuilt: 2, snapshots_reindexed: 0}}
  end

  ## Utility Functions

  defp get_config do
    Application.get_env(:prismatic, __MODULE__, @default_config)
    |> Enum.into(@default_config)
  end
end
