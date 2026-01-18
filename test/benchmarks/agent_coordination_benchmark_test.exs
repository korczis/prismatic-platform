defmodule BenchmarkTest.AgentCoordinationBenchmarkTest do
  @moduledoc """
  Performance benchmark tests for multi-agent coordination.

  Validates performance characteristics:
  - Agent orchestration latency
  - Blackboard read/write throughput
  - Cross-domain communication efficiency
  - Concurrent agent coordination

  ## Performance Targets

  | Operation | Target | Threshold |
  |-----------|--------|-----------|
  | Agent selection | <10ms | <20ms |
  | Blackboard write | <5ms | <10ms |
  | Blackboard read | <2ms | <5ms |
  | Cross-domain message | <15ms | <30ms |
  | Concurrent coordination | >100 ops/sec | >50 ops/sec |
  """

  use ExUnit.Case, async: false

  @moduletag :benchmark
  @moduletag timeout: 300_000  # 5 minutes

  # Performance targets
  @agent_selection_target_ms 10
  @blackboard_write_target_ms 5
  @blackboard_read_target_ms 2
  @cross_domain_target_ms 15
  @coordination_throughput_target 100

  @warmup_iterations 10
  @benchmark_iterations 100

  # ============================================================================
  # Test Helpers
  # ============================================================================

  defp create_test_agent(domain \\ :osint, opts \\ []) do
    index = Keyword.get(opts, :index, :rand.uniform(100_000))

    %{
      id: "#{domain}-agent-#{index}",
      domain: domain,
      capabilities: [:search, :analyze, :report],
      status: :available,
      workload: :rand.uniform(100),
      priority: Enum.random([:low, :normal, :high, :critical]),
      metadata: %{
        created_at: DateTime.utc_now(),
        benchmark: true
      }
    }
  end

  defp create_blackboard_entry(key_prefix \\ "test", opts \\ []) do
    index = Keyword.get(opts, :index, :rand.uniform(100_000))

    %{
      key: "#{key_prefix}:#{index}",
      value: %{
        data: String.duplicate("x", 100),
        timestamp: DateTime.utc_now(),
        version: 1
      },
      metadata: %{
        ttl: 3600,
        source: "benchmark"
      }
    }
  end

  defp measure_time(fun) do
    start_time = System.monotonic_time(:microsecond)
    result = fun.()
    end_time = System.monotonic_time(:microsecond)
    duration_us = end_time - start_time
    {result, duration_us}
  end

  defp run_benchmark(name, fun, iterations \\ @benchmark_iterations) do
    # Warmup
    for _ <- 1..@warmup_iterations, do: fun.()

    # Benchmark
    measurements = for _ <- 1..iterations do
      {_result, duration_us} = measure_time(fun)
      duration_us
    end

    sorted = Enum.sort(measurements)

    %{
      name: name,
      iterations: iterations,
      min_us: Enum.min(sorted),
      max_us: Enum.max(sorted),
      avg_us: div(Enum.sum(sorted), iterations),
      median_us: Enum.at(sorted, div(iterations, 2)),
      p95_us: Enum.at(sorted, div(iterations * 95, 100)),
      p99_us: Enum.at(sorted, div(iterations * 99, 100))
    }
  end

  defp format_duration(microseconds) when microseconds < 1_000 do
    "#{microseconds}us"
  end

  defp format_duration(microseconds) when microseconds < 1_000_000 do
    "#{Float.round(microseconds / 1_000, 2)}ms"
  end

  defp format_duration(microseconds) do
    "#{Float.round(microseconds / 1_000_000, 2)}s"
  end

  defp print_benchmark_result(stats) do
    IO.puts("")
    IO.puts("  #{stats.name}")
    IO.puts("    Iterations: #{stats.iterations}")
    IO.puts("    Min: #{format_duration(stats.min_us)}")
    IO.puts("    Avg: #{format_duration(stats.avg_us)}")
    IO.puts("    Median: #{format_duration(stats.median_us)}")
    IO.puts("    P95: #{format_duration(stats.p95_us)}")
    IO.puts("    P99: #{format_duration(stats.p99_us)}")
    IO.puts("    Max: #{format_duration(stats.max_us)}")
  end

  # ============================================================================
  # Mock Agent Selector (for benchmarking)
  # ============================================================================

  defmodule MockAgentSelector do
    @moduledoc """
    Mock agent selector for benchmark testing.
    """

    @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

    def select_agent(agents, criteria) when is_list(agents) do
      # Simulate selection logic
      domain = criteria[:domain] || Enum.random(@domains)
      priority = criteria[:priority] || :normal

      candidates = agents
      |> Enum.filter(&(&1.domain == domain))
      |> Enum.filter(&(&1.status == :available))
      |> Enum.sort_by(&(&1.workload))

      case candidates do
        [best | _] -> {:ok, %{best | selected_for: priority}}
        [] -> {:error, :no_available_agents}
      end
    end

    def select_agents_batch(agents, criteria_list) when is_list(criteria_list) do
      results = Enum.map(criteria_list, fn criteria ->
        select_agent(agents, criteria)
      end)

      successes = Enum.filter(results, &match?({:ok, _}, &1))
      {:ok, successes}
    end
  end

  # ============================================================================
  # Mock Blackboard (for benchmarking)
  # ============================================================================

  defmodule MockBlackboard do
    @moduledoc """
    Mock blackboard for benchmark testing using ETS.
    """

    @table_name :benchmark_blackboard

    def init do
      if :ets.whereis(@table_name) != :undefined do
        :ets.delete(@table_name)
      end

      :ets.new(@table_name, [:set, :public, :named_table, read_concurrency: true, write_concurrency: true])
    end

    def write(key, value) do
      :ets.insert(@table_name, {key, value, DateTime.utc_now()})
      :ok
    end

    def read(key) do
      case :ets.lookup(@table_name, key) do
        [{^key, value, _timestamp}] -> {:ok, value}
        [] -> {:error, :not_found}
      end
    end

    def delete(key) do
      :ets.delete(@table_name, key)
      :ok
    end

    def batch_write(entries) when is_list(entries) do
      objects = Enum.map(entries, fn {key, value} ->
        {key, value, DateTime.utc_now()}
      end)

      :ets.insert(@table_name, objects)
      {:ok, length(entries)}
    end

    def batch_read(keys) when is_list(keys) do
      results = Enum.map(keys, fn key ->
        case read(key) do
          {:ok, value} -> {key, value}
          {:error, _} -> {key, nil}
        end
      end)

      {:ok, results}
    end

    def count do
      :ets.info(@table_name, :size)
    end

    def cleanup do
      :ets.delete_all_objects(@table_name)
    end
  end

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    MockBlackboard.init()
    on_exit(fn -> MockBlackboard.cleanup() end)
    :ok
  end

  # ============================================================================
  # Agent Selection Benchmarks
  # ============================================================================

  describe "agent selection benchmarks" do
    @tag :benchmark
    test "single agent selection latency" do
      agents = Enum.map(1..100, fn i ->
        domain = Enum.at([:osint, :nabla, :catch], rem(i, 3))
        create_test_agent(domain, index: i)
      end)

      stats = run_benchmark("Single Agent Selection", fn ->
        {:ok, _agent} = MockAgentSelector.select_agent(agents, %{
          domain: :osint,
          priority: :high
        })
      end)

      print_benchmark_result(stats)

      target_us = @agent_selection_target_ms * 1_000
      assert stats.p99_us < target_us * 2,
        "P99 latency #{format_duration(stats.p99_us)} exceeds target"
    end

    @tag :benchmark
    test "batch agent selection latency" do
      agents = Enum.map(1..100, fn i ->
        domain = Enum.at([:osint, :nabla, :catch], rem(i, 3))
        create_test_agent(domain, index: i)
      end)

      criteria_list = Enum.map(1..20, fn _ ->
        %{domain: Enum.random([:osint, :nabla, :catch]), priority: :normal}
      end)

      stats = run_benchmark("Batch Agent Selection (20)", fn ->
        {:ok, _results} = MockAgentSelector.select_agents_batch(agents, criteria_list)
      end)

      print_benchmark_result(stats)

      # Batch should be efficient
      per_selection_us = stats.avg_us / 20
      IO.puts("    Per-selection: #{format_duration(round(per_selection_us))}")
    end

    @tag :benchmark
    test "agent selection with large pool" do
      agents = Enum.map(1..1000, fn i ->
        domain = Enum.at([:osint, :nabla, :catch, :societies], rem(i, 4))
        create_test_agent(domain, index: i)
      end)

      stats = run_benchmark("Selection from 1000 Agents", fn ->
        {:ok, _agent} = MockAgentSelector.select_agent(agents, %{
          domain: :osint,
          priority: :critical
        })
      end)

      print_benchmark_result(stats)

      # Should scale reasonably with pool size
      assert stats.p99_us < 50_000,  # 50ms
        "Selection too slow with large pool"
    end
  end

  # ============================================================================
  # Blackboard Operation Benchmarks
  # ============================================================================

  describe "blackboard operation benchmarks" do
    @tag :benchmark
    test "blackboard write latency" do
      stats = run_benchmark("Blackboard Write", fn ->
        entry = create_blackboard_entry("write-test", index: :rand.uniform(100_000))
        :ok = MockBlackboard.write(entry.key, entry.value)
      end)

      print_benchmark_result(stats)

      target_us = @blackboard_write_target_ms * 1_000
      assert stats.p99_us < target_us * 2,
        "P99 latency #{format_duration(stats.p99_us)} exceeds target"
    end

    @tag :benchmark
    test "blackboard read latency" do
      # Pre-populate data
      keys = Enum.map(1..100, fn i ->
        entry = create_blackboard_entry("read-test", index: i)
        MockBlackboard.write(entry.key, entry.value)
        entry.key
      end)

      stats = run_benchmark("Blackboard Read", fn ->
        key = Enum.random(keys)
        {:ok, _value} = MockBlackboard.read(key)
      end)

      print_benchmark_result(stats)

      target_us = @blackboard_read_target_ms * 1_000
      assert stats.p99_us < target_us * 2,
        "P99 latency #{format_duration(stats.p99_us)} exceeds target"
    end

    @tag :benchmark
    test "blackboard batch write latency" do
      stats = run_benchmark("Blackboard Batch Write (50)", fn ->
        entries = Enum.map(1..50, fn i ->
          entry = create_blackboard_entry("batch-write", index: :rand.uniform(100_000) + i)
          {entry.key, entry.value}
        end)

        {:ok, _count} = MockBlackboard.batch_write(entries)
      end, 50)

      print_benchmark_result(stats)

      per_write_us = stats.avg_us / 50
      IO.puts("    Per-write: #{format_duration(round(per_write_us))}")

      # Batch should be more efficient than individual
      assert per_write_us < @blackboard_write_target_ms * 1_000,
        "Batch write per-item too slow"
    end

    @tag :benchmark
    test "blackboard batch read latency" do
      # Pre-populate
      keys = Enum.map(1..100, fn i ->
        entry = create_blackboard_entry("batch-read", index: i)
        MockBlackboard.write(entry.key, entry.value)
        entry.key
      end)

      stats = run_benchmark("Blackboard Batch Read (50)", fn ->
        sample_keys = Enum.take_random(keys, 50)
        {:ok, _results} = MockBlackboard.batch_read(sample_keys)
      end, 50)

      print_benchmark_result(stats)

      per_read_us = stats.avg_us / 50
      IO.puts("    Per-read: #{format_duration(round(per_read_us))}")
    end

    @tag :benchmark
    test "blackboard write throughput" do
      {_result, duration_us} = measure_time(fn ->
        for i <- 1..1000 do
          entry = create_blackboard_entry("throughput-test", index: i)
          MockBlackboard.write(entry.key, entry.value)
        end
      end)

      throughput = 1000 * 1_000_000 / duration_us

      IO.puts("")
      IO.puts("  Blackboard Write Throughput")
      IO.puts("    Operations: 1000")
      IO.puts("    Duration: #{format_duration(duration_us)}")
      IO.puts("    Throughput: #{Float.round(throughput, 0)} ops/sec")

      assert throughput > 10_000,
        "Write throughput #{throughput} too low"
    end
  end

  # ============================================================================
  # Cross-Domain Communication Benchmarks
  # ============================================================================

  describe "cross-domain communication benchmarks" do
    @tag :benchmark
    test "cross-domain message simulation" do
      # Simulate message passing via blackboard
      stats = run_benchmark("Cross-Domain Message", fn ->
        source_domain = Enum.random([:osint, :nabla, :catch])
        target_domain = Enum.random([:societies, :storage, :web])

        message = %{
          id: "msg-#{:rand.uniform(100_000)}",
          source: source_domain,
          target: target_domain,
          payload: %{action: :analyze, data: %{value: 42}},
          timestamp: DateTime.utc_now()
        }

        # Write to blackboard (message queue simulation)
        key = "messages:#{target_domain}:#{message.id}"
        :ok = MockBlackboard.write(key, message)

        # Read acknowledgment (simulation)
        {:ok, _} = MockBlackboard.read(key)
      end)

      print_benchmark_result(stats)

      target_us = @cross_domain_target_ms * 1_000
      assert stats.p99_us < target_us * 2,
        "P99 latency #{format_duration(stats.p99_us)} exceeds target"
    end

    @tag :benchmark
    test "broadcast message to multiple domains" do
      stats = run_benchmark("Broadcast to 6 Domains", fn ->
        domains = [:osint, :nabla, :catch, :societies, :storage, :web]
        message_id = :rand.uniform(100_000)

        message = %{
          id: "broadcast-#{message_id}",
          payload: %{type: :notification, data: "test"},
          timestamp: DateTime.utc_now()
        }

        # Broadcast to all domains
        for domain <- domains do
          key = "messages:#{domain}:#{message.id}"
          MockBlackboard.write(key, message)
        end
      end)

      print_benchmark_result(stats)

      per_domain_us = stats.avg_us / 6
      IO.puts("    Per-domain: #{format_duration(round(per_domain_us))}")
    end
  end

  # ============================================================================
  # Concurrent Coordination Benchmarks
  # ============================================================================

  describe "concurrent coordination benchmarks" do
    @tag :benchmark
    test "concurrent agent coordination" do
      agents = Enum.map(1..100, fn i ->
        domain = Enum.at([:osint, :nabla, :catch], rem(i, 3))
        create_test_agent(domain, index: i)
      end)

      concurrency = 20

      {results, duration_us} = measure_time(fn ->
        tasks = for i <- 1..concurrency do
          Task.async(fn ->
            operations = for j <- 1..50 do
              # Select agent
              {:ok, agent} = MockAgentSelector.select_agent(agents, %{
                domain: Enum.random([:osint, :nabla, :catch]),
                priority: :normal
              })

              # Write coordination state
              key = "coordination:task-#{i}-#{j}"
              MockBlackboard.write(key, %{agent: agent.id, status: :assigned})

              1
            end

            Enum.sum(operations)
          end)
        end

        Task.await_many(tasks, 30_000)
      end)

      total_operations = Enum.sum(results)
      throughput = total_operations * 1_000_000 / duration_us

      IO.puts("")
      IO.puts("  Concurrent Agent Coordination (#{concurrency} tasks)")
      IO.puts("    Total operations: #{total_operations}")
      IO.puts("    Duration: #{format_duration(duration_us)}")
      IO.puts("    Throughput: #{Float.round(throughput, 0)} ops/sec")

      assert throughput > @coordination_throughput_target,
        "Coordination throughput #{throughput} below target #{@coordination_throughput_target}"
    end

    @tag :benchmark
    test "concurrent blackboard access" do
      concurrency = 50

      {results, duration_us} = measure_time(fn ->
        tasks = for i <- 1..concurrency do
          Task.async(fn ->
            for j <- 1..100 do
              key = "concurrent:#{i}:#{j}"

              # Write
              MockBlackboard.write(key, %{task: i, op: j, time: DateTime.utc_now()})

              # Read
              {:ok, _value} = MockBlackboard.read(key)

              1
            end
            |> Enum.sum()
          end)
        end

        Task.await_many(tasks, 60_000)
      end)

      total_operations = Enum.sum(results) * 2  # Writes + reads
      throughput = total_operations * 1_000_000 / duration_us

      IO.puts("")
      IO.puts("  Concurrent Blackboard Access (#{concurrency} tasks)")
      IO.puts("    Total operations: #{total_operations}")
      IO.puts("    Duration: #{format_duration(duration_us)}")
      IO.puts("    Throughput: #{Float.round(throughput, 0)} ops/sec")

      # Should handle high concurrency
      assert throughput > 50_000,
        "Concurrent blackboard throughput too low"
    end
  end

  # ============================================================================
  # Memory Benchmarks
  # ============================================================================

  describe "memory benchmarks" do
    @tag :benchmark
    test "blackboard memory efficiency" do
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:total)

      # Store 1000 entries
      entry_count = 1000
      for i <- 1..entry_count do
        entry = create_blackboard_entry("memory-test", index: i)
        MockBlackboard.write(entry.key, entry.value)
      end

      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      stored_count = MockBlackboard.count()
      memory_increase = final_memory - initial_memory
      memory_per_entry = memory_increase / stored_count

      IO.puts("")
      IO.puts("  Blackboard Memory Efficiency")
      IO.puts("    Entries stored: #{stored_count}")
      IO.puts("    Total memory increase: #{div(memory_increase, 1024)}KB")
      IO.puts("    Memory per entry: #{Float.round(memory_per_entry, 2)} bytes")

      # Should be reasonably efficient
      assert memory_per_entry < 5000,  # 5KB per entry max
        "Memory per entry #{memory_per_entry} bytes too high"
    end
  end

  # ============================================================================
  # Summary Report
  # ============================================================================

  describe "benchmark summary" do
    @tag :benchmark
    test "generate performance report" do
      IO.puts("")
      IO.puts("=" |> String.duplicate(60))
      IO.puts("AGENT COORDINATION BENCHMARK SUMMARY")
      IO.puts("=" |> String.duplicate(60))
      IO.puts("")
      IO.puts("Performance Targets:")
      IO.puts("  - Agent selection: <#{@agent_selection_target_ms}ms (P99)")
      IO.puts("  - Blackboard write: <#{@blackboard_write_target_ms}ms (P99)")
      IO.puts("  - Blackboard read: <#{@blackboard_read_target_ms}ms (P99)")
      IO.puts("  - Cross-domain message: <#{@cross_domain_target_ms}ms (P99)")
      IO.puts("  - Coordination throughput: >#{@coordination_throughput_target} ops/sec")
      IO.puts("")
      IO.puts("=" |> String.duplicate(60))

      assert true
    end
  end
end
