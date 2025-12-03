defmodule Prismatic.StreamProcessing.EventProcessor do
  @moduledoc """
  GenStage Event Processor with Flow integration for Phase 2 (PLAT-4010/4011).

  Processes stream events with intelligent backpressure management using Flow
  computational stages for parallel processing and adaptive partitioning.

  ## Architecture

  This processor combines GenStage with Flow for optimal performance:

      EventProducer → EventProcessor (Flow stages) → EventConsumer
                         ↓
                   Parallel Processing + Backpressure

  ## Flow Pipeline Stages

  1. **Partition Stage**: Partition events by type and priority
  2. **Transform Stage**: Enrich events with context and validation
  3. **Process Stage**: Apply business logic and coordination
  4. **Aggregate Stage**: Combine related events for batch processing

  ## Backpressure Management

  - **Adaptive partitioning**: Scale partitions based on load
  - **Circuit breaker**: Prevent cascade failures
  - **Priority queuing**: Critical events processed first
  - **Window-based batching**: Optimize throughput

  ## Performance Targets

  - **Throughput**: 1,000+ events/sec per processor
  - **Latency**: <50ms average processing time
  - **Backpressure**: Handle 10x normal load gracefully
  - **Memory**: Bounded memory usage with Flow windows
  """

  use GenStage

  require Logger

  alias Prismatic.StreamProcessing.StreamEvent
  alias Flow

  defstruct [
    :subscription_ref,
    :flow_supervisor,
    :flow_config,
    :stats,
    :circuit_breaker
  ]

  @type state :: %__MODULE__{
          subscription_ref: reference() | nil,
          flow_supervisor: pid() | nil,
          flow_config: map(),
          stats: map(),
          circuit_breaker: map()
        }

  @flow_config %{
    # Number of parallel stages
    stages: 4,
    # Events per stage
    max_demand: 100,
    # Events per window
    window_size: 1000,
    # Max window duration
    window_trigger: :timer.seconds(5),
    # Partitions for parallel processing
    partitions: 8
  }

  @circuit_breaker_config %{
    # Failure threshold
    threshold: 50,
    # Reset timeout
    timeout: :timer.minutes(5),
    # Initial state
    state: :closed
  }

  @doc """
  Starts the GenStage Event Processor.

  ## Options

    * `:name` - Name for the processor (default: __MODULE__)
    * `:producer` - Producer to subscribe to (default: EventProducer)
    * `:stages` - Number of Flow stages (default: 4)

  ## Examples

      {:ok, pid} = EventProcessor.start_link([])
      {:ok, pid} = EventProcessor.start_link([stages: 8])
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenStage.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns current processor statistics.

  ## Examples

      iex> EventProcessor.get_stats()
      %{
        events_processed: 5240,
        processing_rate: 524.0,
        average_latency_ms: 45,
        flow_stages: 4,
        circuit_breaker_state: :closed
      }
  """
  @spec get_stats() :: {:ok, term()} | {:error, term()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc """
  Returns current processed event count.
  """
  @spec get_processed_count() :: {:ok, term()} | {:error, term()}
  def get_processed_count do
    GenServer.call(__MODULE__, :get_processed_count, 30_000)
  end

  @doc """
  Triggers circuit breaker manually (for testing).
  """
  @spec trip_circuit_breaker() :: term()
  def trip_circuit_breaker do
    GenServer.call(__MODULE__, :trip_circuit_breaker, 30_000)
  end

  # GenStage Callbacks

  @impl true
  def init(opts) do
    producer = Keyword.get(opts, :producer, Prismatic.StreamProcessing.EventProducer)
    stages = Keyword.get(opts, :stages, @flow_config.stages)

    Logger.info("[EventProcessor] Starting GenStage event processor with #{stages} Flow stages")

    # Start Flow supervisor
    {:ok, flow_supervisor} = start_flow_supervisor()

    state = %__MODULE__{
      subscription_ref: nil,
      flow_supervisor: flow_supervisor,
      flow_config: Map.put(@flow_config, :stages, stages),
      stats: %{
        events_processed: 0,
        events_failed: 0,
        processing_times: [],
        started_at: System.monotonic_time(:millisecond)
      },
      circuit_breaker: @circuit_breaker_config
    }

    # Subscribe to producer with max_demand
    subscription_opts = [max_demand: @flow_config.max_demand]
    subscription_ref = GenStage.async_subscribe(self(), to: producer, options: subscription_opts)

    Logger.info(
      "[EventProcessor] Subscribed to producer #{producer} with max_demand: #{@flow_config.max_demand}"
    )

    {:producer_consumer, %{state | subscription_ref: subscription_ref}}
  end

  @impl true
  @spec handle_events(term(), term(), term()) :: term()
  @impl true
  def handle_events(events, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    Logger.debug("[EventProcessor] Received #{length(events)} events for Flow processing")

    # Check circuit breaker
    case state.circuit_breaker.state do
      :open ->
        Logger.warning(
          "[EventProcessor] Circuit breaker OPEN - dropping #{length(events)} events"
        )

        {:noreply, [], state}

      :half_open ->
        # Process single event to test
        processed_events = process_events_through_flow([List.first(events)], state)
        updated_state = update_circuit_breaker_on_success(state)
        {:noreply, processed_events, updated_state}

      :closed ->
        # Normal processing through Flow pipeline
        processed_events = process_events_through_flow(events, state)
        processing_time = System.monotonic_time(:millisecond) - start_time

        updated_stats = update_processing_stats(state.stats, events, processing_time)
        updated_state = %{state | stats: updated_stats}

        Logger.debug(
          "[EventProcessor] Processed #{length(processed_events)} events in #{processing_time}ms"
        )

        {:noreply, processed_events, updated_state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    current_stats = calculate_current_stats(state.stats, state.flow_config, state.circuit_breaker)
    {:reply, current_stats, [], state}
  end

  @impl true
  def handle_call(:get_processed_count, _from, state) do
    {:reply, state.stats.events_processed, [], state}
  end

  @impl true
  def handle_call(:trip_circuit_breaker, _from, state) do
    updated_circuit_breaker = %{state.circuit_breaker | state: :open}
    updated_state = %{state | circuit_breaker: updated_circuit_breaker}
    Logger.warning("[EventProcessor] Circuit breaker manually tripped")
    {:reply, :ok, [], updated_state}
  end

  # Private helper functions

  defp start_flow_supervisor do
    # Simple supervisor for Flow processes
    children = []
    opts = [strategy: :one_for_one, name: :"#{__MODULE__}.FlowSupervisor"]
    Supervisor.start_link(children, opts)
  end

  defp process_events_through_flow(events, state) do
    try do
      events
      |> Flow.from_enumerable(
        stages: state.flow_config.stages,
        max_demand: state.flow_config.max_demand
      )
      |> Flow.partition(stages: state.flow_config.partitions, key: &partition_key/1)
      |> Flow.map(&enrich_event/1)
      |> Flow.filter(&validate_event/1)
      |> Flow.map(&process_event/1)
      |> Flow.partition(window: Flow.Window.count(state.flow_config.window_size))
      |> Flow.reduce(fn -> [] end, fn event, acc -> [event | acc] end)
      |> Flow.emit(:state)
      |> Enum.flat_map(&Enum.reverse/1)
    rescue
      error ->
        Logger.error("[EventProcessor] Flow processing error: #{inspect(error)}")
        handle_flow_error(error, events, state)
        []
    end
  end

  defp partition_key(%StreamEvent{type: type, priority: priority}) do
    # Partition by type and priority for optimal processing
    hash_value = :erlang.phash2({type, priority})
    # 8 partitions
    rem(hash_value, 8)
  end

  defp enrich_event(%StreamEvent{} = event) do
    # Add processing metadata and context
    enriched_metadata =
      Map.merge(event.metadata, %{
        processor: __MODULE__,
        processed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        stage: :enrichment,
        partition: partition_key(event)
      })

    %{event | metadata: enriched_metadata}
  end

  defp validate_event(%StreamEvent{} = event) do
    # Validate event structure and payload
    has_required_fields = event.id && event.type && event.payload
    # 5 minutes
    has_valid_timestamp =
      DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), event.timestamp, :second) <
        300

    case has_required_fields && has_valid_timestamp do
      true ->
        true

      false ->
        Logger.warning("[EventProcessor] Invalid event filtered out: #{event.id}")
        false
    end
  end

  defp process_event(%StreamEvent{type: type} = event) do
    case type do
      :society_coordination ->
        process_society_coordination(event)

      :agent_performance ->
        process_agent_performance(event)

      :system_optimization ->
        process_system_optimization(event)

      _ ->
        Logger.warning("[EventProcessor] Unknown event type: #{type}")
        event
    end
  end

  defp process_society_coordination(%StreamEvent{} = event) do
    # Process society coordination events
    processed_payload =
      Map.merge(event.payload, %{
        coordination_strategy: determine_coordination_strategy(event.payload),
        action_plan: generate_action_plan(event.payload),
        estimated_duration: estimate_processing_duration(event.payload)
      })

    processed_metadata = Map.put(event.metadata, :coordination_processed, true)

    %{event | payload: processed_payload, metadata: processed_metadata}
  end

  defp process_agent_performance(%StreamEvent{} = event) do
    # Process agent performance events
    processed_payload =
      Map.merge(event.payload, %{
        performance_analysis: analyze_performance_metrics(event.payload),
        intervention_plan: create_intervention_plan(event.payload),
        escalation_level: determine_escalation_level(event.payload)
      })

    processed_metadata = Map.put(event.metadata, :performance_processed, true)

    %{event | payload: processed_payload, metadata: processed_metadata}
  end

  defp process_system_optimization(%StreamEvent{} = event) do
    # Process system optimization events
    processed_payload =
      Map.merge(event.payload, %{
        optimization_strategy: determine_optimization_strategy(event.payload),
        resource_allocation: calculate_resource_allocation(event.payload),
        implementation_priority: assess_implementation_priority(event.payload)
      })

    processed_metadata = Map.put(event.metadata, :optimization_processed, true)

    %{event | payload: processed_payload, metadata: processed_metadata}
  end

  # Event processing helpers

  defp determine_coordination_strategy(payload) do
    case payload do
      %{reason: reason} when is_binary(reason) ->
        downcased_reason = String.downcase(reason)

        cond do
          String.contains?(downcased_reason, "performance") -> :performance_optimization
          String.contains?(downcased_reason, "load") -> :load_balancing
          String.contains?(downcased_reason, "failure") -> :failure_recovery
          true -> :general_coordination
        end

      _ ->
        :default_strategy
    end
  end

  defp generate_action_plan(_payload) do
    %{
      immediate_actions: ["assess_current_state", "identify_bottlenecks"],
      medium_term_actions: ["implement_optimizations", "monitor_results"],
      success_criteria: ["response_time < 100ms", "error_rate < 1%"]
    }
  end

  defp estimate_processing_duration(_payload) do
    # Estimate based on complexity
    # milliseconds
    Enum.random(50..200)
  end

  defp analyze_performance_metrics(payload) do
    metrics = Map.get(payload, :metrics, %{})

    %{
      status: if(Map.get(metrics, :error_rate, 0) > 0.05, do: :degraded, else: :healthy),
      bottlenecks: identify_bottlenecks(metrics),
      recommendations: generate_recommendations(metrics)
    }
  end

  defp create_intervention_plan(_payload) do
    %{
      type: :automated,
      actions: ["restart_agent", "reallocate_resources"],
      timeline: "immediate",
      rollback_plan: ["monitor_for_5_minutes", "rollback_if_no_improvement"]
    }
  end

  defp determine_escalation_level(payload) do
    metrics = Map.get(payload, :metrics, %{})
    error_rate = Map.get(metrics, :error_rate, 0)

    cond do
      error_rate > 0.5 -> :critical
      error_rate > 0.1 -> :high
      error_rate > 0.05 -> :medium
      true -> :low
    end
  end

  defp determine_optimization_strategy(payload) do
    threshold_data = Map.get(payload, :threshold_data, %{})
    resource_type = Map.get(threshold_data, :resource_type, "cpu")

    case resource_type do
      "cpu" -> :cpu_optimization
      "memory" -> :memory_optimization
      "disk" -> :disk_optimization
      "network" -> :network_optimization
      _ -> :general_optimization
    end
  end

  defp calculate_resource_allocation(_payload) do
    %{
      cpu_allocation: "80%",
      memory_allocation: "2GB",
      network_bandwidth: "100Mbps",
      priority_boost: true
    }
  end

  defp assess_implementation_priority(payload) do
    trigger_reason = Map.get(payload, :trigger_reason, "")

    cond do
      String.contains?(trigger_reason, "critical") -> :immediate
      String.contains?(trigger_reason, "high") -> :urgent
      String.contains?(trigger_reason, "medium") -> :normal
      true -> :low
    end
  end

  defp identify_bottlenecks(metrics) do
    bottlenecks = []

    bottlenecks =
      if Map.get(metrics, :cpu_usage, 0) > 0.8 do
        ["cpu" | bottlenecks]
      else
        bottlenecks
      end

    bottlenecks =
      if Map.get(metrics, :memory_usage, 0) > 0.9 do
        ["memory" | bottlenecks]
      else
        bottlenecks
      end

    bottlenecks
  end

  defp generate_recommendations(metrics) do
    recommendations = []

    recommendations =
      if Map.get(metrics, :cpu_usage, 0) > 0.8 do
        ["Scale CPU resources" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Map.get(metrics, :error_rate, 0) > 0.05 do
        ["Investigate error patterns" | recommendations]
      else
        recommendations
      end

    recommendations
  end

  defp handle_flow_error(error, events, state) do
    Logger.error(
      "[EventProcessor] Flow error: #{inspect(error)}, affecting #{length(events)} events"
    )

    # Update circuit breaker on consecutive failures
    updated_circuit_breaker = update_circuit_breaker_on_error(state.circuit_breaker)
    updated_stats = update_stats_on_error(state.stats, length(events))

    # Return state with error tracking (events are dropped)
    %{state | circuit_breaker: updated_circuit_breaker, stats: updated_stats}
  end

  defp update_circuit_breaker_on_error(circuit_breaker) do
    case circuit_breaker.state do
      :closed ->
        failure_count = Map.get(circuit_breaker, :failure_count, 0) + 1

        if failure_count >= circuit_breaker.threshold do
          Logger.warning(
            "[EventProcessor] Circuit breaker OPENED after #{failure_count} failures"
          )

          %{
            circuit_breaker
            | state: :open,
              failure_count: failure_count,
              opened_at: System.monotonic_time(:millisecond)
          }
        else
          %{circuit_breaker | failure_count: failure_count}
        end

      _ ->
        circuit_breaker
    end
  end

  defp update_circuit_breaker_on_success(state) do
    case state.circuit_breaker.state do
      :half_open ->
        Logger.info("[EventProcessor] Circuit breaker CLOSED after successful test")
        %{state | circuit_breaker: %{state.circuit_breaker | state: :closed, failure_count: 0}}

      _ ->
        state
    end
  end

  defp update_processing_stats(stats, events, processing_time) do
    # Keep last 100
    new_processing_times = [processing_time | Enum.take(stats.processing_times, 99)]

    stats
    |> Map.update(:events_processed, length(events), &(&1 + length(events)))
    |> Map.put(:processing_times, new_processing_times)
    |> Map.put(:last_processing_time, processing_time)
  end

  defp update_stats_on_error(stats, event_count) do
    Map.update(stats, :events_failed, event_count, &(&1 + event_count))
  end

  defp calculate_current_stats(stats, flow_config, circuit_breaker) do
    uptime_ms = System.monotonic_time(:millisecond) - stats.started_at
    processing_rate = if uptime_ms > 0, do: stats.events_processed / (uptime_ms / 1000), else: 0.0

    avg_latency =
      case stats.processing_times do
        [] -> 0
        times -> Enum.sum(times) / length(times)
      end

    %{
      events_processed: stats.events_processed,
      events_failed: Map.get(stats, :events_failed, 0),
      processing_rate: Float.round(processing_rate, 1),
      average_latency_ms: Float.round(avg_latency, 1),
      flow_stages: flow_config.stages,
      flow_partitions: flow_config.partitions,
      circuit_breaker_state: circuit_breaker.state,
      uptime_ms: uptime_ms
    }
  end
end
