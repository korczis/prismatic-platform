defmodule PrismaticMycelialNx.Pipeline.Processor do
  @moduledoc """
  GenStage producer-consumer for staged event processing.

  Implements a three-level processing hierarchy:
  - **L1 Basic**: Fast, simple transformations
  - **L2 Advanced**: Complex processing with caching
  - **L3 Intelligence**: AI/ML-enhanced processing

  ## Architecture

  ```
  +------------------+
  |    Producer      |
  +--------+---------+
           |
           v
  +------------------+
  |  L1 Processor    |  Basic: validation, normalization
  +--------+---------+
           |
           v
  +------------------+
  |  L2 Processor    |  Advanced: enrichment, correlation
  +--------+---------+
           |
           v
  +------------------+
  |  L3 Processor    |  Intelligence: ML inference, scoring
  +--------+---------+
           |
           v
  +------------------+
  |    Consumer      |
  +------------------+
  ```

  ## Usage

      # Create processor with custom handler
      {:ok, processor} = Processor.start_link(
        level: :l2,
        handler: &my_handler/2,
        subscribe_to: [{producer, max_demand: 100}]
      )

      # Use built-in processor macro
      defmodule MyProcessor do
        use PrismaticMycelialNx.Pipeline.Processor,
          level: :l1,
          cache: :processing_cache

        @impl true
        def process(event, context) do
          # Custom processing logic
          {:ok, transform(event), context}
        end
      end

  ## Handler Return Values

  - `{:ok, event, context}` - Continue with single event
  - `{:ok, [events], context}` - Split into multiple events
  - `{:skip, context}` - Drop event (filtered)
  - `{:error, reason, context}` - Move to DLQ

  ## Telemetry Events

  - `[:prismatic_mycelial_nx, :pipeline, :processor, :process]`
  - `[:prismatic_mycelial_nx, :pipeline, :processor, :error]`
  - `[:prismatic_mycelial_nx, :pipeline, :processor, :skip]`
  """

  use GenStage

  require Logger

  alias PrismaticMycelialNx.Pipeline.Event
  alias PrismaticMycelialNx.Cache.Store, as: CacheStore

  # ============================================================================
  # Types
  # ============================================================================

  @type level :: :l1 | :l2 | :l3
  @type handler :: (Event.t(), context() -> handler_result())
  @type context :: map()
  @type handler_result ::
          {:ok, Event.t(), context()}
          | {:ok, [Event.t()], context()}
          | {:skip, context()}
          | {:error, term(), context()}

  @type opts :: [
          level: level(),
          handler: handler(),
          subscribe_to: [GenStage.subscription_options()],
          cache: atom() | nil,
          cache_ttl: non_neg_integer(),
          max_demand: pos_integer(),
          min_demand: pos_integer(),
          batch_size: pos_integer(),
          name: atom()
        ]

  @type state :: %{
          level: level(),
          handler: handler(),
          cache: atom() | nil,
          cache_ttl: non_neg_integer(),
          context: context(),
          stats: map()
        }

  # ============================================================================
  # Constants
  # ============================================================================

  @default_max_demand 100
  @default_min_demand 50
  @default_cache_ttl :timer.minutes(30)

  # ============================================================================
  # Behaviour Definition
  # ============================================================================

  @doc """
  Processes a single event.

  ## Parameters

  - `event` - Event to process
  - `context` - Processing context

  ## Returns

  - `{:ok, event, context}` - Processed event
  - `{:ok, [events], context}` - Multiple output events
  - `{:skip, context}` - Skip event
  - `{:error, reason, context}` - Processing error
  """
  @callback process(Event.t(), context()) :: handler_result()

  @doc """
  Initializes the processor context.

  ## Parameters

  - `opts` - Processor options

  ## Returns

  - `{:ok, context}` - Initial context
  """
  @callback init_context(keyword()) :: {:ok, context()}

  @optional_callbacks [init_context: 1]

  # ============================================================================
  # Macro for Custom Processors
  # ============================================================================

  @doc """
  Provides a macro for defining custom processors.

  ## Options

  - `:level` - Processing level (:l1, :l2, :l3)
  - `:cache` - Cache name for result caching
  - `:cache_ttl` - Cache TTL in milliseconds

  ## Example

      defmodule MyProcessor do
        use PrismaticMycelialNx.Pipeline.Processor,
          level: :l2,
          cache: :my_cache

        @impl true
        def process(event, context) do
          result = transform(event)
          {:ok, result, context}
        end
      end
  """
  defmacro __using__(opts) do
    level = Keyword.get(opts, :level, :l1)
    cache = Keyword.get(opts, :cache)
    cache_ttl = Keyword.get(opts, :cache_ttl, @default_cache_ttl)

    quote do
      @behaviour PrismaticMycelialNx.Pipeline.Processor

      @processor_level unquote(level)
      @processor_cache unquote(cache)
      @processor_cache_ttl unquote(cache_ttl)

      @doc """
      Starts the processor as a supervised child.
      """
      def start_link(opts \\ []) do
        opts =
          opts
          |> Keyword.put(:level, @processor_level)
          |> Keyword.put(:handler, &__MODULE__.process/2)
          |> Keyword.put(:cache, @processor_cache)
          |> Keyword.put(:cache_ttl, @processor_cache_ttl)

        PrismaticMycelialNx.Pipeline.Processor.start_link(opts)
      end

      def child_spec(opts) do
        %{
          id: __MODULE__,
          start: {__MODULE__, :start_link, [opts]},
          type: :worker,
          restart: :permanent
        }
      end

      @impl PrismaticMycelialNx.Pipeline.Processor
      def init_context(_opts), do: {:ok, %{}}

      defoverridable init_context: 1
    end
  end

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the processor with given options.

  ## Options

  - `:level` - Processing level (default: :l1)
  - `:handler` - Event handler function (required)
  - `:subscribe_to` - Producer subscriptions
  - `:cache` - Cache for result caching
  - `:cache_ttl` - Cache TTL
  - `:max_demand` - Maximum demand (default: 100)
  - `:min_demand` - Minimum demand (default: 50)
  - `:name` - Process name

  ## Examples

      {:ok, pid} = Processor.start_link(
        level: :l2,
        handler: &my_handler/2,
        subscribe_to: [{producer, max_demand: 100}]
      )
  """
  @spec start_link(opts()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name)
    gen_opts = if name, do: [name: name], else: []
    GenStage.start_link(__MODULE__, opts, gen_opts)
  end

  @doc """
  Returns processor statistics.
  """
  @spec stats(GenServer.server()) :: map()
  def stats(processor) do
    GenStage.call(processor, :stats)
  end

  @doc """
  Updates the processor context.
  """
  @spec update_context(GenServer.server(), (context() -> context())) :: :ok
  def update_context(processor, fun) when is_function(fun, 1) do
    GenStage.call(processor, {:update_context, fun})
  end

  # ============================================================================
  # GenStage Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    level = Keyword.get(opts, :level, :l1)
    handler = Keyword.fetch!(opts, :handler)
    cache = Keyword.get(opts, :cache)
    cache_ttl = Keyword.get(opts, :cache_ttl, @default_cache_ttl)
    max_demand = Keyword.get(opts, :max_demand, @default_max_demand)
    min_demand = Keyword.get(opts, :min_demand, @default_min_demand)
    subscribe_to = Keyword.get(opts, :subscribe_to, [])

    # Initialize context
    context =
      case Keyword.get(opts, :init_context) do
        nil -> %{}
        fun when is_function(fun, 1) -> fun.(opts) |> elem(1)
      end

    state = %{
      level: level,
      handler: handler,
      cache: cache,
      cache_ttl: cache_ttl,
      context: context,
      stats: %{
        processed: 0,
        skipped: 0,
        errors: 0,
        cache_hits: 0,
        total_time_us: 0,
        started_at: System.monotonic_time(:millisecond)
      }
    }

    Logger.debug("[Processor:#{level}] Started")

    {:producer_consumer, state,
     subscribe_to:
       Enum.map(subscribe_to, fn
         {producer, opts} ->
           {producer, Keyword.merge([max_demand: max_demand, min_demand: min_demand], opts)}

         producer ->
           {producer, [max_demand: max_demand, min_demand: min_demand]}
       end)}
  end

  @impl true
  def handle_events(events, _from, state) do
    {results, state} =
      Enum.reduce(events, {[], state}, fn event, {acc, s} ->
        {result, new_state} = process_event(event, s)

        case result do
          {:emit, events} -> {events ++ acc, new_state}
          :skip -> {acc, new_state}
        end
      end)

    {:noreply, Enum.reverse(results), state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        level: state.level,
        cache_enabled: not is_nil(state.cache),
        uptime_ms: System.monotonic_time(:millisecond) - state.stats.started_at,
        avg_processing_us:
          if state.stats.processed > 0 do
            div(state.stats.total_time_us, state.stats.processed)
          else
            0
          end
      })

    {:reply, stats, [], state}
  end

  @impl true
  def handle_call({:update_context, fun}, _from, state) do
    {:reply, :ok, [], %{state | context: fun.(state.context)}}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp process_event(event, state) do
    start_time = System.monotonic_time(:microsecond)

    # Check cache first
    {result, state} =
      case check_cache(event, state) do
        {:hit, cached_event, state} ->
          state = update_in(state, [:stats, :cache_hits], &(&1 + 1))
          {{:emit, [cached_event]}, state}

        {:miss, state} ->
          execute_handler(event, state)
      end

    # Update timing stats
    elapsed = System.monotonic_time(:microsecond) - start_time
    state = update_in(state, [:stats, :total_time_us], &(&1 + elapsed))

    emit_telemetry(state, :process, %{
      level: state.level,
      duration_us: elapsed,
      event_type: event.type
    })

    {result, state}
  end

  defp execute_handler(event, state) do
    try do
      case state.handler.(event, state.context) do
        {:ok, result_event, new_context} when is_struct(result_event, Event) ->
          result_event = add_processing_metadata(result_event, state.level)
          cache_result(event, result_event, state)
          state = %{state | context: new_context}
          state = update_in(state, [:stats, :processed], &(&1 + 1))
          {{:emit, [result_event]}, state}

        {:ok, result_events, new_context} when is_list(result_events) ->
          result_events = Enum.map(result_events, &add_processing_metadata(&1, state.level))
          state = %{state | context: new_context}
          state = update_in(state, [:stats, :processed], &(&1 + length(result_events)))
          {{:emit, result_events}, state}

        {:skip, new_context} ->
          state = %{state | context: new_context}
          state = update_in(state, [:stats, :skipped], &(&1 + 1))
          emit_telemetry(state, :skip, %{event_id: event.id})
          {:skip, state}

        {:error, reason, new_context} ->
          state = %{state | context: new_context}
          state = update_in(state, [:stats, :errors], &(&1 + 1))
          emit_telemetry(state, :error, %{event_id: event.id, reason: reason})

          error_event = Event.error(event, :processing_error, inspect(reason))
          {{:emit, [error_event]}, state}
      end
    rescue
      e ->
        Logger.error(
          "[Processor:#{state.level}] Handler crashed: #{Exception.message(e)}\n#{Exception.format_stacktrace(__STACKTRACE__)}"
        )

        state = update_in(state, [:stats, :errors], &(&1 + 1))
        emit_telemetry(state, :error, %{event_id: event.id, reason: :handler_crash})

        error_event = Event.error(event, :handler_crash, Exception.message(e))
        {{:emit, [error_event]}, state}
    end
  end

  defp check_cache(_event, %{cache: nil} = state), do: {:miss, state}

  defp check_cache(event, state) do
    cache_key = compute_cache_key(event, state.level)

    case CacheStore.get(state.cache, cache_key) do
      {:ok, cached} ->
        {:hit, cached, state}

      _ ->
        {:miss, state}
    end
  end

  defp cache_result(_original, _result, %{cache: nil} = state), do: state

  defp cache_result(original, result, state) do
    cache_key = compute_cache_key(original, state.level)
    CacheStore.put(state.cache, cache_key, result, ttl: state.cache_ttl)
  end

  defp compute_cache_key(event, level) do
    content_hash = Event.content_hash(event)
    "processor:#{level}:#{Base.encode16(content_hash, case: :lower)}"
  end

  defp add_processing_metadata(event, level) do
    Event.merge_metadata(event, %{
      processed_by: "processor:#{level}",
      processed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  defp emit_telemetry(state, event, measurements) do
    :telemetry.execute(
      [:prismatic_mycelial_nx, :pipeline, :processor, event],
      Map.put(measurements, :timestamp, System.monotonic_time(:microsecond)),
      %{level: state.level}
    )
  end
end

# ============================================================================
# Built-in Processor Implementations
# ============================================================================

defmodule PrismaticMycelialNx.Pipeline.Processor.L1.Basic do
  @moduledoc """
  L1 Basic processor for validation and normalization.

  Performs:
  - Event validation
  - Data normalization
  - Type coercion
  - Required field checks
  """

  use PrismaticMycelialNx.Pipeline.Processor, level: :l1

  alias PrismaticMycelialNx.Pipeline.Event

  @impl true
  def process(event, context) do
    case validate_event(event) do
      :ok ->
        normalized = normalize_event(event)
        {:ok, normalized, context}

      {:error, reason} ->
        {:error, {:validation_failed, reason}, context}
    end
  end

  defp validate_event(%Event{data: nil}), do: {:error, :missing_data}
  defp validate_event(%Event{type: nil}), do: {:error, :missing_type}
  defp validate_event(%Event{}), do: :ok

  defp normalize_event(event) do
    Event.merge_metadata(event, %{
      l1_validated: true,
      l1_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end
end

defmodule PrismaticMycelialNx.Pipeline.Processor.L2.Advanced do
  @moduledoc """
  L2 Advanced processor for enrichment and correlation.

  Performs:
  - Data enrichment
  - Cross-reference correlation
  - Pattern matching
  - Caching of results
  """

  use PrismaticMycelialNx.Pipeline.Processor, level: :l2, cache: :l2_cache

  alias PrismaticMycelialNx.Pipeline.Event

  @impl true
  def init_context(_opts) do
    {:ok, %{enrichment_sources: [], correlation_map: %{}}}
  end

  @impl true
  def process(event, context) do
    enriched =
      event
      |> enrich_data(context)
      |> correlate(context)

    {:ok, enriched, context}
  end

  defp enrich_data(event, _context) do
    # Placeholder for enrichment logic
    Event.merge_metadata(event, %{
      l2_enriched: true,
      l2_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  defp correlate(event, _context) do
    # Placeholder for correlation logic
    Event.merge_metadata(event, %{l2_correlated: true})
  end
end

defmodule PrismaticMycelialNx.Pipeline.Processor.L3.Intelligence do
  @moduledoc """
  L3 Intelligence processor for ML-enhanced processing.

  Performs:
  - ML model inference
  - Confidence scoring
  - Anomaly detection
  - Predictive analysis
  """

  use PrismaticMycelialNx.Pipeline.Processor, level: :l3, cache: :l3_cache

  alias PrismaticMycelialNx.Pipeline.Event

  @impl true
  def init_context(_opts) do
    {:ok, %{model_loaded: false, inference_count: 0}}
  end

  @impl true
  def process(event, context) do
    scored = score_event(event)
    new_context = Map.update!(context, :inference_count, &(&1 + 1))
    {:ok, scored, new_context}
  end

  defp score_event(event) do
    # Placeholder for ML scoring
    confidence = :rand.uniform()

    event
    |> Event.merge_metadata(%{
      l3_processed: true,
      l3_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      ml_confidence: Float.round(confidence, 4)
    })
    |> Event.update_data(fn data ->
      Map.put(data, :confidence_score, confidence)
    end)
  end
end
