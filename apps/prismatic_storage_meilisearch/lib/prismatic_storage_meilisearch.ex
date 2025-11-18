defmodule PrismaticStorageMeilisearch do
  require Logger

  @moduledoc """
  Meilisearch full-text search adapter for Prismatic Storage system.

  This adapter provides instant search capabilities with typo tolerance, faceted
  filtering, and advanced search features using Meilisearch, making it ideal for
  product catalogs, document search, and user-facing search interfaces.

  ## Features

  - **Instant Search**: Sub-20ms search response times
  - **Typo Tolerance**: Automatic handling of typos and misspellings
  - **Faceted Search**: Multi-dimensional filtering and navigation
  - **Highlighting**: Search result highlighting and snippets
  - **Geosearch**: Location-based search capabilities
  - **Synonyms**: Custom synonym dictionaries
  - **Stop Words**: Language-specific stop word filtering

  ## Configuration

      config :prismatic_storage_meilisearch, PrismaticStorageMeilisearch,
        host: "http://localhost:7700",
        api_key: System.get_env("MEILISEARCH_MASTER_KEY"),
        index_name: "prismatic_storage",
        timeout: 5_000,
        max_results: 1000

  ## Usage

      # Create a new adapter instance
      adapter = PrismaticStorageMeilisearch.new(
        host: "http://localhost:7700",
        index_name: "products"
      )

      # Basic operations
      PrismaticStorageMeilisearch.put(adapter, "product:123", %{
        name: "Blue Widget",
        description: "A high-quality blue widget",
        category: "widgets",
        price: 29.99
      })

      # Search operations
      {:ok, results} = PrismaticStorageMeilisearch.search(adapter, "blue widget")

  ## Doctests

      iex> adapter = PrismaticStorageMeilisearch.new(host: "http://localhost:7700")
      iex> is_struct(adapter, PrismaticStorageMeilisearch)
      true

  """

  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  defstruct [
    :adapter_id,
    :client,
    :config,
    :metrics
  ]

  @type t :: %__MODULE__{
          adapter_id: String.t(),
          client: map(),
          config: map(),
          metrics: map()
        }

  @type key :: String.t()
  @type value :: map()
  @type opts :: keyword()

  @default_config %{
    host: "http://localhost:7700",
    api_key: nil,
    index_name: "prismatic_storage",
    timeout: 5_000,
    max_results: 1000,
    primary_key: "id",
    searchable_attributes: ["*"],
    filterable_attributes: [],
    sortable_attributes: [],
    ranking_rules: [
      "words",
      "typo",
      "proximity",
      "attribute",
      "sort",
      "exactness"
    ],
    typo_tolerance: %{
      enabled: true,
      min_word_size_for_typos: %{
        one_typo: 5,
        two_typos: 9
      }
    }
  }

  @doc """
  Creates a new Meilisearch adapter instance.

  ## Options

  - `:host` - Meilisearch server URL (default: "http://localhost:7700")
  - `:api_key` - Meilisearch API key for authentication
  - `:index_name` - Index name for storing documents (default: "prismatic_storage")
  - `:timeout` - Request timeout in milliseconds (default: 5,000)
  - `:max_results` - Maximum number of search results (default: 1,000)
  - `:primary_key` - Primary key field name (default: "id")

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> is_struct(adapter, PrismaticStorageMeilisearch)
      true

      iex> adapter = PrismaticStorageMeilisearch.new(index_name: "products")
      iex> adapter.config.index_name
      "products"

  """
  @spec new(opts()) :: t()
  def new(opts \\ []) do
    config = Map.merge(@default_config, Map.new(opts))
    adapter_id = generate_adapter_id()

    client = %{
      base_url: config.host,
      headers: build_headers(config.api_key),
      timeout: config.timeout
    }

    %__MODULE__{
      adapter_id: adapter_id,
      client: client,
      config: config,
      metrics: %{
        operations: 0,
        searches: 0,
        indexings: 0,
        errors: 0
      }
    }
  end

  @doc """
  Retrieves a document by its key.

  Returns `{:ok, document}` if found, `{:error, :not_found}` otherwise.

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> PrismaticStorageMeilisearch.put(adapter, "doc1", %{title: "Test Document"})
      iex> PrismaticStorageMeilisearch.get(adapter, "doc1")
      {:ok, %{title: "Test Document"}}

      iex> PrismaticStorageMeilisearch.get(adapter, "nonexistent")
      {:error, :not_found}

  """
  @spec get(t(), key(), opts()) :: {:ok, value()} | {:error, :not_found | term()}
  def get(%__MODULE__{client: client, config: config} = adapter, key, _opts \\ []) do
    url = build_url(client.base_url, config.index_name, "documents/#{URI.encode(key)}")

    case make_request(client, :get, url) do
      {:ok, %{status: 200, body: document}} ->
        update_metrics(adapter, :hit)
        {:ok, document}

      {:ok, %{status: 404}} ->
        update_metrics(adapter, :miss)
        {:error, :not_found}

      {:ok, %{status: status}} ->
        update_metrics(adapter, :error)
        {:error, {:http_error, status}}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Stores a document with the given key.

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> PrismaticStorageMeilisearch.put(adapter, "doc1", %{title: "Test", content: "Hello world"})
      :ok

      iex> PrismaticStorageMeilisearch.put(adapter, "doc2", %{title: "Product", price: 99.99})
      :ok

  """
  @spec put(t(), key(), value(), opts()) :: :ok | {:error, term()}
  def put(%__MODULE__{client: client, config: config} = adapter, key, value, _opts \\ []) do
    # Ensure the document has the primary key
    document = Map.put(value, config.primary_key, key)

    url = build_url(client.base_url, config.index_name, "documents")

    case make_request(client, :post, url, [document]) do
      {:ok, %{status: status}} when status in [200, 202] ->
        update_metrics(adapter, :operation)
        :ok

      {:ok, %{status: status, body: body}} ->
        update_metrics(adapter, :error)
        {:error, {:http_error, status, body}}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Deletes a document by its key.

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> PrismaticStorageMeilisearch.put(adapter, "doc1", %{title: "Test"})
      iex> PrismaticStorageMeilisearch.delete(adapter, "doc1")
      :ok
      iex> PrismaticStorageMeilisearch.get(adapter, "doc1")
      {:error, :not_found}

  """
  @spec delete(t(), key(), opts()) :: :ok | {:error, term()}
  def delete(%__MODULE__{client: client, config: config} = adapter, key, _opts \\ []) do
    url = build_url(client.base_url, config.index_name, "documents/#{URI.encode(key)}")

    case make_request(client, :delete, url) do
      {:ok, %{status: status}} when status in [200, 202, 204] ->
        update_metrics(adapter, :operation)
        :ok

      {:ok, %{status: 404}} ->
        # Document already doesn't exist, consider it successful
        :ok

      {:ok, %{status: status, body: body}} ->
        update_metrics(adapter, :error)
        {:error, {:http_error, status, body}}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Validates a key according to Meilisearch constraints.

  ## Examples

      iex> PrismaticStorageMeilisearch.validate_key("valid_key")
      :ok

      iex> PrismaticStorageMeilisearch.validate_key("")
      {:error, :invalid_key}

  """
  @spec validate_key(key()) :: :ok | {:error, :invalid_key}
  def validate_key(key) when is_binary(key) and byte_size(key) > 0 and byte_size(key) <= 512,
    do: :ok

  def validate_key(_), do: {:error, :invalid_key}

  @doc """
  Normalizes a key to ensure consistent storage.

  ## Examples

      iex> PrismaticStorageMeilisearch.normalize_key("PRODUCT:123")
      "product:123"

      iex> PrismaticStorageMeilisearch.normalize_key(123)
      "123"

  """
  @spec normalize_key(term()) :: key()
  def normalize_key(key) when is_binary(key) do
    String.downcase(key)
  end

  @spec normalize_key(term()) :: term()
  def normalize_key(key) do
    key |> to_string() |> String.downcase()
  end

  @doc """
  Generates a unique key for storage.

  Uses UUID v4 for globally unique key generation, suitable for distributed
  Meilisearch deployments across multiple nodes and indexes.

  ## Examples

      iex> key1 = PrismaticStorageMeilisearch.generate_key()
      iex> key2 = PrismaticStorageMeilisearch.generate_key()
      iex> key1 != key2
      true

      iex> key = PrismaticStorageMeilisearch.generate_key()
      iex> is_binary(key)
      true

      iex> key = PrismaticStorageMeilisearch.generate_key()
      iex> String.length(key)
      36

  """
  @spec generate_key() :: String.t()
  def generate_key do
    <<u0::48, _::4, u1::12, _::2, u2::62>> = :crypto.strong_rand_bytes(16)

    <<u0::48, 4::4, u1::12, 2::2, u2::62>>
    |> uuid_to_string()
  end

  @doc """
  Performs search operations against the Meilisearch index.

  ## Query Types

  - `{:search, query}` - Full-text search with optional filters
  - `{:filter, conditions}` - Filter-only query without search
  - `:all` - Returns all documents (up to limit)

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> PrismaticStorageMeilisearch.put(adapter, "doc1", %{title: "Blue Widget", category: "widgets"})
      iex> PrismaticStorageMeilisearch.put(adapter, "doc2", %{title: "Red Widget", category: "widgets"})
      iex> {:ok, results} = PrismaticStorageMeilisearch.query(adapter, {:search, "blue"})
      iex> length(results) >= 1
      true

  """
  @spec query(t(), term(), opts()) :: {:ok, [term()]} | {:error, term()}
  def query(adapter, query_spec, opts \\ [])

  @spec query(term(), term(), term(), term(), term()) :: term()
  def query(%__MODULE__{client: client, config: config} = adapter, {:search, query_text}, opts) do
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)
    filters = Keyword.get(opts, :filters, [])

    search_params = %{
      q: query_text,
      limit: limit,
      offset: offset,
      attributesToRetrieve: ["*"],
      attributesToHighlight: ["*"]
    }

    search_params =
      if filters != [],
        do: Map.put(search_params, :filter, build_filter(filters)),
        else: search_params

    url = build_url(client.base_url, config.index_name, "search")

    case make_request(client, :post, url, search_params) do
      {:ok, %{status: 200, body: %{"hits" => hits}}} ->
        update_metrics(adapter, :search)
        {:ok, hits}

      {:ok, %{status: status, body: body}} ->
        update_metrics(adapter, :error)
        {:error, {:http_error, status, body}}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @spec query(term(), term(), term(), term(), term()) :: term()
  def query(%__MODULE__{client: client, config: config} = adapter, {:filter, conditions}, opts) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    search_params = %{
      q: "",
      limit: limit,
      offset: offset,
      filter: build_filter(conditions),
      attributesToRetrieve: ["*"]
    }

    url = build_url(client.base_url, config.index_name, "search")

    case make_request(client, :post, url, search_params) do
      {:ok, %{status: 200, body: %{"hits" => hits}}} ->
        update_metrics(adapter, :search)
        {:ok, hits}

      {:ok, %{status: status, body: body}} ->
        update_metrics(adapter, :error)
        {:error, {:http_error, status, body}}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @spec query(term(), term(), term(), term()) :: term()
  def query(%__MODULE__{client: client, config: config} = adapter, :all, opts) do
    limit = Keyword.get(opts, :limit, config.max_results)
    offset = Keyword.get(opts, :offset, 0)

    url = build_url(client.base_url, config.index_name, "documents")
    params = %{limit: limit, offset: offset}

    case make_request(client, :get, url, nil, params) do
      {:ok, %{status: 200, body: %{"results" => documents}}} ->
        update_metrics(adapter, :query)
        {:ok, documents}

      {:ok, %{status: status, body: body}} ->
        update_metrics(adapter, :error)
        {:error, {:http_error, status, body}}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @spec query(term(), term(), term()) :: term()
  def query(_adapter, _query_spec, _opts) do
    {:error, :unsupported_query}
  end

  @doc """
  Counts documents matching the given filter.

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> PrismaticStorageMeilisearch.put(adapter, "doc1", %{category: "widgets"})
      iex> PrismaticStorageMeilisearch.put(adapter, "doc2", %{category: "gadgets"})
      iex> {:ok, count} = PrismaticStorageMeilisearch.count(adapter, {:filter, [{"category", "widgets"}]})
      iex> count >= 1
      true

  """
  @spec count(t(), term()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(%__MODULE__{client: client, config: config} = adapter, query_spec) do
    search_params =
      case query_spec do
        {:filter, conditions} ->
          %{q: "", limit: 0, filter: build_filter(conditions)}

        {:search, query_text} ->
          %{q: query_text, limit: 0}

        :all ->
          %{q: "", limit: 0}

        _ ->
          %{q: "", limit: 0}
      end

    url = build_url(client.base_url, config.index_name, "search")

    case make_request(client, :post, url, search_params) do
      {:ok, %{status: 200, body: %{"estimatedTotalHits" => count}}} ->
        update_metrics(adapter, :query)
        {:ok, count}

      {:ok, %{status: 200, body: %{"totalHits" => count}}} ->
        update_metrics(adapter, :query)
        {:ok, count}

      {:ok, %{status: status, body: body}} ->
        update_metrics(adapter, :error)
        {:error, {:http_error, status, body}}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Creates a stream for reading documents from Meilisearch.

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> for i <- 1..5, do: PrismaticStorageMeilisearch.put(adapter, "doc" <> Integer.to_string(i), %{title: "Document " <> Integer.to_string(i)})
      iex> stream = PrismaticStorageMeilisearch.stream(adapter)
      iex> results = stream |> Enum.take(3)
      iex> length(results)
      3

  """
  @spec stream(t(), opts()) :: Enumerable.t()
  def stream(%__MODULE__{client: client, config: config}, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)

    Stream.unfold(0, fn offset ->
      url = build_url(client.base_url, config.index_name, "documents")
      params = %{limit: batch_size, offset: offset}

      case make_request(client, :get, url, nil, params) do
        {:ok, %{status: 200, body: %{"results" => [_ | _] = documents}}} ->
          {documents, offset + length(documents)}

        _ ->
          nil
      end
    end)
    |> Stream.flat_map(& &1)
  end

  @doc """
  Streams data into Meilisearch index with batching for efficiency.

  Consumes a stream of {key, value} tuples and indexes them in Meilisearch in batches.
  Each batch operation returns a task ID that can be monitored for completion.

  ## Options

  - `:batch_size` - Number of documents to index per batch (default: 1000)
  - `:wait` - Whether to wait for indexing to complete (default: false)
  - `:primary_key` - The primary key field name (default: config.primary_key)

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> data_stream = Stream.map(1..1000, fn idx -> {"doc:\#{idx}", %{title: "Document \#{idx}"}} end)
      iex> PrismaticStorageMeilisearch.stream_into(adapter, data_stream)
      :ok

      iex> # With options
      iex> PrismaticStorageMeilisearch.stream_into(adapter, data_stream, batch_size: 500, wait: true)
      :ok

  """
  @spec stream_into(t(), Enumerable.t(), opts()) :: :ok | {:error, term()}
  def stream_into(%__MODULE__{client: client, config: config} = adapter, stream, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)
    wait = Keyword.get(opts, :wait, false)
    primary_key = Keyword.get(opts, :primary_key, config.primary_key)

    try do
      stream
      |> Stream.chunk_every(batch_size)
      |> Enum.each(fn batch ->
        # Build batch documents with primary keys
        documents =
          Enum.map(batch, fn {key, value} ->
            value
            |> Map.put(primary_key, key)
          end)

        # Batch index documents
        url = build_url(client.base_url, config.index_name, "documents")

        case make_request(client, :post, url, documents) do
          {:ok, %{status: status, body: %{"taskUid" => task_uid}}} when status in [200, 202] ->
            update_metrics(adapter, :operation)

            if wait do
              wait_for_task(adapter, task_uid)
            end

            :ok

          {:ok, %{status: status, body: body}} ->
            update_metrics(adapter, :error)
            throw({:indexing_error, status, body})

          {:error, error} ->
            update_metrics(adapter, :error)
            throw({:request_error, error})
        end
      end)

      :ok
    catch
      {:indexing_error, status, body} -> {:error, {:http_error, status, body}}
      {:request_error, error} -> {:error, error}
      error -> {:error, error}
    end
  end

  @doc """
  Performs advanced search with faceting and highlighting.

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> {:ok, results} = PrismaticStorageMeilisearch.search(adapter, "blue widget", [
      ...>   facets: ["category", "price_range"],
      ...>   filters: [{"category", "widgets"}],
      ...>   highlight: true
      ...> ])
      iex> is_map(results)
      true

  """
  @spec search(t(), String.t(), opts()) :: {:ok, map()} | {:error, term()}
  def search(%__MODULE__{client: client, config: config} = adapter, query_text, opts \\ []) do
    limit = Keyword.get(opts, :limit, 20)
    offset = Keyword.get(opts, :offset, 0)
    facets = Keyword.get(opts, :facets, [])
    filters = Keyword.get(opts, :filters, [])
    highlight = Keyword.get(opts, :highlight, false)

    search_params = %{
      q: query_text,
      limit: limit,
      offset: offset,
      attributesToRetrieve: ["*"]
    }

    search_params =
      if facets != [], do: Map.put(search_params, :facets, facets), else: search_params

    search_params =
      if filters != [],
        do: Map.put(search_params, :filter, build_filter(filters)),
        else: search_params

    search_params =
      if highlight, do: Map.put(search_params, :attributesToHighlight, ["*"]), else: search_params

    url = build_url(client.base_url, config.index_name, "search")

    case make_request(client, :post, url, search_params) do
      {:ok, %{status: 200, body: response}} ->
        update_metrics(adapter, :search)
        {:ok, response}

      {:ok, %{status: status, body: body}} ->
        update_metrics(adapter, :error)
        {:error, {:http_error, status, body}}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Gets performance metrics for the adapter.

  ## Examples

      iex> adapter = PrismaticStorageMeilisearch.new()
      iex> metrics = PrismaticStorageMeilisearch.get_metrics(adapter)
      iex> Map.has_key?(metrics, :operations)
      true

  """
  @spec get_metrics(t()) :: map()
  def get_metrics(%__MODULE__{metrics: metrics, client: client, config: config}) do
    # Try to get index stats
    url = build_url(client.base_url, config.index_name, "stats")

    index_stats =
      case make_request(client, :get, url) do
        {:ok, %{status: 200, body: stats}} ->
          %{
            number_of_documents: Map.get(stats, "numberOfDocuments", 0),
            is_indexing: Map.get(stats, "isIndexing", false),
            field_distribution: Map.get(stats, "fieldDistribution", %{})
          }

        _ ->
          %{}
      end

    Map.merge(metrics, index_stats)
  end

  # Private functions

  # Waits for a Meilisearch task to complete.
  #
  # Polls the task status endpoint until the task reaches a terminal state
  # (succeeded or failed). Uses exponential backoff between polls.
  #
  # Parameters:
  #   - adapter: The Meilisearch adapter
  #   - task_uid: The task UID to wait for
  #   - max_attempts: Maximum number of polling attempts (default: 30)
  #
  # Returns:
  #   - `:ok` if task succeeded
  #   - `{:error, reason}` if task failed or timeout occurred
  defp wait_for_task(%__MODULE__{client: client} = adapter, task_uid, max_attempts \\ 30) do
    do_wait_for_task(adapter, client, task_uid, 1, max_attempts, 100)
  end

  defp do_wait_for_task(_adapter, _client, _task_uid, attempt, max_attempts, _delay)
       when attempt > max_attempts do
    Logger.error("[Meilisearch] Task wait timeout after #{max_attempts} attempts")
    {:error, :task_timeout}
  end

  defp do_wait_for_task(adapter, client, task_uid, attempt, max_attempts, delay) do
    url = "#{client.base_url}/tasks/#{task_uid}"

    case make_request(client, :get, url) do
      {:ok, %{status: 200, body: %{"status" => "succeeded"}}} ->
        Logger.debug("[Meilisearch] Task #{task_uid} succeeded after #{attempt} attempts")
        :ok

      {:ok, %{status: 200, body: %{"status" => "failed", "error" => error}}} ->
        Logger.error("[Meilisearch] Task #{task_uid} failed: #{inspect(error)}")
        {:error, {:task_failed, error}}

      {:ok, %{status: 200, body: %{"status" => status}}}
      when status in ["enqueued", "processing"] ->
        # Task still in progress, wait and retry
        wait_time = min(delay * :math.pow(2, attempt - 1), 5000) |> trunc()
        Logger.debug("[Meilisearch] Task #{task_uid} status: #{status}, waiting #{wait_time}ms")

        Process.send_after(self(), {:task_poll_wakeup, task_uid}, wait_time)

        receive do
          {:task_poll_wakeup, ^task_uid} ->
            do_wait_for_task(adapter, client, task_uid, attempt + 1, max_attempts, delay)
        after
          wait_time ->
            do_wait_for_task(adapter, client, task_uid, attempt + 1, max_attempts, delay)
        end

      {:ok, %{status: status}} ->
        Logger.error(
          "[Meilisearch] Unexpected status code #{status} while polling task #{task_uid}"
        )

        {:error, {:http_error, status}}

      {:error, error} ->
        Logger.error("[Meilisearch] Error polling task #{task_uid}: #{inspect(error)}")
        {:error, error}
    end
  end

  defp generate_adapter_id do
    "meilisearch_#{System.unique_integer([:positive])}"
  end

  defp uuid_to_string(<<u0::32, u1::16, u2::16, u3::16, u4::48>>) do
    [
      Base.encode16(<<u0::32>>, case: :lower),
      Base.encode16(<<u1::16>>, case: :lower),
      Base.encode16(<<u2::16>>, case: :lower),
      Base.encode16(<<u3::16>>, case: :lower),
      Base.encode16(<<u4::48>>, case: :lower)
    ]
    |> Enum.join("-")
  end

  defp build_headers(nil), do: %{"Content-Type" => "application/json"}

  defp build_headers(api_key),
    do: %{"Content-Type" => "application/json", "Authorization" => "Bearer #{api_key}"}

  defp build_url(base_url, index_name, path) do
    "#{base_url}/indexes/#{index_name}/#{path}"
  end

  defp build_filter(conditions) when is_list(conditions) do
    conditions
    |> Enum.map_join(" AND ", fn
      {field, value} when is_binary(value) -> "#{field} = \"#{value}\""
      {field, value} -> "#{field} = #{value}"
      condition when is_binary(condition) -> condition
    end)
  end

  defp build_filter(condition) when is_binary(condition), do: condition

  defp make_request(client, method, url, body \\ nil, params \\ %{}) do
    request_opts = [
      method: method,
      url: url,
      headers: client.headers,
      receive_timeout: client.timeout
    ]

    request_opts = if body, do: Keyword.put(request_opts, :json, body), else: request_opts

    request_opts =
      if params != %{}, do: Keyword.put(request_opts, :params, params), else: request_opts

    max_attempts = 4
    base_delay = 1000

    do_request_with_retry(request_opts, 1, max_attempts, base_delay)
  end

  defp do_request_with_retry(request_opts, attempt, max_attempts, base_delay) do
    case Req.request(request_opts) do
      {:ok, response} ->
        {:ok, response}

      {:error, %Req.TransportError{reason: :timeout} = error} ->
        if attempt < max_attempts do
          wait_time = trunc(:math.pow(2, attempt - 1) * base_delay)

          Logger.warning(
            "[Meilisearch] Timeout (attempt #{attempt}/#{max_attempts}), retrying in #{wait_time}ms: #{inspect(error)}"
          )

          Process.sleep(wait_time)
          do_request_with_retry(request_opts, attempt + 1, max_attempts, base_delay)
        else
          Logger.error(
            "[Meilisearch] Persistent timeout after #{max_attempts} attempts: #{inspect(error)} | Request: #{inspect(request_opts)}"
          )

          {:error, error}
        end

      {:error, error} ->
        {:error, error}
    end
  end

  defp update_metrics(%__MODULE__{adapter_id: id}, metric_type) do
    current = Process.get({:metrics, id}, %{operations: 0, searches: 0, indexings: 0, errors: 0})

    updated =
      case metric_type do
        :operation -> Map.update(current, :operations, 0, &(&1 + 1))
        :search -> Map.update(current, :searches, 0, &(&1 + 1))
        :indexing -> Map.update(current, :indexings, 0, &(&1 + 1))
        :error -> Map.update(current, :errors, 0, &(&1 + 1))
        :hit -> Map.update(current, :hits, 0, &(&1 + 1))
        :miss -> Map.update(current, :misses, 0, &(&1 + 1))
        :query -> Map.update(current, :queries, 0, &(&1 + 1))
      end

    Process.put({:metrics, id}, updated)
  end
end
