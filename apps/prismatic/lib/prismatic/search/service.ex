defmodule Prismatic.Search.Service do
  @moduledoc """
  RBAC-aware search service coordinating vector memory searches across all indexes.

  Provides unified search API with comprehensive access control, audit logging,
  and intelligent query embedding generation.

  ## Features
  - **RBAC Enforcement** - Permission checks and row-level filtering
  - **Multi-Index Search** - Search across MCP, Societies, LLM domains
  - **Vector Search** - Semantic similarity with automatic embedding generation
  - **Hybrid Search** - Combined full-text and vector similarity
  - **Audit Logging** - Comprehensive search activity tracking
  - **Telemetry** - Detailed performance metrics

  ## Architecture

  ```
  User Request
      ↓
  Authorization Check (RBAC permissions)
      ↓
  Query Embedding Generation (Embeddings.Client)
      ↓
  RBAC Filter Application (user_context)
      ↓
  Vector Search (VectorAdapter)
      ↓
  Results + Audit Log
  ```

  ## Example Usage

      # Text search with RBAC
      {:ok, results} = Search.Service.search(
        "mcp_blackboard",
        "agent coordination messages",
        user_context
      )

      # Vector similarity search
      {:ok, results} = Search.Service.vector_search(
        "societies",
        "legal compliance workflows",
        user_context,
        limit: 10
      )

      # Hybrid search (text + vector)
      {:ok, results} = Search.Service.hybrid_search(
        "llm_memory",
        "database optimization conversations",
        user_context,
        text_weight: 0.3,
        vector_weight: 0.7
      )

      # Cross-index semantic search
      {:ok, results} = Search.Service.search_all(
        "multi-agent coordination patterns",
        user_context,
        indexes: [:mcp_blackboard, :societies]
      )
  """

  require Logger

  alias Prismatic.Embeddings.Client, as: EmbeddingsClient
  alias Prismatic.Search.VectorAdapter

  alias Prismatic.Search.Indexes.{
    MCPBlackboard,
    MCPTools,
    MCPExecutions,
    Societies,
    LLMMemory
  }

  @type user_context :: %{
          user_id: String.t(),
          org_id: String.t() | nil,
          role: atom(),
          permissions: [String.t()]
        }

  @type search_options :: [
          limit: pos_integer(),
          offset: pos_integer(),
          filter: String.t(),
          threshold: float(),
          similarity: :cosine | :euclidean | :dot_product,
          text_weight: float(),
          vector_weight: float()
        ]

  @type search_result :: %{
          id: String.t(),
          score: float(),
          document: map(),
          index: String.t()
        }

  # Index module mapping
  @index_modules %{
    "mcp_blackboard" => MCPBlackboard,
    "mcp_tools" => MCPTools,
    "mcp_executions" => MCPExecutions,
    "societies" => Societies,
    "llm_memory" => LLMMemory
  }

  @doc """
  Performs full-text search on specified index with RBAC enforcement.

  ## Options
  - `:limit` - Number of results (default: 20)
  - `:offset` - Result offset for pagination (default: 0)
  - `:filter` - Additional Meilisearch filter

  ## Examples

      {:ok, results} = Service.search("mcp_blackboard", "agent status", user_context)

      {:ok, results} = Service.search(
        "societies",
        "legal compliance",
        user_context,
        limit: 50,
        filter: "status = 'active'"
      )
  """
  @spec search(String.t(), String.t(), user_context(), search_options()) ::
          {:ok, [search_result()]} | {:error, term()}
  @spec search(term(), term(), term(), term()) :: term()
  def search(index_name, query_text, user_context, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, index_module} <- get_index_module(index_name),
         :ok <- check_permission(index_module, :read, user_context),
         {:ok, rbac_filter} <- build_rbac_filter(index_module, user_context),
         {:ok, final_filter} <- combine_filters(rbac_filter, Keyword.get(opts, :filter)),
         {:ok, results} <- execute_text_search(index_name, query_text, final_filter, opts) do
      duration = System.monotonic_time(:millisecond) - start_time

      audit_log(:search, %{
        index: index_name,
        query: query_text,
        user_id: user_context.user_id,
        results_count: length(results),
        duration_ms: duration
      })

      emit_telemetry(:search, %{
        index: index_name,
        duration_ms: duration,
        results: length(results)
      })

      {:ok, results}
    else
      {:error, reason} = error ->
        Logger.error("[Search.Service] Search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Performs vector similarity search with automatic embedding generation.

  Automatically generates query embedding and performs vector similarity search
  with RBAC enforcement.

  ## Options
  - `:limit` - Number of results (default: 20)
  - `:threshold` - Minimum similarity score (0.0-1.0)
  - `:similarity` - Similarity metric (:cosine, :euclidean, :dot_product)

  ## Examples

      {:ok, results} = Service.vector_search(
        "llm_memory",
        "database optimization techniques",
        user_context,
        limit: 10,
        threshold: 0.7
      )
  """
  @spec vector_search(String.t(), String.t(), user_context(), search_options()) ::
          {:ok, [search_result()]} | {:error, term()}
  @spec vector_search(term(), term(), term(), term()) :: term()
  def vector_search(index_name, query_text, user_context, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, index_module} <- get_index_module(index_name),
         :ok <- check_permission(index_module, :read, user_context),
         {:ok, query_embedding} <- generate_query_embedding(query_text),
         {:ok, rbac_filter} <- build_rbac_filter(index_module, user_context),
         {:ok, final_filter} <- combine_filters(rbac_filter, Keyword.get(opts, :filter)),
         search_opts <- Keyword.put(opts, :filter, final_filter),
         {:ok, results} <- VectorAdapter.vector_search(index_name, query_embedding, search_opts) do
      duration = System.monotonic_time(:millisecond) - start_time

      audit_log(:vector_search, %{
        index: index_name,
        query: query_text,
        user_id: user_context.user_id,
        results_count: length(results),
        duration_ms: duration
      })

      emit_telemetry(:vector_search, %{
        index: index_name,
        duration_ms: duration,
        results: length(results)
      })

      {:ok, enrich_results(results, index_name)}
    else
      {:error, reason} = error ->
        Logger.error("[Search.Service] Vector search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Performs hybrid search combining full-text and vector similarity.

  Most powerful search method leveraging both Meilisearch's full-text
  capabilities and semantic vector similarity.

  ## Options
  - `:limit` - Number of results (default: 20)
  - `:text_weight` - Weight for text score (default: 0.3)
  - `:vector_weight` - Weight for vector score (default: 0.7)
  - `:threshold` - Minimum similarity score

  ## Examples

      {:ok, results} = Service.hybrid_search(
        "societies",
        "financial analysis workflows",
        user_context,
        limit: 15,
        text_weight: 0.4,
        vector_weight: 0.6
      )
  """
  @spec hybrid_search(String.t(), String.t(), user_context(), search_options()) ::
          {:ok, [search_result()]} | {:error, term()}
  @spec hybrid_search(term(), term(), term(), term()) :: term()
  def hybrid_search(index_name, query_text, user_context, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, index_module} <- get_index_module(index_name),
         :ok <- check_permission(index_module, :read, user_context),
         {:ok, query_embedding} <- generate_query_embedding(query_text),
         {:ok, rbac_filter} <- build_rbac_filter(index_module, user_context),
         {:ok, final_filter} <- combine_filters(rbac_filter, Keyword.get(opts, :filter)),
         search_opts <- Keyword.put(opts, :filter, final_filter),
         {:ok, results} <-
           VectorAdapter.hybrid_search(index_name, query_text, query_embedding, search_opts) do
      duration = System.monotonic_time(:millisecond) - start_time

      audit_log(:hybrid_search, %{
        index: index_name,
        query: query_text,
        user_id: user_context.user_id,
        results_count: length(results),
        duration_ms: duration
      })

      emit_telemetry(:hybrid_search, %{
        index: index_name,
        duration_ms: duration,
        results: length(results)
      })

      {:ok, enrich_results(results, index_name)}
    else
      {:error, reason} = error ->
        Logger.error("[Search.Service] Hybrid search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Searches across multiple indexes simultaneously with RBAC enforcement.

  Useful for cross-domain queries that may span MCP, Societies, and LLM domains.

  ## Options
  - `:indexes` - List of index names to search (default: all)
  - `:limit_per_index` - Results per index (default: 10)
  - `:search_type` - :text, :vector, or :hybrid (default: :hybrid)

  ## Examples

      {:ok, results} = Service.search_all(
        "multi-agent coordination patterns",
        user_context,
        indexes: ["mcp_blackboard", "societies"],
        limit_per_index: 5
      )
  """
  @spec search_all(String.t(), user_context(), search_options()) ::
          {:ok, [search_result()]} | {:error, term()}
  @spec search_all(term(), term(), term()) :: term()
  def search_all(query_text, user_context, opts \\ []) do
    indexes = Keyword.get(opts, :indexes, Map.keys(@index_modules))
    search_type = Keyword.get(opts, :search_type, :hybrid)
    limit_per_index = Keyword.get(opts, :limit_per_index, 10)

    start_time = System.monotonic_time(:millisecond)

    # Parallel search across all indexes
    search_fn =
      case search_type do
        :text -> &search/4
        :vector -> &vector_search/4
        :hybrid -> &hybrid_search/4
      end

    results =
      indexes
      |> Task.async_stream(
        fn index ->
          search_fn.(index, query_text, user_context, Keyword.put(opts, :limit, limit_per_index))
        end,
        max_concurrency: 5,
        timeout: 10_000
      )
      |> Enum.reduce([], fn
        {:ok, {:ok, index_results}}, acc -> acc ++ index_results
        {:ok, {:error, _reason}}, acc -> acc
        {:exit, _reason}, acc -> acc
      end)
      |> Enum.sort_by(& &1.score, :desc)

    duration = System.monotonic_time(:millisecond) - start_time

    audit_log(:search_all, %{
      query: query_text,
      user_id: user_context.user_id,
      indexes: indexes,
      results_count: length(results),
      duration_ms: duration
    })

    {:ok, results}
  end

  @doc """
  Finds similar documents to a reference document across indexes.

  ## Examples

      {:ok, similar} = Service.find_similar(
        "llm_memory",
        "llm_memory:conv-123-turn-5",
        user_context,
        limit: 5
      )
  """
  @spec find_similar(String.t(), String.t(), user_context(), search_options()) ::
          {:ok, [search_result()]} | {:error, term()}
  @spec find_similar(term(), term(), term(), term()) :: term() | nil
  def find_similar(index_name, document_id, user_context, opts \\ []) do
    with {:ok, index_module} <- get_index_module(index_name),
         :ok <- check_permission(index_module, :read, user_context),
         {:ok, document} <- fetch_document(index_name, document_id),
         {:ok, embedding} <- extract_embedding(document),
         {:ok, rbac_filter} <- build_rbac_filter(index_module, user_context),
         search_opts <-
           opts |> Keyword.put(:filter, rbac_filter) |> Keyword.put(:exclude_ids, [document_id]),
         {:ok, results} <- VectorAdapter.find_similar(index_name, embedding, search_opts) do
      audit_log(:find_similar, %{
        index: index_name,
        reference_id: document_id,
        user_id: user_context.user_id,
        results_count: length(results)
      })

      {:ok, enrich_results(results, index_name)}
    end
  end

  # Private Functions

  defp get_index_module(index_name) do
    case Map.fetch(@index_modules, index_name) do
      {:ok, module} -> {:ok, module}
      :error -> {:error, {:unknown_index, index_name}}
    end
  end

  defp check_permission(index_module, action, user_context) do
    permissions = index_module.rbac_permissions()
    required_permission = Map.get(permissions, action)

    if has_permission?(user_context, required_permission) do
      :ok
    else
      {:error, {:permission_denied, required_permission}}
    end
  end

  defp has_permission?(user_context, required_permission) do
    # Super admins bypass permission checks
    user_context.role in [:super_admin] ||
      required_permission in (user_context.permissions || [])
  end

  defp build_rbac_filter(index_module, user_context) do
    filter = index_module.rbac_filter(user_context)
    {:ok, filter}
  rescue
    e ->
      Logger.error("[Search.Service] RBAC filter error: #{inspect(e)}")
      {:error, {:rbac_filter_error, e}}
  end

  defp combine_filters(nil, nil), do: {:ok, nil}
  defp combine_filters(rbac_filter, nil), do: {:ok, rbac_filter}
  defp combine_filters(nil, user_filter), do: {:ok, user_filter}

  defp combine_filters(rbac_filter, user_filter) do
    {:ok, "(#{rbac_filter}) AND (#{user_filter})"}
  end

  defp generate_query_embedding(query_text) do
    case EmbeddingsClient.embed(query_text) do
      {:ok, embedding} ->
        {:ok, embedding}

      {:error, reason} ->
        Logger.error("[Search.Service] Embedding generation failed: #{inspect(reason)}")
        {:error, {:embedding_failed, reason}}
    end
  end

  defp execute_text_search(index_name, query_text, filter, opts) do
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)

    search_params =
      %{
        q: query_text,
        filter: filter,
        limit: limit,
        offset: offset,
        attributesToRetrieve: ["*"]
      }
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Enum.into(%{})

    case Prismatic.Storage.Meilisearch.Adapter.search(index_name, search_params) do
      {:ok, %{"hits" => hits}} ->
        results =
          Enum.map(hits, fn hit ->
            %{
              id: Map.get(hit, "id"),
              # Text search doesn't have similarity scores
              score: 1.0,
              document: hit
            }
          end)

        {:ok, results}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp fetch_document(index_name, document_id) do
    case Prismatic.Storage.Meilisearch.Adapter.get_document(index_name, document_id) do
      {:ok, document} -> {:ok, document}
      {:error, reason} -> {:error, {:document_not_found, reason}}
    end
  end

  defp extract_embedding(document) do
    case Map.get(document, "embedding") do
      embedding when is_list(embedding) -> {:ok, embedding}
      _ -> {:error, :no_embedding}
    end
  end

  defp enrich_results(results, index_name) do
    Enum.map(results, fn result ->
      Map.put(result, :index, index_name)
    end)
  end

  defp audit_log(action, details) do
    Logger.info("[Search.Service] #{action}",
      action: action,
      details: details
    )

    # Note: Audit log persistence can be added via Telemetry handler
    :ok
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:prismatic, :search, :service, event],
      measurements,
      %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )
  end
end
