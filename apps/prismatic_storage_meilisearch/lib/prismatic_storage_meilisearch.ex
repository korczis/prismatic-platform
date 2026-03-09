defmodule PrismaticStorageMeilisearch do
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
    ]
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
  """
  @spec put(t(), key(), value(), opts()) :: :ok | {:error, term()}
  def put(%__MODULE__{client: client, config: config} = adapter, key, value, _opts \\ []) do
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
  """
  @spec delete(t(), key(), opts()) :: :ok | {:error, term()}
  def delete(%__MODULE__{client: client, config: config} = adapter, key, _opts \\ []) do
    url = build_url(client.base_url, config.index_name, "documents/#{URI.encode(key)}")

    case make_request(client, :delete, url) do
      {:ok, %{status: status}} when status in [200, 202, 204, 404] ->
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
  Validates a key according to Meilisearch constraints.
  """
  @spec validate_key(key()) :: :ok | {:error, :invalid_key}
  def validate_key(key) when is_binary(key) and byte_size(key) > 0 and byte_size(key) <= 512,
    do: :ok

  def validate_key(_), do: {:error, :invalid_key}

  @doc """
  Normalizes a key to ensure consistent storage.
  """
  @spec normalize_key(term()) :: key()
  def normalize_key(key) when is_binary(key), do: String.downcase(key)
  def normalize_key(key), do: key |> to_string() |> String.downcase()

  @doc """
  Generates a unique key for storage using UUID v4.
  """
  @spec generate_key() :: String.t()
  def generate_key do
    <<u0::48, _::4, u1::12, _::2, u2::62>> = :crypto.strong_rand_bytes(16)

    <<u0::48, 4::4, u1::12, 2::2, u2::62>>
    |> uuid_to_string()
  end

  @doc """
  Executes a query against the Meilisearch index (trait compliance - arity 2).
  """
  @spec query(t(), term()) :: {:ok, [term()]} | {:error, term()}
  def query(%__MODULE__{} = adapter, query_spec) do
    query(adapter, query_spec, [])
  end

  @doc """
  Executes a query against the Meilisearch index with options.

  ## Query Types

  - `{:search, query}` - Full-text search with optional filters
  - `{:filter, conditions}` - Filter-only query without search
  - `:all` - Returns all documents (up to limit)
  """
  @spec query(t(), term(), opts()) :: {:ok, [term()]} | {:error, term()}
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

  def query(_adapter, _query_spec, _opts), do: {:error, :unsupported_query}

  @doc """
  Counts documents matching the given filter.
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
  """
  @spec stream_into(t(), Enumerable.t(), opts()) :: :ok | {:error, term()}
  def stream_into(%__MODULE__{client: client, config: config} = adapter, stream, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)
    primary_key = Keyword.get(opts, :primary_key, config.primary_key)

    try do
      stream
      |> Stream.chunk_every(batch_size)
      |> Enum.each(fn batch ->
        documents =
          Enum.map(batch, fn {key, value} ->
            Map.put(value, primary_key, key)
          end)

        url = build_url(client.base_url, config.index_name, "documents")

        case make_request(client, :post, url, documents) do
          {:ok, %{status: status}} when status in [200, 202] ->
            update_metrics(adapter, :operation)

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
  """
  @spec get_metrics(t()) :: map()
  def get_metrics(%__MODULE__{metrics: metrics}), do: metrics

  @doc """
  Creates a new index in Meilisearch.

  ## Parameters

    - index_name: Name of the index to create

  ## Returns

    - {:ok, map()} with index info on success
    - {:error, term()} on failure
  """
  @spec create_index(String.t()) :: {:ok, map()} | {:error, term()}
  def create_index(index_name) when is_binary(index_name) do
    adapter = new()
    url = "#{adapter.client.base_url}/indexes"
    body = %{uid: index_name, primaryKey: "id"}

    case make_request(adapter.client, :post, url, body) do
      {:ok, %{status: status, body: response}} when status in [200, 201, 202] ->
        {:ok, response}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Configures an existing index with settings.

  ## Parameters

    - index_name: Name of the index to configure
    - settings: Map of settings to apply

  ## Settings keys

    - :searchable_attributes - Fields to search
    - :filterable_attributes - Fields for filtering
    - :sortable_attributes - Fields for sorting
    - :ranking_rules - Custom ranking rules
  """
  @spec configure_index(String.t(), map()) :: :ok | {:error, term()}
  def configure_index(index_name, settings) when is_binary(index_name) and is_map(settings) do
    adapter = new()
    url = "#{adapter.client.base_url}/indexes/#{index_name}/settings"

    meilisearch_settings = %{
      searchableAttributes: Map.get(settings, :searchable_attributes, ["*"]),
      filterableAttributes: Map.get(settings, :filterable_attributes, []),
      sortableAttributes: Map.get(settings, :sortable_attributes, []),
      rankingRules: Map.get(settings, :ranking_rules, @default_config.ranking_rules)
    }

    case make_request(adapter.client, :patch, url, meilisearch_settings) do
      {:ok, %{status: status}} when status in [200, 202] ->
        :ok

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Gets statistics for an index.

  ## Parameters

    - index_name: Name of the index

  ## Returns

    - {:ok, map()} with stats including number of documents, field distribution, etc.
    - {:error, term()} on failure
  """
  @spec get_index_stats(String.t()) :: {:ok, map()} | {:error, term()}
  def get_index_stats(index_name) when is_binary(index_name) do
    adapter = new()
    url = "#{adapter.client.base_url}/indexes/#{index_name}/stats"

    case make_request(adapter.client, :get, url) do
      {:ok, %{status: 200, body: stats}} ->
        {:ok, stats}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Performs a health check on the Meilisearch adapter.
  """
  @spec health_check(t()) :: :ok | {:error, term()}
  def health_check(%__MODULE__{client: client, config: config} = adapter) do
    # Check if Meilisearch server is reachable
    url = "#{client.base_url}/health"

    case make_request(client, :get, url) do
      {:ok, %{status: 200}} ->
        # Test index operations
        check_index_operations(adapter, config.index_name)

      {:ok, %{status: status}} ->
        {:error, {:server_error, status}}

      {:error, error} ->
        {:error, {:connection_error, error}}
    end
  end

  # Private functions

  defp check_index_operations(adapter, _index_name) do
    test_key = "health_check_#{:erlang.system_time(:millisecond)}"
    test_value = %{check: "health", timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}

    case put(adapter, test_key, test_value) do
      :ok ->
        case get(adapter, test_key) do
          {:ok, _} ->
            delete(adapter, test_key)
            :ok

          {:error, reason} ->
            {:error, {:read_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:write_failed, reason}}
    end
  end

  defp generate_adapter_id, do: "meilisearch_#{System.unique_integer([:positive])}"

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
      receive_timeout: client.timeout,
      retry: :transient,
      max_retries: 3,
      retry_delay: fn attempt -> min(500 * :math.pow(2, attempt), 5000) |> round() end
    ]

    request_opts = if body, do: Keyword.put(request_opts, :json, body), else: request_opts
    request_opts = if params != %{}, do: Keyword.put(request_opts, :params, params), else: request_opts

    case Req.request(request_opts) do
      {:error, %{reason: :econnrefused}} = error ->
        require Logger
        Logger.warning("Meilisearch connection refused - service may be starting up", url: url)
        error

      {:error, %{reason: :timeout}} = error ->
        require Logger
        Logger.warning("Meilisearch request timeout", url: url, timeout: client.timeout)
        error

      result ->
        result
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
