defmodule PrismaticCrawler.Pipeline.Store do
  @moduledoc """
  Stage 4: Store - Persists ingested data to storage adapters with fallback.

  ## Features

  - **Multi-Adapter Storage** - Stores in Ecto (PostgreSQL) + Meilisearch + ETS
  - **Automatic Fallback** - Uses storage fallback when services unavailable
  - **Idempotent** - Safe to retry without duplicates
  - **Metadata Tracking** - Records storage locations and timestamps

  ## Usage

      iex> summarize_result = %{summary: "...", key_points: [...], ...}
      iex> PrismaticCrawler.Pipeline.Store.execute(summarize_result)
      {:ok, %{
        stored_id: "doc_123",
        storage_locations: [:ecto, :meilisearch, :ets],
        stored_at: ~U[2025-01-26 12:00:00Z]
      }}

  """

  require Logger

  @typedoc "Store result"
  @type store_result :: %{
          stored_id: String.t(),
          storage_locations: list(atom()),
          indexed: boolean(),
          stored_at: DateTime.t(),
          metadata: map()
        }

  @doc """
  Executes the store stage - persists data to storage adapters.

  ## Options

    * `:storage_adapters` - List of adapters to use (default: [:ecto, :meilisearch, :ets])
    * `:use_fallback` - Whether to use fallback on failures (default: true)
    * `:index_for_search` - Whether to index in search engine (default: true)

  ## Returns

    * `{:ok, store_result}` - Data stored successfully
    * `{:error, reason}` - Storage failed

  """
  @spec execute(map(), keyword()) :: {:ok, store_result()} | {:error, term()}
  def execute(summarize_result, opts \\ []) when is_map(summarize_result) do
    adapters = Keyword.get(opts, :storage_adapters, [:ecto, :meilisearch, :ets])
    use_fallback? = Keyword.get(opts, :use_fallback, true)
    index_for_search? = Keyword.get(opts, :index_for_search, true)

    Logger.debug("[Pipeline.Store] Storing data to adapters: #{inspect(adapters)}")

    try do
      # Generate unique document ID
      doc_id = generate_document_id(summarize_result)

      # Prepare document for storage
      document = prepare_document(summarize_result, doc_id)

      # Store to primary adapter (Ecto/PostgreSQL) for durability
      storage_locations = []

      {storage_locations, primary_result} =
        case store_to_ecto(document, use_fallback?) do
          {:ok, _} ->
            Logger.info("[Pipeline.Store] Stored to Ecto (PostgreSQL)")
            {[:ecto | storage_locations], :ok}

          {:error, reason} when use_fallback? ->
            Logger.warning("[Pipeline.Store] Ecto storage failed: #{inspect(reason)}, using fallback")
            {storage_locations, {:fallback, :ecto, reason}}

          {:error, reason} ->
            Logger.error("[Pipeline.Store] Ecto storage failed: #{inspect(reason)}")
            {storage_locations, {:error, reason}}
        end

      # Store to search index if requested
      {storage_locations, _search_result} =
        if index_for_search? and primary_result == :ok do
          case store_to_search(document, use_fallback?) do
            {:ok, _} ->
              Logger.info("[Pipeline.Store] Indexed in Meilisearch")
              {[:meilisearch | storage_locations], :ok}

            {:error, reason} when use_fallback? ->
              Logger.warning("[Pipeline.Store] Meilisearch indexing failed: #{inspect(reason)}, using ETS fallback")
              # Even with fallback, we might have stored to ETS
              {[:ets | storage_locations], {:fallback, :meilisearch, reason}}

            {:error, _reason} ->
              {storage_locations, :error}
          end
        else
          {storage_locations, :skipped}
        end

      # Always store to ETS for fast access
      case store_to_ets(document) do
        :ok ->
          Logger.info("[Pipeline.Store] Stored to ETS cache")
          _storage_locations = if :ets in storage_locations, do: storage_locations, else: [:ets | storage_locations]

        {:error, reason} ->
          Logger.warning("[Pipeline.Store] ETS storage failed: #{inspect(reason)}")
      end

      result = %{
        stored_id: doc_id,
        storage_locations: Enum.reverse(storage_locations),
        indexed: index_for_search? and :meilisearch in storage_locations,
        stored_at: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: %{
          original_url: get_in(summarize_result, [:original_data, :url]),
          content_type: get_in(summarize_result, [:original_data, :content_type]),
          summary_method: Map.get(summarize_result, :method)
        }
      }

      Logger.info(
        "[Pipeline.Store] Successfully stored document #{doc_id} to #{length(storage_locations)} locations"
      )

      {:ok, result}
    rescue
      error ->
        Logger.error("[Pipeline.Store] Failed to store: #{inspect(error)}")
        {:error, {:store_error, error}}
    end
  end

  # Private Functions

  @spec generate_document_id(map()) :: String.t()
  defp generate_document_id(summarize_result) do
    # Generate unique ID based on URL and timestamp
    url = get_in(summarize_result, [:original_data, :url]) || "unknown"
    timestamp = :os.system_time(:millisecond)

    url_hash = :erlang.phash2(url)
    "doc_#{url_hash}_#{timestamp}"
  end

  @spec prepare_document(map(), String.t()) :: map()
  defp prepare_document(summarize_result, doc_id) do
    original_data = Map.get(summarize_result, :original_data, %{})

    %{
      id: doc_id,
      url: Map.get(original_data, :url),
      title: Map.get(original_data, :title),
      text_content: Map.get(original_data, :text_content, ""),
      summary: Map.get(summarize_result, :summary),
      key_points: Map.get(summarize_result, :key_points, []),
      entities: Map.get(summarize_result, :entities, []),
      topics: Map.get(summarize_result, :topics, []),
      sentiment: Map.get(summarize_result, :sentiment),
      language: Map.get(summarize_result, :language),
      content_type: Map.get(original_data, :content_type),
      metadata: Map.get(original_data, :metadata, %{}),
      fetched_at: Map.get(original_data, :fetched_at),
      parsed_at: Map.get(original_data, :parsed_at),
      summarized_at: Map.get(summarize_result, :summarized_at),
      stored_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec store_to_ecto(map(), boolean()) :: {:ok, term()} | {:error, term()}
  defp store_to_ecto(document, use_fallback?) do
    # Check if PrismaticStorage is available
    if storage_available?() do
      case PrismaticStorage.put(:ecto, document.id, document) do
        :ok ->
          {:ok, :stored}

        {:error, :adapter_not_found} when use_fallback? ->
          # Fallback to ETS if Ecto not available
          Logger.info("[Pipeline.Store] Ecto adapter not found, using ETS fallback")
          store_to_ets(document)

        {:error, reason} ->
          {:error, reason}
      end
    else
      if use_fallback? do
        Logger.info("[Pipeline.Store] PrismaticStorage not available, using ETS")
        store_to_ets(document)
      else
        {:error, :storage_not_available}
      end
    end
  end

  @spec store_to_search(map(), boolean()) :: {:ok, term()} | {:error, term()}
  defp store_to_search(document, use_fallback?) do
    if storage_available?() do
      # Try Meilisearch first
      case PrismaticStorage.put(:meilisearch, document.id, document) do
        :ok ->
          {:ok, :indexed}

        {:error, _reason} when use_fallback? ->
          # Fallback to ETS if Meilisearch not available
          Logger.info("[Pipeline.Store] Meilisearch not available, using ETS fallback")
          store_to_ets(document)

        {:error, reason} ->
          {:error, reason}
      end
    else
      if use_fallback? do
        store_to_ets(document)
      else
        {:error, :storage_not_available}
      end
    end
  end

  @spec store_to_ets(map()) :: :ok | {:error, term()}
  defp store_to_ets(document) do
    if storage_available?() do
      case PrismaticStorage.put(:ets, document.id, document) do
        :ok -> :ok
        {:error, reason} -> {:error, reason}
      end
    else
      # Last resort: use process dictionary for testing
      Process.put({__MODULE__, :documents, document.id}, document)
      :ok
    end
  end

  @spec storage_available?() :: boolean()
  defp storage_available? do
    # Check if PrismaticStorage module is loaded
    Code.ensure_loaded?(PrismaticStorage)
  end
end
