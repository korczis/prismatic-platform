# Metrics Session Context Benchmarking Suite
#
# ARCHER SUPREME Session Context Performance Benchmark
#
# Run with: mix run apps/prismatic_web/benchmarks/metrics_session_context_benchmark.exs
#
# This benchmark suite validates:
# - JSON serialization/deserialization performance
# - File I/O operations
# - Cross-session data migration
# - Large dataset persistence
# - Compression and optimization
# - Recovery scenarios
#
# Performance Targets (NO MERCY standards):
# - Session save (10,000 entries): <100ms
# - Session load (10,000 entries): <100ms
# - JSON encoding: >100,000 entries/sec
# - JSON decoding: >100,000 entries/sec
# - File write: >50MB/sec
# - File read: >100MB/sec

defmodule MetricsSessionContextBenchmark do
  @moduledoc """
  Comprehensive benchmark suite for session context operations.

  Tests JSON serialization, file I/O, and cross-session persistence.
  AIAD Compliant with NO MERCY / NO DOUBTS doctrine enforcement.
  """

  @results_dir "apps/prismatic_web/benchmarks/results"
  @session_dir ".claude/session-context/benchmark-temp"

  # Performance targets
  @targets %{
    save_10k_entries_ms: 100,
    load_10k_entries_ms: 100,
    json_encode_per_sec: 100_000,
    json_decode_per_sec: 100_000,
    file_write_mb_sec: 50,
    file_read_mb_sec: 100
  }

  def run do
    timestamp = generate_timestamp()

    print_header(timestamp)
    setup_benchmark_environment()

    # Run all session context benchmark categories
    run_json_encoding_benchmarks(timestamp)
    run_json_decoding_benchmarks(timestamp)
    run_file_write_benchmarks(timestamp)
    run_file_read_benchmarks(timestamp)
    run_full_persistence_cycle_benchmarks(timestamp)
    run_data_size_scaling_benchmarks(timestamp)
    run_compression_benchmarks(timestamp)
    run_recovery_scenario_benchmarks(timestamp)

    cleanup_benchmark_environment()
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
    #           METRICS SESSION CONTEXT BENCHMARK SUITE                            #
    #                                                                              #
    #     ARCHER SUPREME Persistence Performance Validation                        #
    #     JSON + File I/O + Cross-Session Continuity                               #
    #     NO MERCY / NO DOUBTS Doctrine Enforcement                                #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}
    Results will be saved to: #{@results_dir}/

    Performance Targets:
      - Session save (10k entries): <#{@targets.save_10k_entries_ms}ms
      - Session load (10k entries): <#{@targets.load_10k_entries_ms}ms
      - JSON encoding: >#{@targets.json_encode_per_sec} entries/sec
      - JSON decoding: >#{@targets.json_decode_per_sec} entries/sec
      - File write: >#{@targets.file_write_mb_sec}MB/sec
      - File read: >#{@targets.file_read_mb_sec}MB/sec

    """)
  end

  defp setup_benchmark_environment do
    IO.puts("Setting up benchmark environment...")
    File.mkdir_p!(@session_dir)
    IO.puts("Benchmark directory ready: #{@session_dir}\n")
  end

  defp cleanup_benchmark_environment do
    IO.puts("\nCleaning up benchmark files...")
    File.rm_rf!(@session_dir)
    IO.puts("Cleanup complete.")
  end

  defp generate_metric_data(count) do
    now = DateTime.utc_now()
    Enum.map(1..count, fn i ->
      key = "{{metric_#{rem(i, 100)}, #{DateTime.to_iso8601(DateTime.add(now, -i))}}}"
      value = %{
        "timestamp" => DateTime.to_iso8601(DateTime.add(now, -i)),
        "value" => :rand.uniform() * 100,
        "context" => %{
          "source" => "benchmark",
          "index" => i,
          "tags" => ["test", "performance", "session"]
        }
      }
      {key, value}
    end)
  end

  defp generate_session_data(entry_count) do
    %{
      "metrics" => generate_metric_data(entry_count),
      "config" => %{
        "buffer_size" => 1000,
        "retention_hours" => 24,
        "session_save_interval" => 300_000,
        "enable_3nl" => true,
        "enable_nabla" => true
      },
      "exported_at" => DateTime.to_iso8601(DateTime.utc_now()),
      "version" => "1.0.0"
    }
  end

  # ===========================================================================
  # Benchmark 1: JSON Encoding Performance
  # ===========================================================================

  defp run_json_encoding_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 1: JSON Encoding Performance ===\n")

    # Pre-generate data of various sizes
    data_100 = generate_session_data(100)
    data_1000 = generate_session_data(1000)
    data_5000 = generate_session_data(5000)
    data_10000 = generate_session_data(10_000)

    single_entry = %{
      "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
      "value" => 42.5,
      "context" => %{"source" => "test"}
    }

    Benchee.run(
      %{
        "encode_single_entry" => fn ->
          Jason.encode!(single_entry)
        end,
        "encode_100_entries" => fn ->
          Jason.encode!(data_100)
        end,
        "encode_1000_entries" => fn ->
          Jason.encode!(data_1000)
        end,
        "encode_5000_entries" => fn ->
          Jason.encode!(data_5000)
        end,
        "encode_10000_entries" => fn ->
          Jason.encode!(data_10000)
        end,
        "encode_pretty_1000" => fn ->
          Jason.encode!(data_1000, pretty: true)
        end,
        "encode_to_iodata_1000" => fn ->
          Jason.encode_to_iodata!(data_1000)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "session_json_encode_#{timestamp}.html")}
      ],
      print: %{fast_warning: false}
    )

    # Calculate encoding throughput
    IO.puts("\n--- Encoding Throughput Analysis ---\n")

    Enum.each([100, 1000, 5000, 10_000], fn count ->
      data = generate_session_data(count)

      {time_us, json} = :timer.tc(fn -> Jason.encode!(data) end)
      time_ms = time_us / 1000

      entries_per_sec = count / (time_ms / 1000)
      bytes = byte_size(json)
      mb_per_sec = (bytes / 1_000_000) / (time_ms / 1000)

      IO.puts("  #{count} entries: #{Float.round(time_ms, 2)}ms, #{Float.round(entries_per_sec, 0)} entries/sec, #{Float.round(mb_per_sec, 2)}MB/sec (#{Float.round(bytes / 1024, 2)}KB)")
    end)

    IO.puts("\n[OK] JSON encoding benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 2: JSON Decoding Performance
  # ===========================================================================

  defp run_json_decoding_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 2: JSON Decoding Performance ===\n")

    # Pre-encode JSON strings of various sizes
    json_100 = Jason.encode!(generate_session_data(100))
    json_1000 = Jason.encode!(generate_session_data(1000))
    json_5000 = Jason.encode!(generate_session_data(5000))
    json_10000 = Jason.encode!(generate_session_data(10_000))

    single_json = Jason.encode!(%{"value" => 42.5, "timestamp" => DateTime.to_iso8601(DateTime.utc_now())})

    Benchee.run(
      %{
        "decode_single_entry" => fn ->
          Jason.decode!(single_json)
        end,
        "decode_100_entries" => fn ->
          Jason.decode!(json_100)
        end,
        "decode_1000_entries" => fn ->
          Jason.decode!(json_1000)
        end,
        "decode_5000_entries" => fn ->
          Jason.decode!(json_5000)
        end,
        "decode_10000_entries" => fn ->
          Jason.decode!(json_10000)
        end,
        "decode_with_keys_atoms" => fn ->
          Jason.decode!(json_1000, keys: :atoms!)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "session_json_decode_#{timestamp}.html")}
      ]
    )

    # Calculate decoding throughput
    IO.puts("\n--- Decoding Throughput Analysis ---\n")

    Enum.each([{100, json_100}, {1000, json_1000}, {5000, json_5000}, {10_000, json_10000}], fn {count, json} ->
      {time_us, _data} = :timer.tc(fn -> Jason.decode!(json) end)
      time_ms = time_us / 1000

      entries_per_sec = count / (time_ms / 1000)
      bytes = byte_size(json)
      mb_per_sec = (bytes / 1_000_000) / (time_ms / 1000)

      IO.puts("  #{count} entries: #{Float.round(time_ms, 2)}ms, #{Float.round(entries_per_sec, 0)} entries/sec, #{Float.round(mb_per_sec, 2)}MB/sec")
    end)

    IO.puts("\n[OK] JSON decoding benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 3: File Write Performance
  # ===========================================================================

  defp run_file_write_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 3: File Write Performance ===\n")

    # Pre-generate JSON strings
    json_small = Jason.encode!(generate_session_data(100))  # ~50KB
    json_medium = Jason.encode!(generate_session_data(1000))  # ~500KB
    json_large = Jason.encode!(generate_session_data(10_000))  # ~5MB

    Benchee.run(
      %{
        "write_small_50kb" => fn ->
          path = Path.join(@session_dir, "write_small_#{:rand.uniform(10000)}.json")
          File.write!(path, json_small)
          File.rm!(path)
        end,
        "write_medium_500kb" => fn ->
          path = Path.join(@session_dir, "write_medium_#{:rand.uniform(10000)}.json")
          File.write!(path, json_medium)
          File.rm!(path)
        end,
        "write_large_5mb" => fn ->
          path = Path.join(@session_dir, "write_large_#{:rand.uniform(10000)}.json")
          File.write!(path, json_large)
          File.rm!(path)
        end,
        "write_stream_large" => fn ->
          path = Path.join(@session_dir, "write_stream_#{:rand.uniform(10000)}.json")
          file = File.open!(path, [:write, :binary])
          IO.binwrite(file, json_large)
          File.close(file)
          File.rm!(path)
        end,
        "write_with_sync" => fn ->
          path = Path.join(@session_dir, "write_sync_#{:rand.uniform(10000)}.json")
          File.write!(path, json_medium, [:sync])
          File.rm!(path)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "session_file_write_#{timestamp}.html")}
      ]
    )

    # Calculate write throughput
    IO.puts("\n--- Write Throughput Analysis ---\n")

    Enum.each([{json_small, "50KB"}, {json_medium, "500KB"}, {json_large, "5MB"}], fn {json, label} ->
      path = Path.join(@session_dir, "throughput_test.json")
      bytes = byte_size(json)

      {time_us, _} = :timer.tc(fn -> File.write!(path, json) end)
      time_ms = time_us / 1000
      mb_per_sec = (bytes / 1_000_000) / (time_ms / 1000)

      File.rm!(path)
      IO.puts("  #{label}: #{Float.round(time_ms, 2)}ms, #{Float.round(mb_per_sec, 2)}MB/sec")
    end)

    IO.puts("\n[OK] File write benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 4: File Read Performance
  # ===========================================================================

  defp run_file_read_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 4: File Read Performance ===\n")

    # Create test files
    path_small = Path.join(@session_dir, "read_small.json")
    path_medium = Path.join(@session_dir, "read_medium.json")
    path_large = Path.join(@session_dir, "read_large.json")

    json_small = Jason.encode!(generate_session_data(100))
    json_medium = Jason.encode!(generate_session_data(1000))
    json_large = Jason.encode!(generate_session_data(10_000))

    File.write!(path_small, json_small)
    File.write!(path_medium, json_medium)
    File.write!(path_large, json_large)

    Benchee.run(
      %{
        "read_small_50kb" => fn ->
          File.read!(path_small)
        end,
        "read_medium_500kb" => fn ->
          File.read!(path_medium)
        end,
        "read_large_5mb" => fn ->
          File.read!(path_large)
        end,
        "read_stream_large" => fn ->
          File.stream!(path_large, [], 65_536) |> Enum.to_list()
        end,
        "read_and_decode_medium" => fn ->
          json = File.read!(path_medium)
          Jason.decode!(json)
        end,
        "read_and_decode_large" => fn ->
          json = File.read!(path_large)
          Jason.decode!(json)
        end,
        "stat_and_read" => fn ->
          File.stat!(path_medium)
          File.read!(path_medium)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "session_file_read_#{timestamp}.html")}
      ]
    )

    # Calculate read throughput
    IO.puts("\n--- Read Throughput Analysis ---\n")

    Enum.each([{path_small, "50KB"}, {path_medium, "500KB"}, {path_large, "5MB"}], fn {path, label} ->
      %{size: bytes} = File.stat!(path)

      {time_us, _} = :timer.tc(fn -> File.read!(path) end)
      time_ms = time_us / 1000
      mb_per_sec = (bytes / 1_000_000) / (time_ms / 1000)

      IO.puts("  #{label}: #{Float.round(time_ms, 2)}ms, #{Float.round(mb_per_sec, 2)}MB/sec")
    end)

    IO.puts("\n[OK] File read benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 5: Full Persistence Cycle
  # ===========================================================================

  defp run_full_persistence_cycle_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 5: Full Persistence Cycle ===\n")

    Benchee.run(
      %{
        "full_cycle_100_entries" => fn ->
          data = generate_session_data(100)
          json = Jason.encode!(data, pretty: true)
          path = Path.join(@session_dir, "cycle_100_#{:rand.uniform(10000)}.json")
          File.write!(path, json)
          loaded_json = File.read!(path)
          _restored = Jason.decode!(loaded_json)
          File.rm!(path)
        end,
        "full_cycle_1000_entries" => fn ->
          data = generate_session_data(1000)
          json = Jason.encode!(data, pretty: true)
          path = Path.join(@session_dir, "cycle_1000_#{:rand.uniform(10000)}.json")
          File.write!(path, json)
          loaded_json = File.read!(path)
          _restored = Jason.decode!(loaded_json)
          File.rm!(path)
        end,
        "full_cycle_5000_entries" => fn ->
          data = generate_session_data(5000)
          json = Jason.encode!(data, pretty: true)
          path = Path.join(@session_dir, "cycle_5000_#{:rand.uniform(10000)}.json")
          File.write!(path, json)
          loaded_json = File.read!(path)
          _restored = Jason.decode!(loaded_json)
          File.rm!(path)
        end,
        "full_cycle_10000_entries" => fn ->
          data = generate_session_data(10_000)
          json = Jason.encode!(data, pretty: true)
          path = Path.join(@session_dir, "cycle_10000_#{:rand.uniform(10000)}.json")
          File.write!(path, json)
          loaded_json = File.read!(path)
          _restored = Jason.decode!(loaded_json)
          File.rm!(path)
        end,
        "save_only_10000" => fn ->
          data = generate_session_data(10_000)
          json = Jason.encode!(data, pretty: true)
          path = Path.join(@session_dir, "save_only_#{:rand.uniform(10000)}.json")
          File.write!(path, json)
          File.rm!(path)
        end,
        "load_only_10000" => {
          fn input ->
            loaded_json = File.read!(input.path)
            Jason.decode!(loaded_json)
          end,
          before_scenario: fn _ ->
            data = generate_session_data(10_000)
            json = Jason.encode!(data, pretty: true)
            path = Path.join(@session_dir, "load_only_persistent.json")
            File.write!(path, json)
            %{path: path}
          end,
          after_scenario: fn input ->
            File.rm!(input.path)
          end
        }
      },
      warmup: 2,
      time: 20,
      memory_time: 3,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "session_full_cycle_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Full persistence cycle benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 6: Data Size Scaling
  # ===========================================================================

  defp run_data_size_scaling_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 6: Data Size Scaling ===\n")

    # Test how performance scales with data size
    sizes = [100, 500, 1000, 2000, 5000, 10_000, 20_000]

    IO.puts("Scaling analysis (encode + write + read + decode):\n")

    results = Enum.map(sizes, fn size ->
      data = generate_session_data(size)
      path = Path.join(@session_dir, "scale_#{size}.json")

      # Encode
      {encode_us, json} = :timer.tc(fn -> Jason.encode!(data) end)

      # Write
      {write_us, _} = :timer.tc(fn -> File.write!(path, json) end)

      # Read
      {read_us, loaded_json} = :timer.tc(fn -> File.read!(path) end)

      # Decode
      {decode_us, _} = :timer.tc(fn -> Jason.decode!(loaded_json) end)

      total_us = encode_us + write_us + read_us + decode_us
      bytes = byte_size(json)

      File.rm!(path)

      result = %{
        size: size,
        encode_ms: encode_us / 1000,
        write_ms: write_us / 1000,
        read_ms: read_us / 1000,
        decode_ms: decode_us / 1000,
        total_ms: total_us / 1000,
        bytes: bytes
      }

      IO.puts("  #{String.pad_leading("#{size}", 6)} entries: " <>
              "encode=#{String.pad_leading("#{Float.round(result.encode_ms, 1)}", 6)}ms, " <>
              "write=#{String.pad_leading("#{Float.round(result.write_ms, 1)}", 6)}ms, " <>
              "read=#{String.pad_leading("#{Float.round(result.read_ms, 1)}", 6)}ms, " <>
              "decode=#{String.pad_leading("#{Float.round(result.decode_ms, 1)}", 6)}ms, " <>
              "total=#{String.pad_leading("#{Float.round(result.total_ms, 1)}", 7)}ms, " <>
              "size=#{Float.round(bytes / 1024, 1)}KB")

      result
    end)

    # Calculate scaling factor
    if length(results) >= 2 do
      first = List.first(results)
      last = List.last(results)

      size_ratio = last.size / first.size
      time_ratio = last.total_ms / first.total_ms
      scaling_factor = time_ratio / size_ratio

      IO.puts("\nScaling Factor: #{Float.round(scaling_factor, 2)}x (1.0 = perfect linear scaling)")

      if scaling_factor <= 1.5 do
        IO.puts("Result: EXCELLENT - Near-linear scaling")
      else
        IO.puts("Result: NEEDS INVESTIGATION - Super-linear scaling detected")
      end
    end

    IO.puts("\n[OK] Data size scaling benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 7: Compression (if available)
  # ===========================================================================

  defp run_compression_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 7: Compression Analysis ===\n")

    data = generate_session_data(5000)
    json = Jason.encode!(data)
    json_pretty = Jason.encode!(data, pretty: true)

    IO.puts("Size comparison:")
    IO.puts("  Compact JSON: #{Float.round(byte_size(json) / 1024, 2)}KB")
    IO.puts("  Pretty JSON: #{Float.round(byte_size(json_pretty) / 1024, 2)}KB")
    IO.puts("  Pretty overhead: #{Float.round((byte_size(json_pretty) - byte_size(json)) / byte_size(json) * 100, 1)}%")

    # Test gzip compression if available
    compressed = :zlib.gzip(json)
    IO.puts("  Gzip compressed: #{Float.round(byte_size(compressed) / 1024, 2)}KB")
    IO.puts("  Compression ratio: #{Float.round(byte_size(json) / byte_size(compressed), 2)}:1")

    IO.puts("\n--- Compression Benchmarks ---\n")

    Benchee.run(
      %{
        "encode_compact" => fn ->
          Jason.encode!(data)
        end,
        "encode_pretty" => fn ->
          Jason.encode!(data, pretty: true)
        end,
        "gzip_compress" => fn ->
          :zlib.gzip(json)
        end,
        "gzip_decompress" => fn ->
          :zlib.gunzip(compressed)
        end,
        "full_cycle_compressed" => fn ->
          encoded = Jason.encode!(data)
          comp = :zlib.gzip(encoded)
          path = Path.join(@session_dir, "compressed_#{:rand.uniform(10000)}.json.gz")
          File.write!(path, comp)
          loaded = File.read!(path)
          decompressed = :zlib.gunzip(loaded)
          Jason.decode!(decompressed)
          File.rm!(path)
        end
      },
      warmup: 2,
      time: 15,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "session_compression_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Compression benchmarks complete\n")
  end

  # ===========================================================================
  # Benchmark 8: Recovery Scenarios
  # ===========================================================================

  defp run_recovery_scenario_benchmarks(timestamp) do
    IO.puts("\n=== BENCHMARK 8: Recovery Scenarios ===\n")

    # Create multiple session files to simulate recovery scenarios
    Enum.each(1..5, fn i ->
      data = generate_session_data(1000)
      json = Jason.encode!(data, pretty: true)
      ts = DateTime.utc_now() |> DateTime.add(-i * 3600) |> DateTime.to_iso8601(:basic)
      path = Path.join(@session_dir, "metrics-history-#{ts}.json")
      File.write!(path, json)
    end)

    Benchee.run(
      %{
        "find_latest_session" => fn ->
          File.ls!(@session_dir)
          |> Enum.filter(&String.starts_with?(&1, "metrics-history"))
          |> Enum.sort(:desc)
          |> List.first()
        end,
        "load_latest_session" => fn ->
          latest = File.ls!(@session_dir)
            |> Enum.filter(&String.starts_with?(&1, "metrics-history"))
            |> Enum.sort(:desc)
            |> List.first()

          if latest do
            path = Path.join(@session_dir, latest)
            json = File.read!(path)
            Jason.decode!(json)
          end
        end,
        "scan_all_sessions" => fn ->
          File.ls!(@session_dir)
          |> Enum.filter(&String.starts_with?(&1, "metrics-history"))
          |> Enum.map(fn file ->
            path = Path.join(@session_dir, file)
            %{size: File.stat!(path).size}
          end)
        end,
        "merge_sessions" => fn ->
          files = File.ls!(@session_dir)
            |> Enum.filter(&String.starts_with?(&1, "metrics-history"))
            |> Enum.take(2)

          merged = Enum.flat_map(files, fn file ->
            path = Path.join(@session_dir, file)
            json = File.read!(path)
            data = Jason.decode!(json)
            Map.get(data, "metrics", [])
          end)

          length(merged)
        end,
        "validate_session_integrity" => fn ->
          files = File.ls!(@session_dir)
            |> Enum.filter(&String.starts_with?(&1, "metrics-history"))

          Enum.all?(files, fn file ->
            path = Path.join(@session_dir, file)
            json = File.read!(path)
            case Jason.decode(json) do
              {:ok, data} -> Map.has_key?(data, "metrics") and Map.has_key?(data, "version")
              {:error, _} -> false
            end
          end)
        end,
        "corrupt_file_detection" => fn ->
          # Test detection of corrupt files
          corrupt_path = Path.join(@session_dir, "corrupt_test.json")
          File.write!(corrupt_path, "{invalid json")

          result = case File.read(corrupt_path) do
            {:ok, content} ->
              case Jason.decode(content) do
                {:ok, _} -> :valid
                {:error, _} -> :corrupt
              end
            {:error, _} -> :missing
          end

          File.rm!(corrupt_path)
          result
        end
      },
      warmup: 2,
      time: 10,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true},
        {Benchee.Formatters.HTML, file: Path.join(@results_dir, "session_recovery_#{timestamp}.html")}
      ]
    )

    IO.puts("\n[OK] Recovery scenario benchmarks complete\n")
  end

  # ===========================================================================
  # Summary
  # ===========================================================================

  defp print_summary(timestamp) do
    IO.puts("""

    ################################################################################
    #                                                                              #
    #                SESSION CONTEXT BENCHMARK SUITE COMPLETE                      #
    #                                                                              #
    ################################################################################

    Timestamp: #{timestamp}

    Results saved to:
      - #{@results_dir}/session_json_encode_#{timestamp}.html
      - #{@results_dir}/session_json_decode_#{timestamp}.html
      - #{@results_dir}/session_file_write_#{timestamp}.html
      - #{@results_dir}/session_file_read_#{timestamp}.html
      - #{@results_dir}/session_full_cycle_#{timestamp}.html
      - #{@results_dir}/session_compression_#{timestamp}.html
      - #{@results_dir}/session_recovery_#{timestamp}.html

    Performance Targets:
      - Session save (10k entries): <#{@targets.save_10k_entries_ms}ms
      - Session load (10k entries): <#{@targets.load_10k_entries_ms}ms
      - JSON encoding: >#{@targets.json_encode_per_sec} entries/sec
      - JSON decoding: >#{@targets.json_decode_per_sec} entries/sec
      - File write: >#{@targets.file_write_mb_sec}MB/sec
      - File read: >#{@targets.file_read_mb_sec}MB/sec

    NO MERCY / NO DOUBTS: All performance targets must be met for production readiness.

    ################################################################################
    """)
  end
end

# ===========================================================================
# Run the benchmark suite
# ===========================================================================

MetricsSessionContextBenchmark.run()
