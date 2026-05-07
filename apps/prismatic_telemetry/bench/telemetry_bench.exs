# Prismatic Telemetry Comprehensive Benchmark Suite
#
# 3NL (Three-Nested-Loops) Approach:
# - L1 (Logic): Logical validation of telemetry correctness
# - L2 (Neural): Pattern recognition for performance optimization
# - L3 (Linguistic): Human-readable benchmark reporting
#
# Run with: mix run apps/prismatic_telemetry/bench/telemetry_bench.exs

# =============================================================================
# Helper Modules for Self-Contained Benchmarks
# =============================================================================

defmodule TelemetryBench.Helpers do
  @moduledoc """
  Helper functions for telemetry benchmarks.
  """

  @doc "Generate random event name"
  def random_event_name do
    segments = Enum.random(1..4)
    Enum.map(1..segments, fn _ ->
      [:request, :response, :query, :cache, :job, :api, :web, :worker]
      |> Enum.random()
    end)
  end

  @doc "Generate random measurements"
  def random_measurements do
    %{
      duration: :rand.uniform(10_000),
      count: :rand.uniform(1000),
      value: :rand.uniform() * 100,
      queue_time: :rand.uniform(500),
      decode_time: :rand.uniform(100)
    }
  end

  @doc "Generate random metadata"
  def random_metadata do
    %{
      path: "/api/v1/#{Enum.random(~w(users posts comments orders))}",
      method: Enum.random(~w(GET POST PUT DELETE PATCH)),
      status: Enum.random([200, 201, 400, 404, 500]),
      user_id: Ecto.UUID.generate(),
      request_id: Ecto.UUID.generate(),
      source: Enum.random(~w(web api mobile worker)),
      environment: Enum.random(~w(production staging development))
    }
  end

  @doc "Generate handler function"
  def create_handler(handler_id) do
    fn _event, _measurements, _metadata, _config ->
      # Simulate minimal work
      :ok
    end
  end

  @doc "Generate expensive handler function"
  def create_expensive_handler(handler_id) do
    fn _event, measurements, metadata, _config ->
      # Simulate expensive computation
      _result = Map.merge(measurements, metadata)
      |> Jason.encode!()
      |> byte_size()
      :ok
    end
  end
end

defmodule TelemetryBench.MockMetricsAggregator do
  @moduledoc """
  Mock metrics aggregator for benchmark isolation.
  """

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    {:ok, %{
      counters: %{},
      gauges: %{},
      histograms: %{},
      summaries: %{}
    }}
  end

  def increment(key, value \\ 1) do
    GenServer.cast(__MODULE__, {:increment, key, value})
  end

  def set_gauge(key, value) do
    GenServer.cast(__MODULE__, {:set_gauge, key, value})
  end

  def record_histogram(key, value) do
    GenServer.cast(__MODULE__, {:record_histogram, key, value})
  end

  def record_summary(key, value) do
    GenServer.cast(__MODULE__, {:record_summary, key, value})
  end

  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 5_000)
  end

  def reset do
    GenServer.cast(__MODULE__, :reset)
  end

  def handle_cast({:increment, key, value}, state) do
    counters = Map.update(state.counters, key, value, &(&1 + value))
    {:noreply, %{state | counters: counters}}
  end

  def handle_cast({:set_gauge, key, value}, state) do
    {:noreply, %{state | gauges: Map.put(state.gauges, key, value)}}
  end

  def handle_cast({:record_histogram, key, value}, state) do
    histograms = Map.update(state.histograms, key, [value], &[value | &1])
    {:noreply, %{state | histograms: histograms}}
  end

  def handle_cast({:record_summary, key, value}, state) do
    summaries = Map.update(state.summaries, key, [value], &[value | &1])
    {:noreply, %{state | summaries: summaries}}
  end

  def handle_cast(:reset, _state) do
    {:noreply, %{counters: %{}, gauges: %{}, histograms: %{}, summaries: %{}}}
  end

  def handle_call(:get_metrics, _from, state) do
    {:reply, state, state}
  end
