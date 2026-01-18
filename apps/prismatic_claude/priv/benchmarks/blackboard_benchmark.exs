defmodule PrismaticClaude.BlackboardBenchmark do
  @moduledoc """
  Benchee performance benchmarks for PrismaticClaude.Blackboard.

  Measures performance of:
  - Memory recording operations
  - Pattern storage and retrieval
  - Query operations
  - Status and analysis functions
  - Concurrent access patterns

  Run with: mix run apps/prismatic_claude/priv/benchmarks/blackboard_benchmark.exs
  """

  alias PrismaticClaude.Blackboard
  alias PrismaticClaude.TaskContext

  # ===== Setup =====

  IO.puts("=== PrismaticClaude.Blackboard Performance Benchmarks ===\n")

  # Ensure Blackboard is running with fresh state
  # If already started, stop it first to ensure clean ETS tables
  cleanup_tables = [
    :blackboard_hot_memory,
    :blackboard_warm_memory,
    :blackboard_cold_memory,
    :blackboard_patterns,
    :blackboard_stats
  ]

  case Process.whereis(Blackboard) do
    nil ->
      IO.puts("No existing Blackboard process found")
    pid when is_pid(pid) ->
      IO.puts("Stopping existing Blackboard process...")
      GenServer.stop(Blackboard, :normal, 5000)
      Process.sleep(100)
  end

  # Clean up any orphaned tables
  Enum.each(cleanup_tables, fn table ->
    try do
      :ets.delete(table)
    rescue
      ArgumentError -> :ok
    end
  end)

  # Start fresh Blackboard
  {:ok, _pid} = Blackboard.start_link([])
  IO.puts("Blackboard started for benchmarks")

  IO.puts("Preparing benchmark data...\n")

  # Pre-populate with test data for read benchmarks
  for i <- 1..1000 do
    context = %TaskContext{
      uuid: "bench-context-#{i}",
      origin: Enum.random([:cli, :api, :web]),
      purpose: Enum.random([:analysis, :synthesis, :routing]),
      content: "Benchmark content #{i} with some substantial text for realistic testing",
      metadata: %{index: i, priority: Enum.random([:low, :medium, :high])}
    }

    Blackboard.record_nutrient_entry(context)
  end

  for i <- 1..500 do
    Blackboard.record_agent_trace(
      "bench-task-#{i}",
      "agent-#{rem(i, 10)}",
      Enum.random([:init, :process, :complete]),
      :rand.uniform(5000),
      %{iteration: i}
    )
  end

  for i <- 1..200 do
    response = %{
      agent: "agent-#{rem(i, 10)}",
      content: String.duplicate("x", :rand.uniform(1000)),
      latency_ms: :rand.uniform(3000),
      metadata: %{}
    }

    Blackboard.record_response_archive("bench-response-#{i}", response)
  end

  IO.puts("Benchmark data prepared. Running benchmarks...\n")

  # ===== Recording Operation Benchmarks =====

  IO.puts("=== Recording Operation Benchmarks ===\n")

  Benchee.run(
    %{
      "record_nutrient_entry" => fn ->
        context = %TaskContext{
          uuid: "perf-#{:rand.uniform(1_000_000)}",
          origin: :benchmark,
          purpose: :performance,
          content: "Performance benchmark content",
          metadata: %{}
        }

        Blackboard.record_nutrient_entry(context)
      end,
      "record_agent_trace (with metadata)" => fn ->
        Blackboard.record_agent_trace(
          "perf-task-#{:rand.uniform(1_000_000)}",
          "perf-agent",
          :benchmark,
          :rand.uniform(1000),
          %{benchmark: true, tokens: 100}
        )
      end,
      "record_agent_trace (minimal)" => fn ->
        Blackboard.record_agent_trace(
          "perf-task-#{:rand.uniform(1_000_000)}",
          "perf-agent",
          :benchmark,
          100.0
        )
      end,
      "record_response_archive" => fn ->
        response = %{
          agent: "perf-agent",
          content: "Benchmark response content for testing",
          latency_ms: 250,
          metadata: %{}
        }

        Blackboard.record_response_archive(
          "perf-response-#{:rand.uniform(1_000_000)}",
          response,
          0.85
        )
      end,
      "record_evolution_log" => fn ->
        mutations = [%{type: :crossover, gene: "test"}]
        selections = [%{id: "variant-1"}]
        fitness_scores = [0.8, 0.9, 0.7]

        Blackboard.record_evolution_log(
          :rand.uniform(1_000_000),
          mutations,
          selections,
          fitness_scores
        )
      end,
      "record_pattern_emergence" => fn ->
        Blackboard.record_pattern_emergence(
          :benchmark_pattern,
          %{data: "benchmark", value: :rand.uniform(100)},
          0.75
        )
      end,
      "record_system_vitals" => fn ->
        Blackboard.record_system_vitals(%{
          heartbeat_bpm: 72,
          breathing_cycle_ms: 3000,
          temperature: 36.7,
          stress_level: 0.1,
          memory_usage: 0.3
        })
      end
    },
    time: 5,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ],
    print: [fast_warning: false]
  )

  # ===== Query Operation Benchmarks =====

  IO.puts("\n=== Query Operation Benchmarks ===\n")

  Benchee.run(
    %{
      "get_memories (last_hour)" => fn ->
        Blackboard.get_memories(:agent_trace, :last_hour)
      end,
      "get_memories (last_24h)" => fn ->
        Blackboard.get_memories(:agent_trace, :last_24h)
      end,
      "get_memories (all)" => fn ->
        Blackboard.get_memories(:nutrient_entry, :all)
      end,
      "search_patterns (no filter)" => fn ->
        Blackboard.search_patterns(:agent_performance)
      end,
      "search_patterns (with filter)" => fn ->
        Blackboard.search_patterns(:agent_performance, %{agent_id: "agent-1"})
      end,
      "get_memory_status" => fn ->
        Blackboard.get_memory_status()
      end,
      "health_check" => fn ->
        Blackboard.health_check()
      end,
      "get_pattern_analysis" => fn ->
        Blackboard.get_pattern_analysis()
      end,
      "replay_memory_pattern" => fn ->
        Blackboard.replay_memory_pattern(:agent_trace, :last_hour)
      end
    },
    time: 5,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ],
    print: [fast_warning: false]
  )

  # ===== Throughput Benchmarks =====

  IO.puts("\n=== Throughput Benchmarks ===\n")

  Benchee.run(
    %{
      "throughput: 100 agent traces" => fn ->
        for i <- 1..100 do
          Blackboard.record_agent_trace(
            "throughput-#{i}-#{:rand.uniform(1_000_000)}",
            "agent-#{rem(i, 5)}",
            :throughput,
            i * 10.0
          )
        end
      end,
      "throughput: 50 responses" => fn ->
        for i <- 1..50 do
          response = %{
            agent: "throughput-agent",
            content: "Response #{i}",
            latency_ms: i * 10,
            metadata: %{}
          }

          Blackboard.record_response_archive("tp-#{i}-#{:rand.uniform(1_000_000)}", response)
        end
      end,
      "throughput: 20 memory queries" => fn ->
        for _ <- 1..20 do
          Blackboard.get_memories(:agent_trace, :last_hour)
        end
      end,
      "throughput: mixed operations (50)" => fn ->
        for i <- 1..50 do
          case rem(i, 3) do
            0 ->
              Blackboard.record_agent_trace("mixed-#{i}", "agent", :mixed, 100.0)

            1 ->
              Blackboard.get_memories(:agent_trace, :last_hour)

            2 ->
              Blackboard.search_patterns(:agent_performance)
          end
        end
      end
    },
    time: 5,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ],
    print: [fast_warning: false]
  )

  # ===== Concurrent Access Benchmarks =====

  IO.puts("\n=== Concurrent Access Benchmarks ===\n")

  Benchee.run(
    %{
      "concurrent: 10 parallel writes" => fn ->
        tasks =
          for i <- 1..10 do
            Task.async(fn ->
              Blackboard.record_agent_trace(
                "concurrent-#{i}-#{:rand.uniform(1_000_000)}",
                "agent-#{i}",
                :concurrent,
                i * 10.0
              )
            end)
          end

        Task.await_many(tasks)
      end,
      "concurrent: 50 parallel writes" => fn ->
        tasks =
          for i <- 1..50 do
            Task.async(fn ->
              Blackboard.record_agent_trace(
                "concurrent-#{i}-#{:rand.uniform(1_000_000)}",
                "agent-#{rem(i, 10)}",
                :concurrent,
                i * 10.0
              )
            end)
          end

        Task.await_many(tasks)
      end,
      "concurrent: 10 parallel reads" => fn ->
        tasks =
          for _ <- 1..10 do
            Task.async(fn ->
              Blackboard.get_memories(:agent_trace, :last_hour)
            end)
          end

        Task.await_many(tasks)
      end,
      "concurrent: 50 parallel reads" => fn ->
        tasks =
          for _ <- 1..50 do
            Task.async(fn ->
              Blackboard.get_memories(:agent_trace, :last_hour)
            end)
          end

        Task.await_many(tasks)
      end,
      "concurrent: mixed 20 ops" => fn ->
        tasks =
          for i <- 1..20 do
            Task.async(fn ->
              if rem(i, 2) == 0 do
                Blackboard.record_agent_trace("mixed-concurrent-#{i}", "agent", :mixed, 100.0)
              else
                Blackboard.get_memories(:agent_trace, :last_hour)
              end
            end)
          end

        Task.await_many(tasks)
      end
    },
    time: 5,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ],
    print: [fast_warning: false]
  )

  # ===== Data Size Benchmarks =====

  IO.puts("\n=== Data Size Benchmarks ===\n")

  Benchee.run(
    %{
      "data_size: tiny content (10 chars)" => fn ->
        response = %{
          agent: "tiny",
          content: "0123456789",
          latency_ms: 10,
          metadata: %{}
        }

        Blackboard.record_response_archive("tiny-#{:rand.uniform(1_000_000)}", response)
      end,
      "data_size: small content (1 KB)" => fn ->
        response = %{
          agent: "small",
          content: String.duplicate("x", 1_000),
          latency_ms: 50,
          metadata: %{}
        }

        Blackboard.record_response_archive("small-#{:rand.uniform(1_000_000)}", response)
      end,
      "data_size: medium content (10 KB)" => fn ->
        response = %{
          agent: "medium",
          content: String.duplicate("x", 10_000),
          latency_ms: 100,
          metadata: %{}
        }

        Blackboard.record_response_archive("medium-#{:rand.uniform(1_000_000)}", response)
      end,
      "data_size: large content (100 KB)" => fn ->
        response = %{
          agent: "large",
          content: String.duplicate("x", 100_000),
          latency_ms: 500,
          metadata: %{}
        }

        Blackboard.record_response_archive("large-#{:rand.uniform(1_000_000)}", response)
      end,
      "data_size: complex metadata" => fn ->
        response = %{
          agent: "complex",
          content: "Content with complex metadata",
          latency_ms: 100,
          metadata: %{
            nested: %{
              level1: %{
                level2: %{
                  data: Enum.to_list(1..100)
                }
              }
            },
            tags: Enum.map(1..50, &"tag-#{&1}"),
            scores: Enum.map(1..20, fn _ -> :rand.uniform() end)
          }
        }

        Blackboard.record_response_archive("complex-#{:rand.uniform(1_000_000)}", response)
      end
    },
    time: 3,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ],
    print: [fast_warning: false]
  )

  # ===== Pattern Analysis Benchmarks =====

  IO.puts("\n=== Pattern Analysis Benchmarks ===\n")

  # First, populate more patterns for realistic analysis
  for i <- 1..100 do
    context = %TaskContext{
      uuid: "pattern-bench-#{i}",
      origin: :benchmark,
      purpose: :pattern_test,
      content: "Pattern benchmark",
      metadata: %{}
    }

    routing_plan = %{
      strategy: Enum.random([:sequential, :parallel, :hybrid]),
      agents: ["agent-1", "agent-2"],
      entropy: :rand.uniform(),
      estimated_duration: 1000,
      metadata: %{system_load: :rand.uniform()}
    }

    Blackboard.record_routing_decision(context, routing_plan)
  end

  Benchee.run(
    %{
      "analyze: routing patterns" => fn ->
        Blackboard.search_patterns(:routing_strategy)
      end,
      "analyze: agent performance" => fn ->
        Blackboard.search_patterns(:agent_performance)
      end,
      "analyze: response quality" => fn ->
        Blackboard.search_patterns(:response_quality)
      end,
      "analyze: full pattern analysis" => fn ->
        Blackboard.get_pattern_analysis()
      end,
      "analyze: replay with insights" => fn ->
        Blackboard.replay_memory_pattern(:agent_trace, :last_24h)
      end
    },
    time: 5,
    memory_time: 2,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ],
    print: [fast_warning: false]
  )

  IO.puts("\n✅ All benchmarks completed!")
  IO.puts("Final memory status:")
  status = Blackboard.get_memory_status()

  IO.puts("""

  Memory Distribution:
    Hot:      #{status.memory_distribution.hot}
    Warm:     #{status.memory_distribution.warm}
    Cold:     #{status.memory_distribution.cold}
    Patterns: #{status.memory_distribution.patterns}
    Total:    #{status.memory_distribution.total}

  Lifecycle:
    Total Entries: #{status.lifecycle.total_entries_processed}
    Breathing Cycles: #{status.lifecycle.breathing_cycles_completed}
    Memory Health: #{Float.round(status.lifecycle.memory_health, 3)}

  Utilization:
    Memory Usage: #{Float.round(status.utilization.memory_usage_mb, 2)} MB
    Storage Efficiency: #{Float.round(status.utilization.storage_efficiency, 3)}
    Pattern Density: #{Float.round(status.utilization.pattern_density, 3)}
  """)
end
