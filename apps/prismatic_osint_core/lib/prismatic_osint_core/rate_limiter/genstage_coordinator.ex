# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintCore.RateLimiter.GenStageCoordinator do
  @moduledoc """
  GenStage Coordinator for Rate Limiting with Backpressure Management.

  ## ARCHER SUPREME GENSTAGE ARCHITECTURE

  Coordinates multiple producers and consumers with intelligent backpressure:
  - **Producer Coordination**: Manage multiple OSINT source producers
  - **Consumer Balancing**: Distribute load across consumers based on rate limits
  - **Backpressure Propagation**: Intelligent demand management under pressure
  - **Dynamic Scaling**: Add/remove consumers based on load
  - **Flow Integration**: Seamless integration with Flow-based processing

  ## Features

  - **Multi-Source Coordination**: Handle multiple OSINT sources with different rate limits
  - **Intelligent Demand Management**: Adjust demand based on rate limit status
  - **Dynamic Consumer Scaling**: Add consumers during high load, remove during low load
  - **Circuit Breaker Integration**: Coordinate with circuit breakers for failover
  - **Telemetry & Monitoring**: Real-time metrics for performance tuning

  ## Usage

      # Start coordinator for OSINT sources
      {:ok, coordinator} = GenStageCoordinator.start_link(
        sources: [
          %{name: :email_api, rate_limit: %{limit: 100, period: 60_000}},
          %{name: :domain_api, rate_limit: %{limit: 50, period: 60_000}},
          %{name: :social_api, rate_limit: %{limit: 200, period: 60_000}}
        ],
        consumers: [
          %{module: EmailProcessor, concurrency: 5},
          %{module: DomainProcessor, concurrency: 3},
          %{module: SocialProcessor, concurrency: 10}
        ]
      )

      # Process with automatic backpressure
      GenStageCoordinator.process_items(coordinator, [
        %{type: :email, data: "test@example.com"},
        %{type: :domain, data: "example.com"}, # REAL:DOCTEST_OK - documentation/test example
        %{type: :social, data: "twitter.com/user"}
      ])
  """

  use GenStage
  require Logger

  alias PrismaticOsintCore.RateLimiter
  alias PrismaticOsintCore.RateLimiter.TestMode

  @type source_config :: %{
          name: atom(),
          rate_limit: map(),
          circuit_breaker: map()
        }

  @type consumer_config :: %{
          module: module(),
          concurrency: pos_integer(),
          max_demand: pos_integer()
        }

  @type coordinator_state :: %{
          sources: [source_config()],
          consumers: [pid()],
          rate_limiters: map(),
          pending_demand: non_neg_integer(),
          buffer: :queue.queue(),
          metrics: map()
        }

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Start the GenStage coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    GenStage.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Process items through the coordinated pipeline.
  """
  @spec process_items(GenServer.server(), [map()]) :: :ok
  def process_items(coordinator, items) when is_list(items) do
    GenStage.cast(coordinator, {:process_items, items})
  end

  @doc """
  Add a new consumer to the coordinator.
  """
  @spec add_consumer(GenServer.server(), consumer_config()) :: :ok
  def add_consumer(coordinator, consumer_config) do
    GenStage.cast(coordinator, {:add_consumer, consumer_config})
  end

  @doc """
  Remove a consumer from the coordinator.
  """
  @spec remove_consumer(GenServer.server(), pid()) :: :ok
  def remove_consumer(coordinator, consumer_pid) do
    GenStage.cast(coordinator, {:remove_consumer, consumer_pid})
  end

  @doc """
  Get coordinator status and metrics.
  """
  @spec get_status(GenServer.server()) :: map()
  def get_status(coordinator) do
    GenStage.call(coordinator, :get_status)
  end

  # =============================================================================
  # Producer Implementation
  # =============================================================================

  defmodule Producer do
    @moduledoc """
    Rate-limited producer for specific OSINT source.
    """

    use GenStage
    require Logger

    alias PrismaticOsintCore.RateLimiter

    def start_link(source_config) do
      GenStage.start_link(__MODULE__, source_config, name: source_name(source_config.name))
    end

    @impl GenStage
    def init(source_config) do
      # Start rate limiter for this source
      {:ok, rate_limiter} =
        RateLimiter.start_link(
          [source: source_config.name] ++ Map.to_list(source_config.rate_limit)
        )

      state = %{
        source: source_config.name,
        rate_limiter: rate_limiter,
        demand: 0,
        buffer: :queue.new(),
        metrics: %{
          produced: 0,
          rate_limited: 0,
          last_reset: System.monotonic_time(:millisecond)
        }
      }

      {:producer, state}
    end

    @impl GenStage
    def handle_demand(incoming_demand, state) do
      new_demand = state.demand + incoming_demand

      case RateLimiter.check_rate_limit(state.rate_limiter) do
        {:ok, :allowed} ->
          # Produce events from buffer
          {events, remaining_buffer, remaining_demand} =
            take_from_buffer(state.buffer, new_demand)

          new_state = %{
            state
            | demand: remaining_demand,
              buffer: remaining_buffer,
              metrics: update_in(state.metrics.produced, &(&1 + length(events)))
          }

          emit_producer_telemetry(state.source, length(events), :produced)
          {:noreply, events, new_state}

        {:error, :rate_limited} ->
          # Schedule retry with backoff
          delay =
            RateLimiter.backoff_delay(%{
              backoff: %{base_delay: 1000, max_delay: 10_000, jitter: true}
            })

          Process.send_after(self(), :retry_production, delay)

          new_metrics = update_in(state.metrics.rate_limited, &(&1 + 1))
          emit_producer_telemetry(state.source, 0, :rate_limited)

          {:noreply, [], %{state | demand: new_demand, metrics: new_metrics}}
      end
    end

    @impl GenStage
    def handle_cast({:add_to_buffer, items}, state) when is_list(items) do
      # Add items to buffer
      new_buffer =
        Enum.reduce(items, state.buffer, fn item, buffer ->
          :queue.in(item, buffer)
        end)

      # Try to satisfy pending demand
      {events, remaining_buffer, remaining_demand} = take_from_buffer(new_buffer, state.demand)

      new_state = %{state | buffer: remaining_buffer, demand: remaining_demand}

      if !Enum.empty?(events) do
        {:noreply, events, new_state}
      else
        {:noreply, [], new_state}
      end
    end

    @impl GenStage
    def handle_info(:retry_production, state) do
      # Retry production after rate limit backoff
      handle_demand(0, state)
    end

    @impl GenStage
    def handle_call(:get_metrics, _from, state) do
      {:reply, state.metrics, state}
    end

    # Helper functions

    defp take_from_buffer(buffer, demand) do
      take_from_buffer(buffer, demand, [])
    end

    defp take_from_buffer(buffer, 0, acc) do
      {Enum.reverse(acc), buffer, 0}
    end

    defp take_from_buffer(buffer, demand, acc) when demand > 0 do
      case :queue.out(buffer) do
        {{:value, item}, new_buffer} ->
          take_from_buffer(new_buffer, demand - 1, [item | acc])

        {:empty, buffer} ->
          {Enum.reverse(acc), buffer, demand}
      end
    end

    defp source_name(name) do
      Module.concat([__MODULE__, name])
    end

    defp emit_producer_telemetry(source, count, type) do
      :telemetry.execute(
        [:prismatic_osint, :genstage_coordinator, :producer, type],
        %{count: count},
        %{source: source}
      )
    end
  end

  # =============================================================================
  # Consumer Implementation
  # =============================================================================

  defmodule Consumer do
    @moduledoc """
    Rate-aware consumer that processes items from producers.
    """

    use GenStage
    require Logger

    def start_link(config) do
      GenStage.start_link(__MODULE__, config)
    end

    @impl GenStage
    def init(config) do
      # Subscribe to all producers
      subscriptions =
        config.producers
        |> Enum.map(fn producer ->
          {producer, max_demand: config.max_demand, min_demand: div(config.max_demand, 2)}
        end)

      state = %{
        config: config,
        processed: 0,
        errors: 0,
        last_activity: System.monotonic_time(:millisecond)
      }

      {:consumer, state, subscribe_to: subscriptions}
    end

    @impl GenStage
    def handle_events(events, _from, state) do
      # Process events
      results =
        Enum.map(events, fn event ->
          process_event(event, state.config)
        end)

      successes = Enum.count(results, &match?(:ok, &1))
      errors = Enum.count(results, &match?({:error, _}, &1))

      new_state = %{
        state
        | processed: state.processed + successes,
          errors: state.errors + errors,
          last_activity: System.monotonic_time(:millisecond)
      }

      # Emit telemetry
      :telemetry.execute(
        [:prismatic_osint, :genstage_coordinator, :consumer, :events_processed],
        %{
          total: length(events),
          successes: successes,
          errors: errors
        },
        %{consumer: state.config.module}
      )

      {:noreply, [], new_state}
    end

    @impl GenStage
    def handle_call(:get_metrics, _from, state) do
      metrics = %{
        processed: state.processed,
        errors: state.errors,
        last_activity: state.last_activity,
        error_rate:
          if(state.processed > 0, do: state.errors / (state.processed + state.errors), else: 0.0)
      }

      {:reply, metrics, state}
    end

    defp process_event(event, config) do
      try do
        # Call the configured processor module
        apply(config.module, :process, [event])
      rescue
        error in [
          UndefinedFunctionError,
          FunctionClauseError,
          ArgumentError,
          RuntimeError,
          MatchError,
          KeyError,
          ErlangError
        ] ->
          Logger.error("Consumer processing error: #{inspect(error)}")
          {:error, error}
      end
    end
  end

  # =============================================================================
  # Coordinator GenStage Implementation
  # =============================================================================

  @impl GenStage
  def init(opts) do
    sources = Keyword.get(opts, :sources, [])
    consumers = Keyword.get(opts, :consumers, [])

    # Start producers for each source
    producer_pids =
      Enum.map(sources, fn source_config ->
        {:ok, pid} = Producer.start_link(source_config)
        {source_config.name, pid}
      end)

    # Start consumers
    consumer_pids =
      Enum.map(consumers, fn consumer_config ->
        config = Map.put(consumer_config, :producers, Enum.map(producer_pids, &elem(&1, 1)))
        {:ok, pid} = Consumer.start_link(config)
        pid
      end)

    state = %{
      sources: sources,
      producers: Map.new(producer_pids),
      consumers: consumer_pids,
      metrics: %{
        total_processed: 0,
        total_errors: 0,
        start_time: System.monotonic_time(:millisecond)
      }
    }

    # Schedule metrics collection
    schedule_metrics_collection()

    Logger.info(
      "GenStage Coordinator started with #{length(sources)} sources and #{length(consumer_pids)} consumers"
    )

    {:producer_consumer, state}
  end

  @impl GenStage
  def handle_demand(_demand, state) do
    # For coordinator, just pass through
    {:noreply, [], state}
  end

  @impl GenStage
  def handle_cast({:process_items, items}, state) do
    # Group items by source type and send to appropriate producers
    grouped =
      Enum.group_by(items, fn item ->
        determine_source_for_item(item, state.sources)
      end)

    Enum.each(grouped, fn {source, source_items} ->
      if producer_pid = state.producers[source] do
        GenStage.cast(producer_pid, {:add_to_buffer, source_items})
      else
        Logger.warning("No producer found for source: #{source}")
      end
    end)

    {:noreply, [], state}
  end

  @impl GenStage
  def handle_cast({:add_consumer, consumer_config}, state) do
    config = Map.put(consumer_config, :producers, Map.values(state.producers))

    case Consumer.start_link(config) do
      {:ok, pid} ->
        new_consumers = [pid | state.consumers]
        Logger.info("Added new consumer: #{consumer_config.module}")
        {:noreply, [], %{state | consumers: new_consumers}}

      {:error, reason} ->
        Logger.error("Failed to add consumer: #{inspect(reason)}")
        {:noreply, [], state}
    end
  end

  @impl GenStage
  def handle_cast({:remove_consumer, consumer_pid}, state) do
    if consumer_pid in state.consumers do
      GenStage.stop(consumer_pid)
      new_consumers = List.delete(state.consumers, consumer_pid)
      Logger.info("Removed consumer: #{inspect(consumer_pid)}")
      {:noreply, [], %{state | consumers: new_consumers}}
    else
      {:noreply, [], state}
    end
  end

  @impl GenStage
  def handle_call(:get_status, _from, state) do
    # Collect metrics from producers and consumers
    producer_metrics = collect_producer_metrics(state.producers)
    consumer_metrics = collect_consumer_metrics(state.consumers)

    status = %{
      sources: length(state.sources),
      producers: map_size(state.producers),
      consumers: length(state.consumers),
      uptime: System.monotonic_time(:millisecond) - state.metrics.start_time,
      producer_metrics: producer_metrics,
      consumer_metrics: consumer_metrics,
      overall_metrics: state.metrics
    }

    {:reply, status, state}
  end

  @impl GenStage
  def handle_info(:collect_metrics, state) do
    # Collect and emit aggregate metrics
    _producer_metrics = collect_producer_metrics(state.producers)
    consumer_metrics = collect_consumer_metrics(state.consumers)

    total_processed = Enum.sum(Enum.map(consumer_metrics, & &1.processed))
    total_errors = Enum.sum(Enum.map(consumer_metrics, & &1.errors))

    # Emit coordinator telemetry
    :telemetry.execute(
      [:prismatic_osint, :genstage_coordinator, :metrics],
      %{
        total_processed: total_processed,
        total_errors: total_errors,
        producers: map_size(state.producers),
        consumers: length(state.consumers)
      },
      %{}
    )

    schedule_metrics_collection()

    {:noreply, [],
     %{
       state
       | metrics: %{state.metrics | total_processed: total_processed, total_errors: total_errors}
     }}
  end

  # =============================================================================
  # Private Functions
  # =============================================================================

  defp determine_source_for_item(item, sources) do
    # Determine which source should handle this item based on type
    item_type = Map.get(item, :type, :default)

    source =
      Enum.find(sources, fn source ->
        case item_type do
          :email -> source.name == :email_api
          :domain -> source.name == :domain_api
          :social -> source.name == :social_api
          _ -> source.name == :default_api
        end
      end)

    if source, do: source.name, else: :default_api
  end

  defp collect_producer_metrics(producers) do
    Enum.map(producers, fn {name, pid} ->
      case GenStage.call(pid, :get_metrics, 5000) do
        metrics when is_map(metrics) -> Map.put(metrics, :name, name)
        _ -> %{name: name, error: :timeout}
      end
    end)
  rescue
    _ in [ArgumentError, RuntimeError, ErlangError] -> []
  end

  defp collect_consumer_metrics(consumers) do
    Enum.map(consumers, fn pid ->
      case GenStage.call(pid, :get_metrics, 5000) do
        metrics when is_map(metrics) -> Map.put(metrics, :pid, pid)
        _ -> %{pid: pid, error: :timeout}
      end
    end)
  rescue
    _ in [ArgumentError, RuntimeError, ErlangError] -> []
  end

  defp schedule_metrics_collection do
    # Every 30 seconds
    Process.send_after(self(), :collect_metrics, 30_000)
  end

  # =============================================================================
  # Flow Integration
  # =============================================================================

  @doc """
  Create a Flow from the GenStage coordinator for stream processing.
  """
  def to_flow(coordinator, opts \\ []) do
    max_demand = Keyword.get(opts, :max_demand, 50)
    stages = Keyword.get(opts, :stages, System.schedulers_online())

    Flow.from_stages([coordinator], max_demand: max_demand, stages: stages)
  end

  # =============================================================================
  # Test Helpers
  # =============================================================================

  @doc """
  Create a simple test processor for testing.
  """
  defmodule TestProcessor do
    def process(_item) do
      # Simple test processing
      case TestMode.should_simulate_rate_limit?() do
        true -> {:error, :rate_limited}
        false -> :ok
      end
    end
  end

  def start_test_coordinator(opts \\ []) do
    test_sources = [
      %{name: :test_api, rate_limit: %{limit: 10, period: 1000}}
    ]

    test_consumers = [
      %{module: TestProcessor, concurrency: 2, max_demand: 5}
    ]

    start_link(
      sources: Keyword.get(opts, :sources, test_sources),
      consumers: Keyword.get(opts, :consumers, test_consumers)
    )
  end
end
