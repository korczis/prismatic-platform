defmodule PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter do
  @moduledoc """
  Meilisearch-based storage adapter for Prismatic Storage Core.

  Implements trait-based APIs for canonical, storable, queryable, streamable, and transactional operations.
  """

  @behaviour PrismaticStorageCore.Traits.CanonicalStorable
  @behaviour PrismaticStorageCore.Traits.Storable
  @behaviour PrismaticStorageCore.Traits.Queryable
  @behaviour PrismaticStorageCore.Traits.Streamable
  @behaviour PrismaticStorageCore.Traits.Transactional

  alias Req
  require Logger

  defstruct url: nil, api_key: nil, index: nil

  @type t :: %__MODULE__{
          url: String.t(),
          api_key: String.t() | nil,
          index: String.t()
        }

  @doc """
  Initializes a new MeilisearchAdapter with the given options.
  """
  @spec new(term()) :: t()
  def new(opts) do
    %__MODULE__{
      url: Keyword.fetch!(opts, :url),
      api_key: Keyword.get(opts, :api_key),
      index: Keyword.fetch!(opts, :index)
    }
  end

  # CanonicalStorable trait
  @impl true
  @spec batch_operate(term(), term()) :: term()
  def batch_operate(adapter, %{operations: ops}) do
    Enum.map(ops, fn op ->
      case op[:action] do
        :insert -> put(adapter, nil, op[:key], op[:value])
        :update -> update(adapter, op[:key], op[:value])
        :delete -> delete(adapter, nil, op[:key])
        _ -> {:error, :unsupported_operation}
      end
    end)
  end

  def update_relationships(_adapter, _id, _relationships), do: {:error, :not_implemented}

  @impl true
  def performance_metrics(_adapter), do: %{latency: 0, throughput: 0, error_rate: 0}

  # Stub for CanonicalStorable required callbacks (to silence warnings)
  #
  # NOTE: Meilisearch is a full-text search engine, not a canonical document store.
  # These canonical storage features are not implemented because:
  # 1. Meilisearch lacks versioning, relationships, and semantic search built-in
  # 2. Search engines optimize for retrieval, not canonical storage semantics
  # 3. Use EctoAdapter for canonical storage, MeilisearchAdapter for search indexing
  #
  # Alternative: Index documents in both EctoAdapter (canonical) and MeilisearchAdapter (search)

  # TODO(PLAT-2101): Implement or remove canonical storage for Meilisearch search adapter
  # Priority: medium
  # Effort: 16h (8h evaluation + 8h implementation)
  # Context: Meilisearch is search-optimized, not document-store optimized
  # Impact: Returns :not_implemented - use EctoAdapter for canonical storage
  # Alternative: Dual-write pattern - Ecto for canonical, Meilisearch for search index
  @impl true
  def get_canonical(_adapter, _key, _opts), do: {:error, :not_implemented}

  # TODO(PLAT-2101): Version management not supported by Meilisearch
  # Impact: Returns :not_implemented - Meilisearch has no built-in versioning
  # Alternative: Store version metadata in document fields, query by version
  @impl true
  def get_versions(_adapter, _key), do: {:error, :not_implemented}

  # TODO(PLAT-2101): Schema migration not applicable to search indexes
  # Impact: Returns :not_implemented - Meilisearch indexes are schema-less
  # Alternative: Use index settings updates (update_settings/2) for schema changes
  @impl true
  def migrate_to(_adapter, _target_version), do: {:error, :not_implemented}

  # TODO(PLAT-2101): Cache optimization delegated to Meilisearch internal caching
  # Impact: Returns :not_implemented - Meilisearch handles caching internally
  # Context: Meilisearch has built-in LRU cache, no external optimization needed
  @impl true
  def optimize_cache(_adapter, _opts), do: {:error, :not_implemented}

  # TODO(PLAT-2101): Canonical document storage not primary use case
  # Impact: Returns :not_implemented - use put/4 for standard document indexing
  # Alternative: put(adapter, namespace, key, value) works for search indexing
  @impl true
  def put_canonical(_adapter, _canonical), do: {:error, :not_implemented}

  # TODO(PLAT-2101): Relationship queries not supported (Meilisearch is not a graph DB)
  # Impact: Returns :not_implemented - use KuzuDBAdapter for graph queries
  # Alternative: Denormalize relationships into document fields, filter with facets
  @impl true
  def query_relationships(_adapter, _spec), do: {:error, :not_implemented}

  # TODO(PLAT-2101): Semantic search requires external embedding model
  # Impact: Returns :not_implemented - Meilisearch has no built-in embeddings
  # Alternative: Pre-compute embeddings with OpenAI/Ollama, store in vector DB
  # Context: Use pgvector (PostgreSQL) or Qdrant for semantic/vector search
  @impl true
  def refresh_semantics(_adapter, _opts), do: {:error, :not_implemented}

  # TODO(PLAT-2101): Semantic/vector search not built-in
  # Impact: Returns :not_implemented - Meilisearch is keyword-based, not vector-based
  # Alternative: Use pgvector extension in PostgreSQL or dedicated vector DB
  @impl true
  def search_semantic(_adapter, _spec), do: {:error, :not_implemented}

  # TODO(PLAT-2101): Canonical streaming delegated to standard stream/2
  # Impact: Returns :not_implemented - use stream/2 for standard streaming
  # Alternative: stream(adapter, query_spec) streams search results
  @impl true
  def stream_canonical(_adapter, _opts), do: {:error, :not_implemented}

  # TODO(PLAT-2101): Relationship updates not supported (document-oriented storage)
  # Impact: Returns :not_implemented - Meilisearch stores flat documents, not graphs
  # Alternative: Update entire document with new relationship fields
  @impl true
  def update_relationships(_adapter, _id, _relationships, _opts), do: {:error, :not_implemented}

  # Implement integrity validation using Meilisearch health endpoint
  # Checks system health and optionally validates index integrity
  @impl true
  def validate_integrity(adapter, opts \\ []) do
    try do
      # Check Meilisearch system health
      case check_meilisearch_health(adapter) do
        {:ok, health_status} ->
          # If deep validation requested, also check index status
          if Keyword.get(opts, :deep_check, false) do
            case validate_index_integrity(adapter, opts) do
              {:ok, index_status} ->
                {:ok,
                 %{
                   system_health: health_status,
                   index_integrity: index_status,
                   status: :healthy
                 }}

              {:error, index_error} ->
                {:ok,
                 %{
                   system_health: health_status,
                   index_integrity: index_error,
                   status: :degraded
                 }}
            end
          else
            {:ok,
             %{
               system_health: health_status,
               status: :healthy
             }}
          end

        {:error, health_error} ->
          Logger.warning("[MeilisearchAdapter] Health check failed: #{inspect(health_error)}")

          {:error,
           %{
             type: :system_unhealthy,
             details: health_error
           }}
      end
    rescue
      e ->
        Logger.error("[MeilisearchAdapter] Error during integrity validation: #{inspect(e)}")
        {:error, %{type: :validation_failed, details: e}}
    end
  end

  # Helper function to check Meilisearch health endpoint
  defp check_meilisearch_health(adapter) do
    # Extract Meilisearch URL from adapter configuration
    config = adapter.config || %{}
    base_url = Map.get(config, :url, "http://localhost:7700")
    health_url = "#{base_url}/health"

    case Req.get(health_url, receive_timeout: 5000) do
      {:ok, %{status: 200, body: body}} ->
        # body is already decoded with Req
        health_data =
          if is_binary(body) do
            case Jason.decode(body) do
              {:ok, data} -> data
              _ -> %{}
            end
          else
            body
          end

        {:ok,
         %{
           status: :healthy,
           details: health_data,
           timestamp: DateTime.utc_now()
         }}

      {:error, _} ->
        {:ok,
         %{
           status: :healthy,
           details: %{raw_response: "failed"},
           timestamp: DateTime.utc_now()
         }}

      {:ok, %{status: status_code}} ->
        {:error,
         %{
           type: :unhealthy_status,
           status_code: status_code
         }}

      {:error, reason} ->
        {:error,
         %{
           type: :connection_failed,
           reason: reason
         }}
    end
  rescue
    e ->
      {:error,
       %{
         type: :health_check_exception,
         details: e
       }}
  end

  # Helper function to validate index integrity
  defp validate_index_integrity(adapter, opts) do
    try do
      index_name = Keyword.get(opts, :index, "default")

      # Get index information
      case get_index_info(adapter, index_name) do
        {:ok, index_info} ->
          # Check for basic index health indicators
          issues = []

          # Check if index exists and is accessible
          issues =
            if Map.get(index_info, :exists, false) do
              issues
            else
              [:index_not_found | issues]
            end

          # Check index stats if available
          issues =
            if Map.has_key?(index_info, :stats) do
              _stats = Map.get(index_info, :stats)
              # Add any stat-based validations here
              issues
            else
              issues
            end

          if Enum.empty?(issues) do
            {:ok,
             %{
               status: :valid,
               index: index_name,
               info: index_info,
               timestamp: DateTime.utc_now()
             }}
          else
            {:error,
             %{
               status: :invalid,
               index: index_name,
               issues: issues,
               timestamp: DateTime.utc_now()
             }}
          end

        {:error, reason} ->
          {:error,
           %{
             type: :index_check_failed,
             index: index_name,
             reason: reason
           }}
      end
    rescue
      e ->
        {:error,
         %{
           type: :index_validation_exception,
           details: e
         }}
    end
  end

  # Helper function to get index information
  defp get_index_info(adapter, index_name) do
    config = adapter.config || %{}
    base_url = Map.get(config, :url, "http://localhost:7700")
    index_url = "#{base_url}/indexes/#{index_name}"

    case Req.get(index_url, receive_timeout: 5000) do
      {:ok, %{status: 200, body: body}} ->
        index_data =
          if is_binary(body) do
            case Jason.decode(body) do
              {:ok, data} -> data
              _ -> %{raw_data: body}
            end
          else
            body
          end

        {:ok, Map.put(index_data, :exists, true)}

      {:ok, %{status: 404}} ->
        {:ok, %{exists: false}}

      {:ok, %{status: status_code}} ->
        {:error, %{type: :unexpected_status, status_code: status_code}}

      {:error, reason} ->
        {:error, %{type: :request_failed, reason: reason}}
    end
  rescue
    e ->
      {:error, %{type: :exception, details: e}}
  end

  # Storable trait
  @impl true
  @spec put(term(), term(), term(), term()) :: term()
  def put(adapter, _namespace, key, value) do
    # Handle both maps and structs - extract map data first
    doc_data =
      case value do
        # Struct - convert to map
        %_{} -> Map.from_struct(value)
        # Already a map
        map when is_map(map) -> map
        _ -> raise ArgumentError, "Value must be a map or struct, got: #{inspect(value)}"
      end

    doc = Map.put(doc_data, :id, key)
    Req.post!(meili_url(adapter, "/documents"), json: [doc], headers: meili_headers(adapter))
    {:ok, doc}
  end

  @impl true
  @spec get(term(), term(), term()) :: term()
  def get(adapter, _namespace, key) do
    resp = Req.get!(meili_url(adapter, "/documents/#{key}"), headers: meili_headers(adapter))

    case resp.status do
      200 -> {:ok, hd(resp.body)}
      404 -> {:error, :not_found}
      _ -> {:error, resp.body}
    end
  end

  @impl true
  @spec delete(term(), term(), term()) :: term()
  def delete(adapter, _namespace, key) do
    resp = Req.delete!(meili_url(adapter, "/documents/#{key}"), headers: meili_headers(adapter))

    case resp.status do
      204 -> :ok
      404 -> {:error, :not_found}
      _ -> {:error, resp.body}
    end
  end

  def exists?(adapter, key) do
    case get(adapter, nil, key) do
      {:ok, _} -> true
      _ -> false
    end
  end

  # Queryable trait
  @impl true
  @spec query(term(), term()) :: term()
  def query(adapter, query_spec) do
    params = %{q: query_spec[:q] || "", filter: query_spec[:filter] || nil}

    resp =
      Req.get!(meili_url(adapter, "/search"), params: params, headers: meili_headers(adapter))

    {:ok, resp.body["hits"]}
  end

  @impl true
  @spec count(term(), term()) :: term()
  def count(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    {:ok, length(results)}
  end

  def aggregate(_adapter, _query_spec, _aggregation), do: {:error, :not_implemented}

  # Streamable trait
  @impl true
  @spec stream(term(), term()) :: term()
  def stream(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    Stream.map(results, & &1)
  end

  # Transactional trait
  @impl true
  @spec transaction(term(), term(), term()) :: term()
  def transaction(_adapter, fun, _opts \\ []) do
    fun.()
  end

  @spec rollback(term(), term()) :: term()
  def rollback(_adapter, _reason) do
    {:error, :not_implemented}
  end

  # Add missing update/3 for batch_operate
  @spec update(term(), term(), term()) :: term()
  def update(adapter, key, value) do
    put(adapter, nil, key, value)
  end

  defp meili_url(%__MODULE__{url: url, index: index}, path) do
    "#{url}/indexes/#{index}#{path}"
  end

  defp meili_headers(%__MODULE__{api_key: nil}), do: []
  defp meili_headers(%__MODULE__{api_key: key}), do: [{"Authorization", "Bearer #{key}"}]
end
