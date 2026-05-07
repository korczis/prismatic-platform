defmodule Prismatic.Memory do
  @moduledoc """
  Unified memory architecture for the Prismatic platform.

  Provides a comprehensive memory system with:
  - Temporal memory decay (Issue #35)
  - Memory compression and optimization (Issue #36)
  - Cross-memory linking and entity resolution (Issue #37)
  - Episodic memory for agent conversations (Issue #38)

  ## Architecture

  The memory system is built on four foundational pillars:

  1. **Decay**: Temporal relevance management with automatic scoring
  2. **Compression**: Storage optimization through clustering and consolidation
  3. **Linking**: Cross-system entity resolution and synchronization
  4. **Episodic**: Session-based memory snapshots and retrieval

  ## Integration

  Integrates with existing memory infrastructure:
  - `Prismatic.LLM.MemoryManager` for conversation memory
  - `Prismatic.Mycelium.EpistemicGraph.MemoryStore` for knowledge graphs
  - Storage adapters (ETS, Ecto, Meilisearch, KuzuDB) for persistence

  ## Examples

      # Apply memory decay
      {:ok, result} = Prismatic.Memory.apply_decay(memory_id, time_factor: 0.95)

      # Compress memory storage
      {:ok, compressed} = Prismatic.Memory.compress_embeddings(embeddings)

      # Resolve entities across systems
      {:ok, links} = Prismatic.Memory.resolve_entity(entity_data)

      # Store episodic snapshot
      {:ok, snapshot} = Prismatic.Memory.store_episode(agent_id, session_data)

  """

  alias Prismatic.Memory.{Compression, Decay, Episodic, Linking}

  @doc """
  Apply temporal decay to a memory based on age, access patterns, and importance.

  ## Parameters
  - `memory_id` - The ID of the memory to decay
  - `options` - Decay configuration options

  ## Options
  - `:time_factor` - Time-based decay multiplier (default: 0.95)
  - `:access_factor` - Access frequency multiplier (default: 0.8)
  - `:importance_factor` - Agent importance multiplier (default: 0.7)
  - `:min_score` - Minimum score threshold (default: 0.1)

  ## Returns
  - `{:ok, decay_result}` on success
  - `{:error, reason}` on failure
  """
  @spec apply_decay(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def apply_decay(memory_id, options \\ []) do
    Decay.apply_decay(memory_id, options)
  end

  @doc """
  Compress embeddings using clustering to reduce storage requirements.

  ## Parameters
  - `embeddings` - List of embedding vectors
  - `options` - Compression configuration options

  ## Options
  - `:max_clusters` - Maximum number of clusters (default: 100)
  - `:similarity_threshold` - Cluster similarity threshold (default: 0.8)
  - `:compression_ratio` - Target compression ratio (default: 0.5)

  ## Returns
  - `{:ok, compressed_embeddings}` on success
  - `{:error, reason}` on failure
  """
  @spec compress_embeddings(list(), keyword()) :: {:ok, map()} | {:error, term()}
  def compress_embeddings(embeddings, options \\ []) do
    Compression.compress_embeddings(embeddings, options)
  end

  @doc """
  Compress graph structure by consolidating low-relevance nodes.

  ## Parameters
  - `graph_data` - Graph structure to compress
  - `options` - Compression configuration options

  ## Options
  - `:relevance_threshold` - Minimum relevance score (default: 0.3)
  - `:max_consolidations` - Maximum nodes to consolidate (default: 1000)

  ## Returns
  - `{:ok, compressed_graph}` on success
  - `{:error, reason}` on failure
  """
  @spec compress_graph(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def compress_graph(graph_data, options \\ []) do
    Compression.compress_graph(graph_data, options)
  end

  @doc """
  Resolve entity across multiple memory systems and create links.

  ## Parameters
  - `entity_data` - Entity information to resolve
  - `options` - Resolution configuration options

  ## Options
  - `:systems` - Memory systems to search (default: [:kuzu, :meilisearch, :ets])
  - `:similarity_threshold` - Entity matching threshold (default: 0.85)
  - `:max_matches` - Maximum matches to return (default: 10)

  ## Returns
  - `{:ok, resolution_result}` on success
  - `{:error, reason}` on failure
  """
  @spec resolve_entity(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def resolve_entity(entity_data, options \\ []) do
    Linking.resolve_entity(entity_data, options)
  end

  @doc """
  Create bidirectional link between entities in different memory systems.

  ## Parameters
  - `source_entity` - Source entity information
  - `destination_entity` - Destination entity information
  - `metadata` - Additional link metadata (optional)

  ## Returns
  - `{:ok, link_result}` on success
  - `{:error, reason}` on failure
  """
  @spec create_link(map(), map(), map()) :: {:ok, map()} | {:error, term()}
  def create_link(source_entity, destination_entity, metadata \\ %{}) do
    Linking.create_link(source_entity, destination_entity, metadata)
  end

  @doc """
  Store episodic memory snapshot for an agent.

  ## Parameters
  - `agent_id` - Agent identifier
  - `session_data` - Session/conversation data
  - `options` - Storage configuration options

  ## Options
  - `:timestamp` - Snapshot timestamp (default: current time)
  - `:embedding_model` - Model for session embeddings (default: "text-embedding-ada-002")
  - `:metadata` - Additional snapshot metadata (default: %{})

  ## Returns
  - `{:ok, snapshot_result}` on success
  - `{:error, reason}` on failure
  """
  @spec store_episode(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def store_episode(agent_id, session_data, options \\ []) do
    Episodic.store_snapshot(agent_id, session_data, options)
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
  - `:sort_order` - Sort order (:asc or :desc, default: :desc)

  ## Returns
  - `{:ok, episodic_memories}` on success
  - `{:error, reason}` on failure
  """
  @spec get_timeline_slice(String.t(), DateTime.t(), DateTime.t(), keyword()) ::
          {:ok, list()} | {:error, term()}
  def get_timeline_slice(agent_id, start_time, end_time, options \\ []) do
    Episodic.get_timeline_slice(agent_id, start_time, end_time, options)
  end

  @doc """
  Get comprehensive memory statistics across all systems.

  ## Returns
  - `{:ok, statistics}` containing memory counts, sizes, and health metrics
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    with {:ok, decay_stats} <- Decay.get_statistics(),
         {:ok, compression_stats} <- Compression.get_statistics(),
         {:ok, linking_stats} <- Linking.get_statistics(),
         {:ok, episodic_stats} <- Episodic.get_statistics() do
      {:ok,
       %{
         decay: decay_stats,
         compression: compression_stats,
         linking: linking_stats,
         episodic: episodic_stats,
         timestamp: DateTime.utc_now()
       }}
    end
  end

  @doc """
  Perform comprehensive memory maintenance across all systems.

  ## Options
  - `:decay` - Enable decay processing (default: true)
  - `:compression` - Enable compression processing (default: true)
  - `:linking` - Enable link maintenance (default: true)
  - `:episodic` - Enable episodic cleanup (default: true)

  ## Returns
  - `{:ok, maintenance_result}` on success
  - `{:error, reason}` on failure
  """
  @spec perform_maintenance(keyword()) :: {:ok, map()} | {:error, term()}
  def perform_maintenance(options \\ []) do
    tasks = []

    tasks =
      if Keyword.get(options, :decay, true) do
        [Task.async(fn -> {:decay, Decay.perform_maintenance()} end) | tasks]
      else
        tasks
      end

    tasks =
      if Keyword.get(options, :compression, true) do
        [Task.async(fn -> {:compression, Compression.perform_maintenance()} end) | tasks]
      else
        tasks
      end

    tasks =
      if Keyword.get(options, :linking, true) do
        [Task.async(fn -> {:linking, Linking.perform_maintenance()} end) | tasks]
      else
        tasks
      end

    tasks =
      if Keyword.get(options, :episodic, true) do
        [Task.async(fn -> {:episodic, Episodic.perform_maintenance()} end) | tasks]
      else
        tasks
      end

    results = Task.await_many(tasks, 30_000)

    maintenance_result =
      Enum.reduce(results, %{}, fn {subsystem, result}, acc ->
        Map.put(acc, subsystem, result)
      end)

    {:ok, maintenance_result}
  end
end
