# Metrics Storage Benchmarking Suite
#
# ARCHER SUPREME ETS Storage Performance Benchmark
#
# Run with: mix run apps/prismatic_web/benchmarks/metrics_storage_benchmark.exs
#
# This benchmark suite validates:
# - ETS table operations under load
# - Memory usage patterns
# - Concurrent access patterns
# - Buffer management performance
# - Retention cleanup performance
# - Query performance at scale
#
# Performance Targets (NO MERCY standards):
# - ETS operations: >100,000 ops/sec
# - Insert latency: <10us per operation
# - Lookup latency: <5us per operation
# - Memory growth: Linear with data size
# - Concurrent scaling: >80% efficiency at 100 processes

defmodule MetricsStorageBenchmark do
  @moduledoc """
  Comprehensive benchmark suite for ETS storage operations.

  Tests raw ETS performance independent of GenServer overhead.
  AIAD Compliant with NO MERCY / NO DOUBTS doctrine enforcement.
  """

  @results_dir "apps/prismatic_web/benchmarks/results"
  @test_table :benchmark_storage_test

  # Performance targets
  @targets %{
    ops_per_sec: 100_000,
    insert_latency_us: 10,
    lookup_latency_us: 5,
    concurrent_efficiency: 0.8
  }

  def run do
    timestamp = generate_timestamp()

    print_header(timestamp)
    setup_test_tables()

    # Run all storage benchmark categories
    run_insert_benchmarks(timestamp)
    run_lookup_benchmarks(timestamp)
    run_update_benchmarks(timestamp)
    run_delete_benchmarks(timestamp)
    run_select_benchmarks(timestamp)
    run_memory_benchmarks(timestamp)
    run_concurrent_benchmarks(timestamp)
    run_buffer_management_benchmarks(timestamp)
    run_cleanup_benchmarks(timestamp)

    cleanup_test_tables()
    print_summary(timestamp)
  end

  # ===========================================================================
  # Setup Helpers
  # ===========================================================================

  defp generate_timestamp do
    DateTime.utc_now() |> DateTime.to_iso8601(:basic) |> String.replace(~r/[^0-9]/, "")
  end

  defp print_header(timestamp) do
    IO.puts("""

    ################################################################################
    #                                                                              #
    #           METRICS STORAGE BENCHMARK SUITE                                    #
    #                                                                              #
    #     ARCHER SUPREME ETS Performance Validation                                #
    #     Raw Storage Operations Benchmarking                                      #
    #     NO MERCY / NO DOUBTS Doctrine Enforcement                                #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}
    Results will be saved to: #{@results_dir}/

    Performance Targets:
      - ETS operations: >#{@targets.ops_per_sec} ops/sec
      - Insert latency: <#{@targets.insert_latency_us}us per operation
      - Lookup latency: <#{@targets.lookup_latency_us}us per operation
      - Concurrent efficiency: >#{@targets.concurrent_efficiency * 100}%

    """)
  end

  defp setup_test_tables do
    IO.puts("Setting up test tables...")

    # Create various table configurations for testing
    tables = [
      {:bench_set, [:set, :named_table, :public]},
      {:bench_ordered_set, [:ordered_set, :named_table, :public]},
      {:bench_bag, [:bag, :named_table, :public]},
      {:bench_read_conc, [:set, :named_table, :public, read_concurrency: true]},
      {:bench_write_conc, [:set, :named_table, :public, write_concurrency: true]},
      {:bench_full_conc, [:set, :named_table, :public, read_concurrency: true, write_concurrency: true]}
    ]

    Enum.each(tables, fn {name, opts} ->
      if :ets.whereis(name) != :undefined do
        :ets.delete(name)
      end
      :ets.new(name, opts)
    end)

    IO.puts("Test tables ready.\n")
  end

  defp cleanup_test_tables do
    tables = [:bench_set, :bench_ordered_set, :bench_bag, :bench_read_conc, :bench_write_conc, :bench_full_conc]
    Enum.each(tables, fn name ->
      if :ets.whereis(name) != :undefined do
        :ets.delete(name)
      end
    end)
  end

  defp clear_table(table) do
    if :ets.whereis(table) != :undefined do
      :ets.delete_all_objects(table)
    end
  end

  defp seed_table(table, count) do
    now = DateTime.utc_now()
    Enum.each(1..count, fn i ->
      key = {:metric, DateTime.add(now, -i)}
      value = %{timestamp: DateTime.add(now, -i), value: i * 1.0, context: %{}}
      :ets.insert(table, {key, value})
    end)
  end

  # ===========================================================================
  # Benchmark 1: Insert Performance
  # ===========================================================================

  defp run_insert_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 1: Insert Performance ===\n")

    Benchee.run(
      %{
        "insert_set_simple" => {
          fn -> :ets.insert(:bench_set, {:key, :value}) end,
          before_scenario: fn _ -> clear_table(:bench_set) end
        },
        "insert_set_complex" => {
          fn ->
            key = {:metric, DateTime.utc_now()}
            value = %{timestamp: DateTime.utc_now(), value: :rand.uniform() * 100, context: %{source: "bench"}}
            :ets.insert(:bench_set, {key, value})
          end,
          before_scenario: fn _ -> clear_table(:bench_set) end
        },
        "insert_ordered_set" => {
          fn ->
            key = {:metric, DateTime.utc_now()}
            :ets.insert(:bench_ordered_set, {key, :rand.uniform() * 100})
          end,
          before_scenario: fn _ -> clear_table(:bench_ordered_set) end
        },
        "insert_with_read_concurrency" => {
          fn ->
            key = {:metric, DateTime.utc_now()}
            :ets.insert(:bench_read_conc, {key, :rand.uniform()})
          end,
          before_scenario: fn _ -> clear_table(:bench_read_conc) end
        },
        "insert_with_write_concurrency" => {
          fn ->
            key = {:metric, DateTime.utc_now()}
            :ets.insert(:bench_write_conc, {key, :rand.uniform()})
          end,
          before_scenario: fn _ -> clear_table(:bench_write_conc) end
        },
        "insert_with_full_concurrency" => {
          fn ->
            key = {:metric, DateTime.utc_now()}
            :ets.insert(:bench_full_conc, {key, :rand.uniform()})
          end,
          before_scenario: fn _ -> clear_table(:bench_full_conc) end
        },
        "batch_insert_10" => {
          fn ->
            entries = for i <- 1..10 do
              {{:batch, i}, %{value: i}}
            end
            :ets.insert(:bench_set, entries)
          end,
          before_scenario: fn _ -> clear_table(:bench_set) end
        },
        "batch_insert_100" => {
          fn ->
            entries = for i <- 1..100 do
              {{:batch, i}, %{value: i}}
            end
            :ets.insert(:bench_set, entries)
          end,
          before_scenario: fn _ -> clear_table(:bench_set) end
        }
      },
      warmup: 2,
      time: 15,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "storage_insert_#{timestamp}.html")}
      ],
      print: %{fast_warning: false}
    )

    IO.puts("\n[OK] Insert benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 2: Lookup Performance
  # ===========================================================================

  defp run_lookup_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 2: Lookup Performance ===\n")

    # Seed tables with data
    Enum.each([:bench_set, :bench_ordered_set, :bench_read_conc, :bench_full_conc], fn table ->
      clear_table(table)
      Enum.each(1..10_000, fn i ->
        :ets.insert(table, {{:lookup, i}, %{value: i}})
      end)
    end)

    Benchee.run(
      %{
        "lookup_single_set" => fn ->
          :ets.lookup(:bench_set, {:lookup, :rand.uniform(10_000)})
        end,
        "lookup_single_ordered_set" => fn ->
          :ets.lookup(:bench_ordered_set, {:lookup, :rand.uniform(10_000)})
        end,
        "lookup_with_read_concurrency" => fn ->
          :ets.lookup(:bench_read_conc, {:lookup, :rand.uniform(10_000)})
        end,
        "lookup_with_full_concurrency" => fn ->
          :ets.lookup(:bench_full_conc, {:lookup, :rand.uniform(10_000)})
        end,
        "lookup_nonexistent" => fn ->
          :ets.lookup(:bench_set, {:nonexistent, :rand.uniform(10_000)})
        end,
        "member_check" => fn ->
          :ets.member(:bench_set, {:lookup, :rand.uniform(10_000)})
        end,
        "lookup_element" => fn ->
          key = {:lookup, :rand.uniform(10_000)}
          case :ets.lookup(:bench_set, key) do
            [{^key, value}] -> value
            [] -> nil
          end
        end,
        "first_and_next" => fn ->
          first = :ets.first(:bench_ordered_set)
          :ets.next(:bench_ordered_set, first)
        end,
        "batch_lookup_10" => fn ->
          Enum.map(1..10, fn _ ->
            :ets.lookup(:bench_set, {:lookup, :rand.uniform(10_000)})
          end)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "storage_lookup_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Lookup benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 3: Update Performance
  # ===========================================================================

  defp run_update_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 3: Update Performance ===\n")

    # Seed data
    clear_table(:bench_set)
    Enum.each(1..10_000, fn i ->
      :ets.insert(:bench_set, {{:update, i}, %{value: i, count: 0}})
    end)

    Benchee.run(
      %{
        "update_via_insert" => fn ->
          key = {:update, :rand.uniform(10_000)}
          :ets.insert(:bench_set, {key, %{value: :rand.uniform() * 100, count: 1}})
        end,
        "update_counter" => fn ->
          :ets.update_counter(:bench_set, {:update, :rand.uniform(10_000)}, {2, 1}, {{:update, 0}, %{count: 0}})
        end,
        "lookup_and_update" => fn ->
          key = {:update, :rand.uniform(10_000)}
          case :ets.lookup(:bench_set, key) do
            [{^key, value}] ->
              new_value = Map.update!(value, :count, &(&1 + 1))
              :ets.insert(:bench_set, {key, new_value})
            [] ->
              :ets.insert(:bench_set, {key, %{value: 0, count: 1}})
          end
        end,
        "update_element" => fn ->
          # This requires a tuple value, so we use a different key format
          key = {:update_elem, :rand.uniform(1000)}
          :ets.insert(:bench_set, {key, {:value, 0}})
          :ets.update_element(:bench_set, key, {2, :rand.uniform(100)})
        end,
        "conditional_update" => fn ->
          key = {:update, :rand.uniform(10_000)}
          case :ets.lookup(:bench_set, key) do
            [{^key, %{count: count} = value}] when count < 100 ->
              :ets.insert(:bench_set, {key, %{value | count: count + 1}})
            _ ->
              :ok
          end
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "storage_update_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Update benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 4: Delete Performance
  # ===========================================================================

  defp run_delete_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 4: Delete Performance ===\n")

    Benchee.run(
      %{
        "delete_single" => {
          fn -> :ets.delete(:bench_set, {:delete, :rand.uniform(10_000)}) end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            seed_table(:bench_set, 10_000)
          end
        },
        "delete_object" => {
          fn ->
            key = {:delete, :rand.uniform(10_000)}
            case :ets.lookup(:bench_set, key) do
              [obj] -> :ets.delete_object(:bench_set, obj)
              [] -> :ok
            end
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            Enum.each(1..10_000, fn i -> :ets.insert(:bench_set, {{:delete, i}, i}) end)
          end
        },
        "delete_all_objects" => {
          fn -> :ets.delete_all_objects(:bench_set) end,
          before_scenario: fn _ -> seed_table(:bench_set, 1000) end
        },
        "delete_match" => {
          fn ->
            :ets.match_delete(:bench_set, {{:delete_match, :_}, :_})
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            Enum.each(1..100, fn i -> :ets.insert(:bench_set, {{:delete_match, i}, i}) end)
            Enum.each(1..100, fn i -> :ets.insert(:bench_set, {{:keep, i}, i}) end)
          end
        },
        "selective_delete_100" => {
          fn ->
            Enum.each(1..100, fn i ->
              :ets.delete(:bench_set, {:selective, i})
            end)
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            Enum.each(1..1000, fn i -> :ets.insert(:bench_set, {{:selective, i}, i}) end)
          end
        }
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "storage_delete_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Delete benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 5: Select/Query Performance
  # ===========================================================================

  defp run_select_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 5: Select/Query Performance ===\n")

    # Seed data for queries
    clear_table(:bench_set)
    now = DateTime.utc_now()
    Enum.each(1..10_000, fn i ->
      key = {:metric, DateTime.add(now, -i)}
      value = %{
        timestamp: DateTime.add(now, -i),
        value: :rand.uniform() * 100,
        type: Enum.random([:latency, :throughput, :error])
      }
      :ets.insert(:bench_set, {key, value})
    end)

    Benchee.run(
      %{
        "select_all" => fn ->
          :ets.select(:bench_set, [{{:_, :_}, [], [:'$_']}])
        end,
        "select_limit_100" => fn ->
          :ets.select(:bench_set, [{{:_, :_}, [], [:'$_']}], 100)
        end,
        "match_pattern" => fn ->
          :ets.match(:bench_set, {{:metric, :_}, :'$1'})
        end,
        "match_object" => fn ->
          :ets.match_object(:bench_set, {{:metric, :_}, %{type: :latency}})
        end,
        "select_count" => fn ->
          :ets.select_count(:bench_set, [{{:_, :_}, [], [true]}])
        end,
        "foldl_sum" => fn ->
          :ets.foldl(fn {_key, %{value: v}}, acc -> acc + v end, 0, :bench_set)
        end,
        "tab2list" => fn ->
          :ets.tab2list(:bench_set)
        end,
        "first_n_100" => fn ->
          Enum.reduce_while(1..100, {:ets.first(:bench_set), []}, fn _, {key, acc} ->
            case key do
              :"$end_of_table" -> {:halt, acc}
              _ -> {:cont, {:ets.next(:bench_set, key), [:ets.lookup(:bench_set, key) | acc]}}
            end
          end)
        end,
        "info_query" => fn ->
          :ets.info(:bench_set, :size)
          :ets.info(:bench_set, :memory)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "storage_select_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Select benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 6: Memory Performance
  # ===========================================================================

  defp run_memory_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 6: Memory Performance ===\n")

    # Test memory usage at different scales
    scales = [100, 1000, 5000, 10_000, 50_000]

    IO.puts("Memory growth analysis:")
    memory_results = Enum.map(scales, fn size ->
      clear_table(:bench_set)
      :erlang.garbage_collect()

      before_memory = :ets.info(:bench_set, :memory) * :erlang.system_info(:wordsize)

      Enum.each(1..size, fn i ->
        key = {:mem_test, i}
        value = %{
          timestamp: DateTime.utc_now(),
          value: :rand.uniform() * 100,
          context: %{index: i, source: "benchmark"}
        }
        :ets.insert(:bench_set, {key, value})
      end)

      after_memory = :ets.info(:bench_set, :memory) * :erlang.system_info(:wordsize)
      growth_bytes = after_memory - before_memory
      bytes_per_entry = growth_bytes / size

      IO.puts("  #{size} entries: #{Float.round(growth_bytes / 1024, 2)} KB total, #{Float.round(bytes_per_entry, 2)} bytes/entry")

      {size, growth_bytes, bytes_per_entry}
    end)

    IO.puts("\n--- Memory Operation Benchmarks ---\n")

    clear_table(:bench_set)
    seed_table(:bench_set, 10_000)

    Benchee.run(
      %{
        "info_memory" => fn ->
          :ets.info(:bench_set, :memory)
        end,
        "info_size" => fn ->
          :ets.info(:bench_set, :size)
        end,
        "info_full" => fn ->
          :ets.info(:bench_set)
        end,
        "slot_lookup" => fn ->
          slot = :rand.uniform(:ets.info(:bench_set, :size))
          :ets.slot(:bench_set, slot)
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "storage_memory_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Memory benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 7: Concurrent Access
  # ===========================================================================

  defp run_concurrent_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 7: Concurrent Access ===\n")

    # Test concurrent operations with different table configurations
    tables = [
      {:bench_set, "No concurrency options"},
      {:bench_read_conc, "Read concurrency"},
      {:bench_write_conc, "Write concurrency"},
      {:bench_full_conc, "Full concurrency"}
    ]

    Enum.each(tables, fn {table, desc} ->
      clear_table(table)
      Enum.each(1..10_000, fn i -> :ets.insert(table, {{:conc, i}, i}) end)
    end)

    Benchee.run(
      %{
        "concurrent_reads_no_opts" => fn ->
          tasks = for _ <- 1..50 do
            Task.async(fn ->
              Enum.each(1..100, fn _ ->
                :ets.lookup(:bench_set, {:conc, :rand.uniform(10_000)})
              end)
            end)
          end
          Task.await_many(tasks, 10_000)
        end,
        "concurrent_reads_read_conc" => fn ->
          tasks = for _ <- 1..50 do
            Task.async(fn ->
              Enum.each(1..100, fn _ ->
                :ets.lookup(:bench_read_conc, {:conc, :rand.uniform(10_000)})
              end)
            end)
          end
          Task.await_many(tasks, 10_000)
        end,
        "concurrent_writes_no_opts" => fn ->
          tasks = for i <- 1..50 do
            Task.async(fn ->
              Enum.each(1..100, fn j ->
                :ets.insert(:bench_set, {{:conc_write, i, j}, j})
              end)
            end)
          end
          Task.await_many(tasks, 10_000)
        end,
        "concurrent_writes_write_conc" => fn ->
          tasks = for i <- 1..50 do
            Task.async(fn ->
              Enum.each(1..100, fn j ->
                :ets.insert(:bench_write_conc, {{:conc_write, i, j}, j})
              end)
            end)
          end
          Task.await_many(tasks, 10_000)
        end,
        "concurrent_mixed_no_opts" => fn ->
          tasks = for i <- 1..100 do
            Task.async(fn ->
              if rem(i, 2) == 0 do
                :ets.lookup(:bench_set, {:conc, :rand.uniform(10_000)})
              else
                :ets.insert(:bench_set, {{:mixed, i}, i})
              end
            end)
          end
          Task.await_many(tasks, 10_000)
        end,
        "concurrent_mixed_full_conc" => fn ->
          tasks = for i <- 1..100 do
            Task.async(fn ->
              if rem(i, 2) == 0 do
                :ets.lookup(:bench_full_conc, {:conc, :rand.uniform(10_000)})
              else
                :ets.insert(:bench_full_conc, {{:mixed, i}, i})
              end
            end)
          end
          Task.await_many(tasks, 10_000)
        end,
        "high_contention_single_key" => fn ->
          key = {:contention, 1}
          :ets.insert(:bench_full_conc, {key, 0})
          tasks = for _ <- 1..100 do
            Task.async(fn ->
              Enum.each(1..10, fn _ ->
                :ets.lookup(:bench_full_conc, key)
                :ets.insert(:bench_full_conc, {key, :rand.uniform(1000)})
              end)
            end)
          end
          Task.await_many(tasks, 10_000)
        end
      },
      warmup: 2,
      time: 20,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "storage_concurrent_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Concurrent benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 8: Buffer Management
  # ===========================================================================

  defp run_buffer_management_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 8: Buffer Management ===\n")

    Benchee.run(
      %{
        "enforce_limit_1000" => {
          fn ->
            # Simulate buffer limit enforcement
            current_size = :ets.info(:bench_set, :size)
            if current_size > 1000 do
              excess = current_size - 1000
              keys = :ets.tab2list(:bench_set)
                |> Enum.take(excess)
                |> Enum.map(fn {key, _} -> key end)
              Enum.each(keys, &:ets.delete(:bench_set, &1))
            end
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            seed_table(:bench_set, 1500)
          end
        },
        "rolling_buffer_insert" => {
          fn ->
            # Insert new, delete oldest
            new_key = {:rolling, DateTime.utc_now()}
            :ets.insert(:bench_set, {new_key, :rand.uniform()})

            # Delete oldest
            case :ets.first(:bench_set) do
              :"$end_of_table" -> :ok
              oldest_key -> :ets.delete(:bench_set, oldest_key)
            end
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            seed_table(:bench_set, 1000)
          end
        },
        "fifo_buffer_100" => fn ->
          clear_table(:bench_set)
          # Simulate FIFO buffer
          Enum.each(1..1000, fn i ->
            key = {:fifo, i}
            :ets.insert(:bench_set, {key, i})

            # Maintain max 100 entries
            if i > 100 do
              :ets.delete(:bench_set, {:fifo, i - 100})
            end
          end)
        end,
        "batch_cleanup" => {
          fn ->
            # Batch delete oldest 10%
            size = :ets.info(:bench_set, :size)
            to_delete = div(size, 10)

            keys = :ets.tab2list(:bench_set)
              |> Enum.take(to_delete)
              |> Enum.map(fn {key, _} -> key end)

            Enum.each(keys, &:ets.delete(:bench_set, &1))
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            seed_table(:bench_set, 5000)
          end
        }
      },
      warmup: 2,
      time: 15,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "storage_buffer_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Buffer management benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 9: Cleanup/Retention
  # ===========================================================================

  defp run_cleanup_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 9: Cleanup/Retention ===\n")

    Benchee.run(
      %{
        "time_based_cleanup" => {
          fn ->
            cutoff = DateTime.add(DateTime.utc_now(), -3600)

            :ets.tab2list(:bench_set)
            |> Enum.filter(fn {{:timed, ts}, _} ->
              DateTime.compare(ts, cutoff) == :lt
            end)
            |> Enum.each(fn {key, _} -> :ets.delete(:bench_set, key) end)
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            now = DateTime.utc_now()
            # Create entries spanning 2 hours
            Enum.each(1..2000, fn i ->
              ts = DateTime.add(now, -i * 4)  # 4 seconds apart
              :ets.insert(:bench_set, {{:timed, ts}, i})
            end)
          end
        },
        "match_delete_cleanup" => {
          fn ->
            :ets.match_delete(:bench_set, {{:cleanup, :_}, :_})
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            Enum.each(1..1000, fn i ->
              if rem(i, 2) == 0 do
                :ets.insert(:bench_set, {{:cleanup, i}, i})
              else
                :ets.insert(:bench_set, {{:keep, i}, i})
              end
            end)
          end
        },
        "select_delete" => {
          fn ->
            # Delete entries with value > 500
            keys = :ets.select(:bench_set, [
              {{{:sel_del, :"$1"}, :"$2"}, [{:>, :"$2", 500}], [{{:sel_del, :"$1"}}]}
            ])
            Enum.each(keys, &:ets.delete(:bench_set, &1))
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            Enum.each(1..1000, fn i ->
              :ets.insert(:bench_set, {{:sel_del, i}, i})
            end)
          end
        },
        "full_table_rebuild" => {
          fn ->
            # Keep only entries matching criteria
            keepers = :ets.select(:bench_set, [
              {{{:rebuild, :"$1"}, :"$2"}, [{:<, :"$2", 500}], [:'$_']}
            ])
            :ets.delete_all_objects(:bench_set)
            :ets.insert(:bench_set, keepers)
          end,
          before_scenario: fn _ ->
            clear_table(:bench_set)
            Enum.each(1..1000, fn i ->
              :ets.insert(:bench_set, {{:rebuild, i}, i})
            end)
          end
        }
      },
      warmup: 2,
      time: 15,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "storage_cleanup_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Cleanup benchmarks complete\n")
  end

  # ===========================================================================
  # Summary
  # ===========================================================================

  defp print_summary(timestamp) do
    IO.puts("""

    ################################################################################
    #                                                                              #
    #                    STORAGE BENCHMARK SUITE COMPLETE                          #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}

    Results saved to:
      - #{@results_dir}/storage_insert_#{timestamp}.html
      - #{@results_dir}/storage_lookup_#{timestamp}.html
      - #{@results_dir}/storage_update_#{timestamp}.html
      - #{@results_dir}/storage_delete_#{timestamp}.html
      - #{@results_dir}/storage_select_#{timestamp}.html
      - #{@results_dir}/storage_memory_#{timestamp}.html
      - #{@results_dir}/storage_concurrent_#{timestamp}.html
      - #{@results_dir}/storage_buffer_#{timestamp}.html
      - #{@results_dir}/storage_cleanup_#{timestamp}.html

    Performance Targets:
      - ETS operations: >#{@targets.ops_per_sec} ops/sec
      - Insert latency: <#{@targets.insert_latency_us}us per operation
      - Lookup latency: <#{@targets.lookup_latency_us}us per operation
      - Concurrent efficiency: >#{@targets.concurrent_efficiency * 100}%

    NO MERCY / NO DOUBTS: All performance targets must be met for production readiness.

    ################################################################################
    """)
  end
end

# ===========================================================================
# Run the benchmark suite
# ===========================================================================

MetricsStorageBenchmark.run()
