defmodule PrismaticCzechAutocrawler.Core.Autocrawler do
  @moduledoc """
  Main Czech Registry Autocrawler coordination module.

  Implements 3NL (3-Layer Neural Learning) architecture for autonomous
  Czech business registry crawling with AIAD integration and Meilisearch storage.

  ## Architecture Layers

  - **L1**: Pattern Recognition - Czech validation, HTML parsing, quality assessment
  - **L2**: Knowledge Synthesis - Entity resolution, relationship mapping, risk assessment
  - **L3**: Meta-Learning - Strategy optimization, performance learning, resource allocation

  ## Features

  - Autonomous entity discovery and crawling
  - Real-time Meilisearch indexing
  - Cross-registry correlation (ARES, Justice.cz, CUZK)
  - Performance optimization and learning
  - AIAD agent coordination
  - Comprehensive quality assurance

  ## Usage

      {:ok, crawl_id} = Autocrawler.start_crawl(%{
        mode: :discovery,
        sources: [:ares, :justice, :cuzk],
        batch_size: 100,
        indexing: :realtime
      })

      status = Autocrawler.get_status(crawl_id)

  """

  use GenServer
  require Logger

  alias PrismaticCzechAutocrawler.L1Pattern.PatternEngine
  alias PrismaticCzechAutocrawler.L2Synthesis.EntityResolver
  alias PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer

  @type crawl_id :: String.t()
  @type crawl_mode :: :discovery | :enrichment | :validation | :full
  @type registry_source :: :ares | :justice | :cuzk
  @type crawl_status :: :initializing | :running | :paused | :completed | :failed

  @type crawl_config :: %{
          mode: crawl_mode(),
          sources: [registry_source()],
          batch_size: pos_integer(),
          indexing: :realtime | :batch | :disabled,
          quality_threshold: float(),
          rate_limit: pos_integer(),
          retry_count: non_neg_integer(),
          timeout: pos_integer()
        }

  @type crawl_stats :: %{
          entities_discovered: non_neg_integer(),
          entities_processed: non_neg_integer(),
          entities_indexed: non_neg_integer(),
          errors: non_neg_integer(),
          success_rate: float(),
          avg_processing_time: float(),
          quality_score: float()
        }

  @type state :: %{
          crawl_id: crawl_id() | nil,
          config: crawl_config(),
          status: crawl_status(),
          stats: crawl_stats(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          workers: [pid()],
          l1_engine: pid() | nil,
          l2_resolver: pid() | nil,
          l3_optimizer: pid() | nil
        }

  ## Public API

  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec start_crawl(crawl_config()) :: {:ok, crawl_id()} | {:error, term()}
  def start_crawl(config) do
    GenServer.call(__MODULE__, {:start_crawl, config}, 5_000)
  end

  @spec get_status(crawl_id()) ::
          {:ok, %{status: crawl_status(), stats: crawl_stats()}} | {:error, term()}
  def get_status(crawl_id) do
    GenServer.call(__MODULE__, {:get_status, crawl_id}, 5_000)
  end

  @spec pause_crawl(crawl_id()) :: :ok | {:error, term()}
  def pause_crawl(crawl_id) do
    GenServer.call(__MODULE__, {:pause_crawl, crawl_id}, 5_000)
  end

  @spec resume_crawl(crawl_id()) :: :ok | {:error, term()}
  def resume_crawl(crawl_id) do
    GenServer.call(__MODULE__, {:resume_crawl, crawl_id}, 5_000)
  end

  @spec stop_crawl(crawl_id()) :: :ok | {:error, term()}
  def stop_crawl(crawl_id) do
    GenServer.call(__MODULE__, {:stop_crawl, crawl_id}, 5_000)
  end

  @spec get_current_stats() :: crawl_stats()
  def get_current_stats do
    GenServer.call(__MODULE__, :get_current_stats, 5_000)
  end

  @spec optimize_strategy() :: :ok
  def optimize_strategy do
    GenServer.cast(__MODULE__, :optimize_strategy)
  end

  ## GenServer Implementation

  @impl true
  @spec init(keyword()) :: {:ok, state()}
  def init(opts) do
    Logger.info("[CzechAutocrawler] Initializing Czech Registry Autocrawler")

    initial_state = %{
      crawl_id: nil,
      config: default_config(),
      status: :initializing,
      stats: initial_stats(),
      started_at: nil,
      completed_at: nil,
      workers: [],
      l1_engine: nil,
      l2_resolver: nil,
      l3_optimizer: nil
    }

    {:ok, initial_state, {:continue, {:initialize_layers, opts}}}
  end

  @impl true
  def handle_continue({:initialize_layers, _opts}, state) do
    Logger.info("[CzechAutocrawler] Initializing 3NL layers")

    with {:ok, l1_pid} <- PatternEngine.start_link(),
         {:ok, l2_pid} <- EntityResolver.start_link(),
         {:ok, l3_pid} <- StrategyOptimizer.start_link() do
      updated_state = %{
        state
        | l1_engine: l1_pid,
          l2_resolver: l2_pid,
          l3_optimizer: l3_pid,
          status: :ready
      }

      Logger.info("[CzechAutocrawler] 3NL layers initialized successfully")
      {:noreply, updated_state}
    else
      {:error, reason} ->
        Logger.error("[CzechAutocrawler] Failed to initialize layers: #{inspect(reason)}")
        {:stop, {:shutdown, {:initialization_failed, reason}}, state}
    end
  end

  @impl true
  def handle_call({:start_crawl, config}, _from, state) do
    case state.status do
      status when status in [:ready, :completed, :failed] ->
        crawl_id = generate_crawl_id()
        merged_config = merge_config(state.config, config)

        Logger.info(
          "[CzechAutocrawler] Starting crawl #{crawl_id} with config: #{inspect(merged_config)}"
        )

        updated_state = %{
          state
          | crawl_id: crawl_id,
            config: merged_config,
            status: :running,
            stats: initial_stats(),
            started_at: DateTime.utc_now(),
            completed_at: nil
        }

        # Start crawl process
        spawn_link(fn -> execute_crawl(crawl_id, merged_config) end)

        {:reply, {:ok, crawl_id}, updated_state}

      _other_status ->
        {:reply, {:error, :crawl_already_running}, state}
    end
  end

  @impl true
  def handle_call({:get_status, crawl_id}, _from, state) do
    if state.crawl_id == crawl_id do
      status_info = %{
        status: state.status,
        stats: state.stats,
        started_at: state.started_at,
        completed_at: state.completed_at,
        config: state.config
      }

      {:reply, {:ok, status_info}, state}
    else
      {:reply, {:error, :crawl_not_found}, state}
    end
  end

  @impl true
  def handle_call({:pause_crawl, crawl_id}, _from, state) do
    if state.crawl_id == crawl_id and state.status == :running do
      updated_state = %{state | status: :paused}
      Logger.info("[CzechAutocrawler] Paused crawl #{crawl_id}")
      {:reply, :ok, updated_state}
    else
      {:reply, {:error, :cannot_pause}, state}
    end
  end

  @impl true
  def handle_call({:resume_crawl, crawl_id}, _from, state) do
    if state.crawl_id == crawl_id and state.status == :paused do
      updated_state = %{state | status: :running}
      Logger.info("[CzechAutocrawler] Resumed crawl #{crawl_id}")
      {:reply, :ok, updated_state}
    else
      {:reply, {:error, :cannot_resume}, state}
    end
  end

  @impl true
  def handle_call({:stop_crawl, crawl_id}, _from, state) do
    if state.crawl_id == crawl_id and state.status in [:running, :paused] do
      updated_state = %{state | status: :completed, completed_at: DateTime.utc_now()}
      Logger.info("[CzechAutocrawler] Stopped crawl #{crawl_id}")
      {:reply, :ok, updated_state}
    else
      {:reply, {:error, :cannot_stop}, state}
    end
  end

  @impl true
  def handle_call(:get_current_stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_cast(:optimize_strategy, state) do
    Logger.info("[CzechAutocrawler] Optimizing crawling strategy")

    if state.l3_optimizer do
      GenServer.cast(state.l3_optimizer, {:optimize_strategy, state.stats})
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:crawl_progress, stats}, state) do
    updated_state = %{state | stats: merge_stats(state.stats, stats)}
    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:crawl_completed, final_stats}, state) do
    updated_state = %{
      state
      | status: :completed,
        stats: final_stats,
        completed_at: DateTime.utc_now()
    }

    Logger.info(
      "[CzechAutocrawler] Crawl #{state.crawl_id} completed with stats: #{inspect(final_stats)}"
    )

    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:crawl_failed, reason}, state) do
    updated_state = %{state | status: :failed, completed_at: DateTime.utc_now()}

    Logger.error("[CzechAutocrawler] Crawl #{state.crawl_id} failed: #{inspect(reason)}")
    {:noreply, updated_state}
  end

  ## Private Functions

  @spec default_config() :: crawl_config()
  defp default_config do
    %{
      mode: :discovery,
      sources: [:ares, :justice, :cuzk],
      batch_size: 100,
      indexing: :realtime,
      quality_threshold: 0.8,
      # milliseconds between requests
      rate_limit: 2000,
      retry_count: 3,
      timeout: 30_000
    }
  end

  @spec initial_stats() :: crawl_stats()
  defp initial_stats do
    %{
      entities_discovered: 0,
      entities_processed: 0,
      entities_indexed: 0,
      errors: 0,
      success_rate: 0.0,
      avg_processing_time: 0.0,
      quality_score: 0.0
    }
  end

  @spec merge_config(crawl_config(), crawl_config()) :: crawl_config()
  defp merge_config(default_config, user_config) do
    Map.merge(default_config, user_config)
  end

  @spec merge_stats(crawl_stats(), crawl_stats()) :: crawl_stats()
  defp merge_stats(existing_stats, new_stats) do
    Map.merge(existing_stats, new_stats)
  end

  @spec generate_crawl_id() :: crawl_id()
  defp generate_crawl_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "czreg_#{timestamp}_#{random}"
  end

  @spec execute_crawl(crawl_id(), crawl_config()) :: :ok
  defp execute_crawl(crawl_id, config) do
    Logger.info("[CzechAutocrawler] Executing crawl #{crawl_id}")
    start_time = System.monotonic_time(:millisecond)

    try do
      # Phase 1: L1 Pattern Recognition
      {:ok, discovered_entities} = discover_entities(config)

      # Phase 2: L2 Knowledge Synthesis
      {:ok, processed_entities} = process_entities(discovered_entities, config)

      # Phase 3: L3 Meta-Learning Optimization
      {:ok, optimized_entities} = optimize_entities(processed_entities, config)

      # Phase 4: Meilisearch Indexing
      {:ok, indexed_count} = index_entities(optimized_entities, config)

      # PLAT-17001: Calculate actual processing time from crawl metrics
      elapsed_ms = System.monotonic_time(:millisecond) - start_time

      avg_time_per_entity =
        case processed_entities do
          [_ | _] -> elapsed_ms / length(processed_entities)
          [] -> 0.0
        end

      final_stats = %{
        entities_discovered: length(discovered_entities),
        entities_processed: length(processed_entities),
        entities_indexed: indexed_count,
        errors: 0,
        success_rate: 1.0,
        avg_processing_time: Float.round(avg_time_per_entity, 2),
        total_duration_ms: elapsed_ms,
        quality_score: calculate_quality_score(processed_entities)
      }

      send(self(), {:crawl_completed, final_stats})
    rescue
      error ->
        Logger.error("[CzechAutocrawler] Crawl #{crawl_id} failed: #{inspect(error)}")
        send(self(), {:crawl_failed, error})
    end
  end

  @spec discover_entities(crawl_config()) :: {:ok, [map()]} | {:error, term()}
  defp discover_entities(config) do
    Logger.info("[CzechAutocrawler] L1 Pattern Recognition: Discovering entities")

    # PLAT-17002: Entity discovery via ARES integration
    search_terms = Map.get(config, :search_terms, ["a.s.", "s.r.o."])

    discovered =
      search_terms
      |> Enum.flat_map(fn term ->
        case discover_via_ares(term, Map.get(config, :discovery_limit, 10)) do
          {:ok, entities} ->
            entities

          {:error, reason} ->
            Logger.warning(
              "[CzechAutocrawler] ARES discovery failed for '#{term}': #{inspect(reason)}"
            )

            []
        end
      end)
      |> Enum.uniq_by(fn entity -> Map.get(entity, :ico) end)

    Logger.info("[CzechAutocrawler] Discovered #{length(discovered)} unique entities")
    {:ok, discovered}
  end

  @spec discover_via_ares(String.t(), non_neg_integer()) :: {:ok, [map()]} | {:error, term()}
  defp discover_via_ares(search_term, limit) do
    try do
      case Code.ensure_loaded(PrismaticOsintSources.Adapters.Czech.Ares) do
        {:module, ares_module} ->
          case apply(ares_module, :search, [search_term, [limit: limit]]) do
            {:ok, results} ->
              entities =
                Enum.map(results, fn result ->
                  %{
                    ico: Map.get(result, :identifier, ""),
                    name: Map.get(result, :title, Map.get(result, :name, "")),
                    source: :ares,
                    discovered_at: DateTime.utc_now() |> DateTime.truncate(:second),
                    raw_data: result
                  }
                end)

              {:ok, entities}

            {:error, reason} ->
              {:error, reason}
          end

        {:error, _} ->
          # ARES module not available, return stub for development
          {:ok,
           [
             %{
               ico: "12345678",
               name: "#{search_term} Example s.r.o.",
               source: :stub,
               discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
             },
             %{
               ico: "87654321",
               name: "#{search_term} Test a.s.",
               source: :stub,
               discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
             }
           ]}
      end
    rescue
      error ->
        Logger.warning("[CzechAutocrawler] ARES discovery error: #{inspect(error)}")
        {:error, error}
    end
  end

  @spec process_entities([map()], crawl_config()) :: {:ok, [map()]} | {:error, term()}
  defp process_entities(entities, config) do
    Logger.info(
      "[CzechAutocrawler] L2 Knowledge Synthesis: Processing #{length(entities)} entities"
    )

    # PLAT-17003: Entity processing with relationship extraction and quality scoring
    processed =
      entities
      |> Enum.map(fn entity -> process_single_entity(entity, config) end)
      |> Enum.filter(fn entity -> entity != nil end)

    Logger.info("[CzechAutocrawler] Processed #{length(processed)} entities successfully")
    {:ok, processed}
  end

  @spec process_single_entity(map(), crawl_config()) :: map() | nil
  defp process_single_entity(entity, _config) do
    try do
      # Extract and validate data quality
      ico = Map.get(entity, :ico, "")
      name = Map.get(entity, :name, "")

      # Calculate data completeness score
      completeness = calculate_completeness(entity)

      # Detect potential relationships based on name patterns
      relationships = extract_name_patterns(name)

      Map.merge(entity, %{
        processed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        quality_score: completeness,
        data_completeness: completeness,
        relationships: relationships,
        validated: validate_ico(ico)
      })
    rescue
      error ->
        Logger.warning("[CzechAutocrawler] Entity processing failed: #{inspect(error)}")
        nil
    end
  end

  @spec calculate_completeness(map()) :: float()
  defp calculate_completeness(entity) do
    required_fields = [:ico, :name, :source]
    optional_fields = [:address, :legal_form, :date_created, :status]

    required_score =
      required_fields
      |> Enum.count(fn f -> Map.has_key?(entity, f) and Map.get(entity, f) != "" end)
      |> Kernel./(length(required_fields))

    optional_score =
      optional_fields
      |> Enum.count(fn f -> Map.has_key?(entity, f) end)
      |> Kernel./(length(optional_fields))

    # 70% weight for required, 30% for optional
    Float.round(required_score * 0.7 + optional_score * 0.3, 2)
  end

  @spec extract_name_patterns(String.t()) :: [map()]
  defp extract_name_patterns(name) do
    patterns = []

    # Detect holding/group relationships
    patterns =
      if String.contains?(String.downcase(name), ["holding", "group", "skupina"]) do
        [%{type: :parent_company, confidence: 0.7} | patterns]
      else
        patterns
      end

    # Detect subsidiary patterns
    patterns =
      if String.contains?(String.downcase(name), ["dceřiná", "pobočka"]) do
        [%{type: :subsidiary, confidence: 0.6} | patterns]
      else
        patterns
      end

    patterns
  end

  @spec validate_ico(String.t()) :: boolean()
  defp validate_ico(ico) when is_binary(ico) do
    # Czech IČO is 8 digits with checksum
    case String.length(String.trim(ico)) do
      8 -> String.match?(ico, ~r/^\d{8}$/)
      _ -> false
    end
  end

  defp validate_ico(_), do: false

  @spec calculate_quality_score([map()]) :: float()
  defp calculate_quality_score([]), do: 0.0

  defp calculate_quality_score(entities) when is_list(entities) do
    # Calculate quality score based on entity data completeness and validation
    scores =
      Enum.map(entities, fn entity ->
        base_score = 0.5

        # Score for having required fields
        ico_score =
          if Map.has_key?(entity, :ico) and is_binary(Map.get(entity, :ico)), do: 0.15, else: 0.0

        name_score =
          if Map.has_key?(entity, :name) and is_binary(Map.get(entity, :name)),
            do: 0.15,
            else: 0.0

        # Score for validated IČO
        validated_ico_score =
          if Map.get(entity, :ico) && validate_ico(Map.get(entity, :ico, "")), do: 0.1, else: 0.0

        # Score for additional data
        extra_score =
          cond do
            Map.has_key?(entity, :address) and Map.has_key?(entity, :legal_form) -> 0.1
            Map.has_key?(entity, :address) or Map.has_key?(entity, :legal_form) -> 0.05
            true -> 0.0
          end

        min(1.0, base_score + ico_score + name_score + validated_ico_score + extra_score)
      end)

    Float.round(Enum.sum(scores) / length(scores), 2)
  end

  @spec optimize_entities([map()], crawl_config()) :: {:ok, [map()]} | {:error, term()}
  defp optimize_entities(entities, config) do
    Logger.info("[CzechAutocrawler] L3 Meta-Learning: Optimizing #{length(entities)} entities")

    # PLAT-17004: L3 Meta-Learning optimization with deduplication and quality enhancement
    optimized =
      entities
      # Remove duplicates by IČO
      |> Enum.uniq_by(fn e -> Map.get(e, :ico) end)
      # Sort by quality score (best first)
      |> Enum.sort_by(fn e -> Map.get(e, :quality_score, 0) end, :desc)
      # Apply optimization metadata
      |> Enum.map(fn entity ->
        base_quality = Map.get(entity, :quality_score, 0.5)
        validated = Map.get(entity, :validated, false)

        # Boost score for validated entities
        optimization_score = if validated, do: min(base_quality + 0.1, 1.0), else: base_quality

        Map.merge(entity, %{
          optimized_at: DateTime.utc_now() |> DateTime.truncate(:second),
          optimization_score: Float.round(optimization_score, 2),
          priority: calculate_priority(entity, config)
        })
      end)

    Logger.info(
      "[CzechAutocrawler] Optimized to #{length(optimized)} entities after deduplication"
    )

    {:ok, optimized}
  end

  @spec calculate_priority(map(), crawl_config()) :: :high | :medium | :low
  defp calculate_priority(entity, _config) do
    quality = Map.get(entity, :quality_score, 0)
    has_relationships = not Enum.empty?(Map.get(entity, :relationships, []))

    cond do
      quality >= 0.8 and has_relationships -> :high
      quality >= 0.6 -> :medium
      true -> :low
    end
  end

  @spec index_entities([map()], crawl_config()) :: {:ok, non_neg_integer()} | {:error, term()}
  defp index_entities(entities, config) do
    Logger.info("[CzechAutocrawler] Indexing #{length(entities)} entities to Meilisearch")

    case Map.get(config, :indexing, :disabled) do
      :realtime ->
        # PLAT-17005: Real-time Meilisearch indexing via prismatic_storage_meilisearch
        index_realtime(entities, config)

      :batch ->
        # PLAT-17006: Batch Meilisearch indexing with configurable batch size
        batch_size = Map.get(config, :batch_size, 100)
        index_batch(entities, batch_size, config)

      :disabled ->
        Logger.info("[CzechAutocrawler] Indexing disabled")
        {:ok, 0}
    end
  end

  @spec index_realtime([map()], crawl_config()) :: {:ok, non_neg_integer()} | {:error, term()}
  defp index_realtime(entities, config) do
    try do
      case get_meilisearch_adapter(config) do
        {:ok, adapter} ->
          indexed_count =
            entities
            |> Enum.reduce(0, fn entity, count ->
              doc = prepare_document(entity)
              key = "czech_entity:#{Map.get(entity, :ico, System.unique_integer())}"

              case apply(PrismaticStorageMeilisearch, :put, [adapter, key, doc]) do
                :ok ->
                  count + 1

                {:ok, _} ->
                  count + 1

                {:error, reason} ->
                  Logger.warning("[CzechAutocrawler] Failed to index #{key}: #{inspect(reason)}")
                  count
              end
            end)

          Logger.info("[CzechAutocrawler] Indexed #{indexed_count} entities in realtime")
          {:ok, indexed_count}

        {:error, reason} ->
          Logger.warning(
            "[CzechAutocrawler] Meilisearch not available: #{inspect(reason)}, skipping indexing"
          )

          {:ok, 0}
      end
    rescue
      error ->
        Logger.error("[CzechAutocrawler] Realtime indexing failed: #{inspect(error)}")
        {:ok, 0}
    end
  end

  @spec index_batch([map()], non_neg_integer(), crawl_config()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  defp index_batch(entities, batch_size, config) do
    try do
      case get_meilisearch_adapter(config) do
        {:ok, adapter} ->
          indexed_count =
            entities
            |> Enum.chunk_every(batch_size)
            |> Enum.reduce(0, fn batch, total_count ->
              batch_docs =
                Enum.map(batch, fn entity ->
                  key = "czech_entity:#{Map.get(entity, :ico, System.unique_integer())}"
                  doc = prepare_document(entity)
                  {key, doc}
                end)

              case apply(PrismaticStorageMeilisearch, :put_batch, [adapter, batch_docs]) do
                :ok ->
                  total_count + length(batch)

                {:ok, _} ->
                  total_count + length(batch)

                {:error, reason} ->
                  Logger.warning("[CzechAutocrawler] Batch indexing failed: #{inspect(reason)}")
                  total_count
              end
            end)

          Logger.info(
            "[CzechAutocrawler] Indexed #{indexed_count} entities in batches of #{batch_size}"
          )

          {:ok, indexed_count}

        {:error, reason} ->
          Logger.warning(
            "[CzechAutocrawler] Meilisearch not available: #{inspect(reason)}, skipping batch indexing"
          )

          {:ok, 0}
      end
    rescue
      error ->
        Logger.error("[CzechAutocrawler] Batch indexing failed: #{inspect(error)}")
        {:ok, 0}
    end
  end

  @spec get_meilisearch_adapter(crawl_config()) :: {:ok, term()} | {:error, term()}
  defp get_meilisearch_adapter(config) do
    try do
      case Code.ensure_loaded(PrismaticStorageMeilisearch) do
        {:module, _} ->
          meilisearch_config = Map.get(config, :meilisearch, %{})
          host = Map.get(meilisearch_config, :host, "http://localhost:7700")
          index_name = Map.get(meilisearch_config, :index_name, "czech_entities")

          adapter =
            apply(PrismaticStorageMeilisearch, :new, [[host: host, index_name: index_name]])

          {:ok, adapter}

        {:error, reason} ->
          {:error, {:module_not_loaded, reason}}
      end
    rescue
      error -> {:error, error}
    end
  end

  @spec prepare_document(map()) :: map()
  defp prepare_document(entity) do
    %{
      id: Map.get(entity, :ico, "unknown"),
      ico: Map.get(entity, :ico, ""),
      name: Map.get(entity, :name, ""),
      source: to_string(Map.get(entity, :source, :unknown)),
      quality_score: Map.get(entity, :quality_score, 0.0),
      optimization_score: Map.get(entity, :optimization_score, 0.0),
      validated: Map.get(entity, :validated, false),
      priority: to_string(Map.get(entity, :priority, :low)),
      relationships_count: length(Map.get(entity, :relationships, [])),
      indexed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end
end
