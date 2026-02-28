defmodule PrismaticCzechAutocrawler.MeilisearchIndexer do
  @moduledoc """
  Meilisearch Real-time Indexer for Czech Registry Autocrawler

  Handles real-time indexing of crawled Czech business entities into Meilisearch
  for instant search capabilities. Integrates with the 3NL processing pipeline
  to index entities as they are processed and validated.

  ## Features

  - Real-time entity indexing during crawl operations
  - Batch indexing for high-throughput scenarios
  - Schema management for Czech business entities
  - Search optimization for Czech-specific queries
  - Quality-based indexing (only index high-quality entities)
  - Conflict resolution for duplicate entities

  ## Schema Design

  Czech business entities are indexed with the following schema:

  ```json
  {
    "id": "CZ12345678",
    "ico": "12345678",
    "dic": "CZ12345678",
    "name": "Example s.r.o.",
    "legal_form": "s.r.o.",
    "registry": "ares",
    "addresses": [...],
    "representatives": [...],
    "business_activities": [...],
    "quality_score": 0.95,
    "indexed_at": "2025-12-23T17:30:00Z"
  }
  ```

  ## Usage

      # Initialize indexer
      {:ok, indexer} = MeilisearchIndexer.start_link()

      # Index single entity
      entity = %{ico: "12345678", name: "Example s.r.o.", ...}
      :ok = MeilisearchIndexer.index_entity(indexer, entity)

      # Batch index entities
      entities = [entity1, entity2, entity3]
      :ok = MeilisearchIndexer.index_entities_batch(indexer, entities)

      # Configure search settings
      :ok = MeilisearchIndexer.configure_search(indexer)
  """

  use GenServer
  require Logger

  alias PrismaticStorageMeilisearch

  @index_name "czech_business_entities"
  @batch_size 100
  @quality_threshold 0.8

  # ============================================================================
  # CLIENT API
  # ============================================================================

  @doc """
  Starts the Meilisearch indexer for Czech entities.

  ## Options

  - `:index_name` - Meilisearch index name (default: "czech_business_entities")
  - `:batch_size` - Batch size for bulk operations (default: 100)
  - `:quality_threshold` - Minimum quality score for indexing (default: 0.8)
  - `:name` - Process name (default: __MODULE__)

  ## Examples

      {:ok, indexer} = MeilisearchIndexer.start_link()

      {:ok, indexer} = MeilisearchIndexer.start_link(
        index_name: "czech_entities_test",
        quality_threshold: 0.9
      )
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Index a single Czech business entity in real-time.

  ## Parameters

  - `indexer` - The indexer process
  - `entity` - The entity map to index
  - `opts` - Options (see below)

  ## Options

  - `:force` - Index regardless of quality score (default: false)
  - `:update_mode` - How to handle existing entities (:replace, :merge, :skip) (default: :replace)

  ## Examples

      entity = %{
        ico: "12345678",
        name: "Example s.r.o.",
        legal_form: "s.r.o.",
        registry: "ares",
        quality_score: 0.92
      }

      :ok = MeilisearchIndexer.index_entity(indexer, entity)

      # Force index low-quality entity
      :ok = MeilisearchIndexer.index_entity(indexer, entity, force: true)
  """
  @spec index_entity(pid(), map(), keyword()) :: :ok | {:error, term()}
  def index_entity(indexer, entity, opts \\ []) do
    GenServer.call(indexer, {:index_entity, entity, opts}, 10_000)
  end

  @doc """
  Index multiple entities in a single batch operation.

  ## Examples

      entities = [entity1, entity2, entity3]
      :ok = MeilisearchIndexer.index_entities_batch(indexer, entities)

      # With options
      :ok = MeilisearchIndexer.index_entities_batch(indexer, entities, force: true)
  """
  @spec index_entities_batch(pid(), [map()], keyword()) :: :ok | {:error, term()}
  def index_entities_batch(indexer, entities, opts \\ []) do
    GenServer.call(indexer, {:index_entities_batch, entities, opts}, 30_000)
  end

  @doc """
  Configure Meilisearch index settings for optimal Czech entity search.

  Sets up:
  - Searchable attributes
  - Filterable attributes
  - Sortable attributes
  - Ranking rules
  - Czech language-specific settings

  ## Examples

      :ok = MeilisearchIndexer.configure_search(indexer)
  """
  @spec configure_search(pid()) :: :ok | {:error, term()}
  def configure_search(indexer) do
    GenServer.call(indexer, :configure_search, 15_000)
  end

  @doc """
  Remove entity from search index.

  ## Examples

      :ok = MeilisearchIndexer.delete_entity(indexer, "CZ12345678")
  """
  @spec delete_entity(pid(), String.t()) :: :ok | {:error, term()}
  def delete_entity(indexer, entity_id) do
    GenServer.call(indexer, {:delete_entity, entity_id}, 5_000)
  end

  @doc """
  Get indexer statistics and health information.

  ## Examples

      {:ok, stats} = MeilisearchIndexer.get_stats(indexer)
      # => %{
      #   entities_indexed: 1234,
      #   index_size: "45MB",
      #   last_indexed: ~U[2025-12-23 17:30:00Z],
      #   quality_rejections: 56
      # }
  """
  @spec get_stats(pid()) :: {:ok, map()}
  def get_stats(indexer) do
    GenServer.call(indexer, :get_stats, 5_000)
  end

  # ============================================================================
  # GENSERVER CALLBACKS
  # ============================================================================

  @impl true
  def init(opts) do
    index_name = Keyword.get(opts, :index_name, @index_name)
    batch_size = Keyword.get(opts, :batch_size, @batch_size)
    quality_threshold = Keyword.get(opts, :quality_threshold, @quality_threshold)

    Logger.info("MeilisearchIndexer starting with index: #{index_name}")

    state = %{
      index_name: index_name,
      batch_size: batch_size,
      quality_threshold: quality_threshold,
      stats: %{
        entities_indexed: 0,
        quality_rejections: 0,
        index_errors: 0,
        last_indexed: nil
      }
    }

    # Initialize index and configure search settings
    case initialize_index(state) do
      :ok ->
        Logger.info("MeilisearchIndexer initialized successfully")
        {:ok, state}

      {:error, reason} ->
        Logger.error("Failed to initialize MeilisearchIndexer: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:index_entity, entity, opts}, _from, state) do
    case index_single_entity(entity, opts, state) do
      :ok ->
        new_stats = update_stats(state.stats, :entity_indexed)
        new_state = %{state | stats: new_stats}
        {:reply, :ok, new_state}

      {:error, :quality_rejected} ->
        new_stats = update_stats(state.stats, :quality_rejected)
        new_state = %{state | stats: new_stats}
        {:reply, :ok, new_state}

      {:error, reason} = error ->
        new_stats = update_stats(state.stats, :index_error)
        new_state = %{state | stats: new_stats}
        Logger.error("Failed to index entity: #{inspect(reason)}")
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call({:index_entities_batch, entities, opts}, _from, state) do
    case index_entities_batch_internal(entities, opts, state) do
      {:ok, indexed_count, rejected_count} ->
        new_stats =
          state.stats
          |> update_stats_count(:entity_indexed, indexed_count)
          |> update_stats_count(:quality_rejected, rejected_count)

        new_state = %{state | stats: new_stats}
        {:reply, :ok, new_state}

      {:error, reason} = error ->
        new_stats = update_stats(state.stats, :index_error)
        new_state = %{state | stats: new_stats}
        Logger.error("Failed to batch index entities: #{inspect(reason)}")
        {:reply, error, new_state}
    end
  end

  @impl true
  def handle_call(:configure_search, _from, state) do
    case configure_search_settings(state) do
      :ok ->
        {:reply, :ok, state}

      {:error, reason} = error ->
        Logger.error("Failed to configure search: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:delete_entity, entity_id}, _from, state) do
    case delete_entity_internal(entity_id, state) do
      :ok ->
        {:reply, :ok, state}

      {:error, reason} = error ->
        Logger.error("Failed to delete entity #{entity_id}: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    # Enhance stats with live Meilisearch index information
    enhanced_stats =
      case get_index_info(state) do
        {:ok, index_info} ->
          Map.merge(state.stats, index_info)

        {:error, _reason} ->
          state.stats
      end

    {:reply, {:ok, enhanced_stats}, state}
  end

  # ============================================================================
  # INTERNAL: INDEX INITIALIZATION
  # ============================================================================

  defp initialize_index(state) do
    with :ok <- create_index_if_not_exists(state),
         :ok <- configure_search_settings(state) do
      :ok
    else
      error -> error
    end
  end

  defp create_index_if_not_exists(state) do
    case PrismaticStorageMeilisearch.create_index(state.index_name) do
      {:ok, _} ->
        Logger.info("Created Meilisearch index: #{state.index_name}")
        :ok

      {:error, :index_already_exists} ->
        Logger.info("Meilisearch index already exists: #{state.index_name}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to create index: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # INTERNAL: ENTITY INDEXING
  # ============================================================================

  defp index_single_entity(entity, opts, state) do
    force = Keyword.get(opts, :force, false)
    _update_mode = Keyword.get(opts, :update_mode, :replace)

    # Check quality threshold unless forced
    if force or passes_quality_threshold?(entity, state.quality_threshold) do
      # Transform entity for Meilisearch
      search_entity = transform_entity_for_search(entity)

      # Index the entity
      case PrismaticStorageMeilisearch.put(state.index_name, search_entity.id, search_entity) do
        :ok ->
          Logger.debug("Indexed entity: #{search_entity.id}")
          :ok

        {:error, reason} ->
          Logger.error("Failed to index entity #{search_entity.id}: #{inspect(reason)}")
          {:error, reason}
      end
    else
      Logger.debug(
        "Entity rejected due to low quality score: #{Map.get(entity, :quality_score, "unknown")}"
      )

      {:error, :quality_rejected}
    end
  end

  defp index_entities_batch_internal(entities, opts, state) do
    force = Keyword.get(opts, :force, false)

    # Filter entities by quality unless forced
    {valid_entities, rejected_count} =
      if force do
        {entities, 0}
      else
        filter_entities_by_quality(entities, state.quality_threshold)
      end

    if Enum.empty?(valid_entities) do
      {:ok, 0, rejected_count}
    else
      # Transform entities for search
      search_entities = Enum.map(valid_entities, &transform_entity_for_search/1)

      # Create batch for Meilisearch
      batch_data =
        Enum.map(search_entities, fn entity ->
          {entity.id, entity}
        end)

      case PrismaticStorageMeilisearch.put_batch(state.index_name, batch_data) do
        :ok ->
          Logger.info("Batch indexed #{length(search_entities)} entities")
          {:ok, length(search_entities), rejected_count}

        {:error, reason} ->
          Logger.error("Failed to batch index entities: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  defp delete_entity_internal(entity_id, state) do
    case PrismaticStorageMeilisearch.delete(state.index_name, entity_id) do
      :ok ->
        Logger.debug("Deleted entity from index: #{entity_id}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to delete entity #{entity_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # INTERNAL: SEARCH CONFIGURATION
  # ============================================================================

  defp configure_search_settings(state) do
    settings = %{
      "searchableAttributes" => [
        "name",
        "ico",
        "dic",
        "legal_form",
        "business_activities",
        "representatives.name",
        "addresses.street",
        "addresses.city"
      ],
      "filterableAttributes" => [
        "registry",
        "legal_form",
        "quality_score",
        "addresses.region",
        "business_activities.nace_code",
        "status"
      ],
      "sortableAttributes" => [
        "name",
        "quality_score",
        "indexed_at",
        "created_at"
      ],
      "rankingRules" => [
        "quality_score:desc",
        "words",
        "typo",
        "proximity",
        "attribute",
        "sort",
        "exactness"
      ],
      "distinctAttribute" => "ico",
      "synonyms" => %{
        "sro" => ["s.r.o.", "společnost s ručením omezeným"],
        "as" => ["a.s.", "akciová společnost"],
        "vos" => ["v.o.s.", "veřejná obchodní společnost"]
      },
      "stopWords" => [
        "a",
        "s",
        "z",
        "v",
        "na",
        "se",
        "o",
        "k",
        "do",
        "pro",
        "od",
        "za"
      ]
    }

    case PrismaticStorageMeilisearch.configure_index(state.index_name, settings) do
      :ok ->
        Logger.info("Configured search settings for index: #{state.index_name}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to configure search settings: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # ============================================================================
  # INTERNAL: ENTITY TRANSFORMATION
  # ============================================================================

  defp transform_entity_for_search(entity) do
    # Generate search-optimized ID
    entity_id = generate_search_id(entity)

    %{
      id: entity_id,
      ico: Map.get(entity, :ico) || Map.get(entity, "ico"),
      dic: Map.get(entity, :dic) || Map.get(entity, "dic"),
      name: Map.get(entity, :name) || Map.get(entity, "name"),
      legal_form: Map.get(entity, :legal_form) || Map.get(entity, "legal_form"),
      registry: Map.get(entity, :registry) || Map.get(entity, "registry"),
      addresses:
        normalize_addresses(Map.get(entity, :addresses) || Map.get(entity, "addresses") || []),
      representatives:
        normalize_representatives(
          Map.get(entity, :representatives) || Map.get(entity, "representatives") || []
        ),
      business_activities:
        normalize_business_activities(
          Map.get(entity, :business_activities) || Map.get(entity, "business_activities") || []
        ),
      quality_score: Map.get(entity, :quality_score) || Map.get(entity, "quality_score") || 0.0,
      status: Map.get(entity, :status) || Map.get(entity, "status") || "active",
      created_at: Map.get(entity, :created_at) || Map.get(entity, "created_at"),
      updated_at: Map.get(entity, :updated_at) || Map.get(entity, "updated_at"),
      indexed_at: DateTime.utc_now() |> DateTime.to_iso8601(),

      # Search optimization fields
      search_name: normalize_for_search(Map.get(entity, :name) || Map.get(entity, "name") || ""),
      search_keywords: generate_search_keywords(entity)
    }
  end

  defp generate_search_id(entity) do
    ico = Map.get(entity, :ico) || Map.get(entity, "ico")
    registry = Map.get(entity, :registry) || Map.get(entity, "registry") || "unknown"

    if ico do
      "#{registry}_#{ico}"
    else
      # Fallback to hash-based ID for entities without IČO
      name = Map.get(entity, :name) || Map.get(entity, "name") || ""
      hash = :crypto.hash(:sha256, name <> registry) |> Base.encode16(case: :lower)
      "#{registry}_#{String.slice(hash, 0, 16)}"
    end
  end

  defp normalize_addresses(addresses) when is_list(addresses) do
    Enum.map(addresses, fn address ->
      %{
        street: Map.get(address, :street) || Map.get(address, "street"),
        city: Map.get(address, :city) || Map.get(address, "city"),
        postal_code: Map.get(address, :postal_code) || Map.get(address, "postal_code"),
        region: Map.get(address, :region) || Map.get(address, "region"),
        country: Map.get(address, :country) || Map.get(address, "country") || "CZ"
      }
    end)
  end

  defp normalize_addresses(_), do: []

  defp normalize_representatives(representatives) when is_list(representatives) do
    Enum.map(representatives, fn rep ->
      %{
        name: Map.get(rep, :name) || Map.get(rep, "name"),
        role: Map.get(rep, :role) || Map.get(rep, "role"),
        birth_date: Map.get(rep, :birth_date) || Map.get(rep, "birth_date")
      }
    end)
  end

  defp normalize_representatives(_), do: []

  defp normalize_business_activities(activities) when is_list(activities) do
    Enum.map(activities, fn activity ->
      %{
        nace_code: Map.get(activity, :nace_code) || Map.get(activity, "nace_code"),
        description: Map.get(activity, :description) || Map.get(activity, "description"),
        primary: Map.get(activity, :primary) || Map.get(activity, "primary") || false
      }
    end)
  end

  defp normalize_business_activities(_), do: []

  defp normalize_for_search(text) when is_binary(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
    |> String.trim()
  end

  defp normalize_for_search(_), do: ""

  defp generate_search_keywords(entity) do
    name = Map.get(entity, :name) || Map.get(entity, "name") || ""
    legal_form = Map.get(entity, :legal_form) || Map.get(entity, "legal_form") || ""
    ico = Map.get(entity, :ico) || Map.get(entity, "ico") || ""

    [name, legal_form, ico]
    |> Enum.filter(&(&1 != ""))
    |> Enum.join(" ")
    |> normalize_for_search()
  end

  # ============================================================================
  # INTERNAL: QUALITY FILTERING
  # ============================================================================

  defp passes_quality_threshold?(entity, threshold) do
    quality_score = Map.get(entity, :quality_score) || Map.get(entity, "quality_score") || 0.0
    quality_score >= threshold
  end

  defp filter_entities_by_quality(entities, threshold) do
    entities
    |> Enum.reduce({[], 0}, fn entity, {valid, rejected_count} ->
      if passes_quality_threshold?(entity, threshold) do
        {[entity | valid], rejected_count}
      else
        {valid, rejected_count + 1}
      end
    end)
    |> then(fn {valid, rejected} -> {Enum.reverse(valid), rejected} end)
  end

  # ============================================================================
  # INTERNAL: STATISTICS
  # ============================================================================

  defp update_stats(stats, :entity_indexed) do
    stats
    |> Map.update(:entities_indexed, 1, &(&1 + 1))
    |> Map.put(:last_indexed, DateTime.utc_now())
  end

  defp update_stats(stats, :quality_rejected) do
    Map.update(stats, :quality_rejections, 1, &(&1 + 1))
  end

  defp update_stats(stats, :index_error) do
    Map.update(stats, :index_errors, 1, &(&1 + 1))
  end

  defp update_stats_count(stats, :entity_indexed, count) do
    stats
    |> Map.update(:entities_indexed, count, &(&1 + count))
    |> Map.put(:last_indexed, DateTime.utc_now())
  end

  defp update_stats_count(stats, :quality_rejected, count) do
    Map.update(stats, :quality_rejections, count, &(&1 + count))
  end

  defp get_index_info(state) do
    case PrismaticStorageMeilisearch.get_index_stats(state.index_name) do
      {:ok, index_stats} ->
        {:ok,
         %{
           index_size: index_stats["indexSize"] || "unknown",
           document_count: index_stats["numberOfDocuments"] || 0,
           is_indexing: index_stats["isIndexing"] || false
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
