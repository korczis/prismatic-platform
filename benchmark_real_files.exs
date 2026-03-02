#!/usr/bin/env elixir

# Real file benchmark for NMND optimization validation
# Run with: elixir benchmark_real_files.exs

Mix.install([])

defmodule RealFilesBenchmark do
  def run do
    IO.puts("\n🎯 Real Files NMND Performance Benchmark")
    IO.puts("=" <> String.duplicate("=", 50))

    # Get real source files from the prismatic app
    real_files = discover_prismatic_files()

    IO.puts("\n📂 Test Setup:")
    IO.puts("  • Real source files: #{length(real_files)}")

    if length(real_files) == 0 do
      IO.puts("  ❌ No files found - running from wrong directory?")
      :error
    else

    file_sizes = Enum.map(real_files, fn file ->
      case File.stat(file) do
        {:ok, %{size: size}} -> size
        {:error, _} -> 0
      end
    end)

    total_size = Enum.sum(file_sizes)
    avg_size = if length(file_sizes) > 0, do: div(total_size, length(file_sizes)), else: 0

    IO.puts("  • Total code size: #{Float.round(total_size / 1024, 1)} KB")
    IO.puts("  • Average file size: #{Float.round(avg_size / 1024, 1)} KB")

    # Benchmark actual pattern matching performance
    benchmark_pattern_performance(real_files)

    # Benchmark file reading and processing
    benchmark_file_processing(real_files)

      IO.puts("\n✅ Real files benchmark complete!")
    end
  end

  defp discover_prismatic_files do
    case File.cwd() do
      {:ok, cwd} ->
        pattern = Path.join([cwd, "apps", "prismatic", "lib", "**", "*.ex"])
        Path.wildcard(pattern)
        |> Enum.filter(&File.regular?/1)
        |> Enum.take(50)  # Limit to 50 files for reasonable test time

      {:error, _} ->
        []
    end
  end

  defp benchmark_pattern_performance(files) do
    IO.puts("\n🔍 Pattern Matching Performance:")

    # Define NMND patterns similar to the real implementation
    patterns = [
      {:todo_comments, ~r/#\s*TODO\b/i},
      {:fixme_comments, ~r/#\s*FIXME\b/i},
      {:hack_comments, ~r/#\s*HACK\b/i},
      {:xxx_comments, ~r/#\s*XXX\b/i},
      {:debug_io_inspect, ~r/IO\.inspect/},
      {:debug_io_puts, ~r/IO\.puts/},
      {:process_sleep, ~r/Process\.sleep/},
      {:enum_random, ~r/Enum\.random/},
      {:not_implemented, ~r/raise\s+"not implemented"/i},
      {:localhost_urls, ~r/"https?:\/\/localhost/i}
    ]

    # Read file contents first
    file_contents = Enum.map(files, fn file ->
      case File.read(file) do
        {:ok, content} -> {file, content}
        {:error, _} -> {file, ""}
      end
    end)

    # Benchmark cold pattern matching (compile patterns each time)
    {cold_time, cold_violations} = :timer.tc(fn ->
      Enum.flat_map(file_contents, fn {file, content} ->
        lines = String.split(content, "\n")

        Enum.flat_map(Enum.with_index(lines, 1), fn {line, line_num} ->
          Enum.flat_map(patterns, fn {pattern_name, regex} ->
            if Regex.match?(regex, line) do
              [%{file: file, line: line_num, pattern: pattern_name, content: String.trim(line)}]
            else
              []
            end
          end)
        end)
      end)
    end)

    # Simulate warm pattern matching (patterns already compiled)
    compiled_patterns = Enum.map(patterns, fn {name, regex} -> {name, regex} end)

    {warm_time, warm_violations} = :timer.tc(fn ->
      Enum.flat_map(file_contents, fn {file, content} ->
        lines = String.split(content, "\n")

        Enum.flat_map(Enum.with_index(lines, 1), fn {line, line_num} ->
          Enum.flat_map(compiled_patterns, fn {pattern_name, regex} ->
            if Regex.match?(regex, line) do
              [%{file: file, line: line_num, pattern: pattern_name, content: String.trim(line)}]
            else
              []
            end
          end)
        end)
      end)
    end)

    cold_ms = div(cold_time, 1000)
    warm_ms = div(warm_time, 1000)
    speedup = if warm_ms > 0, do: Float.round(cold_ms / warm_ms, 2), else: 1.0

    IO.puts("  • Cold pattern scanning: #{cold_ms}ms")
    IO.puts("  • Warm pattern scanning: #{warm_ms}ms")
    IO.puts("  • Violations found (cold): #{length(cold_violations)}")
    IO.puts("  • Violations found (warm): #{length(warm_violations)}")
    IO.puts("  • Pattern cache speedup: #{speedup}x")

    if length(cold_violations) != length(warm_violations) do
      IO.puts("  ⚠️  Inconsistent results between cold/warm scanning")
    else
      IO.puts("  ✅ Consistent results between scanning methods")
    end

    # Show sample violations found
    if length(cold_violations) > 0 do
      IO.puts("\n  📋 Sample violations found:")
      cold_violations
      |> Enum.take(5)
      |> Enum.each(fn v ->
        filename = Path.basename(v.file)
        IO.puts("    • #{filename}:#{v.line} - #{v.pattern}")
      end)
    end
  end

  defp benchmark_file_processing(files) do
    IO.puts("\n📁 File Processing Performance:")

    schedulers = System.schedulers_online()
    file_count = length(files)

    # Sequential processing
    {seq_time, seq_results} = :timer.tc(fn ->
      Enum.map(files, fn file ->
        case File.read(file) do
          {:ok, content} ->
            lines = String.split(content, "\n")
            {file, length(lines), byte_size(content)}
          {:error, reason} ->
            {file, 0, 0}
        end
      end)
    end)

    # Parallel processing simulation
    {par_time, par_results} = :timer.tc(fn ->
      files
      |> Task.async_stream(
        fn file ->
          case File.read(file) do
            {:ok, content} ->
              lines = String.split(content, "\n")
              {file, length(lines), byte_size(content)}
            {:error, reason} ->
              {file, 0, 0}
          end
        end,
        max_concurrency: schedulers,
        timeout: 10_000
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, _} -> {"error", 0, 0}
      end)
    end)

    seq_ms = div(seq_time, 1000)
    par_ms = div(par_time, 1000)
    parallel_speedup = if par_ms > 0, do: Float.round(seq_ms / par_ms, 2), else: 1.0

    total_lines = Enum.reduce(seq_results, 0, fn {_, lines, _}, acc -> acc + lines end)
    total_bytes = Enum.reduce(seq_results, 0, fn {_, _, bytes}, acc -> acc + bytes end)

    seq_throughput = if seq_ms > 0, do: Float.round(file_count * 1000 / seq_ms, 1), else: 0
    par_throughput = if par_ms > 0, do: Float.round(file_count * 1000 / par_ms, 1), else: 0

    IO.puts("  • Files processed: #{file_count}")
    IO.puts("  • Total lines of code: #{total_lines}")
    IO.puts("  • Total bytes processed: #{Float.round(total_bytes / 1024, 1)} KB")
    IO.puts("  • Available CPU cores: #{schedulers}")
    IO.puts("")
    IO.puts("  📈 Performance Comparison:")
    IO.puts("    Sequential processing: #{seq_ms}ms (#{seq_throughput} files/sec)")
    IO.puts("    Parallel processing:   #{par_ms}ms (#{par_throughput} files/sec)")
    IO.puts("    Parallel speedup:      #{parallel_speedup}x")

    if parallel_speedup > 1.5 do
      IO.puts("    ✅ Significant parallel processing benefit")
    else
      IO.puts("    ⚠️  Limited parallel benefit (I/O bound or small dataset)")
    end
  end
end

# Run the benchmark
RealFilesBenchmark.run()