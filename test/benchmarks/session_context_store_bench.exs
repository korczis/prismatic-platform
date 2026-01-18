defmodule Prismatic.SessionContext.StoreBenchmarks do
  @moduledoc """
  Performance benchmarks for SessionContext.Store dual-storage strategy.

  Validates performance targets:
  - ETS reads: <1ms (hot path)
  - ETS writes: <5ms
  - PostgreSQL writes: <10ms (cold path)
  - Concurrent operations: 1000+ ops/sec sustained throughput
  """

  use ExUnit.Case, async: false

  alias Prismatic.SessionContext
  alias Prismatic.SessionContext.Store

  @moduletag :benchmark
  @moduletag :performance

  # Benchmark configuration
  @benchmark_iterations 5
  @warmup_iterations 2
  @small_dataset 100
  @medium_dataset 1_000
  @large_dataset 10_000

  setup_all do
    Application.ensure_all_started(:prismatic)
    :ok
  end

  setup do
    # Start Store GenServer
    start_supervised!(Store)

    # Clean environment for each benchmark
    Store.clear_cache()
    clean_database()

    on_exit(fn ->
      Store.clear_cache()
      clean_database()
    end)

    :ok
  end

  describe "ETS cache performance (hot path)" do
    test "ETS read latency < 1ms (P99)" do
      IO.puts("\n=== ETS Read Latency Benchmark ===")

      # Pre-populate cache with test data
      contexts = generate_test_contexts(@medium_dataset, "ets-read-bench")
      Enum.each(contexts, &Store.save_session/1)

      # Warmup
      for _ <- 1..@warmup_iterations do
        Enum.each(contexts, fn ctx -> Store.load_session(ctx.id) end)
      end

      # Benchmark: Measure individual read latencies
      read_latencies = for ctx <- Enum.take(contexts, 1000) do
        {duration_us, {:ok, _}} = :timer.tc(fn ->
          Store.load_session(ctx.id)
        end)

        duration_us / 1000  # Convert to milliseconds
      end

      # Calculate percentiles
      sorted_latencies = Enum.sort(read_latencies)
      p50 = percentile(sorted_latencies, 50)
      p95 = percentile(sorted_latencies, 95)
      p99 = percentile(sorted_latencies, 99)
      avg = Enum.sum(read_latencies) / length(read_latencies)

      IO.puts("  Read Latency Percentiles:")
      IO.puts("    P50: #{Float.round(p50, 3)}ms")
      IO.puts("    P95: #{Float.round(p95, 3)}ms")
      IO.puts("    P99: #{Float.round(p99, 3)}ms")
      IO.puts("    Avg: #{Float.round(avg, 3)}ms")

      # Verify ETS read target: P99 < 1ms
      assert p99 < 1.0, "ETS read P99 latency (#{p99}ms) exceeds 1ms target"
      assert avg < 0.5, "ETS read average latency (#{avg}ms) exceeds 0.5ms target"
    end

    test "ETS write latency < 5ms (P99)" do
      IO.puts("\n=== ETS Write Latency Benchmark ===")

      # Benchmark: Measure individual write latencies
      write_latencies = for i <- 1..1000 do
        ctx_attrs = %{
          investigation_type: :email,
          identifier: "write-bench-#{i}@example.com",
          status: :created,
          tags: ["benchmark"]
        }

        {duration_us, {:ok, _}} = :timer.tc(fn ->
          Store.save_session(ctx_attrs)
        end)

        duration_us / 1000  # Convert to milliseconds
      end

      # Calculate percentiles
      sorted_latencies = Enum.sort(write_latencies)
      p50 = percentile(sorted_latencies, 50)
      p95 = percentile(sorted_latencies, 95)
      p99 = percentile(sorted_latencies, 99)
      avg = Enum.sum(write_latencies) / length(write_latencies)

      IO.puts("  Write Latency Percentiles:")
      IO.puts("    P50: #{Float.round(p50, 3)}ms")
      IO.puts("    P95: #{Float.round(p95, 3)}ms")
      IO.puts("    P99: #{Float.round(p99, 3)}ms")
      IO.puts("    Avg: #{Float.round(avg, 3)}ms")

      # Verify ETS+PostgreSQL write target: P99 < 10ms (includes DB write)
      assert p99 < 10.0, "Write P99 latency (#{p99}ms) exceeds 10ms target"
      assert avg < 5.0, "Write average latency (#{avg}ms) exceeds 5ms target"
    end

    test "cache hit rate > 95% under realistic load" do
      IO.puts("\n=== Cache Hit Rate Benchmark ===")

      # Simulate realistic workload: 80% reads, 20% writes
      total_operations = 5000
      read_percentage = 0.8

      # Pre-populate with base dataset
      base_contexts = generate_test_contexts(500, "cache-hit-bench")
      Enum.each(base_contexts, &Store.save_session/1)

      # Clear cache stats
      Store.clear_cache()
      Enum.each(base_contexts, &Store.save_session/1)

      # Run mixed workload
      operations = generate_mixed_workload(total_operations, read_percentage, base_contexts)

      Enum.each(operations, fn
        {:read, ctx_id} -> Store.load_session(ctx_id)
        {:write, ctx} -> Store.save_session(ctx)
        {:patch, ctx_id, updates} -> Store.patch_session(ctx_id, updates)
      end)

      # Check cache stats
      {:ok, stats} = Store.get_stats()

      IO.puts("  Cache Statistics:")
      IO.puts("    Total Hits: #{stats.cache_hits}")
      IO.puts("    Total Misses: #{stats.cache_misses}")
      IO.puts("    Hit Rate: #{stats.hit_rate}%")
      IO.puts("    Cache Size: #{stats.cache_size}")

      # Verify cache hit rate > 95% for realistic workload
      assert stats.hit_rate > 95.0, "Cache hit rate (#{stats.hit_rate}%) below 95% target"
    end
  end

  describe "throughput benchmarks" do
    test "sustained read throughput > 10,000 ops/sec" do
      IO.puts("\n=== Read Throughput Benchmark ===")

      # Pre-populate cache
      contexts = generate_test_contexts(@large_dataset, "read-throughput")
      Enum.each(contexts, &Store.save_session/1)

      # Warmup
      for _ <- 1..@warmup_iterations do
        Enum.each(Enum.take(contexts, 1000), fn ctx -> Store.load_session(ctx.id) end)
      end

      # Benchmark sustained read throughput
      throughput_samples = for iteration <- 1..@benchmark_iterations do
        sample_size = 10_000
        sample_contexts = Enum.take(Enum.shuffle(contexts), sample_size)

        {duration_ms, _results} = :timer.tc(fn ->
          Enum.each(sample_contexts, fn ctx ->
            Store.load_session(ctx.id)
          end)
        end, :millisecond)

        ops_per_sec = sample_size / (duration_ms / 1000)
        IO.puts("  Iteration #{iteration}: #{Float.round(ops_per_sec, 2)} ops/sec")
        ops_per_sec
      end

      avg_throughput = Enum.sum(throughput_samples) / length(throughput_samples)
      min_throughput = Enum.min(throughput_samples)

      IO.puts("  Average Throughput: #{Float.round(avg_throughput, 2)} ops/sec")
      IO.puts("  Minimum Throughput: #{Float.round(min_throughput, 2)} ops/sec")

      # Verify sustained throughput > 10,000 ops/sec
      assert avg_throughput > 10_000, "Average read throughput (#{avg_throughput}) below 10K ops/sec"
      assert min_throughput > 8_000, "Minimum read throughput (#{min_throughput}) below 8K ops/sec"
    end

    test "sustained write throughput > 1,000 ops/sec" do
      IO.puts("\n=== Write Throughput Benchmark ===")

      throughput_samples = for iteration <- 1..@benchmark_iterations do
        sample_size = 1000

        {duration_ms, _results} = :timer.tc(fn ->
          for i <- 1..sample_size do
            attrs = %{
              investigation_type: :email,
              identifier: "write-throughput-#{iteration}-#{i}@example.com",
              status: :created,
              tags: ["throughput-bench"]
            }
            Store.save_session(attrs)
          end
        end, :millisecond)

        ops_per_sec = sample_size / (duration_ms / 1000)
        IO.puts("  Iteration #{iteration}: #{Float.round(ops_per_sec, 2)} ops/sec")

        # Cleanup for next iteration
        clean_database()

        ops_per_sec
      end

      avg_throughput = Enum.sum(throughput_samples) / length(throughput_samples)
      min_throughput = Enum.min(throughput_samples)

      IO.puts("  Average Throughput: #{Float.round(avg_throughput, 2)} ops/sec")
      IO.puts("  Minimum Throughput: #{Float.round(min_throughput, 2)} ops/sec")

      # Verify sustained throughput > 1,000 ops/sec (includes DB writes)
      assert avg_throughput > 1_000, "Average write throughput (#{avg_throughput}) below 1K ops/sec"
      assert min_throughput > 800, "Minimum write throughput (#{min_throughput}) below 800 ops/sec"
    end

    test "patch operation throughput > 2,000 ops/sec" do
      IO.puts("\n=== Patch Throughput Benchmark ===")

      # Pre-create contexts for patching
      contexts = generate_test_contexts(1000, "patch-throughput")
      Enum.each(contexts, &Store.save_session/1)

      throughput_samples = for iteration <- 1..@benchmark_iterations do
        {duration_ms, _results} = :timer.tc(fn ->
          Enum.each(contexts, fn ctx ->
            Store.patch_session(ctx.id, %{
              progress_percentage: :rand.uniform(100),
              current_phase: "detection_phase_#{iteration}",
              metadata: %{"iteration" => iteration}
            })
          end)
        end, :millisecond)

        ops_per_sec = length(contexts) / (duration_ms / 1000)
        IO.puts("  Iteration #{iteration}: #{Float.round(ops_per_sec, 2)} ops/sec")
        ops_per_sec
      end

      avg_throughput = Enum.sum(throughput_samples) / length(throughput_samples)

      IO.puts("  Average Throughput: #{Float.round(avg_throughput, 2)} ops/sec")

      # Verify patch throughput > 2,000 ops/sec
      assert avg_throughput > 2_000, "Average patch throughput (#{avg_throughput}) below 2K ops/sec"
    end
  end

  describe "concurrent access benchmarks" do
    test "concurrent reads maintain performance" do
      IO.puts("\n=== Concurrent Read Performance ===")

      # Pre-populate cache
      contexts = generate_test_contexts(1000, "concurrent-read")
      Enum.each(contexts, &Store.save_session/1)

      concurrency_levels = [1, 4, 8, 16, 32]

      results = for concurrency <- concurrency_levels do
        tasks_per_level = 1000

        {duration_ms, _} = :timer.tc(fn ->
          1..concurrency
          |> Task.async_stream(fn _ ->
            for _ <- 1..div(tasks_per_level, concurrency) do
              ctx = Enum.random(contexts)
              Store.load_session(ctx.id)
            end
          end, max_concurrency: concurrency, timeout: 30_000)
          |> Enum.to_list()
        end, :millisecond)

        throughput = tasks_per_level / (duration_ms / 1000)

        IO.puts("  Concurrency #{concurrency}: #{Float.round(throughput, 2)} ops/sec")

        {concurrency, throughput}
      end

      # Verify scaling: 16x concurrency should achieve >8x throughput of 1x
      baseline_throughput = results |> Enum.find(fn {c, _} -> c == 1 end) |> elem(1)
      high_concurrency_throughput = results |> Enum.find(fn {c, _} -> c == 16 end) |> elem(1)

      scaling_factor = high_concurrency_throughput / baseline_throughput

      IO.puts("  Scaling Factor (16x concurrency): #{Float.round(scaling_factor, 2)}x")

      assert scaling_factor > 8.0, "Concurrent scaling (#{scaling_factor}x) below 8x target"
    end

    test "concurrent writes with ETS+PostgreSQL consistency" do
      IO.puts("\n=== Concurrent Write Consistency ===")

      concurrency = 10
      writes_per_worker = 100

      {duration_ms, task_results} = :timer.tc(fn ->
        1..concurrency
        |> Task.async_stream(fn worker_id ->
          for i <- 1..writes_per_worker do
            attrs = %{
              investigation_type: :email,
              identifier: "concurrent-#{worker_id}-#{i}@example.com",
              status: :created,
              tags: ["worker-#{worker_id}"]
            }

            {:ok, ctx} = Store.save_session(attrs)
            ctx.id
          end
        end, max_concurrency: concurrency, timeout: 60_000)
        |> Enum.to_list()
      end, :millisecond)

      # Collect all created IDs
      all_ids = task_results
                |> Enum.map(fn {:ok, ids} -> ids end)
                |> List.flatten()

      total_writes = concurrency * writes_per_worker
      throughput = total_writes / (duration_ms / 1000)

      IO.puts("  Total Writes: #{total_writes}")
      IO.puts("  Duration: #{duration_ms}ms")
      IO.puts("  Throughput: #{Float.round(throughput, 2)} ops/sec")
      IO.puts("  Unique IDs Created: #{length(Enum.uniq(all_ids))}")

      # Verify all writes succeeded with unique IDs
      assert length(all_ids) == total_writes
      assert length(Enum.uniq(all_ids)) == total_writes

      # Verify all writes are in both ETS and PostgreSQL
      consistency_check = Enum.all?(all_ids, fn id ->
        case Store.load_session(id) do
          {:ok, ctx} ->
            # Verify in PostgreSQL too
            case SessionContext.get(id) do
              {:ok, db_ctx} -> ctx.id == db_ctx.id
              _ -> false
            end
          _ -> false
        end
      end)

      assert consistency_check, "ETS-PostgreSQL consistency check failed"
    end
  end

  describe "mycelial state update benchmarks" do
    test "IR state updates achieve <20ms latency" do
      IO.puts("\n=== IR State Update Latency ===")

      # Create test context
      {:ok, ctx} = SessionContext.create(:email, "ir-bench@example.com")

      # Simulate IR state updates (common mycelial operation)
      update_latencies = for iteration <- 1..500 do
        ir_update = %{
          "graph_snapshot" => %{
            "nodes" => Enum.map(1..10, fn i -> %{"id" => "node_#{i}", "value" => i} end),
            "edges" => Enum.map(1..5, fn i -> %{"from" => i, "to" => i + 1} end)
          },
          "reasoning_phase" => "iteration_#{iteration}",
          "execution_depth" => iteration
        }

        {duration_us, {:ok, _}} = :timer.tc(fn ->
          Store.patch_session(ctx.id, %{ir_state: ir_update})
        end)

        duration_us / 1000
      end

      sorted_latencies = Enum.sort(update_latencies)
      p99 = percentile(sorted_latencies, 99)
      avg = Enum.sum(update_latencies) / length(update_latencies)

      IO.puts("  IR Update Latencies:")
      IO.puts("    P99: #{Float.round(p99, 3)}ms")
      IO.puts("    Avg: #{Float.round(avg, 3)}ms")

      # Verify IR state updates < 20ms (mycelial performance target)
      assert p99 < 20.0, "IR update P99 (#{p99}ms) exceeds 20ms target"
    end

    test "detection signal buffering achieves <10ms latency" do
      IO.puts("\n=== Detection Signal Buffering Latency ===")

      # Create test context
      {:ok, ctx} = SessionContext.create(:email, "detection-bench@example.com")

      # Simulate detection signal buffering (high-frequency mycelial operation)
      signal_latencies = for i <- 1..1000 do
        signal = %{
          "id" => "signal_#{i}",
          "score" => :rand.uniform(),
          "category" => Enum.random([:threat, :anomaly, :indicator]),
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
        }

        {duration_us, {:ok, _}} = :timer.tc(fn ->
          Store.patch_session(ctx.id, %{
            detection_state: %{"signals" => [signal]}
          })
        end)

        duration_us / 1000
      end

      sorted_latencies = Enum.sort(signal_latencies)
      p99 = percentile(sorted_latencies, 99)
      avg = Enum.sum(signal_latencies) / length(signal_latencies)

      IO.puts("  Signal Buffer Latencies:")
      IO.puts("    P99: #{Float.round(p99, 3)}ms")
      IO.puts("    Avg: #{Float.round(avg, 3)}ms")

      # Verify signal buffering < 10ms (critical for real-time detection)
      assert p99 < 10.0, "Signal buffer P99 (#{p99}ms) exceeds 10ms target"
    end
  end

  ## Helper Functions

  defp generate_test_contexts(count, prefix) do
    for i <- 1..count do
      %SessionContext{
        id: Ecto.UUID.generate(),
        investigation_type: Enum.random([:email, :url, :domain, :ip]),
        identifier: "#{prefix}-#{i}@example.com",
        status: Enum.random([:created, :running, :completed]),
        tags: ["benchmark", prefix],
        metadata: %{"iteration" => i},
        ir_state: %{},
        detection_state: %{},
        blackboard_state: %{},
        pipeline_state: %{},
        progress_percentage: :rand.uniform(100),
        inserted_at: DateTime.utc_now() |> DateTime.truncate(:second),
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end
  end

  defp generate_mixed_workload(total_ops, read_percentage, base_contexts) do
    read_count = round(total_ops * read_percentage)
    write_count = total_ops - read_count

    reads = for _ <- 1..read_count do
      ctx = Enum.random(base_contexts)
      {:read, ctx.id}
    end

    writes = for i <- 1..write_count do
      if rem(i, 2) == 0 do
        # Patch operation
        ctx = Enum.random(base_contexts)
        {:patch, ctx.id, %{progress_percentage: :rand.uniform(100)}}
      else
        # New write
        {:write, %{
          investigation_type: :email,
          identifier: "mixed-#{i}@example.com",
          status: :created,
          tags: ["mixed-workload"]
        }}
      end
    end

    Enum.shuffle(reads ++ writes)
  end

  defp percentile(sorted_list, percentile) do
    index = round(length(sorted_list) * percentile / 100) - 1
    index = max(0, min(index, length(sorted_list) - 1))
    Enum.at(sorted_list, index)
  end

  defp clean_database do
    # Clean test data from database
    Prismatic.Repo.delete_all(SessionContext)
  end
end
