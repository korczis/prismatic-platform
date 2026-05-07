defmodule PrismaticMycelialNx.Benchmark.PipelineBenchmark do
  @moduledoc """
  Benchee benchmark suite for GenStage pipeline components.

  Measures throughput and latency for:
  - Producer event emission rates
  - Processor processing times per level
  - Consumer consumption rates
  - End-to-end pipeline throughput
  - Backpressure handling efficiency
  - Circuit breaker overhead

  ## Usage

      # Run all pipeline benchmarks
      PrismaticMycelialNx.Benchmark.PipelineBenchmark.run_all()

      # Run specific benchmark
      PrismaticMycelialNx.Benchmark.PipelineBenchmark.run(:producer)
      PrismaticMycelialNx.Benchmark.PipelineBenchmark.run(:flow)

      # Run throughput test
      PrismaticMycelialNx.Benchmark.PipelineBenchmark.throughput_test(events: 10_000)

  ## Benchmark Suites

  - `:producer` - Event production benchmarks
  - `:processor` - Processing stage benchmarks
  - `:consumer` - Consumption benchmarks
  - `:flow` - Flow integration benchmarks
  - `:backpressure` - Backpressure handling benchmarks
  - `:circuit_breaker` - Circuit breaker overhead benchmarks
  - `:e2e` - End-to-end pipeline benchmarks

  ## Metrics Collected

  - Operations per second (IPS)
  - Average latency (microseconds)
  - Standard deviation
  - Memory usage
  - 99th percentile latency
  """

  require Logger

  alias PrismaticMycelialNx.Pipeline.{CircuitBreaker, Consumer, Event, Processor, Producer}
  alias PrismaticMycelialNx.Pipeline.Backpressure.{LoadBalancer, RateLimiter, SpilloverQueue}
  alias PrismaticMycelialNx.Flow.Stage, as: FlowStage
  alias PrismaticMycelialNx.Cache.Store

  @suites [:producer, :processor, :consumer, :flow, :backpressure, :circuit_breaker, :e2e]

  @default_config [
    warmup: 2,
    time: 5,
    memory_time: 2,
    parallel: 1,
    print: [fast_warning: false]
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Runs all pipeline benchmark suites.
  """
  @spec run_all(keyword()) :: {:ok, map()}
  def run_all(opts \\ []) do
    Logger.info("[PipelineBenchmark] Starting comprehensive suite")

    results =
      Enum.reduce(@suites, %{}, fn suite, acc ->
        Logger.info("[PipelineBenchmark] Running #{suite} suite...")
        {:ok, result} = run(suite, opts)
        Map.put(acc, suite, result)
      end)

    Logger.info("[PipelineBenchmark] Complete")
    {:ok, results}
  end

  @doc """
  Runs a specific benchmark suite.
  """
  @spec run(atom(), keyword()) :: {:ok, map()}
  def run(suite, opts \\ []) when suite in @suites do
    config = Keyword.merge(@default_config, opts)

    benchmarks = get_benchmarks(suite)
    results =
      if Code.ensure_loaded?(Benchee) and function_exported?(Benchee, :run, 2) do
        apply(Benchee, :run, [benchmarks, config])
      else
        {:error, :benchee_not_available}
      end

    case results do
      {:error, :benchee_not_available} = error -> error
      benchmark_result -> {:ok, extract_results(benchmark_result)}
    end
  end

  @doc """
  Runs end-to-end throughput test.
  """
  @spec throughput_test(keyword()) :: map()
  def throughput_test(opts \\ []) do
    event_count = Keyword.get(opts, :events, 10_000)
    processor_count = Keyword.get(opts, :processors, 3)

    Logger.info("[ThroughputTest] Starting with #{event_count} events, #{processor_count} processors")

    # Setup pipeline
    {:ok, producer} = Producer.start_link(source: {:manual, []}, max_buffer: event_count)

    processors =
      Enum.reduce(1..processor_count, [], fn i, acc ->
        upstream = if i == 1, do: producer, else: List.last(acc)

        {:ok, proc} =
          Processor.start_link(
            level: Enum.at([:l1, :l2, :l3], rem(i - 1, 3)),
            handler: fn e, c -> {:ok, e, c} end,
            subscribe_to: [upstream],
            max_demand: 1000
          )

        acc ++ [proc]
      end)

    {:ok, consumer} =
      Consumer.start_link(
        handler: fn _e -> :ok end,
        subscribe_to: [List.last(processors)],
        max_demand: 1000
      )

    # Measure throughput
    events = for i <- 1..event_count, do: Event.new(type: :throughput, data: %{i: i})

    start_time = System.monotonic_time(:microsecond)
    :ok = Producer.inject(producer, events)

    # Wait for all events to be consumed
    wait_for_consumption(consumer, event_count, 30_000)

    end_time = System.monotonic_time(:microsecond)
    elapsed_us = end_time - start_time
    elapsed_ms = elapsed_us / 1000

    # Collect stats
    producer_stats = Producer.stats(producer)
    processor_stats = Enum.map(processors, &Processor.stats/1)
    consumer_stats = Consumer.stats(consumer)

    # Cleanup
    GenStage.stop(consumer)
    Enum.each(Enum.reverse(processors), &GenStage.stop/1)
    Producer.stop(producer)

    result = %{
      event_count: event_count,
      elapsed_ms: Float.round(elapsed_ms, 2),
      throughput_eps: Float.round(event_count / (elapsed_ms / 1000), 2),
      latency_per_event_us: Float.round(elapsed_us / event_count, 2),
      producer_stats: producer_stats,
      processor_stats: processor_stats,
      consumer_stats: consumer_stats
    }

    Logger.info("[ThroughputTest] Complete: #{result.throughput_eps} events/sec")
    result
  end

  @doc """
  Returns available benchmark suites.
  """
  @spec suites() :: [atom()]
  def suites, do: @suites

  # ============================================================================
  # Benchmark Definitions
  # ============================================================================

  defp get_benchmarks(:producer) do
    # Setup
    {:ok, producer} = Producer.start_link(source: {:manual, []}, max_buffer: 100_000)

    %{
      "producer_inject_single" => fn ->
        event = Event.new(type: :bench, data: %{x: :rand.uniform()})
        Producer.inject(producer, [event])
      end,
      "producer_inject_batch_10" => fn ->
        events = for i <- 1..10, do: Event.new(type: :bench, data: %{i: i})
        Producer.inject(producer, events)
      end,
      "producer_inject_batch_100" => fn ->
        events = for i <- 1..100, do: Event.new(type: :bench, data: %{i: i})
        Producer.inject(producer, events)
      end,
      "producer_stats" => fn ->
        Producer.stats(producer)
      end
    }
  end

  defp get_benchmarks(:processor) do
    # Setup producers and processors for each level
    {:ok, l1_prod} = Producer.start_link(source: {:manual, []})
    {:ok, l2_prod} = Producer.start_link(source: {:manual, []})
    {:ok, l3_prod} = Producer.start_link(source: {:manual, []})

    {:ok, l1_proc} =
      Processor.start_link(
        level: :l1,
        handler: fn e, c -> {:ok, e, c} end,
        subscribe_to: [l1_prod]
      )

    {:ok, l2_proc} =
      Processor.start_link(
        level: :l2,
        handler: fn e, c -> {:ok, e, c} end,
        subscribe_to: [l2_prod]
      )

    {:ok, l3_proc} =
      Processor.start_link(
        level: :l3,
        handler: fn e, c -> {:ok, Event.merge_metadata(e, %{score: :rand.uniform()}), c} end,
        subscribe_to: [l3_prod]
      )

    # Create consumers to drain events
    {:ok, _c1} = start_drain_consumer(l1_proc)
    {:ok, _c2} = start_drain_consumer(l2_proc)
    {:ok, _c3} = start_drain_consumer(l3_proc)

    %{
      "processor_l1_passthrough" => fn ->
        event = Event.new(type: :bench, data: %{x: 1})
        Producer.inject(l1_prod, [event])
        receive do after 1 -> :ok end
      end,
      "processor_l2_passthrough" => fn ->
        event = Event.new(type: :bench, data: %{x: 1})
        Producer.inject(l2_prod, [event])
        receive do after 1 -> :ok end
      end,
      "processor_l3_with_scoring" => fn ->
        event = Event.new(type: :bench, data: %{x: 1})
        Producer.inject(l3_prod, [event])
        receive do after 1 -> :ok end
      end,
      "processor_stats" => fn ->
        Processor.stats(l1_proc)
      end
    }
  end

  defp get_benchmarks(:consumer) do
    {:ok, producer} = Producer.start_link(source: {:manual, []})

    {:ok, processor} =
      Processor.start_link(
        handler: fn e, c -> {:ok, e, c} end,
        subscribe_to: [producer]
      )

    {:ok, consumer} =
      Consumer.start_link(
        handler: fn _e -> :ok end,
        subscribe_to: [processor]
      )

    %{
      "consumer_single_event" => fn ->
        event = Event.new(type: :bench, data: %{x: 1})
        Producer.inject(producer, [event])
        receive do after 2 -> :ok end
      end,
      "consumer_batch_10" => fn ->
        events = for i <- 1..10, do: Event.new(type: :bench, data: %{i: i})
        Producer.inject(producer, events)
        receive do after 5 -> :ok end
      end,
      "consumer_stats" => fn ->
        Consumer.stats(consumer)
      end
    }
  end

  defp get_benchmarks(:flow) do
    cache_name = :"bench_cache_#{:rand.uniform(1_000_000)}"
    {:ok, _cache} = Store.start_link(name: cache_name)

    small_list = Enum.to_list(1..100)
    medium_list = Enum.to_list(1..1000)
    _large_list = Enum.to_list(1..10_000)

    change_set = MapSet.new(1..50)

    %{
      "flow_map_cached_100" => fn ->
        small_list
        |> Flow.from_enumerable()
        |> FlowStage.map_with_cache(fn x -> x * 2 end, cache: cache_name)
        |> Enum.to_list()
      end,
      "flow_map_cached_1000" => fn ->
        medium_list
        |> Flow.from_enumerable()
        |> FlowStage.map_with_cache(fn x -> x * 2 end, cache: cache_name)
        |> Enum.to_list()
      end,
      "flow_filter_affected_100" => fn ->
        items = for i <- small_list, do: %{id: i, value: i}

        items
        |> Flow.from_enumerable()
        |> FlowStage.filter_affected(change_set: change_set, id_fn: & &1.id)
        |> Enum.to_list()
      end,
      "flow_pipeline_100" => fn ->
        items = for i <- small_list, do: %{id: i, value: i}

        items
        |> Flow.from_enumerable()
        |> FlowStage.filter_affected(change_set: change_set, id_fn: & &1.id)
        |> FlowStage.map_with_cache(fn item -> %{item | value: item.value * 2} end,
          cache: cache_name
        )
        |> Enum.to_list()
      end
    }
  end

  defp get_benchmarks(:backpressure) do
    {:ok, queue} = SpilloverQueue.start_link(max_size: 10_000)
    {:ok, limiter} = RateLimiter.start_link(rate: 10_000, burst: 1000, strategy: :token_bucket)

    workers =
      for _ <- 1..4 do
        {:ok, pid} = Agent.start_link(fn -> 0 end)
        pid
      end

    {:ok, balancer} = LoadBalancer.start_link(workers: workers, strategy: :round_robin)

    %{
      "spillover_enqueue" => fn ->
        SpilloverQueue.enqueue(queue, :item)
      end,
      "spillover_enqueue_dequeue" => fn ->
        SpilloverQueue.enqueue(queue, :item)
        SpilloverQueue.dequeue(queue, 1)
      end,
      "rate_limiter_acquire" => fn ->
        RateLimiter.acquire(limiter)
      end,
      "rate_limiter_check" => fn ->
        RateLimiter.check(limiter)
      end,
      "load_balancer_next_worker" => fn ->
        LoadBalancer.next_worker(balancer)
      end
    }
  end

  defp get_benchmarks(:circuit_breaker) do
    {:ok, _cb_closed} = CircuitBreaker.start_link(name: :bench_cb_closed, threshold: 100)
    {:ok, _cb_open} = CircuitBreaker.start_link(name: :bench_cb_open, threshold: 1)

    # Open the second circuit breaker
    CircuitBreaker.call(:bench_cb_open, fn -> raise "fail" end)

    %{
      "cb_call_closed" => fn ->
        CircuitBreaker.call(:bench_cb_closed, fn -> :ok end)
      end,
      "cb_call_open" => fn ->
        CircuitBreaker.call(:bench_cb_open, fn -> :ok end)
      end,
      "cb_allow_check" => fn ->
        CircuitBreaker.allow?(:bench_cb_closed)
      end,
      "cb_state" => fn ->
        CircuitBreaker.state(:bench_cb_closed)
      end,
      "cb_stats" => fn ->
        CircuitBreaker.stats(:bench_cb_closed)
      end
    }
  end

  defp get_benchmarks(:e2e) do
    %{
      "e2e_100_events" => fn ->
        run_e2e_benchmark(100)
      end,
      "e2e_1000_events" => fn ->
        run_e2e_benchmark(1000)
      end
    }
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp run_e2e_benchmark(count) do
    {:ok, producer} = Producer.start_link(source: {:manual, []})

    {:ok, processor} =
      Processor.start_link(
        handler: fn e, c -> {:ok, e, c} end,
        subscribe_to: [producer]
      )

    {:ok, consumer} =
      Consumer.start_link(
        handler: fn _e -> :ok end,
        subscribe_to: [processor]
      )

    events = for i <- 1..count, do: Event.new(type: :e2e, data: %{i: i})
    Producer.inject(producer, events)

    # Wait for consumption
    wait_for_consumption(consumer, count, 5000)

    # Cleanup
    GenStage.stop(consumer)
    GenStage.stop(processor)
    Producer.stop(producer)
  end

  defp wait_for_consumption(consumer, expected, timeout) do
    deadline = System.monotonic_time(:millisecond) + timeout

    wait_loop(consumer, expected, deadline)
  end

  defp wait_loop(consumer, expected, deadline) do
    stats = Consumer.stats(consumer)

    cond do
      stats.consumed >= expected ->
        :ok

      System.monotonic_time(:millisecond) > deadline ->
        Logger.warning("Timeout waiting for consumption: #{stats.consumed}/#{expected}")
        :timeout

      true ->
        receive do after 10 -> :ok end
        wait_loop(consumer, expected, deadline)
    end
  end

  defp start_drain_consumer(upstream) do
    GenStage.start_link(DrainConsumer, subscribe_to: [upstream])
  end

  defp extract_results(benchee_results) do
    benchee_results.scenarios
    |> Enum.map(fn scenario ->
      {scenario.name,
       %{
         ips: Float.round(scenario.run_time_data.statistics.ips, 2),
         average_us: Float.round(scenario.run_time_data.statistics.average / 1_000, 2),
         std_dev_us: Float.round(scenario.run_time_data.statistics.std_dev / 1_000, 2),
         memory_kb:
           Float.round((scenario.memory_usage_data.statistics.average || 0) / 1_024, 2)
       }}
    end)
    |> Map.new()
  end

  # Drain consumer that just discards events
  defmodule DrainConsumer do
    @moduledoc false
    use GenStage

    @impl true
    def init(opts) do
      {:consumer, %{}, opts}
    end

    @impl true
    def handle_events(_events, _from, state) do
      {:noreply, [], state}
    end
  end
end
