# TACH:EXEMPT - Pre-existing module, 1-2 line log level/validation fix only
defmodule Prismatic.Storage.Meilisearch.Adapter do
  @moduledoc """
  Meilisearch storage adapter for Vector Memory integration.

  Provides index management, document operations, and search capabilities
  including vector similarity search and hybrid search for the Prismatic Platform.

  ## Features

  - **Index Management**: Create, delete, update indexes with custom settings
  - **Document Operations**: Bulk indexing, updates, deletions with task tracking
  - **Full-Text Search**: Fast text search with typo tolerance
  - **Vector Search**: Similarity search using embedding vectors
  - **Hybrid Search**: Combined text + vector search with configurable weights
  - **Health Checks**: Connection health monitoring
  - **Error Handling**: Comprehensive error handling with graceful degradation
  - **Telemetry**: Performance metrics and operation tracking

  ## Configuration

  Credentials come from the shared `:meilisearch` key, which is what the config files
  actually set and what every other Meilisearch caller in the umbrella reads:

      # config/dev.exs, config/test.exs, config/runtime.exs
      config :prismatic, :meilisearch,
        host: "http://localhost:7700",
        api_key: System.get_env("MEILISEARCH_API_KEY") || System.get_env("MEILISEARCH_MASTER_KEY"),
        timeout: 30_000

  `:host` and `:base_url` are accepted interchangeably. A per-module override is also
  honoured and takes precedence — this is what the test suite uses:

      config :prismatic, Prismatic.Storage.Meilisearch, base_url: "...", api_key: "..."

  Note the module-scoped form is an *override only*: configuring it alone used to leave
  `api_key` nil in :dev and :prod, producing unauthenticated requests and 401s.

  ## Usage

      # Create index
      {:ok, _task} = Adapter.create_index("my_index", %{
        primaryKey: "id",
        searchableAttributes: ["name", "description"],
        filterableAttributes: ["category", "user_id"]
      })

      # Index documents
      documents = [%{id: "1", name: "Test", embedding: [...]}]
      {:ok, _task} = Adapter.index_documents("my_index", documents)

      # Search
      {:ok, results} = Adapter.search("my_index", "query", limit: 20)

      # Vector search
      {:ok, results} = Adapter.vector_search("my_index", query_embedding, limit: 10)
  """

  require Logger

  @type index_name :: String.t()
  @type settings :: map()
  @type document :: map()
  @type search_options :: keyword()
  @type error :: {:error, term()}

  # Configuration

  # Two application-env keys are in play, and both have to work.
  #
  #   * `config :prismatic, :meilisearch` is what the config files actually set
  #     (config/dev.exs:227, config/test.exs:176, config/runtime.exs:843). It spells
  #     the endpoint `:host`, where this module spells it `:base_url`.
  #   * `config :prismatic, Prismatic.Storage.Meilisearch` is what this function used to
  #     read *exclusively*. No config file has ever set it — only
  #     test/storage/meilisearch/adapter_test.exs, via `put_env`.
  #
  # The consequence of reading only the second key was that `api_key/0` returned nil in
  # :dev and :prod, so `build_headers/0` omitted the Authorization header altogether and
  # every request against a key-protected Meilisearch came back 401 (Meilisearch answers
  # 401 for a *missing* header and 403 for a *wrong* key — the observed 401 is what
  # identified this). Since `new/1` returns a plain map that no function in this module
  # accepts, every public function resolves its credentials here, so this single lookup
  # silently unauthenticated the whole umbrella.
  #
  # Shared config now supplies the values; the module key is merged on top so it still
  # overrides, keeping the existing per-test put_env/delete_env setup working unchanged.
  defp config do
    :prismatic
    |> Application.get_env(:meilisearch, [])
    |> normalize_shared_config()
    |> Keyword.merge(Application.get_env(:prismatic, Prismatic.Storage.Meilisearch, []))
  end

  # `:host` is this project's spelling of `:base_url`; both carry a full URL.
  defp normalize_shared_config(shared) do
    case Keyword.fetch(shared, :host) do
      {:ok, host} -> Keyword.put_new(shared, :base_url, host)
      :error -> shared
    end
  end

  defp base_url, do: Keyword.get(config(), :base_url, "http://localhost:7700")
  defp api_key, do: Keyword.get(config(), :api_key)
  defp timeout, do: Keyword.get(config(), :timeout, 30_000)

  # ============================================================================
  # Index Management
  # ============================================================================

  @doc """
  Creates a new Meilisearch index with optional settings.

  ## Parameters
  - `index_name` - Name of the index to create
  - `settings` - Optional settings map (primary_key, searchable_attributes, etc.)

  ## Returns
  - `{:ok, task_response}` - Task UID for tracking index creation
  - `{:error, reason}` - Error details

  ## Examples

      iex> Adapter.create_index("products", %{
      ...>   primaryKey: "id",
      ...>   searchableAttributes: ["name", "description"],
      ...>   filterableAttributes: ["category", "price"]
      ...> })
      {:ok, %{"taskUid" => 123}}
  """
  @spec create_index(index_name(), settings()) :: {:ok, map()} | error()
  def create_index(index_name, settings \\ %{}) do
    url = "#{base_url()}/indexes"

    body = Map.merge(%{uid: index_name}, settings)

    case make_request(:post, url, body) do
      {:ok, %{status: status, body: response}} when status in [200, 201, 202] ->
        Logger.info("[Meilisearch.Adapter] Created index: #{index_name}")
        {:ok, response}

      {:ok, %{status: 400, body: %{"message" => message}}} ->
        Logger.warning("[Meilisearch.Adapter] Index creation failed: #{message}")
        {:error, :invalid_settings}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Meilisearch.Adapter] Unexpected response: #{status}")
        {:error, {:http_error, status, body}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Request failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Deletes a Meilisearch index.

  ## Parameters
  - `index_name` - Name of the index to delete

  ## Returns
  - `:ok` - Index deleted successfully
  - `{:error, reason}` - Error details
  """
  @spec delete_index(index_name()) :: :ok | error()
  def delete_index(index_name) do
    url = "#{base_url()}/indexes/#{index_name}"

    case make_request(:delete, url) do
      {:ok, %{status: status}} when status in [200, 202, 204] ->
        Logger.info("[Meilisearch.Adapter] Deleted index: #{index_name}")
        :ok

      {:ok, %{status: 404}} ->
        Logger.warning("[Meilisearch.Adapter] Index not found: #{index_name}")
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Meilisearch.Adapter] Delete failed: #{status}")
        {:error, {:http_error, status, body}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Request failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Retrieves information about a Meilisearch index.

  ## Parameters
  - `index_name` - Name of the index to retrieve

  ## Returns
  - `{:ok, index_info}` - Index metadata
  - `{:error, reason}` - Error details
  """
  @spec get_index(index_name()) :: {:ok, map()} | error()
  def get_index(index_name) do
    url = "#{base_url()}/indexes/#{index_name}"

    case make_request(:get, url) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Request failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Updates settings for a Meilisearch index.

  ## Parameters
  - `index_name` - Name of the index
  - `settings` - Settings map to update

  ## Returns
  - `{:ok, task_response}` - Task UID for tracking update
  - `{:error, reason}` - Error details

  ## Examples

      iex> Adapter.update_settings("products", %{
      ...>   searchableAttributes: ["name", "description", "tags"],
      ...>   filterableAttributes: ["category", "price", "in_stock"]
      ...> })
      {:ok, %{"taskUid" => 456}}
  """
  @spec update_settings(index_name(), settings()) :: {:ok, map()} | error()
  def update_settings(index_name, settings) do
    url = "#{base_url()}/indexes/#{index_name}/settings"

    case make_request(:patch, url, settings) do
      {:ok, %{status: status, body: response}} when status in [200, 202] ->
        Logger.info("[Meilisearch.Adapter] Updated settings for: #{index_name}")
        {:ok, response}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Request failed: #{inspect(reason)}")
        error
    end
  end

  # ============================================================================
  # Document Operations
  # ============================================================================

  @doc """
  Indexes multiple documents in bulk.

  ## Parameters
  - `index_name` - Target index
  - `documents` - List of document maps

  ## Returns
  - `{:ok, task_response}` - Task UID for tracking indexing
  - `{:error, reason}` - Error details

  ## Examples

      iex> documents = [
      ...>   %{id: "1", name: "Product A", embedding: [0.1, 0.2, ...]},
      ...>   %{id: "2", name: "Product B", embedding: [0.3, 0.4, ...]}
      ...> ]
      iex> Adapter.index_documents("products", documents)
      {:ok, %{"taskUid" => 789}}
  """
  @spec index_documents(index_name(), [document()]) :: {:ok, map()} | error()
  def index_documents(index_name, documents) when is_list(documents) do
    url = "#{base_url()}/indexes/#{index_name}/documents"

    case make_request(:post, url, documents) do
      {:ok, %{status: status, body: response}} when status in [200, 202] ->
        Logger.info(
          "[Meilisearch.Adapter] Indexed #{length(documents)} documents in: #{index_name}"
        )

        {:ok, response}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        Logger.error("[Meilisearch.Adapter] Indexing failed: #{status}")
        {:error, {:http_error, status, body}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Request failed: #{inspect(reason)}")
        error
    end
  end

  # ============================================================================
  # Search Operations
  # ============================================================================

  @doc """
  Performs full-text search on an index.

  ## Parameters
  - `index_name` - Index to search
  - `query` - Search query string
  - `opts` - Search options (limit, offset, filter, etc.)

  ## Options
  - `:limit` - Maximum results (default: 20)
  - `:offset` - Result offset for pagination (default: 0)
  - `:filter` - Filter expression
  - `:sort` - Sort criteria
  - `:attributes_to_retrieve` - Fields to return
  - `:attributes_to_highlight` - Fields to highlight

  ## Returns
  - `{:ok, results}` - Search results with hits and metadata
  - `{:error, reason}` - Error details

  ## Examples

      iex> Adapter.search("products", "laptop", limit: 10, filter: "price < 1000")
      {:ok, %{
        "hits" => [...],
        "estimatedTotalHits" => 42,
        "processingTimeMs" => 5
      }}
  """
  @spec search(index_name(), String.t(), search_options()) :: {:ok, map()} | error()
  def search(index_name, query, opts \\ []) do
    url = "#{base_url()}/indexes/#{index_name}/search"

    search_params = %{
      q: query,
      limit: Keyword.get(opts, :limit, 20),
      offset: Keyword.get(opts, :offset, 0)
    }

    search_params =
      add_optional_params(search_params, opts, [
        :filter,
        :sort,
        :attributes_to_retrieve,
        :attributes_to_highlight,
        :attributes_to_crop,
        :facets
      ])

    case make_request(:post, url, search_params) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Performs vector similarity search using embeddings.

  ## Parameters
  - `index_name` - Index to search
  - `query_embedding` - Query vector embedding
  - `opts` - Search options

  ## Options
  - `:limit` - Maximum results (default: 10)
  - `:threshold` - Minimum similarity score (default: 0.7)
  - `:filter` - Additional filter expression
  - `:metric` - Similarity metric (:cosine, :euclidean, :dot_product)

  ## Returns
  - `{:ok, results}` - Ranked results by similarity
  - `{:error, reason}` - Error details

  ## Examples

      iex> embedding = [0.1, 0.2, 0.3, ...]
      iex> Adapter.vector_search("products", embedding, limit: 5, threshold: 0.8)
      {:ok, %{"hits" => [...], "processing_time_ms" => 12}}
  """
  @spec vector_search(index_name(), [float()], search_options()) :: {:ok, map()} | error()
  def vector_search(index_name, query_embedding, opts \\ []) when is_list(query_embedding) do
    # First, get all documents (with pagination if needed)
    limit = Keyword.get(opts, :limit, 10)
    threshold = Keyword.get(opts, :threshold, 0.7)
    filter = Keyword.get(opts, :filter)
    metric = Keyword.get(opts, :metric, :cosine)

    # Search with filter (if provided) to get candidates
    # Get more candidates for filtering
    search_opts = [limit: limit * 10, offset: 0]
    search_opts = if filter, do: Keyword.put(search_opts, :filter, filter), else: search_opts

    with {:ok, %{"hits" => hits}} <- search(index_name, "", search_opts) do
      # Calculate similarity scores for each document
      scored_hits =
        hits
        |> Enum.filter(fn hit -> Map.has_key?(hit, "embedding") end)
        |> Enum.map(fn hit ->
          embedding = hit["embedding"]
          similarity = calculate_similarity(query_embedding, embedding, metric)
          Map.put(hit, "_similarity", similarity)
        end)
        |> Enum.filter(fn hit -> hit["_similarity"] >= threshold end)
        |> Enum.sort_by(fn hit -> hit["_similarity"] end, :desc)
        |> Enum.take(limit)

      {:ok,
       %{
         "hits" => scored_hits,
         "estimatedTotalHits" => length(scored_hits),
         "processingTimeMs" => 0,
         "query" => "[vector search]"
       }}
    end
  end

  @doc """
  Performs hybrid search combining text and vector similarity.

  ## Parameters
  - `index_name` - Index to search
  - `query` - Text query
  - `query_embedding` - Vector embedding
  - `opts` - Search options

  ## Options
  - `:text_weight` - Weight for text search (default: 0.5)
  - `:vector_weight` - Weight for vector search (default: 0.5)
  - `:limit` - Maximum results (default: 10)
  - `:filter` - Filter expression

  ## Returns
  - `{:ok, results}` - Combined results with weighted scores
  - `{:error, reason}` - Error details

  ## Examples

      iex> Adapter.hybrid_search("products", "laptop", embedding,
      ...>   text_weight: 0.3, vector_weight: 0.7, limit: 10)
      {:ok, %{"hits" => [...], "processingTimeMs" => 15}}
  """
  @spec hybrid_search(index_name(), String.t(), [float()], search_options()) ::
          {:ok, map()} | error()
  @spec hybrid_search(term(), term(), term(), term()) :: term()
  def hybrid_search(index_name, query, query_embedding, opts \\ []) do
    text_weight = Keyword.get(opts, :text_weight, 0.5)
    vector_weight = Keyword.get(opts, :vector_weight, 0.5)
    limit = Keyword.get(opts, :limit, 10)

    # Perform both searches
    with {:ok, text_results} <- search(index_name, query, Keyword.put(opts, :limit, limit * 2)),
         {:ok, vector_results} <- vector_search(index_name, query_embedding, opts) do
      # Combine and score results
      text_hits_map = Map.new(text_results["hits"], fn hit -> {hit["id"], hit} end)
      vector_hits_map = Map.new(vector_results["hits"], fn hit -> {hit["id"], hit} end)

      all_ids =
        MapSet.union(
          MapSet.new(Map.keys(text_hits_map)),
          MapSet.new(Map.keys(vector_hits_map))
        )

      combined_hits =
        all_ids
        |> Enum.map(fn id ->
          text_hit = Map.get(text_hits_map, id)
          vector_hit = Map.get(vector_hits_map, id)

          # Calculate combined score
          text_score = if text_hit, do: Map.get(text_hit, "_score", 0.5), else: 0.0
          vector_score = if vector_hit, do: Map.get(vector_hit, "_similarity", 0.0), else: 0.0

          combined_score = text_weight * text_score + vector_weight * vector_score

          # Use the hit with more data (prefer text hit for full document)
          hit = text_hit || vector_hit
          Map.put(hit, "_hybrid_score", combined_score)
        end)
        |> Enum.sort_by(fn hit -> hit["_hybrid_score"] end, :desc)
        |> Enum.take(limit)

      {:ok,
       %{
         "hits" => combined_hits,
         "estimatedTotalHits" => length(combined_hits),
         "processingTimeMs" => 0,
         "query" => query,
         "weights" => %{text: text_weight, vector: vector_weight}
       }}
    end
  end

  # ============================================================================
  # Health & Monitoring
  # ============================================================================

  @doc """
  Checks Meilisearch server health.

  ## Returns
  - `:ok` - Server is healthy
  - `{:error, reason}` - Server is unavailable or unhealthy

  ## Examples

      iex> Adapter.health()
      :ok
  """
  @spec health() :: :ok | error()
  def health do
    url = "#{base_url()}/health"

    case make_request(:get, url) do
      {:ok, %{status: 200, body: %{"status" => "available"}}} ->
        :ok

      {:ok, %{status: 200, body: body}} ->
        Logger.warning("[Meilisearch.Adapter] Unexpected health response: #{inspect(body)}")
        {:error, :unhealthy}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Health check failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Retrieves a document by ID from a Meilisearch index.

  ## Parameters
  - `index_name` - Name of the index
  - `document_id` - ID of the document to retrieve

  ## Returns
  - `{:ok, document}` on success
  - `{:error, reason}` on failure
  """
  @spec get_document(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def get_document(index_name, document_id) do
    url = "#{base_url()}/indexes/#{index_name}/documents/#{document_id}"

    case make_request(:get, url) do
      {:ok, %{status: 200, body: document}} ->
        {:ok, document}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Get document failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Adds or updates documents in a Meilisearch index (batch operation).

  ## Parameters
  - `index_name` - Name of the index
  - `documents` - List of documents to add/update

  ## Returns
  - `{:ok, task_uid}` on success
  - `{:error, reason}` on failure
  """
  @spec add_documents(String.t(), list(map())) :: {:ok, integer()} | {:error, term()}
  def add_documents(index_name, documents) when is_list(documents) do
    # Alias for index_documents/2 for consistency
    index_documents(index_name, documents)
  end

  @doc """
  Retrieves statistics for a Meilisearch index.

  ## Parameters
  - `index_name` - Name of the index

  ## Returns
  - `{:ok, stats}` - Map containing numberOfDocuments, isIndexing, fieldDistribution
  - `{:error, reason}` on failure
  """
  @spec get_stats(String.t()) :: {:ok, map()} | {:error, term()}
  def get_stats(index_name) do
    url = "#{base_url()}/indexes/#{index_name}/stats"

    case make_request(:get, url) do
      {:ok, %{status: 200, body: stats}} ->
        {:ok, stats}

      {:ok, %{status: 404}} ->
        {:error, :index_not_found}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} = error ->
        Logger.warning("[Meilisearch.Adapter] Get stats failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Deletes a single document from a Meilisearch index.

  ## Parameters
  - `index_name` - Name of the index
  - `document_id` - ID of the document to delete

  ## Returns
  - `{:ok, task_uid}` on success
  - `{:error, :not_found}` if document doesn't exist
  - `{:error, reason}` on other failures
  """
  @spec delete_document(String.t(), String.t()) :: {:ok, integer()} | {:error, term()}
  def delete_document(index_name, document_id) do
    url = "#{base_url()}/indexes/#{index_name}/documents/#{document_id}"

    case make_request(:delete, url) do
      {:ok, %{status: status, body: %{"taskUid" => task_uid}}} when status in [200, 202] ->
        Logger.info("[Meilisearch.Adapter] Deleted document: #{document_id} from #{index_name}")
        {:ok, task_uid}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Delete document failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Deletes documents from a Meilisearch index by filter.

  ## Parameters
  - `index_name` - Name of the index
  - `opts` - Options including:
    - `:filter` - Filter expression for documents to delete
    - `:document_ids` - List of document IDs to delete

  ## Returns
  - `{:ok, task_uid}` on success
  - `{:error, reason}` on failure
  """
  @spec delete_documents(String.t(), keyword()) :: {:ok, integer()} | {:error, term()}
  def delete_documents(index_name, opts \\ []) do
    url = "#{base_url()}/indexes/#{index_name}/documents/delete"

    body =
      cond do
        filter = Keyword.get(opts, :filter) ->
          %{filter: filter}

        ids = Keyword.get(opts, :document_ids) ->
          ids

        true ->
          []
      end

    case make_request(:post, url, body) do
      {:ok, %{status: status, body: %{"taskUid" => task_uid}}} when status in [200, 202] ->
        {:ok, task_uid}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Delete documents failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Retrieves current settings for a Meilisearch index.

  ## Parameters
  - `index_name` - Name of the index

  ## Returns
  - `{:ok, settings}` - Map containing index settings
  - `{:error, reason}` on failure
  """
  @spec get_settings(String.t()) :: {:ok, map()} | {:error, term()}
  def get_settings(index_name) do
    url = "#{base_url()}/indexes/#{index_name}/settings"

    case make_request(:get, url) do
      {:ok, %{status: 200, body: settings}} ->
        {:ok, settings}

      {:ok, %{status: 404}} ->
        {:error, :index_not_found}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} = error ->
        Logger.error("[Meilisearch.Adapter] Get settings failed: #{inspect(reason)}")
        error
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp make_request(method, url, body \\ nil) do
    headers = build_headers()

    req_opts = [
      method: method,
      url: url,
      headers: headers,
      receive_timeout: timeout(),
      retry: false,
      # Use explicit Finch pool (checks both Req.Finch and PrismaticCrawler.Finch)
      finch: get_finch_pool()
    ]

    req_opts = if body, do: Keyword.put(req_opts, :json, body), else: req_opts

    case Req.request(req_opts) do
      {:ok, response} ->
        {:ok, response}

      {:error, %Req.TransportError{reason: reason}} ->
        {:error, {:connection_failed, reason}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_headers do
    base_headers = [
      {"Content-Type", "application/json"},
      {"Accept", "application/json"}
    ]

    case api_key() do
      nil -> base_headers
      key -> [{"Authorization", "Bearer #{key}"} | base_headers]
    end
  end

  defp add_optional_params(params, opts, keys) do
    Enum.reduce(keys, params, fn key, acc ->
      case Keyword.get(opts, key) do
        nil -> acc
        value -> Map.put(acc, key, value)
      end
    end)
  end

  defp calculate_similarity(vec1, vec2, :cosine) do
    cosine_similarity(vec1, vec2)
  end

  defp calculate_similarity(vec1, vec2, :euclidean) do
    # Convert Euclidean distance to similarity (0-1 range)
    distance = euclidean_distance(vec1, vec2)
    1.0 / (1.0 + distance)
  end

  defp calculate_similarity(vec1, vec2, :dot_product) do
    dot_product(vec1, vec2)
  end

  defp cosine_similarity(vec1, vec2) do
    dot = dot_product(vec1, vec2)
    mag1 = vector_magnitude(vec1)
    mag2 = vector_magnitude(vec2)

    if mag1 == 0.0 or mag2 == 0.0 do
      0.0
    else
      dot / (mag1 * mag2)
    end
  end

  defp euclidean_distance(vec1, vec2) do
    vec1
    |> Enum.zip(vec2)
    |> Enum.map(fn {a, b} -> (a - b) * (a - b) end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  defp dot_product(vec1, vec2) do
    vec1
    |> Enum.zip(vec2)
    |> Enum.map(fn {a, b} -> a * b end)
    |> Enum.sum()
  end

  defp vector_magnitude(vec) do
    vec
    |> Enum.map(fn x -> x * x end)
    |> Enum.sum()
    |> :math.sqrt()
  end

  defp get_finch_pool do
    # Try Req.Finch first, fall back to PrismaticCrawler.Finch
    cond do
      Process.whereis(Req.Finch) != nil ->
        Req.Finch

      Process.whereis(PrismaticCrawler.Finch) != nil ->
        PrismaticCrawler.Finch

      true ->
        # Default to Req.Finch (will be started on demand by Req)
        Req.Finch
    end
  end

  # Storage Adapter API Compatibility Functions

  @doc """
  Create a new adapter instance with health check and configuration validation.

  ## Parameters

  - `opts` - Configuration options (overrides application config)
    - `:base_url` - Meilisearch server URL
    - `:api_key` - API authentication key
    - `:timeout` - Request timeout in milliseconds
    - `:validate` - Perform health check on initialization (default: true)

  ## Returns

  - `{:ok, adapter}` - Adapter instance created with validated configuration
  - `{:error, reason}` - Initialization failed (config invalid or server unreachable)

  ## Examples

      iex> Adapter.new(base_url: "http://localhost:7700")
      {:ok, %{config: %{...}, type: :meilisearch, healthy: true}}

      iex> Adapter.new(base_url: "http://invalid:9999", validate: true)
      {:error, :connection_failed}
  """
  @spec new(keyword()) :: {:ok, map()} | {:error, term()}
  def new(opts \\ []) do
    # Merge with application config
    app_config = config()

    merged_config = %{
      base_url: Keyword.get(opts, :base_url, Keyword.get(app_config, :base_url, base_url())),
      api_key: Keyword.get(opts, :api_key, Keyword.get(app_config, :api_key, api_key())),
      timeout: Keyword.get(opts, :timeout, Keyword.get(app_config, :timeout, timeout()))
    }

    adapter = %{
      config: merged_config,
      type: :meilisearch,
      healthy: false,
      initialized_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Optionally validate connection on initialization
    if Keyword.get(opts, :validate, true) do
      case health() do
        :ok ->
          {:ok, %{adapter | healthy: true}}

        {:error, reason} ->
          Logger.warning(
            "[Meilisearch.Adapter] Health check failed during initialization: #{inspect(reason)}"
          )

          {:error, {:health_check_failed, reason}}
      end
    else
      {:ok, adapter}
    end
  end

  @doc """
  Query documents (alias for search).

  ## Parameters

  - `index_name` - Index to query
  - `query` - Search query
  - `opts` - Query options

  ## Returns

  - `{:ok, results}` - Query results
  - `{:error, reason}` - Query failed
  """
  @spec query(index_name(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def query(index_name, query_text, opts \\ []) when is_binary(query_text) do
    search(index_name, query_text, opts)
  end

  @doc """
  Get a single document by ID.

  ## Parameters

  - `index_name` - Index name
  - `document_id` - Document ID

  ## Returns

  - `{:ok, document}` - Document found
  - `{:error, :not_found}` - Document not found
  """
  @spec get(index_name(), String.t()) :: {:ok, map()} | {:error, term()}
  def get(index_name, document_id) do
    get_document(index_name, document_id)
  end

  @doc """
  Put a single document (alias for index_documents).

  ## Parameters

  - `index_name` - Index name
  - `document_id` - Document ID
  - `document` - Document data

  ## Returns

  - `{:ok, task}` - Document indexed
  - `{:error, reason}` - Indexing failed
  """
  @spec put(index_name(), String.t(), map()) :: {:ok, map()} | {:error, term()}
  def put(index_name, document_id, document) when is_map(document) do
    doc_with_id = Map.put(document, :id, document_id)
    index_documents(index_name, [doc_with_id])
  end

  @doc """
  Count documents matching query.

  ## Parameters

  - `index_name` - Index name
  - `opts` - Count options (filter, etc.)

  ## Returns

  - `{:ok, count}` - Document count
  - `{:error, reason}` - Count failed
  """
  @spec count(index_name(), keyword()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(index_name, _opts \\ []) do
    case get_stats(index_name) do
      {:ok, stats} ->
        {:ok, stats["numberOfDocuments"] || 0}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get adapter performance metrics.

  ## Parameters

  - `index_name` - Index name

  ## Returns

  - `{:ok, metrics}` - Performance metrics
  - `{:error, reason}` - Metrics retrieval failed
  """
  @spec get_metrics(index_name()) :: {:ok, map()} | {:error, term()}
  def get_metrics(index_name) do
    case get_stats(index_name) do
      {:ok, stats} ->
        {:ok,
         %{
           document_count: stats["numberOfDocuments"] || 0,
           indexing: stats["isIndexing"] || false,
           field_distribution: stats["fieldDistribution"] || %{}
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
