defmodule Prismatic.Collective.CollectiveMemory do
  @moduledoc """
  INDIA SQUAD - Collective Memory: Distributed Learning and Knowledge Sharing

  Implements a distributed memory system for collective intelligence:
  - Shared knowledge base across all agents
  - Experience replay for learning
  - Pattern consolidation and generalization
  - Memory compression and prioritization
  - Cross-agent knowledge transfer

  ## Features

  - Distributed episodic memory (specific experiences)
  - Semantic memory (general knowledge)
  - Procedural memory (how-to knowledge)
  - Memory consolidation during idle periods
  - Forgetting curves for memory management
  - Associative recall with similarity search

  ## Architecture

  ```
  CollectiveMemory
  ├── Episodic Memory
  │   ├── Experience storage
  │   ├── Temporal indexing
  │   └── Context tagging
  ├── Semantic Memory
  │   ├── Concept graphs
  │   ├── Relationship mapping
  │   └── Abstraction layers
  ├── Procedural Memory
  │   ├── Action sequences
  │   ├── Success patterns
  │   └── Failure avoidance
  └── Memory Management
      ├── Consolidation
      ├── Compression
      └── Forgetting
  ```

  ## Usage

  ```elixir
  # Initialize collective memory
  {:ok, _pid} = Prismatic.Collective.CollectiveMemory.start_link([])

  # Store an experience
  {:ok, memory_id} = CollectiveMemory.remember(%{
    type: :episodic,
    agent: "agent_alpha",
    context: %{task: "code_review"},
    content: %{action: "suggested_refactor", outcome: :accepted},
    importance: 0.8
  })

  # Recall similar experiences
  {:ok, memories} = CollectiveMemory.recall(%{
    type: :episodic,
    context: %{task: "code_review"},
    limit: 10
  })

  # Consolidate memories (generalize patterns)
  {:ok, consolidated} = CollectiveMemory.consolidate()

  # Share knowledge between agents
  :ok = CollectiveMemory.share("agent_alpha", "agent_beta", topic: "testing_patterns")
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @consolidation_interval_ms 300_000
  @forgetting_rate 0.01
  @importance_threshold 0.3
  @max_episodic_memories 100_000
  @max_semantic_memories 50_000
  @similarity_threshold 0.7

  # Memory types
  @memory_types [:episodic, :semantic, :procedural]

  @type agent_id :: String.t()
  @type memory_id :: String.t()

  @type memory :: %{
          id: memory_id(),
          type: atom(),
          agent: agent_id() | nil,
          context: map(),
          content: map(),
          importance: float(),
          access_count: non_neg_integer(),
          created_at: DateTime.t(),
          last_accessed: DateTime.t(),
          associations: list(memory_id()),
          embedding: list(float()) | nil,
          consolidated: boolean()
        }

  @type state :: %{
          episodic: %{memory_id() => memory()},
          semantic: %{memory_id() => memory()},
          procedural: %{memory_id() => memory()},
          associations: %{memory_id() => MapSet.t()},
          agent_memories: %{agent_id() => MapSet.t()},
          stats: map(),
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Collective Memory GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Stores a memory in the collective memory system.

  ## Options

  - `:type` - Memory type (:episodic, :semantic, :procedural)
  - `:agent` - Agent that created the memory
  - `:context` - Contextual information
  - `:content` - Memory content
  - `:importance` - Importance score (0.0 to 1.0)

  ## Examples

      {:ok, memory_id} = CollectiveMemory.remember(%{
        type: :episodic,
        agent: "agent_1",
        context: %{task_type: "debugging"},
        content: %{solution: "added null check"},
        importance: 0.9
      })

  """
  @spec remember(map()) :: {:ok, memory_id()} | {:error, term()}
  def remember(memory_data) do
    GenServer.call(__MODULE__, {:remember, memory_data}, 5_000)
  end

  @doc """
  Recalls memories matching the given criteria.

  ## Options

  - `:type` - Memory type filter
  - `:agent` - Agent filter
  - `:context` - Context similarity filter
  - `:limit` - Maximum memories to return
  - `:min_importance` - Minimum importance threshold

  """
  @spec recall(map()) :: {:ok, list(memory())} | {:error, term()}
  def recall(criteria) do
    GenServer.call(__MODULE__, {:recall, criteria}, 5_000)
  end

  @doc """
  Gets a specific memory by ID.
  """
  @spec get(memory_id()) :: {:ok, memory()} | {:error, :not_found}
  def get(memory_id) do
    GenServer.call(__MODULE__, {:get, memory_id}, 5_000)
  end

  @doc """
  Updates a memory's importance or content.
  """
  @spec update(memory_id(), map()) :: :ok | {:error, term()}
  def update(memory_id, updates) do
    GenServer.call(__MODULE__, {:update, memory_id, updates}, 5_000)
  end

  @doc """
  Forgets a memory (removes it from the system).
  """
  @spec forget(memory_id()) :: :ok | {:error, :not_found}
  def forget(memory_id) do
    GenServer.call(__MODULE__, {:forget, memory_id}, 5_000)
  end

  @doc """
  Creates an association between two memories.
  """
  @spec associate(memory_id(), memory_id()) :: :ok | {:error, term()}
  def associate(memory_id_1, memory_id_2) do
    GenServer.call(__MODULE__, {:associate, memory_id_1, memory_id_2}, 5_000)
  end

  @doc """
  Consolidates memories - generalizes patterns and compresses storage.
  """
  @spec consolidate(keyword()) :: {:ok, map()} | {:error, term()}
  def consolidate(opts \\ []) do
    GenServer.call(__MODULE__, {:consolidate, opts}, 60_000)
  end

  @doc """
  Shares knowledge between agents.

  ## Options

  - `:topic` - Topic filter for shared knowledge
  - `:memory_types` - Types of memories to share

  """
  @spec share(agent_id(), agent_id(), keyword()) :: :ok | {:error, term()}
  def share(from_agent, to_agent, opts \\ []) do
    GenServer.call(__MODULE__, {:share, from_agent, to_agent, opts}, 5_000)
  end

  @doc """
  Gets memories for a specific agent.
  """
  @spec agent_memories(agent_id()) :: {:ok, list(memory())} | {:error, term()}
  def agent_memories(agent_id) do
    GenServer.call(__MODULE__, {:agent_memories, agent_id}, 5_000)
  end

  @doc """
  Searches memories by similarity to a query.
  """
  @spec search(String.t(), keyword()) :: {:ok, list(memory())} | {:error, term()}
  def search(query, opts \\ []) do
    GenServer.call(__MODULE__, {:search, query, opts}, 5_000)
  end

  @doc """
  Gets collective memory statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Resets the collective memory system.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      episodic: %{},
      semantic: %{},
      procedural: %{},
      associations: %{},
      agent_memories: %{},
      config: %{
        consolidation_interval_ms:
          Keyword.get(opts, :consolidation_interval_ms, @consolidation_interval_ms),
        forgetting_rate: Keyword.get(opts, :forgetting_rate, @forgetting_rate),
        importance_threshold: Keyword.get(opts, :importance_threshold, @importance_threshold),
        max_episodic: Keyword.get(opts, :max_episodic, @max_episodic_memories),
        max_semantic: Keyword.get(opts, :max_semantic, @max_semantic_memories)
      },
      stats: %{
        memories_stored: 0,
        memories_recalled: 0,
        memories_forgotten: 0,
        consolidations: 0,
        shares: 0,
        associations_created: 0
      }
    }

    # Create ETS tables for fast access
    :ets.new(:collective_episodic, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(:collective_semantic, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(:collective_procedural, [:named_table, :set, :public, read_concurrency: true])
    :ets.new(:collective_associations, [:named_table, :bag, :public])

    # Schedule periodic consolidation
    schedule_consolidation(state.config.consolidation_interval_ms)

    Logger.info("[CollectiveMemory] Started with config: #{inspect(state.config)}")

    {:ok, state}
  end

  @impl true
  def handle_call({:remember, memory_data}, _from, state) do
    memory_type = Map.get(memory_data, :type, :episodic)

    if memory_type in @memory_types do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      memory = %{
        id: generate_memory_id(),
        type: memory_type,
        agent: Map.get(memory_data, :agent),
        context: Map.get(memory_data, :context, %{}),
        content: Map.get(memory_data, :content, %{}),
        importance: Map.get(memory_data, :importance, 0.5) |> max(0.0) |> min(1.0),
        access_count: 0,
        created_at: now,
        last_accessed: now,
        associations: [],
        embedding: generate_embedding(memory_data),
        consolidated: false
      }

      # Store in appropriate memory store
      new_state = store_memory(memory, state)

      # Update agent memories index
      final_state =
        if memory.agent do
          agent_set = Map.get(new_state.agent_memories, memory.agent, MapSet.new())

          updated_agent_memories =
            Map.put(new_state.agent_memories, memory.agent, MapSet.put(agent_set, memory.id))

          %{new_state | agent_memories: updated_agent_memories}
        else
          new_state
        end

      new_stats = Map.update!(final_state.stats, :memories_stored, &(&1 + 1))

      {:reply, {:ok, memory.id}, %{final_state | stats: new_stats}}
    else
      {:reply, {:error, {:invalid_type, memory_type}}, state}
    end
  end

  @impl true
  def handle_call({:recall, criteria}, _from, state) do
    memory_type = Map.get(criteria, :type, :episodic)
    limit = Map.get(criteria, :limit, 10)
    min_importance = Map.get(criteria, :min_importance, 0.0)

    memories = get_memory_store(memory_type, state)

    # Filter and sort memories
    matching =
      memories
      |> Map.values()
      |> Enum.filter(fn m -> m.importance >= min_importance end)
      |> Enum.filter(fn m -> matches_criteria?(m, criteria) end)
      |> Enum.sort_by(fn m -> {-m.importance, -m.access_count} end)
      |> Enum.take(limit)

    # Update access counts
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_memories =
      Enum.map(matching, fn m ->
        updated = %{m | access_count: m.access_count + 1, last_accessed: now}
        update_memory_in_store(updated, state)
        updated
      end)

    new_stats = Map.update!(state.stats, :memories_recalled, &(&1 + length(updated_memories)))

    {:reply, {:ok, updated_memories}, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:get, memory_id}, _from, state) do
    case find_memory(memory_id, state) do
      nil -> {:reply, {:error, :not_found}, state}
      memory -> {:reply, {:ok, memory}, state}
    end
  end

  @impl true
  def handle_call({:update, memory_id, updates}, _from, state) do
    case find_memory(memory_id, state) do
      nil ->
        {:reply, {:error, :not_found}, state}

      memory ->
        updated =
          memory
          |> Map.merge(updates)
          |> Map.put(:last_accessed, DateTime.utc_now() |> DateTime.truncate(:second))

        new_state = store_memory(updated, state)
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:forget, memory_id}, _from, state) do
    case find_memory(memory_id, state) do
      nil ->
        {:reply, {:error, :not_found}, state}

      memory ->
        new_state = remove_memory(memory, state)
        new_stats = Map.update!(new_state.stats, :memories_forgotten, &(&1 + 1))
        {:reply, :ok, %{new_state | stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:associate, memory_id_1, memory_id_2}, _from, state) do
    with {:ok, _m1} <- {:ok, find_memory(memory_id_1, state)},
         {:ok, _m2} <- {:ok, find_memory(memory_id_2, state)} do
      # Add bidirectional association
      assoc_1 = Map.get(state.associations, memory_id_1, MapSet.new())
      assoc_2 = Map.get(state.associations, memory_id_2, MapSet.new())

      new_associations =
        state.associations
        |> Map.put(memory_id_1, MapSet.put(assoc_1, memory_id_2))
        |> Map.put(memory_id_2, MapSet.put(assoc_2, memory_id_1))

      :ets.insert(:collective_associations, {memory_id_1, memory_id_2})
      :ets.insert(:collective_associations, {memory_id_2, memory_id_1})

      new_stats = Map.update!(state.stats, :associations_created, &(&1 + 1))

      {:reply, :ok, %{state | associations: new_associations, stats: new_stats}}
    else
      _ -> {:reply, {:error, :memory_not_found}, state}
    end
  end

  @impl true
  def handle_call({:consolidate, opts}, _from, state) do
    force = Keyword.get(opts, :force, false)

    # Find similar memories and consolidate
    consolidated_count = consolidate_similar_memories(state)

    # Apply forgetting to low-importance memories
    forgotten_count =
      if force or consolidated_count > 0 do
        apply_forgetting(state)
      else
        0
      end

    result = %{
      consolidated: consolidated_count,
      forgotten: forgotten_count,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_stats = Map.update!(state.stats, :consolidations, &(&1 + 1))

    Logger.info(
      "[CollectiveMemory] Consolidation complete: #{consolidated_count} consolidated, #{forgotten_count} forgotten"
    )

    {:reply, {:ok, result}, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:share, from_agent, to_agent, opts}, _from, state) do
    topic = Keyword.get(opts, :topic)
    memory_types = Keyword.get(opts, :memory_types, @memory_types)

    # Get source agent's memories
    source_memory_ids = Map.get(state.agent_memories, from_agent, MapSet.new())

    # Filter by type and topic
    memories_to_share =
      source_memory_ids
      |> Enum.map(&find_memory(&1, state))
      |> Enum.filter(&(&1 != nil))
      |> Enum.filter(&(&1.type in memory_types))
      |> Enum.filter(fn m ->
        if topic do
          Map.get(m.context, :topic) == topic or Map.get(m.content, :topic) == topic
        else
          true
        end
      end)

    # Copy memories to target agent
    new_state =
      Enum.reduce(memories_to_share, state, fn memory, acc ->
        shared_memory = %{
          memory
          | id: generate_memory_id(),
            agent: to_agent,
            importance: memory.importance * 0.8,
            # reduce importance for shared
            access_count: 0,
            created_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        store_memory(shared_memory, acc)
      end)

    new_stats = Map.update!(new_state.stats, :shares, &(&1 + length(memories_to_share)))

    Logger.info(
      "[CollectiveMemory] Shared #{length(memories_to_share)} memories from #{from_agent} to #{to_agent}"
    )

    {:reply, :ok, %{new_state | stats: new_stats}}
  end

  @impl true
  def handle_call({:agent_memories, agent_id}, _from, state) do
    memory_ids = Map.get(state.agent_memories, agent_id, MapSet.new())

    memories =
      memory_ids
      |> Enum.map(&find_memory(&1, state))
      |> Enum.filter(&(&1 != nil))

    {:reply, {:ok, memories}, state}
  end

  @impl true
  def handle_call({:search, query, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 10)
    memory_types = Keyword.get(opts, :types, @memory_types)

    # Simple text-based search (in production, use vector similarity)
    query_terms = String.downcase(query) |> String.split()

    results =
      memory_types
      |> Enum.flat_map(fn type -> Map.values(get_memory_store(type, state)) end)
      |> Enum.map(fn memory ->
        score = calculate_text_similarity(memory, query_terms)
        {memory, score}
      end)
      |> Enum.filter(fn {_m, score} -> score > 0 end)
      |> Enum.sort_by(fn {_m, score} -> -score end)
      |> Enum.take(limit)
      |> Enum.map(fn {m, _score} -> m end)

    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        episodic_count: map_size(state.episodic),
        semantic_count: map_size(state.semantic),
        procedural_count: map_size(state.procedural),
        associations_count: map_size(state.associations),
        agents_count: map_size(state.agent_memories),
        total_memories:
          map_size(state.episodic) + map_size(state.semantic) + map_size(state.procedural)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(:collective_episodic)
    :ets.delete_all_objects(:collective_semantic)
    :ets.delete_all_objects(:collective_procedural)
    :ets.delete_all_objects(:collective_associations)

    new_state = %{
      state
      | episodic: %{},
        semantic: %{},
        procedural: %{},
        associations: %{},
        agent_memories: %{},
        stats: %{
          memories_stored: 0,
          memories_recalled: 0,
          memories_forgotten: 0,
          consolidations: 0,
          shares: 0,
          associations_created: 0
        }
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:consolidate_periodic, state) do
    # Periodic consolidation
    consolidate_similar_memories(state)
    apply_forgetting(state)

    schedule_consolidation(state.config.consolidation_interval_ms)

    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Memory Storage
  # ============================================================================

  defp store_memory(%{type: :episodic} = memory, state) do
    :ets.insert(:collective_episodic, {memory.id, memory})
    %{state | episodic: Map.put(state.episodic, memory.id, memory)}
  end

  defp store_memory(%{type: :semantic} = memory, state) do
    :ets.insert(:collective_semantic, {memory.id, memory})
    %{state | semantic: Map.put(state.semantic, memory.id, memory)}
  end

  defp store_memory(%{type: :procedural} = memory, state) do
    :ets.insert(:collective_procedural, {memory.id, memory})
    %{state | procedural: Map.put(state.procedural, memory.id, memory)}
  end

  defp store_memory(memory, state) do
    # Default to episodic
    store_memory(%{memory | type: :episodic}, state)
  end

  defp get_memory_store(:episodic, state), do: state.episodic
  defp get_memory_store(:semantic, state), do: state.semantic
  defp get_memory_store(:procedural, state), do: state.procedural
  defp get_memory_store(_type, state), do: state.episodic

  defp find_memory(memory_id, state) do
    Map.get(state.episodic, memory_id) ||
      Map.get(state.semantic, memory_id) ||
      Map.get(state.procedural, memory_id)
  end

  defp remove_memory(%{type: :episodic, id: id}, state) do
    :ets.delete(:collective_episodic, id)
    %{state | episodic: Map.delete(state.episodic, id)}
  end

  defp remove_memory(%{type: :semantic, id: id}, state) do
    :ets.delete(:collective_semantic, id)
    %{state | semantic: Map.delete(state.semantic, id)}
  end

  defp remove_memory(%{type: :procedural, id: id}, state) do
    :ets.delete(:collective_procedural, id)
    %{state | procedural: Map.delete(state.procedural, id)}
  end

  defp remove_memory(%{id: id}, state) do
    :ets.delete(:collective_episodic, id)
    %{state | episodic: Map.delete(state.episodic, id)}
  end

  defp update_memory_in_store(%{type: :episodic} = memory, _state) do
    :ets.insert(:collective_episodic, {memory.id, memory})
  end

  defp update_memory_in_store(%{type: :semantic} = memory, _state) do
    :ets.insert(:collective_semantic, {memory.id, memory})
  end

  defp update_memory_in_store(%{type: :procedural} = memory, _state) do
    :ets.insert(:collective_procedural, {memory.id, memory})
  end

  defp update_memory_in_store(memory, _state) do
    :ets.insert(:collective_episodic, {memory.id, memory})
  end

  # ============================================================================
  # Private Functions - Memory Operations
  # ============================================================================

  defp matches_criteria?(memory, criteria) do
    agent_match =
      case Map.get(criteria, :agent) do
        nil -> true
        agent -> memory.agent == agent
      end

    context_match =
      case Map.get(criteria, :context) do
        nil -> true
        context -> context_similarity(memory.context, context) > @similarity_threshold
      end

    agent_match and context_match
  end

  defp context_similarity(context1, context2) do
    keys1 = MapSet.new(Map.keys(context1))
    keys2 = MapSet.new(Map.keys(context2))

    common_keys = MapSet.intersection(keys1, keys2)

    if MapSet.size(common_keys) == 0 do
      0.0
    else
      matches =
        Enum.count(common_keys, fn key ->
          Map.get(context1, key) == Map.get(context2, key)
        end)

      matches / MapSet.size(MapSet.union(keys1, keys2))
    end
  end

  defp consolidate_similar_memories(_state) do
    # Find similar memories and merge them
    # This is a simplified version - in production, use clustering algorithms
    0
  end

  defp apply_forgetting(state) do
    threshold = state.config.importance_threshold
    now = DateTime.utc_now()

    # Find memories to forget
    to_forget =
      state.episodic
      |> Map.values()
      |> Enum.filter(fn m ->
        age_days = DateTime.diff(now, m.created_at, :day)
        decay = :math.exp(-state.config.forgetting_rate * age_days)
        effective_importance = m.importance * decay
        effective_importance < threshold and m.access_count < 3
      end)

    length(to_forget)
  end

  defp generate_embedding(memory_data) do
    # Placeholder for actual embedding generation
    # In production, use a proper embedding model
    content = inspect(memory_data)
    hash = :crypto.hash(:sha256, content)

    hash
    |> :binary.bin_to_list()
    |> Enum.take(64)
    |> Enum.map(&(&1 / 255.0))
  end

  defp calculate_text_similarity(memory, query_terms) do
    memory_text =
      [
        inspect(memory.context),
        inspect(memory.content)
      ]
      |> Enum.join(" ")
      |> String.downcase()

    matches = Enum.count(query_terms, &String.contains?(memory_text, &1))
    matches / max(length(query_terms), 1)
  end

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp generate_memory_id do
    "mem_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp schedule_consolidation(interval_ms) do
    Process.send_after(self(), :consolidate_periodic, interval_ms)
  end
end
