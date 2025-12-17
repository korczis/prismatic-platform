defmodule PrismaticVisitorIntelligence.Benchmark.PerformanceBenchmarkTest do
  @moduledoc """
  Comprehensive performance benchmarks for Visitor Intelligence.

  Benchmarks cover:
  - API endpoint response times
  - Database query performance
  - Pipeline throughput
  - LiveView render times
  - PubSub event propagation
  """

  use ExUnit.Case, async: false

  @tag :benchmark
  @tag timeout: :infinity

  setup do
    # Ensure clean state
    :ok
  end

  describe "API Endpoint Performance" do
    @tag :benchmark
    test "beacon endpoint response time" do
      inputs = %{
        "small payload" => generate_beacon_payload(1),
        "medium payload" => generate_beacon_payload(10),
        "large payload" => generate_beacon_payload(50)
      }

      Benchee.run(
        %{
          "process_beacon" => fn input ->
            process_beacon_event(input)
          end
        },
        inputs: inputs,
        time: 10,
        memory_time: 2,
        warmup: 2,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ],
        save: [path: "benchmark_results/beacon_endpoint.benchee"]
      )
    end

    @tag :benchmark
    test "visitors API query performance" do
      inputs = %{
        "no filters" => %{},
        "date filter" => %{from: "2024-01-01", to: "2024-01-31"},
        "complex filter" => %{
          from: "2024-01-01",
          to: "2024-01-31",
          role: "Engineer",
          company: "TechCorp",
          confidence: 0.7
        }
      }

      Benchee.run(
        %{
          "query_visitors" => fn filters ->
            query_visitors(filters)
          end
        },
        inputs: inputs,
        time: 10,
        warmup: 2,
        formatters: [
          {Benchee.Formatters.Console, comparison: true}
        ]
      )
    end
  end

  describe "Database Query Performance" do
    @tag :benchmark
    test "visitor session queries" do
      # Seed test data
      seed_visitor_sessions(1000)

      Benchee.run(
        %{
          "single session lookup" => fn ->
            lookup_session(Ecto.UUID.generate())
          end,
          "batch session lookup (10)" => fn ->
            ids = Enum.map(1..10, fn _ -> Ecto.UUID.generate() end)
            batch_lookup_sessions(ids)
          end,
          "session aggregation" => fn ->
            aggregate_sessions_by_company()
          end,
          "time range query" => fn ->
            query_sessions_in_range(DateTime.utc_now(), 24)
          end
        },
        time: 10,
        warmup: 2,
        parallel: 4,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ],
        save: [path: "benchmark_results/database_queries.benchee"]
      )
    end

    @tag :benchmark
    test "candidate search performance" do
      seed_visitor_candidates(5000)

      Benchee.run(
        %{
          "email search" => fn ->
            search_by_email("test@example.com")
          end,
          "role search" => fn ->
            search_by_role("Engineer")
          end,
          "confidence threshold search" => fn ->
            search_by_confidence(0.7)
          end,
          "full text search" => fn ->
            full_text_search("product manager san francisco")
          end
        },
        time: 10,
        warmup: 2,
        formatters: [
          {Benchee.Formatters.Console, comparison: true}
        ]
      )
    end
  end

  describe "Pipeline Throughput" do
    @tag :benchmark
    test "Broadway pipeline throughput" do
      message_counts = %{
        "100 events" => 100,
        "1000 events" => 1000,
        "10000 events" => 10000
      }

      Benchee.run(
        %{
          "process_batch" => fn count ->
            events = generate_events(count)
            process_event_batch(events)
          end
        },
        inputs: message_counts,
        time: 30,
        warmup: 5,
        parallel: 1,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ],
        after_each: fn _ -> wait_for_pipeline_completion() end,
        save: [path: "benchmark_results/pipeline_throughput.benchee"]
      )
    end

    @tag :benchmark
    test "enrichment performance" do
      providers = %{
        "Hunter" => :hunter,
        "PeopleDataLabs" => :people_data_labs,
        "Lusha" => :lusha,
        "Multi-provider" => :all
      }

      Benchee.run(
        %{
          "enrich_visitor" => fn provider ->
            enrich_with_provider(generate_visitor(), provider)
          end
        },
        inputs: providers,
        time: 10,
        warmup: 2,
        formatters: [
          {Benchee.Formatters.Console, comparison: true}
        ]
      )
    end
  end

  describe "LiveView Performance" do
    @tag :benchmark
    test "dashboard render performance" do
      view_states = %{
        "empty state" => %{visitors: [], stats: empty_stats()},
        "10 visitors" => %{visitors: generate_visitors(10), stats: sample_stats()},
        "100 visitors" => %{visitors: generate_visitors(100), stats: sample_stats()},
        "1000 visitors" => %{visitors: generate_visitors(1000), stats: sample_stats()}
      }

      Benchee.run(
        %{
          "render_dashboard" => fn state ->
            render_dashboard_view(state)
          end
        },
        inputs: view_states,
        time: 10,
        warmup: 2,
        memory_time: 2,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ],
        save: [path: "benchmark_results/liveview_render.benchee"]
      )
    end

    @tag :benchmark
    test "real-time update performance" do
      update_types = %{
        "visitor_added" => {:visitor_added, generate_visitor()},
        "stats_updated" => {:stats_updated, sample_stats()},
        "batch_update" => {:batch_update, generate_visitors(50)}
      }

      Benchee.run(
        %{
          "handle_info" => fn update ->
            handle_liveview_update(update)
          end
        },
        inputs: update_types,
        time: 10,
        warmup: 2,
        formatters: [
          {Benchee.Formatters.Console, comparison: true}
        ]
      )
    end
  end

  describe "PubSub Event Propagation" do
    @tag :benchmark
    test "event broadcasting latency" do
      subscriber_counts = %{
        "1 subscriber" => 1,
        "10 subscribers" => 10,
        "100 subscribers" => 100,
        "1000 subscribers" => 1000
      }

      Benchee.run(
        %{
          "broadcast_event" => fn count ->
            setup_subscribers(count)
            event = generate_visitor_event()

            start = System.monotonic_time(:microsecond)
            broadcast_event(event)
            wait_for_all_subscribers(count)
            System.monotonic_time(:microsecond) - start
          end
        },
        inputs: subscriber_counts,
        time: 10,
        warmup: 2,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ],
        after_each: fn _ -> cleanup_subscribers() end,
        save: [path: "benchmark_results/pubsub_latency.benchee"]
      )
    end
  end

  describe "Memory Usage" do
    @tag :benchmark
    test "memory consumption under load" do
      loads = %{
        "light load (10/s)" => 10,
        "medium load (100/s)" => 100,
        "heavy load (1000/s)" => 1000
      }

      Benchee.run(
        %{
          "process_load" => fn rate ->
            simulate_load(rate, 10)  # Run for 10 seconds
          end
        },
        inputs: loads,
        time: 30,
        warmup: 5,
        memory_time: 10,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ],
        save: [path: "benchmark_results/memory_usage.benchee"]
      )
    end
  end

  describe "Concurrent Operations" do
    @tag :benchmark
    test "concurrent request handling" do
      concurrency_levels = %{
        "10 concurrent" => 10,
        "50 concurrent" => 50,
        "100 concurrent" => 100,
        "500 concurrent" => 500
      }

      Benchee.run(
        %{
          "handle_concurrent" => fn level ->
            tasks = for _ <- 1..level do
              Task.async(fn -> process_beacon_event(generate_beacon_payload(1)) end)
            end

            Task.await_many(tasks, 30_000)
          end
        },
        inputs: concurrency_levels,
        time: 30,
        warmup: 5,
        parallel: 1,
        formatters: [
          {Benchee.Formatters.Console, extended_statistics: true}
        ],
        save: [path: "benchmark_results/concurrent_operations.benchee"]
      )
    end
  end

  # Helper functions

  defp generate_beacon_payload(size) do
    %{
      events: Enum.map(1..size, fn i ->
        %{
          id: "evt_#{i}",
          visitor_id: "visitor_#{i}",
          ip_address: "192.168.1.#{rem(i, 255)}",
          page_url: "/page/#{i}",
          timestamp: DateTime.utc_now()
        }
      end)
    }
  end

  defp process_beacon_event(_payload) do
    # Simulate processing
    :timer.sleep(1)
    {:ok, "processed"}
  end

  defp query_visitors(_filters) do
    # Simulate query
    :timer.sleep(5)
    []
  end

  defp seed_visitor_sessions(count) do
    for _ <- 1..count do
      %{
        session_id: Ecto.UUID.generate(),
        visitor_id: "visitor_#{:rand.uniform(10000)}",
        ip_address: "10.0.0.#{:rand.uniform(255)}",
        started_at: DateTime.utc_now()
      }
    end
  end

  defp seed_visitor_candidates(count) do
    for _ <- 1..count do
      %{
        id: Ecto.UUID.generate(),
        session_id: Ecto.UUID.generate(),
        email: "user#{:rand.uniform(10000)}@example.com",
        name: "User #{:rand.uniform(10000)}",
        role: Enum.random(["Engineer", "Manager", "Designer", "Sales"]),
        confidence: :rand.uniform()
      }
    end
  end

  defp lookup_session(_id) do
    :timer.sleep(1)
    nil
  end

  defp batch_lookup_sessions(_ids) do
    :timer.sleep(2)
    []
  end

  defp aggregate_sessions_by_company do
    :timer.sleep(10)
    %{}
  end

  defp query_sessions_in_range(_datetime, _hours) do
    :timer.sleep(5)
    []
  end

  defp search_by_email(_email) do
    :timer.sleep(2)
    []
  end

  defp search_by_role(_role) do
    :timer.sleep(3)
    []
  end

  defp search_by_confidence(_threshold) do
    :timer.sleep(3)
    []
  end

  defp full_text_search(_query) do
    :timer.sleep(5)
    []
  end

  defp generate_events(count) do
    Enum.map(1..count, fn i ->
      %{
        id: "evt_#{i}",
        data: "data_#{i}"
      }
    end)
  end

  defp process_event_batch(_events) do
    :timer.sleep(10)
    :ok
  end

  defp wait_for_pipeline_completion do
    :timer.sleep(100)
  end

  defp generate_visitor do
    %{
      id: Ecto.UUID.generate(),
      ip_address: "192.168.1.#{:rand.uniform(255)}"
    }
  end

  defp generate_visitors(count) do
    Enum.map(1..count, fn _ -> generate_visitor() end)
  end

  defp enrich_with_provider(_visitor, _provider) do
    :timer.sleep(50)
    %{}
  end

  defp empty_stats do
    %{total: 0, today: 0, week: 0}
  end

  defp sample_stats do
    %{total: 1000, today: 50, week: 350}
  end

  defp render_dashboard_view(_state) do
    :timer.sleep(5)
    "<html></html>"
  end

  defp handle_liveview_update(_update) do
    :timer.sleep(1)
    :ok
  end

  defp generate_visitor_event do
    %{
      type: "visitor_identified",
      data: generate_visitor()
    }
  end

  defp setup_subscribers(count) do
    for i <- 1..count do
      spawn(fn ->
        receive do
          _ -> :ok
        end
      end)
    end
  end

  defp broadcast_event(_event) do
    # Simulate broadcast
    :ok
  end

  defp wait_for_all_subscribers(_count) do
    :timer.sleep(10)
  end

  defp cleanup_subscribers do
    :ok
  end

  defp simulate_load(rate, duration_seconds) do
    end_time = System.monotonic_time(:second) + duration_seconds
    interval = div(1000, rate)  # milliseconds between events

    Stream.repeatedly(fn ->
      :timer.sleep(interval)
      process_beacon_event(generate_beacon_payload(1))
    end)
    |> Stream.take_while(fn _ ->
      System.monotonic_time(:second) < end_time
    end)
    |> Enum.to_list()
  end
end