end

defmodule TelemetryBench.SpanContext do
  @moduledoc """
  Mock span context for distributed tracing benchmarks.
  """

  defstruct [:trace_id, :span_id, :parent_span_id, :sampled, :baggage, :start_time, :end_time]

  def new(opts \\ []) do
    %__MODULE__{
      trace_id: Keyword.get(opts, :trace_id, generate_trace_id()),
      span_id: generate_span_id(),
      parent_span_id: Keyword.get(opts, :parent_span_id),
      sampled: Keyword.get(opts, :sampled, true),
      baggage: Keyword.get(opts, :baggage, %{}),
      start_time: System.monotonic_time(:nanosecond),
      end_time: nil
    }
  end

  def finish(span) do
    %{span | end_time: System.monotonic_time(:nanosecond)}
  end

  def child_span(parent) do
    new(trace_id: parent.trace_id, parent_span_id: parent.span_id)
  end

  defp generate_trace_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp generate_span_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end
end

# =============================================================================
# Setup
# =============================================================================

alias TelemetryBench.{Helpers, MockMetricsAggregator, SpanContext}

# Start required processes
{:ok, _pid} = MockMetricsAggregator.start_link()

# Pre-generate test data for consistent benchmarks
small_event = [:prismatic, :request]
medium_event = [:prismatic, :web, :request, :stop]
large_event = [:prismatic, :api, :v2, :users, :create, :completed]

small_measurements = %{duration: 100}
medium_measurements = %{duration: 100, count: 1, queue_time: 50}
large_measurements = Helpers.random_measurements()

small_metadata = %{path: "/api"}
medium_metadata = %{path: "/api/users", status: 200, method: "GET"}
large_metadata = Helpers.random_metadata()

# Pre-generate batch data
batch_100 = Enum.map(1..100, fn _ -> {Helpers.random_event_name(), Helpers.random_measurements(), Helpers.random_metadata()} end)
batch_1000 = Enum.map(1..1000, fn _ -> {Helpers.random_event_name(), Helpers.random_measurements(), Helpers.random_metadata()} end)

