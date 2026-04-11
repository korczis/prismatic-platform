defmodule Prismatic.WebCrawl.MeilisearchIndexer do
  @moduledoc """
  Meilisearch document indexing for web crawl results.

  Provides comprehensive indexing capabilities for WebDocument structs into Meilisearch,
  enabling fast full-text search across crawled web content with faceted filtering,
  typo tolerance, and relevance ranking.

  ## Features

  - Document serialization to Meilisearch format
  - Batch indexing with configurable batch sizes
  - Index configuration management (searchable attributes, ranking rules, filters)
  - Error handling and retry logic
  - Telemetry instrumentation
  - Health checks and index statistics

  ## Index Schema

  Meilisearch documents include:
  - `id` (primary key) - Document UUID
  - `url` - Original URL
  - `canonical_url` - Normalized URL (unique)
  - `title` - Page title (searchable)
  - `content` - Main content (searchable)
  - `summary` - Content summary (searchable)
  - `domain` - Domain name (filterable)
  - `subdomain` - Subdomain (filterable)
  - `tags` - Array of tags (filterable)
  - `quality_score` - Quality score 0.0-1.0 (sortable)
  - `crawled_at` - Crawl timestamp (sortable)
  - `word_count` - Word count (sortable)
  - `language` - Detected language (filterable)
  - `status_code` - HTTP status (filterable)
  - `is_duplicate` - Duplicate flag (filterable)

  ## Usage

      alias Prismatic.WebCrawl.{MeilisearchIndexer, WebDocument}

      # Index single document
      {:ok, document} = WebDocument.create(%{url: "https://example.com", ...})
      {:ok, task_uid} = MeilisearchIndexer.index_document(document)

      # Batch index multiple documents
      documents = WebDocument.list(limit: 100)
      {:ok, task_uid} = MeilisearchIndexer.index_batch(documents)

      # Configure index settings
      :ok = MeilisearchIndexer.configure_index()

      # Get index statistics
      {:ok, stats} = MeilisearchIndexer.get_stats()

  ## Configuration

      config :prismatic, Prismatic.WebCrawl.MeilisearchIndexer,
        index_name: "web_documents",
        batch_size: 100,
        timeout: 30_000,
        retry_attempts: 3

  ## Telemetry

  Emits the following events:
  - `[:prismatic, :meilisearch, :index, :start]`
  - `[:prismatic, :meilisearch, :index, :stop]`
  - `[:prismatic, :meilisearch, :index, :exception]`
  """

  require Logger
  alias Prismatic.WebCrawl.WebDocument

  @typedoc "Meilisearch document format"
  @type meilisearch_doc :: %{
          required(:id) => String.t(),
          required(:url) => String.t(),
          required(:canonical_url) => String.t(),
          required(:domain) => String.t(),
          required(:crawled_at) => integer(),
          optional(:title) => String.t() | nil,
          optional(:content) => String.t() | nil,
          optional(:summary) => String.t() | nil,
          optional(:subdomain) => String.t() | nil,
          optional(:tags) => [String.t()],
          optional(:quality_score) => float() | nil,
          optional(:word_count) => integer(),
          optional(:language) => String.t() | nil,
          optional(:status_code) => integer(),
          optional(:is_duplicate) => boolean()
        }

  @typedoc "Indexing options"
  @type index_options :: [
          batch_size: pos_integer(),
          timeout: timeout(),
          retry_attempts: non_neg_integer(),
          primary_key: String.t()
        ]

  @typedoc "Index statistics"
  @type index_stats :: %{
          number_of_documents: non_neg_integer(),
          is_indexing: boolean(),
          field_distribution: map()
        }

  @default_index_name "web_documents"
  @default_batch_size 100
  @default_timeout 30_000
  @default_retry_attempts 3

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Index a document into Meilisearch.

  Handles two types of documents:
  1. WebDocument structs - Fully validated documents from the crawler pipeline
  2. Plain maps - Direct document maps from crawlers that don't use WebDocument schema

  ## Parameters

  - `document` - WebDocument struct OR plain map with document data
  - `opts` - Indexing options (optional):
    - `:index_name` - Override default index (required for plain maps)
    - `:timeout` - Request timeout in milliseconds
    - `:retry_attempts` - Number of retry attempts on failure

  ## Returns

  - `{:ok, task_uid}` - Meilisearch task UID for tracking indexing progress
  - `{:error, reason}` - Error details

  ## Examples

      # Index WebDocument struct
      {:ok, document} = WebDocument.create(%{url: "https://example.com", ...})
      {:ok, task_uid} = MeilisearchIndexer.index_document(document)

      # Index plain map
      document_map = %{id: "123", url: "https://example.com", content: "..."}
      {:ok, task_uid} = MeilisearchIndexer.index_document(document_map, index_name: "custom_index")
  """
  @spec index_document(WebDocument.t(), index_options()) ::
          {:ok, String.t() | integer()} | {:error, term()}
  @spec index_document(term(), term()) :: term()

  # Header clause for multiple implementations with defaults
  def index_document(document, opts \\ [])

  def index_document(document_map, opts)
      when is_map(document_map) and is_list(opts) and not is_struct(document_map) do
    start_time = System.monotonic_time()
    metadata = %{operation: :index_document, document_id: Map.get(document_map, :id, "unknown")}

    :telemetry.execute(
      [:prismatic, :meilisearch, :index, :start],
      %{system_time: System.system_time()},
      metadata
    )

    result =
      try do
        # Use the document map directly since it's already in the right format
        meilisearch_doc = document_map
        index_name = get_index_name(opts)

        case add_documents(index_name, [meilisearch_doc], opts) do
          {:ok, task} ->
            {:ok, Map.get(task, "taskUid") || Map.get(task, "uid")}

          {:error, reason} = error ->
            Logger.error(
              "Failed to index document #{Map.get(document_map, :id, "unknown")}: #{inspect(reason)}"
            )

            error
        end
      rescue
        e in [RuntimeError, ArgumentError, KeyError, UndefinedFunctionError] ->
          Logger.error("Exception indexing document: #{inspect(e)}")
          {:error, e}
      end

    duration = System.monotonic_time() - start_time

    case result do
      {:ok, task_uid} ->
        :telemetry.execute(
          [:prismatic, :meilisearch, :index, :stop],
          %{duration: duration},
          Map.put(metadata, :task_uid, task_uid)
        )

      {:error, reason} ->
        :telemetry.execute(
          [:prismatic, :meilisearch, :index, :exception],
          %{duration: duration},
          Map.put(metadata, :reason, reason)
        )
    end

    result
  end

  def index_document(%WebDocument{} = document, opts) do
    start_time = System.monotonic_time()
    metadata = %{operation: :index_document, document_id: document.id}

    :telemetry.execute(
      [:prismatic, :meilisearch, :index, :start],
      %{system_time: System.system_time()},
      metadata
    )

    result =
      try do
        meilisearch_doc = serialize_document(document)
        index_name = get_index_name(opts)

        case add_documents(index_name, [meilisearch_doc], opts) do
          {:ok, task} ->
            {:ok, Map.get(task, "taskUid") || Map.get(task, "uid")}

          {:error, reason} = error ->
            Logger.error("Failed to index document #{document.id}: #{inspect(reason)}")
            error
        end
      rescue
        e in [RuntimeError, ArgumentError, KeyError, UndefinedFunctionError] ->
          Logger.error("Exception indexing document: #{inspect(e)}")
          {:error, e}
      end

    duration = System.monotonic_time() - start_time

    case result do
      {:ok, task_uid} ->
        :telemetry.execute(
          [:prismatic, :meilisearch, :index, :stop],
          %{duration: duration},
          Map.put(metadata, :task_uid, task_uid)
        )

      {:error, reason} ->
        :telemetry.execute(
          [:prismatic, :meilisearch, :index, :exception],
          %{duration: duration},
          Map.put(metadata, :reason, reason)
        )
    end

    result
  end

  @doc """
  Index multiple WebDocuments in batch.

  Automatically splits large document sets into batches based on configured batch size.

  ## Parameters

  - `documents` - List of WebDocument structs
  - `opts` - Indexing options (optional)
    - `:batch_size` - Documents per batch (default: 100)
    - `:timeout` - Request timeout (default: 30_000ms)
    - `:retry_attempts` - Number of retries (default: 3)

  ## Returns

  - `{:ok, task_uids}` - List of Meilisearch task UIDs
  - `{:error, reason}` - Error details

  ## Examples

      documents = WebDocument.list(limit: 500)
      {:ok, task_uids} = MeilisearchIndexer.index_batch(documents, batch_size: 50)
      # => {:ok, [42, 43, 44, ...]}
  """
  @spec index_batch([WebDocument.t()], index_options()) ::
          {:ok, [String.t() | integer()]} | {:error, term()}
  @spec index_batch(term(), term()) :: term()
  def index_batch(documents, opts \\ []) when is_list(documents) do
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    index_name = get_index_name(opts)

    start_time = System.monotonic_time()

    metadata = %{
      operation: :index_batch,
      document_count: Enum.count(documents),
      batch_size: batch_size
    }

    :telemetry.execute(
      [:prismatic, :meilisearch, :index, :start],
      %{system_time: System.system_time()},
      metadata
    )

    result =
      try do
        task_uids =
          documents
          |> Enum.chunk_every(batch_size)
          |> Enum.reduce_while([], fn batch, acc ->
            meilisearch_docs = Enum.map(batch, &serialize_document/1)

            case add_documents(index_name, meilisearch_docs, opts) do
              {:ok, task} ->
                task_uid = Map.get(task, "taskUid") || Map.get(task, "uid")
                {:cont, [task_uid | acc]}

              {:error, reason} = error ->
                Logger.error("Failed to index batch: #{inspect(reason)}")
                {:halt, error}
            end
          end)

        case task_uids do
          {:error, _reason} = error -> error
          uids when is_list(uids) -> {:ok, Enum.reverse(uids)}
        end
      rescue
        e in [RuntimeError, ArgumentError, KeyError, UndefinedFunctionError] ->
          Logger.error("Exception indexing batch: #{inspect(e)}")
          {:error, e}
      end

    duration = System.monotonic_time() - start_time

    case result do
      {:ok, task_uids} ->
        :telemetry.execute(
          [:prismatic, :meilisearch, :index, :stop],
          %{duration: duration},
          Map.put(metadata, :task_uids, task_uids)
        )

      {:error, reason} ->
        :telemetry.execute(
          [:prismatic, :meilisearch, :index, :exception],
          %{duration: duration},
          Map.put(metadata, :reason, reason)
        )
    end

    result
  end

  @doc """
  Delete a document from Meilisearch index.

  ## Parameters

  - `document_id` - UUID of document to delete
  - `opts` - Options (optional)

  ## Returns

  - `{:ok, task_uid}` - Meilisearch task UID
  - `{:error, reason}` - Error details
  """
  @spec delete_document(String.t(), keyword()) :: {:ok, String.t() | integer()} | {:error, term()}
  def delete_document(document_id, opts \\ []) when is_binary(document_id) do
    index_name = get_index_name(opts)

    case delete_documents(index_name, [document_id], opts) do
      {:ok, task} ->
        {:ok, task["taskUid"] || task["uid"]}

      {:error, reason} = error ->
        Logger.error("Failed to delete document #{document_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Configure Meilisearch index settings.

  Sets up searchable attributes, ranking rules, filterable attributes, and sortable attributes
  for optimal search performance.

  ## Returns

  - `:ok` - Configuration successful
  - `{:error, reason}` - Configuration failed

  ## Examples

      :ok = MeilisearchIndexer.configure_index()
  """
  @spec configure_index(keyword()) :: :ok | {:error, term()}
  def configure_index(opts \\ []) do
    index_name = get_index_name(opts)

    settings = %{
      "searchableAttributes" => [
        "title",
        "content",
        "summary",
        "url",
        "domain"
      ],
      "filterableAttributes" => [
        "domain",
        "subdomain",
        "tags",
        "language",
        "status_code",
        "is_duplicate",
        "quality_score",
        "crawled_at"
      ],
      "sortableAttributes" => [
        "quality_score",
        "crawled_at",
        "word_count"
      ],
      "rankingRules" => [
        "words",
        "typo",
        "proximity",
        "attribute",
        "sort",
        "exactness",
        "quality_score:desc"
      ],
      "displayedAttributes" => [
        "id",
        "url",
        "canonical_url",
        "title",
        "summary",
        "domain",
        "subdomain",
        "tags",
        "quality_score",
        "crawled_at",
        "word_count",
        "language"
      ],
      "typoTolerance" => %{
        "enabled" => true,
        "minWordSizeForTypos" => %{
          "oneTypo" => 4,
          "twoTypos" => 8
        }
      },
      "pagination" => %{
        "maxTotalHits" => 10_000
      }
    }

    case update_settings(index_name, settings, opts) do
      {:ok, _task} ->
        Logger.info("Successfully configured Meilisearch index: #{index_name}")
        :ok

      {:error, reason} = error ->
        Logger.error("Failed to configure index #{index_name}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get index statistics.

  ## Returns

  - `{:ok, stats}` - Index statistics map
  - `{:error, reason}` - Error details
  """
  @spec get_stats(keyword()) :: {:ok, index_stats()} | {:error, term()}
  def get_stats(opts \\ []) do
    index_name = get_index_name(opts)

    case get_index_stats(index_name, opts) do
      {:ok, stats} ->
        {:ok, stats}

      {:error, reason} = error ->
        Logger.error("Failed to get index stats: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Health check for Meilisearch connection.

  ## Returns

  - `:ok` - Meilisearch is healthy
  - `{:error, reason}` - Health check failed
  """
  @spec health_check(keyword()) :: :ok | {:error, term()}
  def health_check(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    case get_health(timeout) do
      {:ok, %{"status" => "available"}} -> :ok
      {:ok, response} -> {:error, {:unhealthy, response}}
      {:error, reason} -> {:error, reason}
    end
  end

  # ===========================================================================
  # Private Functions - Document Serialization
  # ===========================================================================

  @spec serialize_document(WebDocument.t()) :: meilisearch_doc()
  defp serialize_document(%WebDocument{} = doc) do
    %{
      id: doc.id,
      url: doc.url,
      canonical_url: doc.canonical_url,
      domain: doc.domain,
      crawled_at: DateTime.to_unix(doc.crawled_at),
      title: doc.title,
      content: truncate_content(doc.content),
      summary: doc.summary,
      subdomain: doc.subdomain,
      tags: doc.tags || [],
      quality_score: doc.quality_score,
      word_count: doc.word_count || 0,
      language: doc.language,
      status_code: doc.status_code,
      is_duplicate: doc.is_duplicate || false
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  @spec truncate_content(String.t() | nil) :: String.t() | nil
  defp truncate_content(nil), do: nil

  defp truncate_content(content) when is_binary(content) do
    max_length = 50_000

    if String.length(content) > max_length do
      String.slice(content, 0, max_length) <> "..."
    else
      content
    end
  end

  # ===========================================================================
  # Private Functions - Meilisearch Client Adapter
  # ===========================================================================

  @spec add_documents(String.t(), [meilisearch_doc()], keyword()) ::
          {:ok, map()} | {:error, term()}
  defp add_documents(index_name, documents, opts) do
    call_meilisearch(:add_documents, [index_name, documents], opts)
  end

  @spec delete_documents(String.t(), [String.t()], keyword()) ::
          {:ok, map()} | {:error, term()}
  defp delete_documents(index_name, document_ids, opts) do
    call_meilisearch(:delete_documents, [index_name, document_ids], opts)
  end

  @spec update_settings(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  defp update_settings(index_name, settings, opts) do
    call_meilisearch(:update_settings, [index_name, settings], opts)
  end

  @spec get_index_stats(String.t(), keyword()) :: {:ok, index_stats()} | {:error, term()}
  defp get_index_stats(index_name, opts) do
    call_meilisearch(:get_stats, [index_name], opts)
  end

  @spec get_health(timeout()) :: {:ok, map()} | {:error, term()}
  defp get_health(timeout) do
    call_meilisearch(:health, [], timeout: timeout)
  end

  @spec call_meilisearch(atom(), list(), keyword()) :: {:ok, term()} | {:error, term()}
  defp call_meilisearch(function, args, opts) do
    retry_attempts = Keyword.get(opts, :retry_attempts, @default_retry_attempts)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    do_call_with_retry(function, args, timeout, retry_attempts, 0)
  end

  @spec do_call_with_retry(atom(), list(), timeout(), non_neg_integer(), non_neg_integer()) ::
          {:ok, term()} | {:error, term()}
  defp do_call_with_retry(function, args, timeout, max_attempts, attempt) do
    try do
      # Call Meilisearch adapter directly
      result = apply(Prismatic.Storage.Meilisearch.Adapter, function, args)

      case result do
        {:ok, _response} = success ->
          success

        {:error, _reason} when attempt < max_attempts ->
          backoff = calculate_backoff(attempt)

          Logger.warning(
            "Meilisearch call failed, retrying in #{backoff}ms (attempt #{attempt + 1}/#{max_attempts})"
          )

          # ARCHER SUPREME BRAVO SQUAD FIX: Non-blocking retry with receive/after
          # Enables cancellable retry delays without blocking process
          receive do
            {:cancel_retry, reason} ->
              Logger.info("Meilisearch retry cancelled: #{inspect(reason)}")
              {:error, :retry_cancelled}
          after
            backoff ->
              do_call_with_retry(function, args, timeout, max_attempts, attempt + 1)
          end

        {:error, _reason} = error ->
          error
      end
    rescue
      e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
        if attempt < max_attempts do
          backoff = calculate_backoff(attempt)
          Logger.warning("Meilisearch exception, retrying in #{backoff}ms: #{inspect(e)}")

          # ARCHER SUPREME BRAVO SQUAD FIX: Non-blocking exception recovery
          # Use receive/after for cancellable backoff
          receive do
            {:cancel_retry, reason} ->
              Logger.info("Meilisearch exception retry cancelled: #{inspect(reason)}")
              {:error, :retry_cancelled}
          after
            backoff ->
              do_call_with_retry(function, args, timeout, max_attempts, attempt + 1)
          end
        else
          {:error, e}
        end
    end
  end

  @spec calculate_backoff(non_neg_integer()) :: non_neg_integer()
  defp calculate_backoff(attempt) do
    # Exponential backoff with jitter: base * 2^attempt + random(0, 1000)
    base = 1000
    exponential = (base * :math.pow(2, attempt)) |> trunc()
    jitter = :rand.uniform(1000)
    exponential + jitter
  end

  # ===========================================================================
  # Private Functions - Configuration
  # ===========================================================================

  @spec get_index_name(keyword()) :: String.t()
  defp get_index_name(opts) do
    Keyword.get(opts, :index_name) ||
      Application.get_env(:prismatic, __MODULE__)[:index_name] ||
      @default_index_name
  end
end
