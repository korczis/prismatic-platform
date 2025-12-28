defmodule PrismaticCzechAutocrawler.PipelineIntegration do
  @moduledoc """
  Pipeline Integration Module - 3NL to Meilisearch Integration

  Integrates the 3NL processing pipeline (L1→L2→L3) with real-time Meilisearch
  indexing, providing end-to-end entity processing from raw registry data to
  searchable business intelligence.

  ## Integration Flow

  ```
  Registry Data
        ↓
  L1 Pattern Recognition (Czech validation, HTML parsing)
        ↓
  L2 Knowledge Synthesis (Entity resolution, deduplication)
        ↓
  L3 Meta-Learning (Strategy optimization, quality scoring)
        ↓
  Meilisearch Indexing (Real-time search index)
        ↓
  Business Intelligence (Search, analytics, insights)
  ```

  ## Key Features

  - **End-to-end processing** - Complete pipeline from raw data to searchable index
  - **Quality gates** - Only high-quality entities reach the search index
  - **Real-time indexing** - Entities indexed immediately after processing
  - **Error handling** - Graceful degradation with detailed error tracking
  - **Performance monitoring** - Comprehensive metrics across all pipeline stages
  - **Backpressure management** - Adaptive throttling based on system performance

  ## Usage

      # Start pipeline integration
      {:ok, pipeline} = PipelineIntegration.start_link()

      # Process entities from registry
      registry_data = [raw_entity1, raw_entity2, raw_entity3]
      {:ok, results} = PipelineIntegration.process_entities(pipeline, registry_data, :ares)

      # Stream processing for large datasets
      PipelineIntegration.stream_entities(pipeline, registry_stream, :justice)

      # Get pipeline performance metrics
      {:ok, metrics} = PipelineIntegration.get_metrics(pipeline)
  """

  use GenServer
  require Logger

  alias PrismaticCzechAutocrawler.L1Pattern.{
    CzechValidators,
    HTMLAnalyzer,
    QualityAssessor,
    LanguageProcessor
  }

  alias PrismaticCzechAutocrawler.L2Synthesis.{EntityResolver, RelationshipMapper}
  alias PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer
  alias PrismaticCzechAutocrawler.MeilisearchIndexer

  @batch_size 50
  @quality_threshold 0.8
  @performance_check_interval :timer.seconds(30)

  # ============================================================================
  # CLIENT API
  # ============================================================================

  @doc """
  Starts the pipeline integration process.

  ## Options

  - `:batch_size` - Entity batch size for processing (default: 50)
  - `:quality_threshold` - Minimum quality for Meilisearch indexing (default: 0.8)
  - `:enable_l3_optimization` - Enable L3 strategy optimization (default: true)
  - `:performance_monitoring` - Enable performance monitoring (default: true)
  - `:name` - Process name (default: __MODULE__)

  ## Examples

      {:ok, pipeline} = PipelineIntegration.start_link()

      {:ok, pipeline} = PipelineIntegration.start_link(
        batch_size: 100,
        quality_threshold: 0.9,
        enable_l3_optimization: true
      )
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Process a batch of entities through the complete 3NL pipeline.

  ## Parameters

  - `pipeline` - The pipeline process
  - `raw_entities` - List of raw entity maps from registry
  - `registry` - Registry source (:ares, :justice, :cuzk)
  - `opts` - Processing options

  ## Options

  - `:index_mode` - Meilisearch indexing mode (:realtime, :batch, :disabled) (default: :realtime)
  - `:quality_override` - Override quality threshold for indexing (default: nil)
  - `:include_relationships` - Include relationship mapping in L2 (default: true)
  - `:strategy_optimization` - Run L3 strategy optimization (default: true)

  ## Returns

      {:ok, %{
        processed: 45,
        indexed: 42,
        l1_validated: 47,
        l2_resolved: 45,
        l3_optimized: 45,
        quality_rejections: 3,
        errors: [],
        duration_ms: 1250
      }}

  ## Examples

      raw_entities = [
        %{"ico" => "12345678", "name" => "Example s.r.o.", ...},
        %{"ico" => "87654321", "name" => "Test a.s.", ...}
      ]

      {:ok, results} = PipelineIntegration.process_entities(
        pipeline,
        raw_entities,
        :ares,
        index_mode: :batch,
        quality_override: 0.7
      )
  """
  @spec process_entities(pid(), [map()], atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def process_entities(pipeline, raw_entities, registry, opts \\ []) do
    GenServer.call(pipeline, {:process_entities, raw_entities, registry, opts}, 60_000)
  end

  @doc """
  Stream process entities for large datasets with backpressure management.

  ## Parameters

  - `pipeline` - The pipeline process
  - `entity_stream` - Stream of raw entities
  - `registry` - Registry source
  - `opts` - Processing options

  ## Examples

      entity_stream = File.stream!("large_dataset.json")
      |> Stream.map(&Jason.decode!/1)

      PipelineIntegration.stream_entities(pipeline, entity_stream, :ares)
  """
  @spec stream_entities(pid(), Enumerable.t(), atom(), keyword()) :: :ok | {:error, term()}
  def stream_entities(pipeline, entity_stream, registry, opts \\ []) do
    # Use bounded timeout (10 minutes) for large streaming operations instead of :infinity
    # This prevents GenServer from blocking indefinitely while still allowing large datasets
    timeout = Keyword.get(opts, :timeout, :timer.minutes(10))
    GenServer.call(pipeline, {:stream_entities, entity_stream, registry, opts}, timeout)
  end

  @doc """
  Get comprehensive pipeline performance metrics.

  ## Examples

      {:ok, metrics} = PipelineIntegration.get_metrics(pipeline)
      # => %{
      #   entities_processed: 1250,
      #   l1_success_rate: 0.95,
      #   l2_resolution_rate: 0.88,
      #   l3_optimization_rate: 0.92,
      #   indexing_success_rate: 0.97,
      #   average_processing_time: 125.5,
      #   quality_distribution: %{high: 0.7, medium: 0.2, low: 0.1},
      #   registry_performance: %{ares: 0.96, justice: 0.89, cuzk: 0.85}
      # }
  """
  @spec get_metrics(pid()) :: {:ok, map()}
  def get_metrics(pipeline) do
    GenServer.call(pipeline, :get_metrics, 5_000)
  end

  @doc """
  Get current pipeline status and health information.

  ## Examples

      {:ok, status} = PipelineIntegration.get_status(pipeline)
      # => %{
      #   status: :running,
      #   current_batch: 15,
      #   entities_in_queue: 150,
      #   l1_health: :healthy,
      #   l2_health: :healthy,
      #   l3_health: :healthy,
      #   indexer_health: :healthy
      # }
  """
  @spec get_status(pid()) :: {:ok, map()}
  def get_status(pipeline) do
    GenServer.call(pipeline, :get_status, 5_000)
  end

  # ============================================================================
  # GENSERVER CALLBACKS
  # ============================================================================

  @impl true
  def init(opts) do
    batch_size = Keyword.get(opts, :batch_size, @batch_size)
    quality_threshold = Keyword.get(opts, :quality_threshold, @quality_threshold)
    enable_l3_optimization = Keyword.get(opts, :enable_l3_optimization, true)
    performance_monitoring = Keyword.get(opts, :performance_monitoring, true)

    Logger.info("PipelineIntegration starting with batch_size=#{batch_size}")

    # Start component processes
    with {:ok, l1_pattern} <- start_l1_components(),
         {:ok, l2_synthesis} <- start_l2_components(),
         {:ok, l3_meta} <- start_l3_components(enable_l3_optimization),
         {:ok, indexer} <- MeilisearchIndexer.start_link() do
      state = %{
        batch_size: batch_size,
        quality_threshold: quality_threshold,
        enable_l3_optimization: enable_l3_optimization,
        performance_monitoring: performance_monitoring,

        # Component processes
        l1_pattern: l1_pattern,
        l2_synthesis: l2_synthesis,
        l3_meta: l3_meta,
        meilisearch_indexer: indexer,

        # Performance metrics
        metrics: initialize_metrics(),

        # Runtime state
        current_batch: 0,
        entities_in_queue: 0,
        status: :running
      }

      # Start performance monitoring if enabled
      if performance_monitoring do
        schedule_performance_check()
      end

      Logger.info("PipelineIntegration initialized successfully")
      {:ok, state}
    else
      {:error, reason} ->
        Logger.error("Failed to initialize PipelineIntegration: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:process_entities, raw_entities, registry, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result = execute_pipeline_batch(raw_entities, registry, opts, state)
      duration = System.monotonic_time(:millisecond) - start_time

      # Update metrics
      new_metrics = update_batch_metrics(state.metrics, result, duration, registry)
      new_state = %{state | metrics: new_metrics, current_batch: state.current_batch + 1}

      result_with_duration = Map.put(result, :duration_ms, duration)
      {:reply, {:ok, result_with_duration}, new_state}
    rescue
      error ->
        duration = System.monotonic_time(:millisecond) - start_time
        Logger.error("Pipeline batch processing failed: #{inspect(error)}")

        error_result = %{
          processed: 0,
          indexed: 0,
          errors: [inspect(error)],
          duration_ms: duration
        }

        {:reply, {:error, error_result}, state}
    end
  end

  @impl true
  def handle_call({:stream_entities, entity_stream, registry, opts}, _from, state) do
    try do
      stream_result = execute_pipeline_stream(entity_stream, registry, opts, state)
      {:reply, stream_result, state}
    rescue
      error ->
        Logger.error("Pipeline stream processing failed: #{inspect(error)}")
        {:reply, {:error, inspect(error)}, state}
    end
  end

  @impl true
  def handle_call(:get_metrics, _from, state) do
    enhanced_metrics = enhance_metrics_with_component_stats(state.metrics, state)
    {:reply, {:ok, enhanced_metrics}, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    # PLAT-17007: Component-level health checks via telemetry (IMPLEMENTED)
    # Queries actual L1/L2/L3/Indexer process health
    l1_health = check_l1_health(state.l1_pattern)
    l2_health = check_l2_health(state.l2_synthesis)
    l3_health = check_l3_health(state.l3_meta)
    indexer_health = check_indexer_health(state.meilisearch_indexer)

    # Emit telemetry for health status
    :telemetry.execute(
      [:prismatic_czech_autocrawler, :pipeline, :health_check],
      %{
        l1_healthy: if(l1_health == :healthy, do: 1, else: 0),
        l2_healthy: if(l2_health == :healthy, do: 1, else: 0),
        l3_healthy: if(l3_health == :healthy, do: 1, else: 0),
        indexer_healthy: if(indexer_health == :healthy, do: 1, else: 0)
      },
      %{pipeline: self()}
    )

    status = %{
      status: state.status,
      current_batch: state.current_batch,
      entities_in_queue: state.entities_in_queue,
      l1_health: l1_health,
      l2_health: l2_health,
      l3_health: l3_health,
      indexer_health: indexer_health,
      overall_health: compute_overall_health([l1_health, l2_health, l3_health, indexer_health])
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info(:performance_check, state) do
    # Perform periodic performance monitoring
    if state.performance_monitoring do
      perform_performance_check(state)
      schedule_performance_check()
    end

    {:noreply, state}
  end

  # ============================================================================
  # INTERNAL: COMPONENT INITIALIZATION
  # ============================================================================

  defp start_l1_components do
    # L1 components are stateless modules, no processes needed
    {:ok,
     %{
       validators: CzechValidators,
       html_analyzer: HTMLAnalyzer,
       quality_assessor: QualityAssessor,
       language_processor: LanguageProcessor
     }}
  end

  defp start_l2_components do
    # L2 components are stateless modules, no processes needed
    {:ok,
     %{
       entity_resolver: EntityResolver,
       relationship_mapper: RelationshipMapper
     }}
  end

  defp start_l3_components(enable_optimization) do
    if enable_optimization do
      case StrategyOptimizer.start_link([]) do
        {:ok, pid} ->
          {:ok, %{strategy_optimizer: pid, enabled: true}}

        {:error, reason} ->
          Logger.warning("L3 optimization disabled due to startup error: #{inspect(reason)}")
          {:ok, %{strategy_optimizer: nil, enabled: false}}
      end
    else
      {:ok, %{strategy_optimizer: nil, enabled: false}}
    end
  end

  # ============================================================================
  # INTERNAL: COMPONENT HEALTH CHECKS (PLAT-17007)
  # ============================================================================

  @spec check_l1_health(map()) :: :healthy | :degraded | :unhealthy
  defp check_l1_health(l1_pattern) do
    # L1 components are stateless modules - verify they're loaded
    modules = [
      Map.get(l1_pattern, :validators, CzechValidators),
      Map.get(l1_pattern, :html_analyzer, HTMLAnalyzer),
      Map.get(l1_pattern, :quality_assessor, QualityAssessor),
      Map.get(l1_pattern, :language_processor, LanguageProcessor)
    ]

    loaded_count =
      Enum.count(modules, fn mod ->
        case Code.ensure_loaded(mod) do
          {:module, _} -> true
          {:error, _} -> false
        end
      end)

    cond do
      loaded_count == length(modules) -> :healthy
      loaded_count >= 2 -> :degraded
      true -> :unhealthy
    end
  end

  @spec check_l2_health(map()) :: :healthy | :degraded | :unhealthy
  defp check_l2_health(l2_synthesis) do
    # L2 components are stateless modules - verify they're loaded
    modules = [
      Map.get(l2_synthesis, :entity_resolver, EntityResolver),
      Map.get(l2_synthesis, :relationship_mapper, RelationshipMapper)
    ]

    loaded_count =
      Enum.count(modules, fn mod ->
        case Code.ensure_loaded(mod) do
          {:module, _} -> true
          {:error, _} -> false
        end
      end)

    cond do
      loaded_count == length(modules) -> :healthy
      loaded_count >= 1 -> :degraded
      true -> :unhealthy
    end
  end

  @spec check_l3_health(map()) :: :healthy | :degraded | :disabled
  defp check_l3_health(l3_meta) do
    if Map.get(l3_meta, :enabled, false) do
      optimizer_pid = Map.get(l3_meta, :strategy_optimizer)

      cond do
        is_nil(optimizer_pid) ->
          :degraded

        not Process.alive?(optimizer_pid) ->
          :degraded

        true ->
          # Check responsiveness with timeout
          try do
            :sys.get_state(optimizer_pid, 1_000)
            :healthy
          catch
            :exit, _ -> :degraded
          end
      end
    else
      :disabled
    end
  end

  @spec check_indexer_health(pid() | nil) :: :healthy | :degraded | :unhealthy
  defp check_indexer_health(nil), do: :unhealthy

  defp check_indexer_health(indexer_pid) do
    cond do
      not Process.alive?(indexer_pid) ->
        :unhealthy

      true ->
        # Check responsiveness
        try do
          :sys.get_state(indexer_pid, 1_000)
          :healthy
        catch
          :exit, _ -> :degraded
        end
    end
  end

  @spec compute_overall_health([atom()]) :: :healthy | :degraded | :unhealthy
  defp compute_overall_health(health_statuses) do
    # Filter out :disabled statuses
    active_statuses = Enum.reject(health_statuses, &(&1 == :disabled))

    unhealthy_count = Enum.count(active_statuses, &(&1 == :unhealthy))
    degraded_count = Enum.count(active_statuses, &(&1 == :degraded))

    cond do
      unhealthy_count > 0 -> :unhealthy
      degraded_count > 0 -> :degraded
      true -> :healthy
    end
  end

  # ============================================================================
  # INTERNAL: PIPELINE EXECUTION
  # ============================================================================

  defp execute_pipeline_batch(raw_entities, registry, opts, state) do
    index_mode = Keyword.get(opts, :index_mode, :realtime)
    quality_override = Keyword.get(opts, :quality_override)
    include_relationships = Keyword.get(opts, :include_relationships, true)
    strategy_optimization = Keyword.get(opts, :strategy_optimization, true)

    # Initialize result tracking
    result = %{
      processed: 0,
      indexed: 0,
      l1_validated: 0,
      l2_resolved: 0,
      l3_optimized: 0,
      quality_rejections: 0,
      errors: []
    }

    # Step 1: L1 Pattern Recognition
    {l1_results, l1_errors} = process_l1_batch(raw_entities, registry, state.l1_pattern)
    result = %{result | l1_validated: length(l1_results), errors: result.errors ++ l1_errors}

    # Step 2: L2 Knowledge Synthesis
    {l2_results, l2_errors} =
      process_l2_batch(l1_results, include_relationships, state.l2_synthesis)

    result = %{result | l2_resolved: length(l2_results), errors: result.errors ++ l2_errors}

    # Step 3: L3 Meta-Learning (optional)
    {l3_results, l3_errors} =
      if strategy_optimization and state.enable_l3_optimization do
        process_l3_batch(l2_results, state.l3_meta)
      else
        {l2_results, []}
      end

    result = %{result | l3_optimized: length(l3_results), errors: result.errors ++ l3_errors}

    # Step 4: Quality filtering and Meilisearch indexing
    {indexed_count, quality_rejections, index_errors} =
      process_indexing(
        l3_results,
        index_mode,
        quality_override || state.quality_threshold,
        state.meilisearch_indexer
      )

    %{
      result
      | processed: length(l3_results),
        indexed: indexed_count,
        quality_rejections: quality_rejections,
        errors: result.errors ++ index_errors
    }
  end

  defp execute_pipeline_stream(entity_stream, registry, opts, state) do
    # Process stream in batches with backpressure
    entity_stream
    |> Stream.chunk_every(state.batch_size)
    |> Enum.reduce({:ok, %{total_processed: 0, total_indexed: 0, errors: []}}, fn batch, acc ->
      case acc do
        {:ok, cumulative} ->
          case execute_pipeline_batch(batch, registry, opts, state) do
            batch_result ->
              {:ok,
               %{
                 total_processed:
                   Map.get(cumulative, :total_processed, 0) + Map.get(batch_result, :processed, 0),
                 total_indexed:
                   Map.get(cumulative, :total_indexed, 0) + Map.get(batch_result, :indexed, 0),
                 errors: Map.get(cumulative, :errors, []) ++ Map.get(batch_result, :errors, [])
               }}
          end

        error ->
          error
      end
    end)
  end

  # ============================================================================
  # INTERNAL: L1 PATTERN RECOGNITION
  # ============================================================================

  defp process_l1_batch(raw_entities, registry, l1_components) do
    validators = Map.get(l1_components, :validators, CzechValidators)
    html_analyzer = Map.get(l1_components, :html_analyzer, HTMLAnalyzer)
    language_processor = Map.get(l1_components, :language_processor, LanguageProcessor)
    quality_assessor = Map.get(l1_components, :quality_assessor, QualityAssessor)

    Enum.reduce(raw_entities, {[], []}, fn raw_entity, {results, errors} ->
      try do
        # Step 1.1: Czech validation
        validation_result = validators.validate_entity(raw_entity, registry)

        # Step 1.2: HTML analysis (if applicable)
        html_result =
          if raw_entity["html_content"] do
            html_analyzer.analyze_structure(raw_entity["html_content"])
          else
            %{complexity: :simple, forms: [], tables: []}
          end

        # Step 1.3: Language processing
        language_result =
          language_processor.process_text(
            raw_entity["name"] || "",
            raw_entity
          )

        # Step 1.4: Quality assessment
        quality_result =
          quality_assessor.assess_quality(raw_entity, %{
            validation: validation_result,
            html: html_result,
            language: language_result
          })

        # Combine L1 results
        l1_entity =
          Map.merge(raw_entity, %{
            l1_validation: validation_result,
            l1_html_analysis: html_result,
            l1_language: language_result,
            l1_quality: quality_result,
            registry: registry
          })

        {[l1_entity | results], errors}
      rescue
        error ->
          {results, ["L1 processing error for entity: #{inspect(error)}" | errors]}
      end
    end)
    |> then(fn {results, errors} -> {Enum.reverse(results), Enum.reverse(errors)} end)
  end

  # ============================================================================
  # INTERNAL: L2 KNOWLEDGE SYNTHESIS
  # ============================================================================

  defp process_l2_batch(l1_entities, include_relationships, l2_components) do
    entity_resolver = Map.get(l2_components, :entity_resolver, EntityResolver)
    relationship_mapper = Map.get(l2_components, :relationship_mapper, RelationshipMapper)

    Enum.reduce(l1_entities, {[], []}, fn l1_entity, {results, errors} ->
      try do
        # Step 2.1: Entity resolution
        resolution_result =
          entity_resolver.resolve_entities([l1_entity], %{
            similarity_threshold: 0.85,
            merge_strategy: :intelligent
          })

        # Step 2.2: Relationship mapping (optional)
        relationship_result =
          if include_relationships do
            relationship_mapper.map_relationships(l1_entity, %{
              depth: 1,
              types: [:ownership, :management, :geographic]
            })
          else
            %{relationships: [], clusters: []}
          end

        # Combine L2 results
        l2_entity =
          Map.merge(l1_entity, %{
            l2_resolution: resolution_result,
            l2_relationships: relationship_result
          })

        {[l2_entity | results], errors}
      rescue
        error ->
          {results, ["L2 processing error for entity: #{inspect(error)}" | errors]}
      end
    end)
    |> then(fn {results, errors} -> {Enum.reverse(results), Enum.reverse(errors)} end)
  end

  # ============================================================================
  # INTERNAL: L3 META-LEARNING
  # ============================================================================

  defp process_l3_batch(l2_entities, l3_components) do
    if Map.get(l3_components, :enabled, false) and Map.get(l3_components, :strategy_optimizer) do
      try do
        # Extract performance metrics from L2 processing
        performance_data = extract_performance_metrics(l2_entities)

        # Run strategy optimization
        optimizer = Map.get(l3_components, :strategy_optimizer)

        optimization_result =
          StrategyOptimizer.optimize_strategy(
            optimizer,
            performance_data
          )

        # Apply optimizations to entities
        optimized_entities =
          Enum.map(l2_entities, fn entity ->
            Map.put(entity, :l3_optimization, optimization_result)
          end)

        {optimized_entities, []}
      rescue
        error ->
          Logger.error("L3 optimization failed: #{inspect(error)}")
          # Fallback: continue without optimization
          {l2_entities, ["L3 optimization error: #{inspect(error)}"]}
      end
    else
      {l2_entities, []}
    end
  end

  defp extract_performance_metrics(l2_entities) do
    %{
      entity_count: length(l2_entities),
      average_quality: calculate_average_quality(l2_entities),
      resolution_success_rate: calculate_resolution_success_rate(l2_entities),
      relationship_density: calculate_relationship_density(l2_entities)
    }
  end

  # ============================================================================
  # INTERNAL: MEILISEARCH INDEXING
  # ============================================================================

  defp process_indexing(entities, index_mode, quality_threshold, indexer) do
    case index_mode do
      :disabled ->
        {0, 0, []}

      :realtime ->
        process_realtime_indexing(entities, quality_threshold, indexer)

      :batch ->
        process_batch_indexing(entities, quality_threshold, indexer)
    end
  end

  defp process_realtime_indexing(entities, quality_threshold, indexer) do
    Enum.reduce(entities, {0, 0, []}, fn entity, {indexed, rejected, errors} ->
      entity_quality = get_entity_quality(entity)

      if entity_quality >= quality_threshold do
        case MeilisearchIndexer.index_entity(indexer, entity) do
          :ok ->
            {indexed + 1, rejected, errors}

          {:error, reason} ->
            {indexed, rejected, ["Indexing error: #{inspect(reason)}" | errors]}
        end
      else
        {indexed, rejected + 1, errors}
      end
    end)
  end

  defp process_batch_indexing(entities, quality_threshold, indexer) do
    # Filter by quality
    quality_entities =
      Enum.filter(entities, fn entity ->
        get_entity_quality(entity) >= quality_threshold
      end)

    rejected_count = length(entities) - length(quality_entities)

    if Enum.empty?(quality_entities) do
      {0, rejected_count, []}
    else
      case MeilisearchIndexer.index_entities_batch(indexer, quality_entities) do
        :ok ->
          {length(quality_entities), rejected_count, []}

        {:error, reason} ->
          {0, rejected_count, ["Batch indexing error: #{inspect(reason)}"]}
      end
    end
  end

  defp get_entity_quality(entity) do
    l1_quality = Map.get(entity, :l1_quality) || Map.get(entity, "l1_quality") || %{}

    Map.get(l1_quality, :composite_score) ||
      Map.get(l1_quality, "composite_score") ||
      Map.get(entity, :quality_score) ||
      Map.get(entity, "quality_score") ||
      0.0
  end

  # ============================================================================
  # INTERNAL: METRICS AND MONITORING
  # ============================================================================

  defp initialize_metrics do
    %{
      entities_processed: 0,
      batches_completed: 0,
      total_duration: 0,
      l1_success_count: 0,
      l2_success_count: 0,
      l3_success_count: 0,
      indexing_success_count: 0,
      quality_rejections: 0,
      error_count: 0,
      registry_stats: %{},
      quality_distribution: %{high: 0, medium: 0, low: 0}
    }
  end

  defp update_batch_metrics(metrics, batch_result, duration, registry) do
    metrics
    |> Map.update(:entities_processed, batch_result.processed, &(&1 + batch_result.processed))
    |> Map.update(:batches_completed, 1, &(&1 + 1))
    |> Map.update(:total_duration, duration, &(&1 + duration))
    |> Map.update(:l1_success_count, batch_result.l1_validated, &(&1 + batch_result.l1_validated))
    |> Map.update(:l2_success_count, batch_result.l2_resolved, &(&1 + batch_result.l2_resolved))
    |> Map.update(:l3_success_count, batch_result.l3_optimized, &(&1 + batch_result.l3_optimized))
    |> Map.update(:indexing_success_count, batch_result.indexed, &(&1 + batch_result.indexed))
    |> Map.update(
      :quality_rejections,
      batch_result.quality_rejections,
      &(&1 + batch_result.quality_rejections)
    )
    |> Map.update(:error_count, length(batch_result.errors), &(&1 + length(batch_result.errors)))
    |> update_registry_stats(registry, batch_result)
  end

  defp update_registry_stats(metrics, registry, batch_result) do
    registry_key = to_string(registry)
    registry_stats = metrics.registry_stats

    updated_stats =
      Map.update(
        registry_stats,
        registry_key,
        %{
          entities: batch_result.processed,
          indexed: batch_result.indexed,
          success_rate: safe_divide(batch_result.indexed, batch_result.processed)
        },
        fn existing ->
          new_entities = Map.get(existing, :entities, 0) + batch_result.processed
          new_indexed = Map.get(existing, :indexed, 0) + batch_result.indexed

          Map.merge(existing, %{
            entities: new_entities,
            indexed: new_indexed,
            success_rate: safe_divide(new_indexed, new_entities)
          })
        end
      )

    %{metrics | registry_stats: updated_stats}
  end

  defp enhance_metrics_with_component_stats(metrics, state) do
    # Calculate derived metrics
    total_entities = metrics.entities_processed

    base_metrics =
      Map.merge(metrics, %{
        l1_success_rate: safe_divide(metrics.l1_success_count, total_entities),
        l2_resolution_rate: safe_divide(metrics.l2_success_count, total_entities),
        l3_optimization_rate: safe_divide(metrics.l3_success_count, total_entities),
        indexing_success_rate: safe_divide(metrics.indexing_success_count, total_entities),
        average_processing_time: safe_divide(metrics.total_duration, metrics.batches_completed),
        error_rate: safe_divide(metrics.error_count, total_entities)
      })

    # Add component-specific stats if available
    case MeilisearchIndexer.get_stats(state.meilisearch_indexer) do
      {:ok, indexer_stats} ->
        Map.put(base_metrics, :indexer_stats, indexer_stats)

      _ ->
        base_metrics
    end
  end

  defp safe_divide(_numerator, 0), do: 0.0
  defp safe_divide(numerator, denominator), do: numerator / denominator

  # ============================================================================
  # INTERNAL: PERFORMANCE MONITORING
  # ============================================================================

  defp schedule_performance_check do
    Process.send_after(self(), :performance_check, @performance_check_interval)
  end

  defp perform_performance_check(state) do
    # PLAT-17008: Comprehensive performance monitoring (IMPLEMENTED)
    # Memory usage
    memory_stats = :erlang.memory()
    process_memory = Process.info(self(), :memory) |> elem(1)

    # Processing rate calculation
    {processing_rate, avg_batch_time} = calculate_processing_rate(state.metrics)

    # Component health
    l1_health = check_l1_health(state.l1_pattern)
    l2_health = check_l2_health(state.l2_synthesis)
    l3_health = check_l3_health(state.l3_meta)
    indexer_health = check_indexer_health(state.meilisearch_indexer)

    # Backpressure analysis
    backpressure_status = analyze_backpressure(state.entities_in_queue, processing_rate)

    # Emit comprehensive telemetry
    :telemetry.execute(
      [:prismatic_czech_autocrawler, :pipeline, :performance],
      %{
        # Memory metrics
        total_memory_bytes: Keyword.get(memory_stats, :total, 0),
        process_memory_bytes: process_memory,
        heap_size_bytes: Keyword.get(memory_stats, :processes, 0),
        ets_memory_bytes: Keyword.get(memory_stats, :ets, 0),

        # Processing metrics
        processing_rate_per_sec: processing_rate,
        avg_batch_time_ms: avg_batch_time,
        entities_in_queue: state.entities_in_queue,
        batches_processed: state.current_batch,

        # Health metrics
        healthy_components:
          Enum.count([l1_health, l2_health, l3_health, indexer_health], &(&1 == :healthy)),
        total_components: 4
      },
      %{
        pipeline: self(),
        backpressure: backpressure_status,
        l1_health: l1_health,
        l2_health: l2_health,
        l3_health: l3_health,
        indexer_health: indexer_health
      }
    )

    # Log performance summary
    Logger.debug("""
    [PipelineIntegration] Performance check:
      Queue: #{state.entities_in_queue} entities
      Rate: #{Float.round(processing_rate, 2)} entities/sec
      Memory: #{div(process_memory, 1024)} KB
      Backpressure: #{backpressure_status}
      Components: L1=#{l1_health}, L2=#{l2_health}, L3=#{l3_health}, Indexer=#{indexer_health}
    """)

    # Trigger backpressure handling if needed
    if backpressure_status == :high do
      Logger.warning(
        "[PipelineIntegration] High backpressure detected - queue depth #{state.entities_in_queue}"
      )
    end
  end

  @spec calculate_processing_rate(map()) :: {float(), float()}
  defp calculate_processing_rate(metrics) do
    total_processed = Map.get(metrics, :total_processed, 0)
    total_duration_ms = Map.get(metrics, :total_duration_ms, 0)

    if total_duration_ms > 0 do
      # Entities per second
      rate = total_processed / (total_duration_ms / 1_000)
      # Average batch time
      batch_count = Map.get(metrics, :batch_count, 1)
      avg_batch_time = if batch_count > 0, do: total_duration_ms / batch_count, else: 0.0
      {rate, avg_batch_time}
    else
      {0.0, 0.0}
    end
  end

  @spec analyze_backpressure(non_neg_integer(), float()) :: :low | :medium | :high
  defp analyze_backpressure(queue_depth, processing_rate) do
    # Calculate estimated time to drain queue
    drain_time_sec = if processing_rate > 0, do: queue_depth / processing_rate, else: :infinity

    cond do
      queue_depth < 100 -> :low
      drain_time_sec == :infinity -> :high
      # More than 60 seconds to drain
      drain_time_sec > 60 -> :high
      # More than 30 seconds to drain
      drain_time_sec > 30 -> :medium
      true -> :low
    end
  end

  # Helper functions for quality metrics
  defp calculate_average_quality(entities) do
    if Enum.empty?(entities) do
      0.0
    else
      total_quality =
        Enum.reduce(entities, 0.0, fn entity, acc ->
          acc + get_entity_quality(entity)
        end)

      total_quality / length(entities)
    end
  end

  defp calculate_resolution_success_rate(entities) do
    if Enum.empty?(entities) do
      0.0
    else
      successful =
        Enum.count(entities, fn entity ->
          resolution = Map.get(entity, :l2_resolution) || Map.get(entity, "l2_resolution")
          resolution && Map.get(resolution, :success) != false
        end)

      successful / length(entities)
    end
  end

  defp calculate_relationship_density(entities) do
    if Enum.empty?(entities) do
      0.0
    else
      total_relationships =
        Enum.reduce(entities, 0, fn entity, acc ->
          relationships =
            Map.get(entity, :l2_relationships) || Map.get(entity, "l2_relationships") || %{}

          relationship_list =
            Map.get(relationships, :relationships) || Map.get(relationships, "relationships") ||
              []

          acc + length(relationship_list)
        end)

      total_relationships / length(entities)
    end
  end
end
