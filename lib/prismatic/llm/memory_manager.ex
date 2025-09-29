defmodule Prismatic.LLM.MemoryManager do
  @moduledoc """
  Memory management system for LLM conversations.

  Handles four types of memory:
  - **Short-term**: Recent conversation context (last 10-20 turns)
  - **Long-term**: Important facts and insights across conversations
  - **Episodic**: Significant events and milestones
  - **Vector**: Semantic search-enabled content embeddings

  ## Memory Policies

  - `:auto_inject` - Automatically include relevant memories based on context
  - `:include_recent` - Include only recent short-term memories
  - `:include_important` - Include high-scoring long-term and episodic memories
  - `:semantic_search` - Use vector search to find relevant memories
  - `:explicit_only` - Only include explicitly requested memories
  - `:disabled` - No memory injection

  ## Example Usage

      # Store a new memory
      {:ok, memory} = MemoryManager.store_memory(
        scope: :conversation,
        scope_id: conversation_id,
        kind: :short,
        content: "User prefers concise explanations",
        score: 0.8
      )

      # Retrieve relevant memories
      {:ok, memories} = MemoryManager.get_relevant_memories(
        conversation_id,
        :auto_inject
      )

      # Update memory importance
      MemoryManager.update_memory_score(memory_id, 0.9)
  """

  alias Prismatic.LLM.Contracts.MemoryItem
  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.LlmMemories

  require Logger

  @type memory_policy :: :auto_inject | :include_recent | :include_important |
                        :semantic_search | :explicit_only | :disabled
  @type scope :: :agent | :conversation | :thread | :global
  @type kind :: :short | :long | :episodic | :vector

  @short_term_limit 20
  @importance_threshold 0.7
  @memory_ttl_days 30

  @doc """
  Store a new memory item.
  """
  @spec store_memory(map()) :: {:ok, MemoryItem.t()} | {:error, atom()}
  def store_memory(params) do
    attrs = %{
      id: Ecto.UUID.generate(),
      scope: Map.fetch!(params, :scope),
      scope_id: Map.fetch!(params, :scope_id),
      kind: Map.fetch!(params, :kind),
      content: Map.fetch!(params, :content),
      score: Map.get(params, :score, 0.5),
      ttl: calculate_ttl(Map.get(params, :kind)),
      source_turn_id: Map.get(params, :source_turn_id)
    }

    case Repo.insert(LlmMemories.changeset(%LlmMemories{}, attrs)) do
      {:ok, memory} ->
        {:ok, to_contract(memory)}

      {:error, changeset} ->
        Logger.warning("Failed to store memory: #{inspect(changeset.errors)}")
        {:error, :storage_failed}
    end
  end

  @doc """
  Retrieve relevant memories based on policy.
  """
  @spec get_relevant_memories(String.t(), memory_policy()) ::
    {:ok, [MemoryItem.t()]} | {:error, atom()}
  def get_relevant_memories(scope_id, policy) do
    case policy do
      :disabled ->
        {:ok, []}

      :auto_inject ->
        get_auto_injected_memories(scope_id)

      :include_recent ->
        get_recent_memories(scope_id)

      :include_important ->
        get_important_memories(scope_id)

      :semantic_search ->
        get_semantic_memories(scope_id)

      :explicit_only ->
        {:ok, []}
    end
  end

  @doc """
  Update memory score (importance).
  """
  @spec update_memory_score(String.t(), float()) :: :ok | {:error, atom()}
  def update_memory_score(memory_id, new_score) when new_score >= 0.0 and new_score <= 1.0 do
    case Repo.get(LlmMemories, memory_id) do
      nil ->
        {:error, :not_found}

      memory ->
        changeset = LlmMemories.changeset(memory, %{score: new_score})

        case Repo.update(changeset) do
          {:ok, _} -> :ok
          {:error, _} -> {:error, :update_failed}
        end
    end
  end

  @doc """
  Clean up expired memories.
  """
  @spec cleanup_expired_memories() :: {:ok, non_neg_integer()}
  def cleanup_expired_memories do
    now = NaiveDateTime.utc_now()

    {count, _} =
      from(m in LlmMemories, where: not is_nil(m.ttl) and m.ttl < ^now)
      |> Repo.delete_all()

    Logger.info("Cleaned up #{count} expired memories")
    {:ok, count}
  end

  @doc """
  Extract facts from conversation turn for memory storage.
  """
  @spec extract_facts_from_turn(String.t(), String.t(), String.t()) ::
    {:ok, [map()]} | {:error, atom()}
  def extract_facts_from_turn(turn_id, content, conversation_id) do
    # This would typically use an LLM to extract structured facts
    # For now, we'll use simple heuristics

    facts = []

    # Extract user preferences
    facts = if String.contains?(String.downcase(content), ["prefer", "like", "want"]) do
      [%{
        scope: :conversation,
        scope_id: conversation_id,
        kind: :long,
        content: "User preference: #{extract_preference(content)}",
        score: 0.8,
        source_turn_id: turn_id
      } | facts]
    else
      facts
    end

    # Extract important information
    facts = if String.contains?(String.downcase(content), ["important", "remember", "note"]) do
      [%{
        scope: :conversation,
        scope_id: conversation_id,
        kind: :long,
        content: "Important: #{String.trim(content)}",
        score: 0.9,
        source_turn_id: turn_id
      } | facts]
    else
      facts
    end

    # Store conversation context as short-term memory
    facts = [%{
      scope: :conversation,
      scope_id: conversation_id,
      kind: :short,
      content: String.slice(content, 0, 500),  # Truncate for storage
      score: 0.5,
      source_turn_id: turn_id
    } | facts]

    {:ok, facts}
  end

  @doc """
  Store multiple extracted facts.
  """
  @spec store_extracted_facts([map()]) :: {:ok, [MemoryItem.t()]} | {:error, atom()}
  def store_extracted_facts(facts) do
    results = Enum.map(facts, &store_memory/1)

    case Enum.split_with(results, &match?({:ok, _}, &1)) do
      {successes, []} ->
        memories = Enum.map(successes, &elem(&1, 1))
        {:ok, memories}

      {_successes, failures} ->
        Logger.warning("Some facts failed to store: #{inspect(failures)}")
        {:error, :partial_failure}
    end
  end

  @doc """
  Get memory statistics for a scope.
  """
  @spec get_memory_stats(String.t()) :: {:ok, map()}
  def get_memory_stats(scope_id) do
    stats =
      from(m in LlmMemories, where: m.scope_id == ^scope_id)
      |> Repo.aggregate(:count, :id)

    kind_stats =
      from(m in LlmMemories,
           where: m.scope_id == ^scope_id,
           group_by: m.kind,
           select: {m.kind, count(m.id)})
      |> Repo.all()
      |> Map.new()

    {:ok, %{
      total_memories: stats,
      by_kind: kind_stats,
      avg_score: get_average_score(scope_id)
    }}
  end

  # Private functions

  defp get_auto_injected_memories(scope_id) do
    # Combine recent short-term and important long-term memories
    recent_query =
      from(m in LlmMemories,
           where: m.scope_id == ^scope_id and m.kind == :short,
           order_by: [desc: m.inserted_at],
           limit: 10)

    important_query =
      from(m in LlmMemories,
           where: m.scope_id == ^scope_id and
                  m.kind in [:long, :episodic] and
                  m.score >= @importance_threshold,
           order_by: [desc: m.score],
           limit: 5)

    recent_memories = Repo.all(recent_query)
    important_memories = Repo.all(important_query)

    all_memories = (recent_memories ++ important_memories)
    |> Enum.uniq_by(& &1.id)
    |> Enum.map(&to_contract/1)

    {:ok, all_memories}
  end

  defp get_recent_memories(scope_id) do
    memories =
      from(m in LlmMemories,
           where: m.scope_id == ^scope_id and m.kind == :short,
           order_by: [desc: m.inserted_at],
           limit: @short_term_limit)
      |> Repo.all()
      |> Enum.map(&to_contract/1)

    {:ok, memories}
  end

  defp get_important_memories(scope_id) do
    memories =
      from(m in LlmMemories,
           where: m.scope_id == ^scope_id and
                  m.kind in [:long, :episodic] and
                  m.score >= @importance_threshold,
           order_by: [desc: m.score],
           limit: 10)
      |> Repo.all()
      |> Enum.map(&to_contract/1)

    {:ok, memories}
  end

  defp get_semantic_memories(scope_id) do
    # This would use vector search in a real implementation
    # For now, return high-scoring memories
    memories =
      from(m in LlmMemories,
           where: m.scope_id == ^scope_id and m.kind == :vector,
           order_by: [desc: m.score],
           limit: 5)
      |> Repo.all()
      |> Enum.map(&to_contract/1)

    {:ok, memories}
  end

  defp calculate_ttl(:short) do
    # Short-term memories expire in 7 days
    NaiveDateTime.utc_now()
    |> NaiveDateTime.add(7 * 24 * 60 * 60, :second)
  end

  defp calculate_ttl(:long) do
    # Long-term memories expire in 30 days
    NaiveDateTime.utc_now()
    |> NaiveDateTime.add(@memory_ttl_days * 24 * 60 * 60, :second)
  end

  defp calculate_ttl(:episodic) do
    # Episodic memories expire in 90 days
    NaiveDateTime.utc_now()
    |> NaiveDateTime.add(90 * 24 * 60 * 60, :second)
  end

  defp calculate_ttl(:vector) do
    # Vector memories expire in 60 days
    NaiveDateTime.utc_now()
    |> NaiveDateTime.add(60 * 24 * 60 * 60, :second)
  end

  defp extract_preference(content) do
    # Simple preference extraction
    content
    |> String.slice(0, 200)
    |> String.trim()
  end

  defp get_average_score(scope_id) do
    case Repo.aggregate(
      from(m in LlmMemories, where: m.scope_id == ^scope_id),
      :avg,
      :score
    ) do
      nil -> 0.0
      avg -> Float.round(avg, 2)
    end
  end

  defp to_contract(%LlmMemories{} = memory) do
    %MemoryItem{
      id: memory.id,
      scope: String.to_atom(memory.scope),
      scope_id: memory.scope_id,
      kind: String.to_atom(memory.kind),
      content: memory.content,
      score: memory.score || 0.0,
      ttl: memory.ttl,
      inserted_at: memory.inserted_at
    }
  end
end