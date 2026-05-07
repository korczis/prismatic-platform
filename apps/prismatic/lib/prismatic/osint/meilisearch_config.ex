defmodule Prismatic.OSINT.MeilisearchConfig do
  @moduledoc """
  Meilisearch index configuration for investigations.

  This module provides functions to create and configure the Meilisearch index
  optimized for investigation search with:

  - **Sub-50ms search latency** (p95)
  - **Full-text search** across all text fields
  - **Advanced filtering** by type, status, priority, classification
  - **Typo tolerance** for user-friendly search
  - **Ranking rules** prioritizing relevance and risk scores

  ## Usage

      # Create and configure index
      Prismatic.OSINT.MeilisearchConfig.setup_index()

      # Update index settings
      Prismatic.OSINT.MeilisearchConfig.update_settings()

      # Health check
      Prismatic.OSINT.MeilisearchConfig.health_check()

  ## Configuration

      config :prismatic, Prismatic.OSINT.MeilisearchConfig,
        meilisearch_url: "http://localhost:7700",
        meilisearch_api_key: "masterKey",
        index_name: "investigations"
  """

  require Logger

  @index_name "investigations"

  @doc """
  Creates and configures the investigations index in Meilisearch.

  This should be run during application startup or deployment.

  ## Returns

  - `{:ok, task_uid}` - Index creation/update task started
  - `{:error, reason}` - Failed to create index

  ## Example

      iex> Prismatic.OSINT.MeilisearchConfig.setup_index()
      {:ok, %{"taskUid" => 123}}
  """
  @spec setup_index() :: {:ok, :configured} | {:error, term()}
  def setup_index do
    with {:ok, _} <- create_index(),
         {:ok, _} <- update_settings() do
      Logger.info("Meilisearch investigations index configured successfully")
      {:ok, :configured}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Creates the investigations index if it doesn't exist.
  """
  @spec create_index() :: {:ok, term()} | {:error, term()}
  def create_index do
    client = get_client()
    url = "#{client.url}/indexes"

    payload = %{
      uid: @index_name,
      primaryKey: "id"
    }

    case Req.post(url,
           json: payload,
           headers: [{"Authorization", "Bearer #{client.api_key}"}],
           retry: false
         ) do
      {:ok, %{status: status}} when status in [200, 201, 202] ->
        Logger.info("Created Meilisearch index: #{@index_name}")
        {:ok, :created}

      {:ok, %{status: 409}} ->
        Logger.info("Meilisearch index #{@index_name} already exists")
        {:ok, :exists}

      {:ok, %{status: status, body: body}} ->
        Logger.error("Failed to create index: #{status} - #{inspect(body)}")
        {:error, "HTTP #{status}: #{inspect(body)}"}

      {:error, reason} ->
        Logger.error("Failed to create index: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Updates the index settings with optimized configuration.

  ## Settings Applied

  - **Searchable attributes**: Fields used for full-text search
  - **Filterable attributes**: Fields that can be used in filters
  - **Sortable attributes**: Fields that can be used for sorting
  - **Ranking rules**: Custom ranking for search results
  - **Typo tolerance**: Configuration for typo handling
  - **Synonyms**: Common search term synonyms
  """
  @spec update_settings() :: {:ok, term()} | {:error, term()}
  def update_settings do
    client = get_client()
    url = "#{client.url}/indexes/#{@index_name}/settings"

    settings = build_settings()

    case Req.patch(url,
           json: settings,
           headers: [{"Authorization", "Bearer #{client.api_key}"}],
           retry: false
         ) do
      {:ok, %{status: status}} when status in [200, 202] ->
        Logger.info("Updated Meilisearch index settings")
        {:ok, :updated}

      {:ok, %{status: status, body: body}} ->
        Logger.error("Failed to update settings: #{status} - #{inspect(body)}")
        {:error, "HTTP #{status}: #{inspect(body)}"}

      {:error, reason} ->
        Logger.error("Failed to update settings: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Performs a health check on the Meilisearch server and investigations index.

  ## Returns

  - `{:ok, stats}` - Server is healthy with index statistics
  - `{:error, reason}` - Health check failed
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    client = get_client()

    with {:ok, server_health} <- check_server_health(client),
         {:ok, index_stats} <- get_index_stats(client) do
      {:ok,
       %{
         server: server_health,
         index: index_stats
       }}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets current index statistics.

  ## Returns

  ```elixir
  %{
    number_of_documents: 1234,
    is_indexing: false,
    field_distribution: %{...}
  }
  ```
  """
  @spec get_index_stats() :: {:ok, term()} | {:error, term()}
  def get_index_stats do
    client = get_client()
    get_index_stats(client)
  end

  ## Private Functions

  defp get_client do
    config = Application.get_env(:prismatic, Prismatic.OSINT.MeilisearchSyncWorker, [])

    %{
      url: Keyword.get(config, :meilisearch_url, "http://localhost:7700"),
      api_key: Keyword.get(config, :meilisearch_api_key, "masterKey"),
      index: @index_name
    }
  end

  defp build_settings do
    %{
      # Fields used for full-text search (ordered by importance)
      searchableAttributes: [
        "target_value",
        "case_number",
        "search_keywords",
        "tags"
      ],

      # Fields that can be used in filter expressions
      filterableAttributes: [
        "target_type",
        "status",
        "priority",
        "classification",
        "operation_profile",
        "risk_score",
        "confidence_score",
        "created_by",
        "organization_id",
        "inserted_at",
        "updated_at",
        "started_at",
        "completed_at"
      ],

      # Fields that can be used for sorting
      sortableAttributes: [
        "risk_score",
        "confidence_score",
        "priority",
        "inserted_at",
        "updated_at",
        "started_at",
        "completed_at"
      ],

      # Ranking rules determine result ordering (in priority order)
      rankingRules: [
        # Number of matched query words
        "words",
        # Fewer typos = higher rank
        "typo",
        # Closer words = higher rank
        "proximity",
        # Earlier attribute in searchableAttributes = higher rank
        "attribute",
        # Custom sort rules
        "sort",
        # Exact matches = higher rank
        "exactness",
        # Higher risk score = higher rank (custom rule)
        "risk_score:desc",
        # Higher confidence = higher rank (custom rule)
        "confidence_score:desc"
      ],

      # Typo tolerance configuration
      typoTolerance: %{
        enabled: true,
        minWordSizeForTypos: %{
          # Allow 1 typo for words ≥ 4 chars
          oneTypo: 4,
          # Allow 2 typos for words ≥ 8 chars
          twoTypos: 8
        },
        disableOnWords: [],
        # No typos on case numbers
        disableOnAttributes: ["case_number"]
      },

      # Display attributes in search results
      displayedAttributes: [
        "id",
        "case_number",
        "target_type",
        "target_value",
        "status",
        "priority",
        "classification",
        "operation_profile",
        "risk_score",
        "confidence_score",
        "tags",
        "inserted_at",
        "updated_at"
      ],

      # Synonyms for common search terms
      synonyms: %{
        "investigation" => ["case", "inquiry", "probe"],
        "email" => ["e-mail", "mail", "address"],
        "company" => ["business", "corporation", "firm", "organization"],
        "person" => ["individual", "subject", "target"],
        "high" => ["urgent", "important", "critical"],
        "completed" => ["done", "finished", "closed"]
      },

      # Stop words (words ignored in search)
      stopWords: [
        "the",
        "a",
        "an",
        "and",
        "or",
        "but",
        "in",
        "on",
        "at",
        "to",
        "for"
      ],

      # Faceting configuration for advanced filtering
      faceting: %{
        maxValuesPerFacet: 100
      },

      # Pagination settings
      pagination: %{
        maxTotalHits: 10_000
      }
    }
  end

  defp check_server_health(client) do
    url = "#{client.url}/health"

    case Req.get(url, retry: false) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, "Health check failed: #{status} - #{inspect(body)}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_index_stats(client) do
    url = "#{client.url}/indexes/#{@index_name}/stats"

    case Req.get(url, headers: [{"Authorization", "Bearer #{client.api_key}"}], retry: false) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: 404}} ->
        {:error, :index_not_found}

      {:ok, %{status: status, body: body}} ->
        {:error, "Failed to get stats: #{status} - #{inspect(body)}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Searches investigations with filters and pagination.

  ## Parameters

  - `query` - Search query string
  - `opts` - Search options:
    - `:filter` - Filter expression (e.g., "status = 'completed'")
    - `:sort` - Sort fields (e.g., ["risk_score:desc"])
    - `:limit` - Number of results (default: 20)
    - `:offset` - Pagination offset (default: 0)
    - `:attributes_to_retrieve` - Fields to return

  ## Examples

      # Search all email investigations
      search("test@example.com", filter: "target_type = 'email'")

      # Search high-priority cases
      search("", filter: "priority IN ['high', 'critical']", sort: ["risk_score:desc"])

      # Search with pagination
      search("investigation", limit: 50, offset: 100)
  """
  @spec search(term(), term()) :: term()
  def search(query, opts \\ []) do
    client = get_client()
    url = "#{client.url}/indexes/#{@index_name}/search"

    payload = build_search_payload(query, opts)

    case Req.post(url,
           json: payload,
           headers: [{"Authorization", "Bearer #{client.api_key}"}],
           retry: false
         ) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, "Search failed: #{status} - #{inspect(body)}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_search_payload(query, opts) do
    payload = %{q: query}

    payload
    |> maybe_add(:filter, Keyword.get(opts, :filter))
    |> maybe_add(:sort, Keyword.get(opts, :sort))
    |> maybe_add(:limit, Keyword.get(opts, :limit, 20))
    |> maybe_add(:offset, Keyword.get(opts, :offset, 0))
    |> maybe_add(:attributesToRetrieve, Keyword.get(opts, :attributes_to_retrieve))
    |> maybe_add(:attributesToHighlight, Keyword.get(opts, :attributes_to_highlight))
    |> maybe_add(:facets, Keyword.get(opts, :facets))
  end

  defp maybe_add(payload, _key, nil), do: payload
  defp maybe_add(payload, key, value), do: Map.put(payload, key, value)

  @doc """
  Deletes all documents from the investigations index.

  **WARNING**: This is a destructive operation. Use with caution.

  ## Returns

  - `{:ok, task_uid}` - Deletion task started
  - `{:error, reason}` - Deletion failed
  """
  @spec clear_index() :: term()
  def clear_index do
    client = get_client()
    url = "#{client.url}/indexes/#{@index_name}/documents"

    case Req.delete(url, headers: [{"Authorization", "Bearer #{client.api_key}"}], retry: false) do
      {:ok, %{status: status}} when status in [200, 202] ->
        Logger.warning("Cleared all documents from #{@index_name} index")
        {:ok, :cleared}

      {:ok, %{status: status, body: body}} ->
        {:error, "Clear failed: #{status} - #{inspect(body)}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Deletes the investigations index entirely.

  **WARNING**: This is a destructive operation. The index will need to be recreated.

  ## Returns

  - `{:ok, :deleted}` - Index deleted successfully
  - `{:error, reason}` - Deletion failed
  """
  @spec delete_index() :: :ok | {:error, term()}
  def delete_index do
    client = get_client()
    url = "#{client.url}/indexes/#{@index_name}"

    case Req.delete(url, headers: [{"Authorization", "Bearer #{client.api_key}"}], retry: false) do
      {:ok, %{status: status}} when status in [200, 202, 204] ->
        Logger.warning("Deleted Meilisearch index: #{@index_name}")
        {:ok, :deleted}

      {:ok, %{status: status, body: body}} ->
        {:error, "Delete failed: #{status} - #{inspect(body)}"}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
