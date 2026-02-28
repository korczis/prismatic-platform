defmodule Prismatic.LLM.MemoryManager do
  @moduledoc """
  Memory management system for LLM interactions.

  Handles:
  - Long-term memory storage and retrieval
  - Memory scoring and relevance ranking
  - Automatic memory injection into prompts
  - Memory consolidation and cleanup
  """

  require Logger
  import Ecto.Query, warn: false
  alias Prismatic.Repo
  alias PrismaticCore.Schema.LLM.Memory

  # Consolidation threshold - memories with score >= 0.8 trigger consolidation
  @consolidation_threshold 0.8

  # Maximum number of memories to return in searches
  @max_memories 50

  @doc """
  Updates the relevance score for a specific memory.

  ## Parameters
  - `memory_id` - The ID of the memory to update
  - `score` - The new score (0.0 to 1.0)

  ## Returns
  - `{:ok, updated_memory}` on success
  - `{:error, reason}` on failure
  """
  @spec update_memory_score(String.t() | integer(), float()) :: {:ok, map()} | {:error, term()}
  def update_memory_score(memory_id, score) when is_number(score) do
    with :ok <- validate_score(score),
         {:ok, memory} <- get_memory_by_id(memory_id),
         {:ok, updated_memory} <- update_memory_in_database(memory, score),
         :ok <- trigger_consolidation_if_needed(updated_memory) do
      {:ok,
       %{
         memory_id: updated_memory.id,
         score: updated_memory.score,
         updated_at: updated_memory.updated_at,
         consolidation_triggered: score >= @consolidation_threshold
       }}
    else
      {:error, :invalid_score} ->
        {:error, "Score must be between 0.0 and 1.0"}

      {:error, :not_found} ->
        {:error, "Memory with ID #{memory_id} not found"}

      {:error, reason} ->
        Logger.error("Failed to update memory score: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Retrieves relevant memories for a given entity and injection mode.

  ## Parameters
  - `entity_id` - The entity ID to retrieve memories for
  - `mode` - The injection mode (`:auto_inject`, `:manual`, etc.)

  ## Returns
  - `{:ok, memories}` on success
  - `{:error, reason}` on failure
  """
  @spec get_relevant_memories(String.t() | integer(), atom()) ::
          {:ok, list(map())} | {:error, term()}
  @spec get_relevant_memories(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_relevant_memories(entity_id, mode) when is_atom(mode) do
    try do
      memories =
        Memory
        |> where([m], m.agent_id == ^entity_id)
        |> where(
          [m],
          is_nil(m.expires_at) or
            m.expires_at > ^(DateTime.utc_now() |> DateTime.truncate(:second))
        )
        |> filter_by_mode(mode)
        |> order_by([m], desc: m.score, desc: m.updated_at)
        |> limit(@max_memories)
        |> Repo.all()
        |> Enum.map(&format_memory/1)

      {:ok, memories}
    rescue
      e ->
        Logger.error("Failed to retrieve memories for #{entity_id}: #{inspect(e)}")
        {:error, :database_error}
    end
  end

  @doc """
  Stores a new memory.

  ## Parameters
  - `entity_id` - The entity ID this memory relates to
  - `content` - The memory content
  - `metadata` - Additional metadata (optional)

  ## Returns
  - `{:ok, memory}` on success
  - `{:error, reason}` on failure
  """
  @spec store_memory(String.t() | integer(), String.t(), map()) :: {:ok, map()} | {:error, term()}
  def store_memory(entity_id, content, metadata \\ %{}) do
    attrs = %{
      agent_id: entity_id,
      memory_type: determine_memory_type(metadata),
      content: content,
      metadata: metadata,
      score: calculate_initial_score(content, metadata)
    }

    changeset = Memory.changeset(%Memory{}, attrs)

    case Repo.insert(changeset) do
      {:ok, memory} ->
        Logger.info("Memory stored successfully for entity #{entity_id}")
        {:ok, format_memory(memory)}

      {:error, changeset} ->
        errors =
          Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
            Enum.reduce(opts, msg, fn {key, value}, acc ->
              String.replace(acc, "%{#{key}}", to_string(value))
            end)
          end)

        Logger.error("Failed to store memory: #{inspect(errors)}")
        {:error, {:validation_failed, errors}}
    end
  end

  @doc """
  Deletes a memory by ID.

  ## Parameters
  - `memory_id` - The ID of the memory to delete

  ## Returns
  - `:ok` on success
  - `{:error, reason}` on failure
  """
  @spec delete_memory(String.t() | integer()) :: :ok | {:error, term()}
  def delete_memory(memory_id) do
    case get_memory_by_id(memory_id) do
      {:ok, memory} ->
        case Repo.delete(memory) do
          {:ok, _deleted_memory} ->
            Logger.info("Memory #{memory_id} deleted successfully")
            :ok

          {:error, changeset} ->
            Logger.error("Failed to delete memory #{memory_id}: #{inspect(changeset)}")
            {:error, :deletion_failed}
        end

      {:error, :not_found} ->
        {:error, "Memory with ID #{memory_id} not found"}

      {:error, reason} ->
        Logger.error("Failed to find memory for deletion: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Private helper functions

  @spec validate_score(float()) :: :ok | {:error, :invalid_score}
  defp validate_score(score) when is_number(score) and score >= 0.0 and score <= 1.0, do: :ok
  defp validate_score(_), do: {:error, :invalid_score}

  @spec get_memory_by_id(String.t() | integer()) :: {:ok, Memory.t()} | {:error, :not_found}
  defp get_memory_by_id(memory_id) do
    case Repo.get(Memory, memory_id) do
      nil -> {:error, :not_found}
      memory -> {:ok, memory}
    end
  end

  @spec update_memory_in_database(Memory.t(), float()) :: {:ok, Memory.t()} | {:error, term()}
  defp update_memory_in_database(memory, new_score) do
    changeset = Memory.score_changeset(memory, new_score)

    case Repo.update(changeset) do
      {:ok, updated_memory} -> {:ok, updated_memory}
      {:error, changeset} -> {:error, changeset}
    end
  end

  @spec trigger_consolidation_if_needed(Memory.t()) :: :ok
  defp trigger_consolidation_if_needed(%Memory{score: score})
       when score >= @consolidation_threshold do
    # In a full implementation, this would trigger background consolidation
    Logger.info("High-score memory detected (#{score}), consolidation triggered")
    :ok
  end

  defp trigger_consolidation_if_needed(_memory), do: :ok

  @spec filter_by_mode(Ecto.Query.t(), atom()) :: Ecto.Query.t()
  defp filter_by_mode(query, :auto_inject) do
    where(query, [m], m.memory_type in [:long, :vector])
  end

  defp filter_by_mode(query, :manual) do
    where(query, [m], m.memory_type in [:short, :episodic])
  end

  defp filter_by_mode(query, _mode), do: query

  @spec format_memory(Memory.t()) :: map()
  defp format_memory(%Memory{} = memory) do
    %{
      id: memory.id,
      agent_id: memory.agent_id,
      session_id: memory.session_id,
      memory_type: memory.memory_type,
      content: memory.content,
      metadata: memory.metadata,
      score: memory.score,
      expires_at: memory.expires_at,
      inserted_at: memory.inserted_at,
      updated_at: memory.updated_at
    }
  end

  @spec determine_memory_type(map()) :: atom()
  defp determine_memory_type(%{type: type}) when type in [:short, :long, :vector, :episodic],
    do: type

  defp determine_memory_type(%{session_id: session_id}) when not is_nil(session_id), do: :short
  defp determine_memory_type(%{embedding: embedding}) when is_list(embedding), do: :vector
  defp determine_memory_type(_), do: :long

  @spec calculate_initial_score(String.t(), map()) :: float()
  defp calculate_initial_score(content, metadata) do
    base_score =
      case String.length(content) do
        # Long content is more valuable
        len when len > 500 -> 0.8
        # Medium content
        len when len > 100 -> 0.6
        # Short content
        _ -> 0.4
      end

    # Adjust based on metadata
    priority_boost =
      case Map.get(metadata, :priority, :normal) do
        :high -> 0.2
        :critical -> 0.3
        _ -> 0.0
      end

    min(1.0, base_score + priority_boost)
  end
end
