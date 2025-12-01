defmodule PrismaticWeb.LLM.MemoryManager do
  @moduledoc """
  Advanced Memory Management System for LLM Agents.

  This module provides sophisticated memory management capabilities including:
  - Short-term working memory with automatic expiration
  - Long-term semantic memory with retrieval and consolidation
  - Vector-based episodic memory for context and experience
  - Procedural memory for learned behaviors and patterns

  ## Memory Types

  ### Short-term Memory
  - Recent conversation context (last 10-20 turns)
  - Current task state and intermediate results
  - Active prompt templates and parameters
  - Real-time emotional/sentiment state

  ### Long-term Memory
  - Important facts and knowledge learned over time
  - User preferences and behavioral patterns
  - Domain expertise and specialized knowledge
  - Consolidated conversation summaries

  ### Vector Memory
  - Semantic embeddings of key conversations
  - Contextual similarity matching
  - Experience-based retrieval
  - Cross-conversation pattern recognition

  ### Episodic Memory
  - Specific conversation episodes with metadata
  - Temporal context and situational awareness
  - Event sequences and causal relationships
  - Learning from past interactions

  ## Architecture

  Uses a multi-tier storage approach:
  - ETS for hot short-term memory (fast access)
  - PostgreSQL for persistent long-term storage
  - Vector database for similarity search (Meilisearch/custom)
  - Blackboard for shared knowledge consolidation
  """

  use GenServer

  alias PrismaticWeb.LLM.BlackboardBridge

  require Logger

  @vsn "1.0.0"

  # alias PrismaticWeb.Repo  # Unused alias
  # alias PrismaticWeb.Schemas.{LlmAgents, LlmConversations, LlmTurns}  # Unused aliases

  # Memory types
  @memory_types [:short_term, :long_term, :vector, :episodic]

  # Configuration
  # 1 hour in milliseconds
  @short_term_ttl 3_600_000
  # Importance score threshold for long-term storage
  @long_term_threshold 0.8
  # 1 hour
  @consolidation_interval 3_600_000
  # 30 minutes
  @cleanup_interval 1_800_000

  defstruct [
    # ETS table for fast access
    :short_term_memories,
    # Per-agent memory configuration
    :agent_configs,
    # Memories pending consolidation
    :consolidation_queue,
    :metrics
  ]

  @type memory_type :: :short_term | :long_term | :vector | :episodic
  @type memory_item :: %{
          id: String.t(),
          agent_id: String.t(),
          type: memory_type(),
          content: term(),
          importance: float(),
          created_at: DateTime.t(),
          expires_at: DateTime.t() | nil,
          metadata: map()
        }

  @type agent_memory_config :: %{
          short_term_capacity: pos_integer(),
          long_term_enabled: boolean(),
          vector_enabled: boolean(),
          episodic_enabled: boolean(),
          consolidation_strategy: atom()
        }

  # Public API

  @doc """
  Starts the memory manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a memory item for an agent.

  ## Parameters
  - `agent_id`: ID of the agent
  - `memory_type`: Type of memory (:short_term, :long_term, :vector, :episodic)
  - `content`: Memory content (can be any term)
  - `opts`: Additional options including importance, metadata, TTL

  ## Examples

      MemoryManager.store_memory("agent-123", :short_term, "User prefers technical explanations",
        importance: 0.7, metadata: %{source: "conversation", turn_id: "turn-456"})
  """
  @spec store_memory(String.t(), memory_type(), term(), keyword()) :: :ok | {:error, term()}
  def store_memory(agent_id, memory_type, content, opts \\ []) do
    GenServer.call(__MODULE__, {:store_memory, agent_id, memory_type, content, opts})
  end

  @doc """
  Retrieves memories for an agent by type and optional filters.

  ## Parameters
  - `agent_id`: ID of the agent
  - `memory_type`: Type of memory to retrieve
  - `opts`: Retrieval options including limit, importance_min, since

  ## Examples

      {:ok, memories} = MemoryManager.get_memories("agent-123", :short_term, limit: 10)
  """
  @spec get_memories(String.t(), memory_type(), keyword()) ::
          {:ok, [memory_item()]} | {:error, term()}
  @spec get_memories(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_memories(agent_id, memory_type, opts \\ []) do
    GenServer.call(__MODULE__, {:get_memories, agent_id, memory_type, opts})
  end

  @doc """
  Searches memories using semantic similarity or text matching.

  ## Parameters
  - `agent_id`: ID of the agent
  - `query`: Search query (text or vector)
  - `opts`: Search options including memory_types, limit, threshold

  ## Examples

      {:ok, memories} = MemoryManager.search_memories("agent-123", "user preferences",
        memory_types: [:long_term, :episodic], limit: 5)
  """
  @spec search_memories(String.t(), String.t() | [float()], keyword()) ::
          {:ok, [memory_item()]} | {:error, term()}
  @spec search_memories(term(), term(), term()) :: term()
  def search_memories(agent_id, query, opts \\ []) do
    GenServer.call(__MODULE__, {:search_memories, agent_id, query, opts})
  end

  @doc """
  Processes a conversation interaction to extract and store relevant memories.

  ## Parameters
  - `agent_id`: ID of the agent
  - `conversation_id`: ID of the conversation
  - `messages`: List of messages in the interaction
  - `response`: Agent's response

  ## Examples

      MemoryManager.process_interaction("agent-123", "conv-456",
        [%{role: "user", content: "I prefer detailed explanations"}],
        %{content: "I'll provide detailed technical explanations going forward."})
  """
  @spec process_interaction(String.t(), String.t(), [map()], map()) :: :ok | {:error, term()}
  def process_interaction(agent_id, conversation_id, messages, response) do
    GenServer.cast(
      __MODULE__,
      {:process_interaction, agent_id, conversation_id, messages, response}
    )
  end

  @doc """
  Consolidates memories for better organization and removes duplicates.
  """
  @spec consolidate_memories(String.t() | nil) :: :ok
  def consolidate_memories(agent_id \\ nil) do
    GenServer.cast(__MODULE__, {:consolidate_memories, agent_id})
  end

  @doc """
  Clears memories of a specific type for an agent.

  ## Parameters
  - `agent_id`: ID of the agent
  - `memory_type`: Type of memory to clear
  - `opts`: Clearing options including older_than, importance_max

  ## Examples

      MemoryManager.clear_memories("agent-123", :short_term, older_than: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), -3600))
  """
  @spec clear_memories(String.t(), memory_type(), keyword()) :: :ok | {:error, term()}
  def clear_memories(agent_id, memory_type, opts \\ []) do
    GenServer.call(__MODULE__, {:clear_memories, agent_id, memory_type, opts})
  end

  @doc """
  Gets memory statistics for an agent or globally.

  ## Examples

      {:ok, stats} = MemoryManager.get_memory_stats("agent-123")
      {:ok, global_stats} = MemoryManager.get_memory_stats()
  """
  @spec get_memory_stats(String.t() | nil) :: {:ok, map()} | {:error, term()}
  def get_memory_stats(agent_id \\ nil) do
    GenServer.call(__MODULE__, {:get_memory_stats, agent_id})
  end

  @doc """
  Configures memory settings for an agent.

  ## Parameters
  - `agent_id`: ID of the agent
  - `config`: Agent memory configuration

  ## Examples

      config = %{
        short_term_capacity: 50,
        long_term_enabled: true,
        vector_enabled: true,
        episodic_enabled: false,
        consolidation_strategy: :importance_based
      }
      MemoryManager.configure_agent_memory("agent-123", config)
  """
  @spec configure_agent_memory(String.t(), agent_memory_config()) :: :ok
  def configure_agent_memory(agent_id, config) do
    GenServer.cast(__MODULE__, {:configure_agent_memory, agent_id, config})
  end

  # GenServer Callbacks

  @impl GenServer
  def init(_opts) do
    # Create ETS table for short-term memories
    table = :ets.new(:short_term_memories, [:set, :protected, {:read_concurrency, true}])

    state = %__MODULE__{
      short_term_memories: table,
      agent_configs: %{},
      consolidation_queue: :queue.new(),
      metrics: init_metrics()
    }

    # Schedule periodic tasks
    schedule_consolidation()
    schedule_cleanup()

    Logger.info("Memory Manager started successfully")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:store_memory, agent_id, memory_type, content, opts}, _from, state) do
    case store_memory_impl(agent_id, memory_type, content, opts, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_memories, agent_id, memory_type, opts}, _from, state) do
    result = get_memories_impl(agent_id, memory_type, opts, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:search_memories, agent_id, query, opts}, _from, state) do
    result = search_memories_impl(agent_id, query, opts, state)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:clear_memories, agent_id, memory_type, opts}, _from, state) do
    {:ok, new_state} = clear_memories_impl(agent_id, memory_type, opts, state)
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:get_memory_stats, agent_id}, _from, state) do
    stats = get_memory_stats_impl(agent_id, state)
    {:reply, {:ok, stats}, state}
  end

  @impl GenServer
  def handle_cast({:process_interaction, agent_id, conversation_id, messages, response}, state) do
    new_state = process_interaction_impl(agent_id, conversation_id, messages, response, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:consolidate_memories, agent_id}, state) do
    new_state = consolidate_memories_impl(agent_id, state)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:configure_agent_memory, agent_id, config}, state) do
    new_configs = Map.put(state.agent_configs, agent_id, config)
    new_state = %{state | agent_configs: new_configs}

    Logger.info("Memory configuration updated for agent #{agent_id}")
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:consolidation_cycle, state) do
    new_state = perform_consolidation_cycle(state)
    schedule_consolidation()
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:cleanup_cycle, state) do
    new_state = perform_cleanup_cycle(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  @impl true
  @spec code_change(term(), term(), term()) :: term()
  def code_change("1.0.0", state, _extra) do
    # Migration from version 1.0.0 (no changes needed for initial version)
    # ETS table short_term_memories persists across hot-swaps automatically
    {:ok, state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change("1.1.0", old_state, _extra) do
    # Example migration from v1.0.0 to v1.1.0
    # Handles: ETS schema migration, consolidation queue, agent configs
    Logger.info("Migrating MemoryManager from v1.0.0 to v1.1.0")

    # 1. Migrate ETS table entries (in-place transformation)
    if old_state.short_term_memories != nil do
      migration_count =
        :ets.foldl(
          fn {key, memory_item}, acc ->
            # Add new fields to each memory item
            migrated_item =
              memory_item
              |> Map.put_new(:access_count, 0)
              |> Map.put_new(
                :last_accessed,
                DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
              )
              |> Map.put_new(:tags, [])
              |> Map.update(:metadata, %{}, fn meta ->
                meta
                |> Map.put_new(:source, "migration_v1.1.0")
                |> Map.put_new(:version, "1.1.0")
              end)

            # Update in-place
            :ets.insert(old_state.short_term_memories, {key, migrated_item})
            acc + 1
          end,
          0,
          old_state.short_term_memories
        )

      Logger.info("Migrated #{migration_count} short-term memory items")
    end

    # 2. Migrate agent_configs with new fields
    enhanced_configs =
      Map.new(old_state.agent_configs || %{}, fn {agent_id, config} ->
        enhanced_config =
          config
          |> Map.put_new(:memory_retention_days, 30)
          |> Map.put_new(:auto_consolidate, true)
          |> Map.put_new(:max_vector_memories, 1000)

        {agent_id, enhanced_config}
      end)

    # 3. Migrate consolidation_queue (could be list or queue)
    migrated_queue =
      if is_list(old_state.consolidation_queue) do
        Enum.map(old_state.consolidation_queue, fn item ->
          Map.put_new(item, :priority, :normal)
        end)
      else
        old_state.consolidation_queue
      end

    # 4. Enhance metrics
    enhanced_metrics =
      (old_state.metrics || %{})
      |> Map.put_new(:total_memories_created, 0)
      |> Map.put_new(:consolidations_performed, 0)
      |> Map.put_new(:memory_access_patterns, %{})

    # 5. Build new state
    new_state = %{
      old_state
      | agent_configs: enhanced_configs,
        consolidation_queue: migrated_queue,
        metrics: enhanced_metrics
    }

    # 6. Add new top-level fields
    final_state =
      new_state
      |> Map.put_new(:semantic_search_enabled, false)
      |> Map.put_new(:compression_enabled, false)

    Logger.info("MemoryManager migration completed")

    {:ok, final_state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change("1.2.0", old_state, _extra) do
    # Example: Breaking ETS schema change for short-term memories
    Logger.info("Migrating MemoryManager from v1.1.0 to v1.2.0 (breaking ETS schema)")

    # 1. Create new ETS table with enhanced schema
    new_ets_table =
      :ets.new(:short_term_memories_v2, [:set, :public, read_concurrency: true, write_concurrency: true])

    # 2. Migrate data from old to new table with schema transformation
    if old_state.short_term_memories != nil do
      migration_count =
        :ets.foldl(
          fn {key, old_memory}, acc ->
            # Transform to new schema: split metadata into separate fields
            new_memory = %{
              id: old_memory.id,
              agent_id: old_memory.agent_id,
              type: old_memory.type,
              content: old_memory.content,
              importance: old_memory.importance,
              created_at: old_memory.created_at,
              expires_at: old_memory.expires_at,
              # New schema: extract common metadata to top-level
              access_count: Map.get(old_memory, :access_count, 0),
              last_accessed: Map.get(old_memory, :last_accessed, old_memory.created_at),
              tags: Map.get(old_memory, :tags, []),
              # Remaining metadata
              metadata: Map.drop(old_memory.metadata || %{}, [:source, :version, :access_count])
            }

            :ets.insert(new_ets_table, {key, new_memory})
            acc + 1
          end,
          0,
          old_state.short_term_memories
        )

      Logger.info("Migrated #{migration_count} memories to new ETS schema")

      # 3. Delete old table (optional, could keep for rollback)
      # :ets.delete(old_state.short_term_memories)
    end

    # 4. Build new state with new ETS table
    new_state = %{
      old_state
      | short_term_memories: new_ets_table
    }

    # 5. Add schema version tracking
    final_state = Map.put(new_state, :ets_schema_version, "1.2.0")

    {:ok, final_state}
  end

  @spec code_change(term(), term(), term()) :: term()
  @impl true
  def code_change(old_vsn, state, _extra) do
    # Default: verify ETS table exists and is accessible
    Logger.info("code_change called for MemoryManager from unknown version #{inspect(old_vsn)}")

    # Check if ETS table is valid
    new_state =
      if state.short_term_memories == nil do
        Logger.warning("No ETS table reference in state, creating new one")

        new_table =
          :ets.new(:short_term_memories, [:set, :public, read_concurrency: true, write_concurrency: true])

        %{state | short_term_memories: new_table}
      else
        case :ets.info(state.short_term_memories) do
          :undefined ->
            Logger.error("ETS table for short-term memories not found, creating new one")

            new_table =
              :ets.new(:short_term_memories, [:set, :public, read_concurrency: true, write_concurrency: true])

            %{state | short_term_memories: new_table}

          _info ->
            state
        end
      end

    {:ok, new_state}
  end

  # Implementation Functions

  defp store_memory_impl(agent_id, memory_type, content, opts, state) do
    memory_id = generate_memory_id()
    importance = Keyword.get(opts, :importance, calculate_importance(content))
    metadata = Keyword.get(opts, :metadata, %{})
    ttl = Keyword.get(opts, :ttl)

    expires_at =
      case {memory_type, ttl} do
        {:short_term, nil} ->
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(@short_term_ttl, :millisecond)

        {:short_term, ttl_ms} ->
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(ttl_ms, :millisecond)

        {_, nil} ->
          nil

        {_, ttl_ms} ->
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(ttl_ms, :millisecond)
      end

    memory_item = %{
      id: memory_id,
      agent_id: agent_id,
      type: memory_type,
      content: content,
      importance: importance,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      expires_at: expires_at,
      metadata: metadata
    }

    case memory_type do
      :short_term ->
        # Store in ETS for fast access
        key = {agent_id, memory_id}
        :ets.insert(state.short_term_memories, {key, memory_item})

        # Check capacity limits
        new_state = enforce_short_term_capacity(agent_id, state)
        {:ok, new_state}

      :long_term ->
        # Store in Blackboard for persistence
        scope = {:agent_memory, agent_id}

        fact = %{
          type: "long_term_memory",
          content: content,
          importance: importance,
          metadata: metadata,
          stored_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        case BlackboardBridge.put_fact(scope, fact) do
          :ok -> {:ok, state}
          error -> error
        end

      :vector ->
        # For now, store as long-term with vector flag
        # In real implementation, this would use vector embeddings
        scope = {:agent_memory, agent_id}

        fact = %{
          type: "vector_memory",
          content: content,
          importance: importance,
          metadata: Map.put(metadata, :embedding_required, true),
          stored_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        case BlackboardBridge.put_fact(scope, fact) do
          :ok -> {:ok, state}
          error -> error
        end

      :episodic ->
        # Store episodic memories with temporal context
        scope = {:agent_memory, agent_id}

        fact = %{
          type: "episodic_memory",
          content: content,
          importance: importance,
          metadata:
            Map.merge(metadata, %{
              temporal_context: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
              episode_type: "conversation_interaction"
            }),
          stored_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        case BlackboardBridge.put_fact(scope, fact) do
          :ok -> {:ok, state}
          error -> error
        end
    end
  end

  defp get_memories_impl(agent_id, memory_type, opts, state) do
    limit = Keyword.get(opts, :limit, 20)
    importance_min = Keyword.get(opts, :importance_min, 0.0)
    since = Keyword.get(opts, :since)

    case memory_type do
      :short_term ->
        # Retrieve from ETS
        pattern = {{agent_id, :_}, :_}

        memories =
          state.short_term_memories
          |> :ets.match(pattern)
          |> Enum.map(fn [memory] -> memory end)
          |> filter_memories_by_criteria(importance_min, since)
          |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
          |> Enum.take(limit)

        {:ok, memories}

      memory_type when memory_type in [:long_term, :vector, :episodic] ->
        # Retrieve from Blackboard
        scope = {:agent_memory, agent_id}
        type_filter = "#{memory_type}_memory"

        case BlackboardBridge.list_facts(scope, %{type: type_filter, limit: limit * 2}) do
          {:ok, facts} ->
            memories =
              facts
              |> Enum.map(&convert_fact_to_memory/1)
              |> filter_memories_by_criteria(importance_min, since)
              |> Enum.take(limit)

            {:ok, memories}

          error ->
            error
        end
    end
  end

  defp search_memories_impl(agent_id, query, opts, state) do
    memory_types = Keyword.get(opts, :memory_types, @memory_types)
    limit = Keyword.get(opts, :limit, 10)
    threshold = Keyword.get(opts, :threshold, 0.5)

    # For demo, perform simple text matching
    # In real implementation, this would use vector similarity search
    results =
      memory_types
      |> Enum.flat_map(fn memory_type ->
        case get_memories_impl(agent_id, memory_type, [limit: limit * 2], state) do
          {:ok, memories} -> memories
          {:error, _} -> []
        end
      end)
      |> Enum.filter(fn memory ->
        content_text = extract_text_content(memory.content)
        similarity = calculate_text_similarity(query, content_text)
        similarity >= threshold
      end)
      |> Enum.sort_by(fn memory ->
        content_text = extract_text_content(memory.content)
        -calculate_text_similarity(query, content_text)
      end)
      |> Enum.take(limit)

    {:ok, results}
  end

  defp clear_memories_impl(agent_id, memory_type, opts, state) do
    older_than = Keyword.get(opts, :older_than)
    importance_max = Keyword.get(opts, :importance_max, 1.0)

    case memory_type do
      :short_term ->
        # Clear from ETS
        pattern = {{agent_id, :_}, :_}

        memories_to_delete =
          state.short_term_memories
          |> :ets.match(pattern)
          |> Enum.filter(fn [memory] ->
            should_delete_memory?(memory, older_than, importance_max)
          end)

        Enum.each(memories_to_delete, fn [memory] ->
          key = {agent_id, memory.id}
          :ets.delete(state.short_term_memories, key)
        end)

        Logger.info("Cleared #{length(memories_to_delete)} short-term memories for agent #{agent_id}")

        {:ok, state}

      memory_type when memory_type in [:long_term, :vector, :episodic] ->
        # For persistent memories, we don't delete but could mark as archived
        # This is a simplified implementation
        Logger.info("Memory clearing for #{memory_type} not implemented (would archive instead of delete)")

        {:ok, state}
    end
  end

  defp process_interaction_impl(agent_id, conversation_id, messages, response, state) do
    # Extract key information from the interaction
    user_messages = Enum.filter(messages, &(&1.role == "user"))
    last_user_message = List.last(user_messages)

    if last_user_message do
      # Store recent interaction in short-term memory
      interaction_memory = %{
        conversation_id: conversation_id,
        user_input: last_user_message.content,
        agent_response: response.content,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }

      store_memory_impl(agent_id, :short_term, interaction_memory, [importance: 0.6], state)

      # Extract potential long-term knowledge
      extracted_facts =
        extract_facts_from_interaction(last_user_message.content, response.content)

      # Store high-importance facts in long-term memory
      Enum.each(extracted_facts, fn {fact, importance} ->
        if importance >= @long_term_threshold do
          store_memory_impl(agent_id, :long_term, fact, [importance: importance], state)
        end
      end)

      # Add to consolidation queue if significant
      interaction_importance = calculate_interaction_importance(messages, response)

      new_queue =
        if interaction_importance >= 0.7 do
          consolidation_item = %{
            agent_id: agent_id,
            conversation_id: conversation_id,
            interaction: interaction_memory,
            importance: interaction_importance,
            queued_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          }

          :queue.in(consolidation_item, state.consolidation_queue)
        else
          state.consolidation_queue
        end

      %{state | consolidation_queue: new_queue}
    else
      state
    end
  end

  defp consolidate_memories_impl(agent_id, state) do
    # Process consolidation queue
    {processed_items, remaining_queue} =
      process_consolidation_queue(state.consolidation_queue, agent_id)

    # Perform memory consolidation for processed items
    Enum.each(processed_items, &perform_memory_consolidation/1)

    Logger.info("Consolidated #{length(processed_items)} memory items")
    %{state | consolidation_queue: remaining_queue}
  end

  defp get_memory_stats_impl(agent_id, state) do
    if agent_id do
      # Get stats for specific agent
      short_term_count = count_agent_short_term_memories(agent_id, state)

      # Get long-term stats from Blackboard
      scope = {:agent_memory, agent_id}

      long_term_stats =
        case BlackboardBridge.list_facts(scope) do
          {:ok, facts} ->
            long_term = Enum.count(facts, &(&1.type == "long_term_memory"))
            vector = Enum.count(facts, &(&1.type == "vector_memory"))
            episodic = Enum.count(facts, &(&1.type == "episodic_memory"))

            %{long_term: long_term, vector: vector, episodic: episodic}

          {:error, _} ->
            %{long_term: 0, vector: 0, episodic: 0}
        end

      Map.merge(%{short_term: short_term_count}, long_term_stats)
    else
      # Get global stats
      total_short_term = :ets.info(state.short_term_memories, :size)
      queue_length = :queue.len(state.consolidation_queue)

      %{
        total_short_term_memories: total_short_term,
        consolidation_queue_length: queue_length,
        active_agents: count_active_agents(state),
        memory_usage: get_memory_usage_bytes(state)
      }
    end
  end

  # Helper Functions

  defp init_metrics do
    %{
      memories_stored: 0,
      memories_retrieved: 0,
      consolidations_performed: 0,
      cleanup_cycles: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }
  end

  defp generate_memory_id do
    12 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
  end

  defp calculate_importance(content) do
    # Simple importance calculation based on content length and keywords
    text = extract_text_content(content)
    base_score = min(String.length(text) / 200, 1.0)

    # Boost for important keywords
    importance_keywords = [
      "prefer",
      "like",
      "dislike",
      "important",
      "remember",
      "always",
      "never"
    ]

    keyword_boost =
      Enum.count(importance_keywords, fn keyword ->
        String.contains?(String.downcase(text), keyword)
      end) * 0.1

    min(base_score + keyword_boost, 1.0)
  end

  defp extract_text_content(content) when is_binary(content), do: content

  defp extract_text_content(content) when is_map(content) do
    content
    |> Map.values()
    |> Enum.join(" ")
  end

  defp extract_text_content(_), do: ""

  defp calculate_text_similarity(query, text) do
    # Simple word overlap similarity
    query_words = String.split(String.downcase(query))
    text_words = String.split(String.downcase(text))

    intersection = MapSet.intersection(MapSet.new(query_words), MapSet.new(text_words))
    union = MapSet.union(MapSet.new(query_words), MapSet.new(text_words))

    if MapSet.size(union) > 0 do
      MapSet.size(intersection) / MapSet.size(union)
    else
      0.0
    end
  end

  defp extract_facts_from_interaction(user_input, agent_response) do
    # Simple fact extraction using pattern matching
    facts = []

    # Extract user preferences
    preference_patterns = [
      ~r/I (prefer|like|want) (.+)/i,
      ~r/I (don't like|dislike|hate) (.+)/i,
      ~r/Please (always|never) (.+)/i
    ]

    user_facts =
      Enum.flat_map(preference_patterns, fn pattern ->
        case Regex.run(pattern, user_input) do
          [_, preference_type, content] ->
            importance = if preference_type in ["always", "never"], do: 0.9, else: 0.7

            [
              {%{type: "user_preference", preference: preference_type, content: content}, importance}
            ]

          nil ->
            []
        end
      end)

    # Extract knowledge from agent response
    knowledge_patterns = [
      ~r/I (understand|learned|noted) that (.+)/i,
      ~r/Based on your (.+), I will (.+)/i
    ]

    agent_facts =
      Enum.flat_map(knowledge_patterns, fn pattern ->
        case Regex.run(pattern, agent_response) do
          [_, context, knowledge] ->
            [{%{type: "learned_knowledge", context: context, knowledge: knowledge}, 0.8}]

          nil ->
            []
        end
      end)

    facts ++ user_facts ++ agent_facts
  end

  defp calculate_interaction_importance(messages, response) do
    # Calculate importance based on various factors
    user_message_count = Enum.count(messages, &(&1.role == "user"))
    total_length = Enum.sum(Enum.map(messages, &String.length(&1.content || "")))
    response_length = String.length(response.content || "")

    # Base importance
    base = min(user_message_count / 5.0, 1.0)

    # Length factor
    length_factor = min((total_length + response_length) / 1000, 1.0)

    # Question/answer pattern boost
    last_message = List.last(messages)

    question_boost =
      if last_message && String.contains?(last_message.content || "", "?"), do: 0.2, else: 0.0

    min(base + length_factor * 0.3 + question_boost, 1.0)
  end

  defp enforce_short_term_capacity(agent_id, state) do
    config = Map.get(state.agent_configs, agent_id, %{short_term_capacity: 100})
    capacity = Map.get(config, :short_term_capacity, 100)

    # Count current memories for this agent
    pattern = {{agent_id, :_}, :_}

    current_memories =
      state.short_term_memories
      |> :ets.match(pattern)
      |> Enum.map(fn [memory] -> memory end)
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

    if length(current_memories) > capacity do
      # Remove oldest memories beyond capacity
      to_remove = Enum.drop(current_memories, capacity)

      Enum.each(to_remove, fn memory ->
        key = {agent_id, memory.id}
        :ets.delete(state.short_term_memories, key)
      end)

      Logger.debug("Removed #{length(to_remove)} old short-term memories for agent #{agent_id}")
    end

    state
  end

  defp filter_memories_by_criteria(memories, importance_min, since) do
    Enum.filter(memories, fn memory ->
      importance_ok = memory.importance >= importance_min

      since_ok =
        case since do
          nil -> true
          since_dt -> DateTime.compare(memory.created_at, since_dt) != :lt
        end

      # Check if not expired
      not_expired =
        case memory.expires_at do
          nil ->
            true

          expires_at ->
            DateTime.utc_now()
            |> DateTime.truncate(:second)
            |> DateTime.truncate(:second)
            |> DateTime.before?(expires_at)
        end

      importance_ok and since_ok and not_expired
    end)
  end

  defp convert_fact_to_memory(fact) do
    %{
      id: fact.id || generate_memory_id(),
      agent_id: extract_agent_id_from_fact(fact),
      type: convert_fact_type_to_memory_type(fact.type),
      content: fact.content,
      importance: fact.importance || 0.5,
      created_at: fact.stored_at || DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      expires_at: nil,
      metadata: fact.metadata || %{}
    }
  end

  defp extract_agent_id_from_fact(fact) do
    # Extract agent ID from fact metadata or scope
    case fact.metadata do
      %{agent_id: agent_id} -> agent_id
      _ -> "unknown"
    end
  end

  defp convert_fact_type_to_memory_type("long_term_memory"), do: :long_term
  defp convert_fact_type_to_memory_type("vector_memory"), do: :vector
  defp convert_fact_type_to_memory_type("episodic_memory"), do: :episodic
  defp convert_fact_type_to_memory_type(_), do: :long_term

  defp should_delete_memory?(memory, older_than, importance_max) do
    age_check =
      case older_than do
        nil -> true
        older_than_dt -> DateTime.before?(memory.created_at, older_than_dt)
      end

    importance_check = memory.importance <= importance_max

    age_check and importance_check
  end

  defp process_consolidation_queue(queue, target_agent_id) do
    _items_to_process = []
    _remaining_queue = queue

    # For simplicity, process a batch of items
    {items_to_process, remaining_queue} = extract_consolidation_batch(queue, target_agent_id, 10)

    {items_to_process, remaining_queue}
  end

  defp extract_consolidation_batch(queue, target_agent_id, max_items) do
    extract_consolidation_batch_impl(queue, target_agent_id, max_items, [], :queue.new())
  end

  defp extract_consolidation_batch_impl(queue, target_agent_id, max_items, acc, remaining) when max_items > 0 do
    case :queue.out(queue) do
      {{:value, item}, rest} ->
        if is_nil(target_agent_id) or item.agent_id == target_agent_id do
          extract_consolidation_batch_impl(
            rest,
            target_agent_id,
            max_items - 1,
            [item | acc],
            remaining
          )
        else
          new_remaining = :queue.in(item, remaining)
          extract_consolidation_batch_impl(rest, target_agent_id, max_items, acc, new_remaining)
        end

      {:empty, _} ->
        {acc, remaining}
    end
  end

  defp extract_consolidation_batch_impl(queue, _target_agent_id, 0, acc, remaining) do
    # Add remaining items back to queue
    final_remaining = :queue.join(remaining, queue)
    {acc, final_remaining}
  end

  defp perform_memory_consolidation(consolidation_item) do
    # Perform actual consolidation logic
    # This could involve:
    # - Merging similar memories
    # - Promoting important short-term memories to long-term
    # - Creating summaries of conversation episodes
    # - Updating vector embeddings

    Logger.debug("Consolidating memory for agent #{consolidation_item.agent_id}")

    # For now, just log the consolidation
    :ok
  end

  defp count_agent_short_term_memories(agent_id, state) do
    pattern = {{agent_id, :_}, :_}

    state.short_term_memories
    |> :ets.match(pattern)
    |> length()
  end

  defp count_active_agents(state) do
    pattern = {{:_, :_}, :_}

    state.short_term_memories
    |> :ets.match(pattern)
    |> Enum.map(fn [memory] -> memory.agent_id end)
    |> Enum.uniq()
    |> length()
  end

  defp get_memory_usage_bytes(state) do
    # Get approximate memory usage
    # Words to bytes
    ets_memory = :ets.info(state.short_term_memories, :memory) * 8

    %{
      ets_table_bytes: ets_memory,
      process_memory_bytes: Process.info(self(), :memory)[:memory]
    }
  end

  defp perform_consolidation_cycle(state) do
    Logger.debug("Starting memory consolidation cycle")

    # Process pending consolidations
    new_state = consolidate_memories_impl(nil, state)

    # Update metrics
    new_metrics = Map.update!(new_state.metrics, :consolidations_performed, &(&1 + 1))

    %{new_state | metrics: new_metrics}
  end

  defp perform_cleanup_cycle(state) do
    Logger.debug("Starting memory cleanup cycle")

    # Clean up expired short-term memories
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    all_memories = :ets.tab2list(state.short_term_memories)

    expired_keys =
      all_memories
      |> Enum.filter(fn {_key, memory} ->
        case memory.expires_at do
          nil -> false
          expires_at -> DateTime.compare(now, expires_at) != :lt
        end
      end)
      |> Enum.map(fn {key, _memory} -> key end)

    # Delete expired memories
    Enum.each(expired_keys, fn key ->
      :ets.delete(state.short_term_memories, key)
    end)

    if length(expired_keys) > 0 do
      Logger.info("Cleaned up #{length(expired_keys)} expired memories")
    end

    # Update metrics
    new_metrics = Map.update!(state.metrics, :cleanup_cycles, &(&1 + 1))

    %{state | metrics: new_metrics}
  end

  defp schedule_consolidation do
    Process.send_after(self(), :consolidation_cycle, @consolidation_interval)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_cycle, @cleanup_interval)
  end
end
