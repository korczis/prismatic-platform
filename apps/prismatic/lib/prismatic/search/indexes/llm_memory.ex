defmodule Prismatic.Search.Indexes.LLMMemory do
  @moduledoc """
  LLM Memory vector index configuration.

  Indexes LLM conversation turns, prompts, and episodic memories for semantic retrieval.

  ## Use Cases
  - "Find conversations about database optimization"
  - "Retrieve similar prompts to current query"
  - "Build context from past conversations with user"
  - "Search prompt library by semantic similarity"
  - "Find conversations using specific model/provider"

  ## Memory Tiers
  - `:short_term` - Recent conversation context (last N turns)
  - `:long_term` - Consolidated important conversations
  - `:episodic` - User-specific memory patterns and preferences
  - `:semantic` - Vector-indexed knowledge base
  """

  @index_name "llm_memory"

  def index_name, do: @index_name

  @spec settings() :: term()
  def settings do
    %{
      primaryKey: "id",
      searchableAttributes: [
        "content",
        "prompt",
        "response",
        "summary",
        "tags"
      ],
      filterableAttributes: [
        "user_id",
        "conversation_id",
        "provider",
        "model",
        "memory_tier",
        "timestamp",
        "temperature",
        "tokens",
        "role",
        "org_id"
      ],
      sortableAttributes: [
        "timestamp",
        "tokens",
        "temperature",
        "created_at"
      ],
      rankingRules: [
        "words",
        "typo",
        "proximity",
        "attribute",
        "sort",
        "exactness"
      ],
      typoTolerance: %{enabled: true},
      faceting: %{maxValuesPerFacet: 100},
      pagination: %{maxTotalHits: 100_000}
    }
  end

  @spec rbac_permissions() :: term()
  def rbac_permissions do
    %{
      read: "llm:memory:read",
      write: "llm:memory:write",
      admin: "llm:admin"
    }
  end

  @spec rbac_filter(term()) :: term()
  def rbac_filter(user_context) do
    cond do
      # Super admin and LLM admin see all
      user_context.role in [:super_admin, :llm_admin] ->
        nil

      # Organization-based filtering with audit logging
      user_context.role in [:org_admin, :auditor] and user_context.org_id ->
        "org_id = '#{user_context.org_id}'"

      # Users see only their own conversations
      true ->
        "user_id = '#{user_context.user_id}'"
    end
  end

  @spec to_document(term(), term()) :: term()
  def to_document(memory, embedding) do
    %{
      id: "llm_memory:#{memory.id}",
      user_id: memory.user_id,
      org_id: memory.org_id,
      conversation_id: memory.conversation_id,
      memory_tier: Atom.to_string(memory.memory_tier),

      # Content fields
      role: memory.role,
      content: memory.content,
      prompt: extract_prompt(memory),
      response: extract_response(memory),
      summary: memory.summary,

      # LLM metadata
      provider: memory.provider,
      model: memory.model,
      temperature: memory.temperature,
      tokens: memory.tokens,

      # Categorization
      tags: memory.tags || [],

      # Timestamps
      timestamp: memory.timestamp,
      created_at: memory.created_at,

      # Vector embedding
      embedding: embedding,

      # Additional metadata
      metadata: memory.metadata || %{}
    }
  end

  defp extract_prompt(%{role: "user", content: content}), do: content
  defp extract_prompt(%{role: "system", content: content}), do: content
  defp extract_prompt(_), do: nil

  defp extract_response(%{role: "assistant", content: content}), do: content
  defp extract_response(_), do: nil
end
