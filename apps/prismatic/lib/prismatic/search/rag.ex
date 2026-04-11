defmodule Prismatic.Search.RAG do
  @moduledoc """
  Retrieval-Augmented Generation (RAG) API for context-aware LLM operations.

  Provides specialized queries for building LLM context from vector memory across
  MCP, Societies, and LLM domains. Optimized for semantic similarity and
  relevance-ranked retrieval.

  ## Features
  - **Context Building** - Retrieve relevant context for LLM prompts
  - **Conversation Recall** - Find similar past conversations
  - **Cross-Domain Search** - Query across multiple knowledge domains
  - **Precedent Search** - Find similar MCP tool executions and workflows
  - **Semantic Memory** - Retrieve episodic and semantic memories

  ## Architecture

  ```
  LLM Request → RAG.retrieve_context() → Vector Search → Ranked Results → LLM Prompt
  ```

  ## Example Usage

      # Build context for LLM prompt
      {:ok, context} = RAG.retrieve_context(
        "How do I optimize PostgreSQL queries?",
        user_context,
        domains: [:llm_memory, :mcp_executions],
        limit: 5
      )

      # Find similar conversations
      {:ok, similar} = RAG.find_similar_conversations(
        "database optimization",
        user_context,
        limit: 3
      )

      # Search for precedents in MCP executions
      {:ok, precedents} = RAG.find_execution_precedents(
        "optimize_database",
        user_context,
        filters: %{status: "success"}
      )
  """

  require Logger

  alias Prismatic.Search.Service

  @type user_context :: Service.user_context()
  @type rag_options :: [
          domains: [:mcp | :societies | :llm],
          limit: pos_integer(),
          threshold: float(),
          time_window: {:hours | :days | :months, pos_integer()},
          filters: map(),
          rerank: boolean()
        ]

  @type context_item :: %{
          source: String.t(),
          content: String.t(),
          relevance: float(),
          metadata: map()
        }

  ## Context Retrieval

  @doc """
  Retrieves relevant context for an LLM prompt across multiple domains.

  Performs hybrid search across specified domains and returns ranked context items.

  ## Options
  - `:domains` - Knowledge domains to search (default: all)
  - `:limit` - Total context items to return (default: 10)
  - `:threshold` - Minimum relevance score (default: 0.6)
  - `:time_window` - Restrict to recent items (e.g., {:days, 7})
  - `:rerank` - Apply semantic reranking (default: true)

  ## Examples

      {:ok, context} = RAG.retrieve_context(
        "How to implement rate limiting in Elixir?",
        user_context,
        domains: [:llm_memory, :mcp_executions],
        limit: 5,
        threshold: 0.7
      )

      # Returns: [
      #   %{
      #     source: "llm_memory:conv-123-turn-5",
      #     content: "GenServer-based rate limiter with ETS...",
      #     relevance: 0.89,
      #     metadata: %{...}
      #   },
      #   ...
      # ]
  """
  @spec retrieve_context(String.t(), user_context(), rag_options()) ::
          {:ok, [context_item()]} | {:error, term()}
  @spec retrieve_context(term(), term(), term()) :: term()
  def retrieve_context(query, user_context, opts \\ []) do
    domains = Keyword.get(opts, :domains, [:mcp, :societies, :llm])
    limit = Keyword.get(opts, :limit, 10)
    threshold = Keyword.get(opts, :threshold, 0.6)
    rerank = Keyword.get(opts, :rerank, true)

    with {:ok, indexes} <- map_domains_to_indexes(domains),
         {:ok, time_filter} <- build_time_filter(Keyword.get(opts, :time_window)),
         search_opts <- build_search_opts(limit, threshold, time_filter),
         {:ok, results} <-
           Service.search_all(query, user_context, Keyword.put(search_opts, :indexes, indexes)) do
      context_items =
        results
        |> Enum.map(&transform_to_context_item/1)
        |> maybe_rerank(query, rerank)
        |> Enum.take(limit)

      emit_telemetry(:retrieve_context, %{
        query: query,
        domains: domains,
        results_count: Enum.count(context_items)
      })

      {:ok, context_items}
    else
      {:error, reason} = error ->
        Logger.error("[RAG] Context retrieval failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Finds similar past conversations for building conversation context.

  Searches LLM memory for semantically similar conversations to provide
  relevant historical context.

  ## Options
  - `:limit` - Number of conversations (default: 5)
  - `:threshold` - Minimum similarity (default: 0.65)
  - `:time_window` - Recent conversations only
  - `:same_user_only` - Only user's own conversations (default: true)

  ## Examples

      {:ok, similar} = RAG.find_similar_conversations(
        "database performance optimization",
        user_context,
        limit: 3,
        threshold: 0.7
      )
  """
  @spec find_similar_conversations(String.t(), user_context(), rag_options()) ::
          {:ok, [context_item()]} | {:error, term()}
  @spec find_similar_conversations(term(), term(), term()) :: term() | nil
  def find_similar_conversations(query, user_context, opts \\ []) do
    limit = Keyword.get(opts, :limit, 5)
    threshold = Keyword.get(opts, :threshold, 0.65)
    same_user_only = Keyword.get(opts, :same_user_only, true)

    filter =
      if same_user_only do
        "user_id = '#{user_context.user_id}'"
      else
        nil
      end

    search_opts = [
      # Get more for deduplication
      limit: limit * 2,
      threshold: threshold,
      filter: filter
    ]

    case Service.hybrid_search("llm_memory", query, user_context, search_opts) do
      {:ok, results} ->
        # Deduplicate by conversation_id
        conversations =
          results
          |> Enum.map(&transform_to_context_item/1)
          |> deduplicate_by_conversation()
          |> Enum.take(limit)

        emit_telemetry(:find_similar_conversations, %{
          query: query,
          results_count: Enum.count(conversations)
        })

        {:ok, conversations}

      {:error, reason} = error ->
        Logger.error("[RAG] Conversation search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Finds execution precedents for MCP tool invocations.

  Searches MCP execution history for similar successful executions to guide
  current tool usage.

  ## Options
  - `:limit` - Number of precedents (default: 5)
  - `:filters` - Additional filters (status, duration_ms, etc.)
  - `:threshold` - Minimum similarity (default: 0.7)

  ## Examples

      {:ok, precedents} = RAG.find_execution_precedents(
        "optimize PostgreSQL indexes",
        user_context,
        filters: %{status: "success", tool_name: "database_optimizer"},
        limit: 5
      )
  """
  @spec find_execution_precedents(String.t(), user_context(), rag_options()) ::
          {:ok, [context_item()]} | {:error, term()}
  @spec find_execution_precedents(term(), term(), term()) :: term() | nil
  def find_execution_precedents(query, user_context, opts \\ []) do
    limit = Keyword.get(opts, :limit, 5)
    threshold = Keyword.get(opts, :threshold, 0.7)
    filters = Keyword.get(opts, :filters, %{})

    filter_string = build_filter_string(filters)

    search_opts = [
      limit: limit,
      threshold: threshold,
      filter: filter_string
    ]

    case Service.hybrid_search("mcp_executions", query, user_context, search_opts) do
      {:ok, results} ->
        precedents = Enum.map(results, &transform_to_context_item/1)

        emit_telemetry(:find_execution_precedents, %{
          query: query,
          results_count: Enum.count(precedents)
        })

        {:ok, precedents}

      {:error, reason} = error ->
        Logger.error("[RAG] Precedent search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Recalls episodic memories for a specific agent or user.

  Searches across all domains for memories associated with an agent or user,
  building a comprehensive episodic memory context.

  ## Examples

      {:ok, memories} = RAG.recall_episodic_memory(
        "agent-001",
        user_context,
        query: "data analysis tasks",
        limit: 10
      )
  """
  @spec recall_episodic_memory(String.t(), user_context(), rag_options()) ::
          {:ok, [context_item()]} | {:error, term()}
  @spec recall_episodic_memory(term(), term(), term()) :: term()
  def recall_episodic_memory(agent_or_user_id, user_context, opts \\ []) do
    query = Keyword.get(opts, :query)
    limit = Keyword.get(opts, :limit, 10)

    # Search across multiple domains
    indexes = ["mcp_blackboard", "societies", "llm_memory"]

    filter =
      cond do
        String.starts_with?(agent_or_user_id, "agent-") ->
          "agent_id = '#{agent_or_user_id}'"

        String.starts_with?(agent_or_user_id, "user-") ->
          "user_id = '#{agent_or_user_id}'"

        true ->
          nil
      end

    indexes_count = Enum.count(indexes)

    search_opts = [
      indexes: indexes,
      limit_per_index: div(limit, indexes_count),
      filter: filter
    ]

    case query do
      nil ->
        # No query - return recent items by timestamp
        # This would need a different search strategy
        {:error, :query_required}

      query_text ->
        # Service.search_all/3 always returns {:ok, results}
        {:ok, results} = Service.search_all(query_text, user_context, search_opts)
        memories = Enum.map(results, &transform_to_context_item/1)
        {:ok, memories}
    end
  end

  @doc """
  Builds a structured RAG prompt with retrieved context.

  Takes query and context items, formats them into a structured prompt
  suitable for LLM consumption.

  ## Example

      {:ok, context} = RAG.retrieve_context(query, user_context)
      prompt = RAG.build_prompt(query, context)
  """
  @spec build_prompt(String.t(), [context_item()]) :: String.t()
  def build_prompt(query, context_items) do
    context_section =
      context_items
      |> Enum.with_index(1)
      |> Enum.map(fn {item, index} ->
        """
        [Context #{index}] (Relevance: #{Float.round(item.relevance, 2)})
        Source: #{item.source}
        #{item.content}
        """
      end)
      |> Enum.join("\n---\n\n")

    """
    # Query
    #{query}

    # Retrieved Context
    #{context_section}

    # Instructions
    Use the above context to provide a comprehensive and accurate response to the query.
    Cite specific context items when relevant using [Context N] notation.
    """
  end

  ## Private Functions

  defp map_domains_to_indexes(domains) do
    index_map = %{
      mcp: ["mcp_blackboard", "mcp_tools", "mcp_executions"],
      societies: ["societies"],
      llm: ["llm_memory"]
    }

    indexes =
      domains
      |> Enum.flat_map(fn domain -> Map.get(index_map, domain, []) end)
      |> Enum.uniq()

    {:ok, indexes}
  end

  defp build_time_filter(nil), do: {:ok, nil}

  defp build_time_filter({unit, amount}) do
    cutoff =
      case unit do
        :hours ->
          DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -amount * 3600, :second)

        :days ->
          DateTime.add(
            DateTime.utc_now() |> DateTime.truncate(:second),
            -amount * 86_400,
            :second
          )

        :months ->
          DateTime.add(
            DateTime.utc_now() |> DateTime.truncate(:second),
            -amount * 2_592_000,
            :second
          )
      end

    cutoff_unix = DateTime.to_unix(cutoff)
    {:ok, "timestamp > #{cutoff_unix}"}
  end

  defp build_search_opts(limit, threshold, time_filter) do
    [
      limit_per_index: limit,
      threshold: threshold,
      search_type: :hybrid,
      text_weight: 0.3,
      vector_weight: 0.7
    ]
    |> maybe_add_filter(time_filter)
  end

  defp maybe_add_filter(opts, nil), do: opts
  defp maybe_add_filter(opts, filter), do: Keyword.put(opts, :filter, filter)

  defp transform_to_context_item(result) do
    %{
      source: result.id,
      content: extract_content(result.document),
      relevance: result.score,
      metadata: extract_metadata(result)
    }
  end

  defp extract_content(document) do
    # Extract primary content field
    content =
      Map.get(document, "content") ||
        Map.get(document, "description") ||
        Map.get(document, "response") ||
        Map.get(document, "summary") ||
        Jason.encode!(document) |> String.slice(0, 500)

    # Limit content length
    String.slice(content, 0, 2000)
  end

  defp extract_metadata(result) do
    doc = result.document

    %{
      index: result.index,
      timestamp: Map.get(doc, "timestamp"),
      user_id: Map.get(doc, "user_id"),
      conversation_id: Map.get(doc, "conversation_id"),
      agent_id: Map.get(doc, "agent_id"),
      tags: Map.get(doc, "tags", [])
    }
  end

  defp maybe_rerank(items, _query, false), do: items

  defp maybe_rerank(items, query, true) do
    # Advanced semantic reranking with multiple strategies
    # Combines relevance scores, semantic similarity, and recency
    items
    |> apply_semantic_boosting(query)
    |> apply_recency_boosting()
    |> apply_diversity_reranking()
    |> Enum.sort_by(& &1.final_score, :desc)
  end

  # Semantic boosting: Enhance scores based on semantic match quality
  defp apply_semantic_boosting(items, query) do
    query_terms = extract_keywords(query)

    Enum.map(items, fn item ->
      content_terms = extract_keywords(item.content)

      # Calculate term overlap
      term_overlap = calculate_term_overlap(query_terms, content_terms)

      # Boost score based on term overlap
      semantic_boost = 1.0 + term_overlap * 0.3

      Map.put(item, :semantic_score, item.relevance * semantic_boost)
    end)
  end

  # Recency boosting: Prefer more recent content
  defp apply_recency_boosting(items) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Enum.map(items, fn item ->
      recency_boost =
        case Map.get(item.metadata, :timestamp) do
          nil ->
            1.0

          timestamp when is_binary(timestamp) ->
            case DateTime.from_iso8601(timestamp) do
              {:ok, dt, _offset} ->
                calculate_recency_boost(dt, now)

              _ ->
                1.0
            end

          %DateTime{} = dt ->
            calculate_recency_boost(dt, now)

          _ ->
            1.0
        end

      boosted_score = Map.get(item, :semantic_score, item.relevance) * recency_boost
      Map.put(item, :boosted_score, boosted_score)
    end)
  end

  # Diversity reranking: Avoid too many similar results
  defp apply_diversity_reranking(items) do
    items
    |> Enum.with_index()
    |> Enum.map(fn {item, index} ->
      # Apply diversity penalty for items with similar conversation_id
      diversity_penalty = calculate_diversity_penalty(item, items, index)

      final_score = Map.get(item, :boosted_score, item.relevance) * diversity_penalty

      item
      |> Map.put(:final_score, final_score)
      |> Map.put(:ranking_details, %{
        original_relevance: item.relevance,
        semantic_boost: Map.get(item, :semantic_score, 0.0) / item.relevance,
        recency_boost: Map.get(item, :boosted_score, 0.0) / Map.get(item, :semantic_score, 1.0),
        diversity_penalty: diversity_penalty,
        final_score: final_score
      })
    end)
  end

  # Helper: Extract keywords from text
  defp extract_keywords(text) when is_binary(text) do
    text
    |> String.downcase()
    |> String.split(~r/\W+/, trim: true)
    |> Enum.reject(&(String.length(&1) < 3))
    |> MapSet.new()
  end

  # Helper: Calculate term overlap (Jaccard similarity)
  defp calculate_term_overlap(query_terms, content_terms) do
    intersection = MapSet.intersection(query_terms, content_terms) |> MapSet.size()
    union = MapSet.union(query_terms, content_terms) |> MapSet.size()

    if union > 0 do
      intersection / union
    else
      0.0
    end
  end

  # Helper: Calculate recency boost (exponential decay)
  defp calculate_recency_boost(timestamp, now) do
    age_days = DateTime.diff(now, timestamp, :second) / 86_400

    cond do
      age_days < 1 -> 1.3
      age_days < 7 -> 1.2
      age_days < 30 -> 1.1
      age_days < 90 -> 1.0
      age_days < 365 -> 0.95
      true -> 0.9
    end
  end

  # Helper: Calculate diversity penalty
  defp calculate_diversity_penalty(item, all_items, current_index) do
    conversation_id = Map.get(item.metadata, :conversation_id)

    if conversation_id do
      # Count how many items with same conversation_id appeared before this one
      prior_similar =
        all_items
        |> Enum.take(current_index)
        |> Enum.count(fn prior_item ->
          Map.get(prior_item.metadata, :conversation_id) == conversation_id
        end)

      # Apply penalty for duplicates (0.9^n where n is number of duplicates)
      :math.pow(0.9, prior_similar)
    else
      1.0
    end
  end

  defp deduplicate_by_conversation(items) do
    items
    |> Enum.group_by(fn item -> item.metadata.conversation_id end)
    |> Enum.map(fn {_conv_id, group} ->
      # Take highest relevance from each conversation
      Enum.max_by(group, & &1.relevance)
    end)
    |> Enum.sort_by(& &1.relevance, :desc)
  end

  defp build_filter_string(filters) when filters == %{}, do: nil

  defp build_filter_string(filters) do
    filters
    |> Enum.map(fn {key, value} ->
      "#{key} = '#{value}'"
    end)
    |> Enum.join(" AND ")
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :search, :rag, event],
      measurements,
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end
end