# =============================================================================
# Benchmark Suite 1: Event Emission Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 1: Event Emission Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_telemetry/Telemetry.execute/small_event" => fn ->
      :telemetry.execute(small_event, small_measurements, small_metadata)
    end,
    "prismatic_telemetry/Telemetry.execute/medium_event" => fn ->
      :telemetry.execute(medium_event, medium_measurements, medium_metadata)
    end,
    "prismatic_telemetry/Telemetry.execute/large_event" => fn ->
      :telemetry.execute(large_event, large_measurements, large_metadata)
    end,
    "prismatic_telemetry/Telemetry.execute/dynamic_event" => fn ->
      :telemetry.execute(
        Helpers.random_event_name(),
        Helpers.random_measurements(),
        Helpers.random_metadata()
      )
    end,
    "prismatic_telemetry/Telemetry.execute/with_span_context" => fn ->
      span = SpanContext.new()
      :telemetry.execute(small_event, small_measurements, Map.put(small_metadata, :span, span))
    end,
    "prismatic_telemetry/Telemetry.execute/nested_event_chain" => fn ->
      parent_span = SpanContext.new()
      :telemetry.execute([:prismatic, :request, :start], %{system_time: System.system_time()}, %{span: parent_span})
      child_span = SpanContext.child_span(parent_span)
      :telemetry.execute([:prismatic, :db, :query, :start], %{system_time: System.system_time()}, %{span: child_span})
      :telemetry.execute([:prismatic, :db, :query, :stop], %{duration: 50}, %{span: SpanContext.finish(child_span)})
      :telemetry.execute([:prismatic, :request, :stop], %{duration: 100}, %{span: SpanContext.finish(parent_span)})
    end,
    "prismatic_telemetry/Telemetry.execute/high_cardinality_metadata" => fn ->
      metadata = Map.merge(large_metadata, %{
        tags: Enum.map(1..10, fn i -> "tag_#{i}" end),
        headers: Enum.map(1..20, fn i -> {"header_#{i}", "value_#{i}"} end) |> Map.new()
      })
      :telemetry.execute(medium_event, medium_measurements, metadata)
    end,
    "prismatic_telemetry/Telemetry.execute/with_timestamps" => fn ->
      measurements = Map.merge(medium_measurements, %{
        start_time: System.monotonic_time(:nanosecond),
        end_time: System.monotonic_time(:nanosecond)
      })
      :telemetry.execute(medium_event, measurements, medium_metadata)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 2: Metrics Aggregation Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 2: Metrics Aggregation Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_telemetry/MetricsAggregator.increment/simple" => fn ->
      MockMetricsAggregator.increment(:request_count)
    end,
    "prismatic_telemetry/MetricsAggregator.increment/with_value" => fn ->
      MockMetricsAggregator.increment(:request_count, :rand.uniform(100))
    end,
    "prismatic_telemetry/MetricsAggregator.set_gauge/simple" => fn ->
      MockMetricsAggregator.set_gauge(:memory_usage, :rand.uniform(1_000_000))
    end,
    "prismatic_telemetry/MetricsAggregator.record_histogram/simple" => fn ->
      MockMetricsAggregator.record_histogram(:request_duration, :rand.uniform(10_000))
    end,
    "prismatic_telemetry/MetricsAggregator.record_summary/simple" => fn ->
      MockMetricsAggregator.record_summary(:response_size, :rand.uniform(100_000))
    end,
    "prismatic_telemetry/MetricsAggregator.batch/mixed_metrics" => fn ->
      MockMetricsAggregator.increment(:request_count)
      MockMetricsAggregator.set_gauge(:active_connections, :rand.uniform(1000))
      MockMetricsAggregator.record_histogram(:request_duration, :rand.uniform(10_000))
      MockMetricsAggregator.record_summary(:response_size, :rand.uniform(100_000))
    end,
    "prismatic_telemetry/MetricsAggregator.increment/high_frequency" => fn ->
      Enum.each(1..10, fn _ ->
        MockMetricsAggregator.increment(:high_freq_counter)
      end)
    end,
    "prismatic_telemetry/MetricsAggregator.record_histogram/with_labels" => fn ->
      labels = %{method: "GET", status: 200, path: "/api/users"}
      key = {:request_duration, labels}
      MockMetricsAggregator.record_histogram(key, :rand.uniform(10_000))
    end,
    "prismatic_telemetry/MetricsAggregator.get_metrics/all" => fn ->
      MockMetricsAggregator.get_metrics()
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 3: Span/Trace Operations
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 3: Span/Trace Operations")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_telemetry/SpanContext.new/simple" => fn ->
      SpanContext.new()
    end,
    "prismatic_telemetry/SpanContext.child_span/simple" => fn ->
      parent = SpanContext.new()
      SpanContext.child_span(parent)
    end,
    "prismatic_telemetry/SpanContext.finish/simple" => fn ->
      span = SpanContext.new()
      SpanContext.finish(span)
    end,
    "prismatic_telemetry/SpanContext.hierarchy/deep" => fn ->
      root = SpanContext.new()
      child1 = SpanContext.child_span(root)
      child2 = SpanContext.child_span(child1)
      child3 = SpanContext.child_span(child2)
      SpanContext.finish(child3)
      SpanContext.finish(child2)
      SpanContext.finish(child1)
      SpanContext.finish(root)
    end,
    "prismatic_telemetry/SpanContext.new/with_baggage" => fn ->
      SpanContext.new(baggage: %{
        user_id: Ecto.UUID.generate(),
        session_id: Ecto.UUID.generate(),
        request_id: Ecto.UUID.generate()
      })
    end,
    "prismatic_telemetry/SpanContext.hierarchy/parallel_siblings" => fn ->
      parent = SpanContext.new()
      siblings = Enum.map(1..5, fn _ -> SpanContext.child_span(parent) end)
      Enum.each(siblings, &SpanContext.finish/1)
      SpanContext.finish(parent)
    end,
    "prismatic_telemetry/SpanContext.serialize/json" => fn ->
      span = SpanContext.new()
      span
      |> Map.from_struct()
      |> Jason.encode!()
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 4: Handler Attachment and Execution
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 4: Handler Attachment and Execution")
IO.puts(String.duplicate("=", 80))

