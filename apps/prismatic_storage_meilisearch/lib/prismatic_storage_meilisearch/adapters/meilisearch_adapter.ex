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
  def new(opts) do
    %__MODULE__{
      url: Keyword.fetch!(opts, :url),
      api_key: Keyword.get(opts, :api_key),
      index: Keyword.fetch!(opts, :index)
    }
  end

  # CanonicalStorable trait
  @impl true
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

  # TODO(PLAT-2101): Integrity validation delegated to Meilisearch internal checks
  # Impact: Returns :not_implemented - Meilisearch validates internally
  # Alternative: Use Meilisearch health endpoint (/health) for system validation
  @impl true
  def validate_integrity(_adapter, _opts), do: {:error, :not_implemented}

  # Storable trait
  @impl true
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
  def get(adapter, _namespace, key) do
    resp = Req.get!(meili_url(adapter, "/documents/#{key}"), headers: meili_headers(adapter))

    case resp.status do
      200 -> {:ok, hd(resp.body)}
      404 -> {:error, :not_found}
      _ -> {:error, resp.body}
    end
  end

  @impl true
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
  def query(adapter, query_spec) do
    params = %{q: query_spec[:q] || "", filter: query_spec[:filter] || nil}

    resp =
      Req.get!(meili_url(adapter, "/search"), params: params, headers: meili_headers(adapter))

    {:ok, resp.body["hits"]}
  end

  @impl true
  def count(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    {:ok, length(results)}
  end

  def aggregate(_adapter, _query_spec, _aggregation), do: {:error, :not_implemented}

  # Streamable trait
  @impl true
  def stream(adapter, query_spec) do
    {:ok, results} = query(adapter, query_spec)
    Stream.map(results, & &1)
  end

  # Transactional trait
  @impl true
  def transaction(_adapter, fun, _opts \\ []) do
    fun.()
  end

  def rollback(_adapter, _reason) do
    {:error, :not_implemented}
  end

  # Add missing update/3 for batch_operate
  def update(adapter, key, value) do
    put(adapter, nil, key, value)
  end

  defp meili_url(%__MODULE__{url: url, index: index}, path) do
    "#{url}/indexes/#{index}#{path}"
  end

  defp meili_headers(%__MODULE__{api_key: nil}), do: []
  defp meili_headers(%__MODULE__{api_key: key}), do: [{"Authorization", "Bearer #{key}"}]
end