# Setup handlers for this suite
handler_id_base = "bench_handler_"
handler_events = [[:prismatic, :bench, :event]]

# Attach a simple handler
:telemetry.attach(
  "#{handler_id_base}simple",
  [:prismatic, :bench, :simple],
  fn _event, _measurements, _metadata, _config -> :ok end,
  nil
)

# Attach multiple handlers for fan-out test
Enum.each(1..10, fn i ->
  :telemetry.attach(
    "#{handler_id_base}fanout_#{i}",
    [:prismatic, :bench, :fanout],
    fn _event, _measurements, _metadata, _config -> :ok end,
    nil
  )
end)

Benchee.run(
  %{
    "prismatic_telemetry/Telemetry.attach_detach/simple" => fn ->
      id = "temp_handler_#{:rand.uniform(1_000_000)}"
      :telemetry.attach(id, [:prismatic, :temp], fn _, _, _, _ -> :ok end, nil)
      :telemetry.detach(id)
    end,
    "prismatic_telemetry/Telemetry.execute/single_handler" => fn ->
      :telemetry.execute([:prismatic, :bench, :simple], %{value: 1}, %{})
    end,
    "prismatic_telemetry/Telemetry.execute/multiple_handlers" => fn ->
      :telemetry.execute([:prismatic, :bench, :fanout], %{value: 1}, %{})
    end,
    "prismatic_telemetry/Telemetry.execute/no_handlers" => fn ->
      :telemetry.execute([:prismatic, :no_handlers, :event], %{value: 1}, %{})
    end,
    "prismatic_telemetry/Telemetry.execute/with_computation" => {
      fn ->
        :telemetry.execute([:prismatic, :bench, :compute], %{value: 1}, %{data: large_metadata})
      end,
      before_scenario: fn _ ->
        :telemetry.attach(
          "compute_handler",
          [:prismatic, :bench, :compute],
          fn _event, measurements, metadata, _config ->
            Map.merge(measurements, metadata) |> Jason.encode!()
            :ok
          end,
          nil
        )
      end,
      after_scenario: fn _ ->
        :telemetry.detach("compute_handler")
      end
    },
    "prismatic_telemetry/Telemetry.execute/with_config" => {
      fn ->
        :telemetry.execute([:prismatic, :bench, :config], %{value: 1}, %{})
      end,
      before_scenario: fn _ ->
        :telemetry.attach(
          "config_handler",
          [:prismatic, :bench, :config],
          fn _event, _measurements, _metadata, config ->
            _multiplier = config[:multiplier]
            :ok
          end,
          %{multiplier: 2, prefix: "prismatic"}
        )
      end,
      after_scenario: fn _ ->
        :telemetry.detach("config_handler")
      end
    },
    "prismatic_telemetry/Telemetry.list_handlers/simple" => fn ->
      :telemetry.list_handlers([:prismatic])
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# Cleanup handlers
Enum.each(1..10, fn i ->
  :telemetry.detach("#{handler_id_base}fanout_#{i}")
end)
:telemetry.detach("#{handler_id_base}simple")

# =============================================================================
# Benchmark Suite 5: Batch Event Processing
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 5: Batch Event Processing")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_telemetry/Telemetry.batch/100_sequential" => fn ->
      Enum.each(batch_100, fn {event, measurements, metadata} ->
        :telemetry.execute([:prismatic | event], measurements, metadata)
      end)
    end,
    "prismatic_telemetry/Telemetry.batch/100_parallel" => fn ->
      batch_100
      |> Task.async_stream(fn {event, measurements, metadata} ->
        :telemetry.execute([:prismatic | event], measurements, metadata)
      end, max_concurrency: 10)
      |> Stream.run()
    end,
    "prismatic_telemetry/Telemetry.batch/1000_sequential" => fn ->
      Enum.each(batch_1000, fn {event, measurements, metadata} ->
        :telemetry.execute([:prismatic | event], measurements, metadata)
      end)
    end,
    "prismatic_telemetry/Telemetry.batch/1000_parallel" => fn ->
      batch_1000
      |> Task.async_stream(fn {event, measurements, metadata} ->
        :telemetry.execute([:prismatic | event], measurements, metadata)
      end, max_concurrency: 50)
      |> Stream.run()
    end,
    "prismatic_telemetry/Telemetry.burst/same_event" => fn ->
      Enum.each(1..100, fn _ ->
        :telemetry.execute(small_event, small_measurements, small_metadata)
      end)
    end,
    "prismatic_telemetry/Telemetry.batch/interleaved_events" => fn ->
      events = [
        {[:prismatic, :request, :start], %{system_time: 0}, %{}},
        {[:prismatic, :db, :query], %{duration: 10}, %{}},
        {[:prismatic, :cache, :hit], %{}, %{}},
        {[:prismatic, :request, :stop], %{duration: 100}, %{}}
      ]
      Enum.each(1..25, fn _ ->
        Enum.each(events, fn {event, m, md} ->
          :telemetry.execute(event, m, md)
        end)
      end)
    end,
    "prismatic_telemetry/Telemetry.batch/high_cardinality" => fn ->
      Enum.each(1..100, fn i ->
        :telemetry.execute(
          [:prismatic, :request],
          %{duration: i},
          %{user_id: Ecto.UUID.generate(), path: "/api/users/#{i}"}
        )
      end)
    end
  },
  warmup: 1,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 6: PrismaticTelemetry API Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 6: PrismaticTelemetry API Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_telemetry/PrismaticTelemetry.emit/simple" => fn ->
      PrismaticTelemetry.emit(:request)
    end,
    "prismatic_telemetry/PrismaticTelemetry.emit/with_measurements" => fn ->
      PrismaticTelemetry.emit(:request, %{duration: 100})
    end,
    "prismatic_telemetry/PrismaticTelemetry.emit/with_metadata" => fn ->
      PrismaticTelemetry.emit(:request, %{duration: 100}, %{path: "/api"})
    end,
    "prismatic_telemetry/PrismaticTelemetry.counter/simple" => fn ->
      PrismaticTelemetry.counter(:request_count)
    end,
    "prismatic_telemetry/PrismaticTelemetry.counter/with_value" => fn ->
      PrismaticTelemetry.counter(:request_count, 5)
    end,
    "prismatic_telemetry/PrismaticTelemetry.timing/simple" => fn ->
      PrismaticTelemetry.timing(:request_duration, 150)
    end,
    "prismatic_telemetry/PrismaticTelemetry.gauge/simple" => fn ->
      PrismaticTelemetry.gauge(:memory_usage, 1_000_000)
    end,
    "prismatic_telemetry/PrismaticTelemetry.measure/simple" => fn ->
      PrismaticTelemetry.measure(:computation, fn ->
        Enum.sum(1..100)
      end)
    end,
    "prismatic_telemetry/PrismaticTelemetry.measure/with_metadata" => fn ->
      PrismaticTelemetry.measure(:computation, %{type: :sum}, fn ->
        Enum.sum(1..100)
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 7: Measurement Computation
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 7: Measurement Computation")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_telemetry/System.monotonic_time/nanosecond" => fn ->
      System.monotonic_time(:nanosecond)
    end,
    "prismatic_telemetry/System.monotonic_time/microsecond" => fn ->
      System.monotonic_time(:microsecond)
    end,
    "prismatic_telemetry/System.monotonic_time/millisecond" => fn ->
      System.monotonic_time(:millisecond)
    end,
    "prismatic_telemetry/System.system_time/nanosecond" => fn ->
      System.system_time(:nanosecond)
    end,
    "prismatic_telemetry/Measurement.duration/calculation" => fn ->
      start = System.monotonic_time(:nanosecond)
      _work = Enum.sum(1..10)
      stop = System.monotonic_time(:nanosecond)
      _duration = stop - start
    end,
    "prismatic_telemetry/System.convert_time_unit/ns_to_ms" => fn ->
      time_ns = System.monotonic_time(:nanosecond)
      _ms = System.convert_time_unit(time_ns, :nanosecond, :millisecond)
    end,
    "prismatic_telemetry/DateTime.utc_now/simple" => fn ->
      DateTime.utc_now()
    end,
    "prismatic_telemetry/DateTime.utc_now/with_truncation" => fn ->
      DateTime.utc_now() |> DateTime.truncate(:millisecond)
    end
  },
  warmup: 1,
  time: 3,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 8: Event Filtering and Routing
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 8: Event Filtering and Routing")
IO.puts(String.duplicate("=", 80))

# Setup routing configuration
routing_table = %{
  [:prismatic, :request] => [:handler1, :handler2],
  [:prismatic, :db] => [:handler3],
  [:prismatic, :cache] => [:handler4, :handler5, :handler6],
  [:prismatic, :api] => [:handler7]
}

sampling_rates = %{
  [:prismatic, :request] => 1.0,
  [:prismatic, :debug] => 0.1,
  [:prismatic, :trace] => 0.01
}

Benchee.run(
  %{
    "prismatic_telemetry/Routing.lookup/hit" => fn ->
      Map.get(routing_table, [:prismatic, :request], [])
    end,
    "prismatic_telemetry/Routing.lookup/miss" => fn ->
      Map.get(routing_table, [:prismatic, :unknown], [])
    end,
    "prismatic_telemetry/Routing.prefix_match/simple" => fn ->
      event = [:prismatic, :request, :start]
      prefix = Enum.take(event, 2)
      Map.get(routing_table, prefix, [])
    end,
    "prismatic_telemetry/Sampling.decision/simple" => fn ->
      rate = Map.get(sampling_rates, [:prismatic, :debug], 1.0)
      :rand.uniform() < rate
    end,
    "prismatic_telemetry/Filter.by_metadata/simple" => fn ->
      metadata = large_metadata
      metadata[:status] >= 400
    end,
    "prismatic_telemetry/Filter.by_measurement/simple" => fn ->
      measurements = %{duration: 150, count: 5}
      measurements.duration > 100
    end,
    "prismatic_telemetry/Routing.decision/complex" => fn ->
      event = [:prismatic, :request, :stop]
      measurements = %{duration: 150}
      metadata = %{status: 500, path: "/api/users"}

      handlers = Map.get(routing_table, Enum.take(event, 2), [])
      sample_rate = Map.get(sampling_rates, Enum.take(event, 2), 1.0)
      should_sample = :rand.uniform() < sample_rate
      is_error = metadata[:status] >= 400
      is_slow = measurements[:duration] > 100

      {handlers, should_sample, is_error or is_slow}
    end
  },
  warmup: 1,
  time: 3,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 9: Memory and Allocation Patterns
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 9: Memory and Allocation Patterns")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_telemetry/Map.creation/small" => fn ->
      %{duration: 100}
    end,
    "prismatic_telemetry/Map.creation/medium" => fn ->
      %{duration: 100, count: 1, queue_time: 50, decode_time: 10}
    end,
    "prismatic_telemetry/Map.creation/large" => fn ->
      Helpers.random_measurements()
    end,
    "prismatic_telemetry/Map.merge/small" => fn ->
      Map.merge(%{a: 1}, %{b: 2})
    end,
    "prismatic_telemetry/Map.merge/medium" => fn ->
      Map.merge(medium_measurements, medium_metadata)
    end,
    "prismatic_telemetry/Map.merge/large" => fn ->
      Map.merge(large_measurements, large_metadata)
    end,
    "prismatic_telemetry/List.event_name/creation" => fn ->
      [:prismatic, :request, :stop]
    end,
    "prismatic_telemetry/List.event_name/concatenation" => fn ->
      base = [:prismatic]
      event = [:request, :stop]
      base ++ event
    end,
    "prismatic_telemetry/SpanContext.struct/creation" => fn ->
      %SpanContext{
        trace_id: "abc123",
        span_id: "def456",
        parent_span_id: nil,
        sampled: true,
        baggage: %{},
        start_time: System.monotonic_time(:nanosecond),
        end_time: nil
      }
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 2,
  reduction_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 10: Concurrent Access Patterns
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 10: Concurrent Access Patterns")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_telemetry/Concurrent.emit/2_procs" => fn ->
      Task.async_stream(1..2, fn _ ->
        Enum.each(1..50, fn _ ->
          :telemetry.execute(small_event, small_measurements, small_metadata)
        end)
      end, max_concurrency: 2)
      |> Stream.run()
    end,
    "prismatic_telemetry/Concurrent.emit/4_procs" => fn ->
      Task.async_stream(1..4, fn _ ->
        Enum.each(1..25, fn _ ->
          :telemetry.execute(small_event, small_measurements, small_metadata)
        end)
      end, max_concurrency: 4)
      |> Stream.run()
    end,
    "prismatic_telemetry/Concurrent.emit/8_procs" => fn ->
      Task.async_stream(1..8, fn _ ->
        Enum.each(1..12, fn _ ->
          :telemetry.execute(small_event, small_measurements, small_metadata)
        end)
      end, max_concurrency: 8)
      |> Stream.run()
    end,
    "prismatic_telemetry/Concurrent.emit/mixed_events" => fn ->
      events = [small_event, medium_event, large_event]
      Task.async_stream(1..4, fn _ ->
        Enum.each(1..25, fn _ ->
          event = Enum.random(events)
          :telemetry.execute(event, medium_measurements, medium_metadata)
        end)
      end, max_concurrency: 4)
      |> Stream.run()
    end,
    "prismatic_telemetry/Concurrent.metrics/update" => fn ->
      Task.async_stream(1..4, fn _ ->
        Enum.each(1..25, fn i ->
          MockMetricsAggregator.increment(:concurrent_counter, i)
        end)
      end, max_concurrency: 4)
      |> Stream.run()
    end,
    "prismatic_telemetry/Sequential.emit/baseline_100" => fn ->
      Enum.each(1..100, fn _ ->
        :telemetry.execute(small_event, small_measurements, small_metadata)
      end)
    end,
    "prismatic_telemetry/Concurrent.spawn/emit_collect" => fn ->
      parent = self()
      Enum.each(1..10, fn i ->
        spawn(fn ->
          :telemetry.execute(small_event, %{value: i}, %{})
          send(parent, {:done, i})
        end)
      end)
      Enum.each(1..10, fn _ ->
        receive do
          {:done, _} -> :ok
        end
      end)
    end
  },
  warmup: 1,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Cleanup
# =============================================================================

GenServer.stop(MockMetricsAggregator)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Telemetry Benchmark Suite Complete")
IO.puts(String.duplicate("=", 80))
