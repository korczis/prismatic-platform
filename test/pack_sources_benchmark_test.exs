defmodule Scripts.PackSourcesBenchmarkTest do
  @moduledoc """
  Performance benchmarks for scripts/pack-sources.sh

  Measures performance across different modes and options.
  Run with: mix test test/scripts/pack_sources_benchmark_test.exs

  ARCHER SUPREME MANDATE: Comprehensive performance testing for production readiness.
  """

  use ExUnit.Case, async: false

  @moduletag :benchmark
  @moduletag timeout: :infinity

  @script_path "scripts/pack-sources.sh"
  @output_dir System.tmp_dir!()
  @benchmark_runs 3

  setup_all do
    # Ensure we're in project root
    File.cd!(Path.expand("../..", __DIR__))

    # Clean up any previous test artifacts
    cleanup_test_artifacts()

    on_exit(fn -> cleanup_test_artifacts() end)

    :ok
  end

  defp cleanup_test_artifacts do
    @output_dir
    |> File.ls!()
    |> Enum.filter(&String.starts_with?(&1, "prismatic-platform-"))
    |> Enum.each(fn file ->
      path = Path.join(@output_dir, file)
      if File.dir?(path), do: File.rm_rf!(path), else: File.rm(path)
    end)
  end

  describe "performance benchmarks" do
    @tag timeout: 600_000
    test "benchmark fast mode with different compression levels" do
      results =
        for level <- [0, 3, 6, 9] do
          times =
            for _run <- 1..@benchmark_runs do
              {time_us, {_output, 0}} =
                :timer.tc(fn ->
                  System.cmd("bash", [
                    @script_path,
                    "--fast",
                    "--compress",
                    "#{level}",
                    "--output-dir",
                    @output_dir
                  ])
                end)

              time_us / 1000  # Convert to milliseconds
            end

          avg_time = Enum.sum(times) / length(times)
          min_time = Enum.min(times)
          max_time = Enum.max(times)

          # Get file size
          zip_file = find_latest_zip("fast")
          size_bytes = if zip_file, do: File.stat!(zip_file).size, else: 0
          size_mb = size_bytes / 1024 / 1024

          %{
            compression_level: level,
            avg_time_ms: Float.round(avg_time, 2),
            min_time_ms: Float.round(min_time, 2),
            max_time_ms: Float.round(max_time, 2),
            size_mb: Float.round(size_mb, 2)
          }
        end

      # Print benchmark results
      IO.puts("\n")
      IO.puts("=" |> String.duplicate(70))
      IO.puts("COMPRESSION LEVEL BENCHMARK (Fast Mode, #{@benchmark_runs} runs each)")
      IO.puts("=" |> String.duplicate(70))
      IO.puts("")

      header = String.pad_trailing("Level", 10) <>
               String.pad_leading("Avg (ms)", 12) <>
               String.pad_leading("Min (ms)", 12) <>
               String.pad_leading("Max (ms)", 12) <>
               String.pad_leading("Size (MB)", 12)

      IO.puts(header)
      IO.puts("-" |> String.duplicate(70))

      for result <- results do
        row = String.pad_trailing("#{result.compression_level}", 10) <>
              String.pad_leading("#{result.avg_time_ms}", 12) <>
              String.pad_leading("#{result.min_time_ms}", 12) <>
              String.pad_leading("#{result.max_time_ms}", 12) <>
              String.pad_leading("#{result.size_mb}", 12)
        IO.puts(row)
      end

      IO.puts("=" |> String.duplicate(70))

      # All results should complete
      assert length(results) == 4
    end

    @tag timeout: 600_000
    test "benchmark estimate mode performance" do
      times =
        for _run <- 1..5 do
          {time_us, {_output, 0}} =
            :timer.tc(fn ->
              System.cmd("bash", [@script_path, "--estimate"])
            end)

          time_us / 1000
        end

      avg_time = Enum.sum(times) / length(times)
      min_time = Enum.min(times)
      max_time = Enum.max(times)

      IO.puts("\n")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("ESTIMATE MODE BENCHMARK (5 runs)")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("Average: #{Float.round(avg_time, 2)} ms")
      IO.puts("Min:     #{Float.round(min_time, 2)} ms")
      IO.puts("Max:     #{Float.round(max_time, 2)} ms")
      IO.puts("=" |> String.duplicate(50))

      # Estimate mode should be fast (under 1 second)
      assert avg_time < 1000, "Estimate mode should complete under 1 second"
    end

    @tag timeout: 600_000
    test "benchmark dry run performance" do
      times =
        for _run <- 1..5 do
          {time_us, {_output, 0}} =
            :timer.tc(fn ->
              System.cmd("bash", [@script_path, "--dry-run", "--verbose"])
            end)

          time_us / 1000
        end

      avg_time = Enum.sum(times) / length(times)

      IO.puts("\n")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("DRY RUN MODE BENCHMARK (5 runs)")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("Average: #{Float.round(avg_time, 2)} ms")
      IO.puts("=" |> String.duplicate(50))

      # Dry run should be very fast (under 100ms)
      assert avg_time < 100, "Dry run mode should complete under 100ms"
    end

    @tag timeout: 600_000
    test "benchmark manifest generation overhead" do
      # Without manifest
      {time_no_manifest_us, {_, 0}} =
        :timer.tc(fn ->
          System.cmd("bash", [
            @script_path,
            "--fast",
            "--output-dir",
            @output_dir
          ])
        end)

      time_no_manifest = time_no_manifest_us / 1000

      # With manifest
      {time_with_manifest_us, {_, 0}} =
        :timer.tc(fn ->
          System.cmd("bash", [
            @script_path,
            "--fast",
            "--manifest",
            "--output-dir",
            @output_dir
          ])
        end)

      time_with_manifest = time_with_manifest_us / 1000

      overhead = time_with_manifest - time_no_manifest
      overhead_percent = (overhead / time_no_manifest) * 100

      IO.puts("\n")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("MANIFEST GENERATION OVERHEAD")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("Without manifest: #{Float.round(time_no_manifest, 2)} ms")
      IO.puts("With manifest:    #{Float.round(time_with_manifest, 2)} ms")
      IO.puts("Overhead:         #{Float.round(overhead, 2)} ms (#{Float.round(overhead_percent, 1)}%)")
      IO.puts("=" |> String.duplicate(50))

      # Manifest overhead should be minimal (under 10% of total time)
      assert overhead_percent < 10, "Manifest generation should add less than 10% overhead"
    end

    @tag timeout: 600_000
    test "benchmark split archive performance" do
      # Create archive and split
      {time_us, {_, 0}} =
        :timer.tc(fn ->
          System.cmd("bash", [
            @script_path,
            "--fast",
            "--split",
            "--split-size",
            "30",
            "--output-dir",
            @output_dir
          ])
        end)

      time_ms = time_us / 1000

      # Count parts created
      parts_dir = find_parts_dir()
      parts_count = if parts_dir do
        Path.wildcard(Path.join(parts_dir, "*.zip")) |> length()
      else
        0
      end

      IO.puts("\n")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("SPLIT ARCHIVE BENCHMARK (30MB parts)")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("Total time: #{Float.round(time_ms, 2)} ms")
      IO.puts("Parts created: #{parts_count}")
      IO.puts("Avg per part: #{Float.round(time_ms / max(parts_count, 1), 2)} ms")
      IO.puts("=" |> String.duplicate(50))

      assert parts_count >= 2, "Should create multiple parts"
    end

    @tag timeout: 600_000
    test "benchmark file count and size analysis" do
      {_, 0} = System.cmd("bash", [
        @script_path,
        "--fast",
        "--output-dir",
        @output_dir
      ])

      zip_file = find_latest_zip("fast")

      # Get file count from zip listing
      {listing, 0} = System.cmd("unzip", ["-l", zip_file])
      lines = String.split(listing, "\n")
      file_count_line = Enum.find(lines, &String.contains?(&1, "files"))
      file_count = extract_file_count(file_count_line)

      # Get sizes
      %{size: compressed_size} = File.stat!(zip_file)

      # Estimate uncompressed size
      {du_output, 0} = System.cmd("unzip", ["-l", zip_file])
      total_line = Enum.find(String.split(du_output, "\n"), &String.match?(&1, ~r/^\s*\d+\s+\d+ files/))
      uncompressed_size = extract_uncompressed_size(total_line)

      compression_ratio = if uncompressed_size > 0 do
        Float.round((1 - compressed_size / uncompressed_size) * 100, 1)
      else
        0
      end

      IO.puts("\n")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("ARCHIVE ANALYSIS")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("File count: #{file_count}")
      IO.puts("Compressed size: #{Float.round(compressed_size / 1024 / 1024, 2)} MB")
      IO.puts("Uncompressed size: #{Float.round(uncompressed_size / 1024 / 1024, 2)} MB")
      IO.puts("Compression ratio: #{compression_ratio}%")
      IO.puts("=" |> String.duplicate(50))

      assert file_count > 10_000, "Should contain many files"
      assert compression_ratio > 0, "Should achieve positive compression"
    end
  end

  describe "scalability tests" do
    @tag timeout: 600_000
    test "verify consistent performance across runs" do
      times =
        for run <- 1..5 do
          {time_us, {_, 0}} =
            :timer.tc(fn ->
              System.cmd("bash", [
                @script_path,
                "--fast",
                "--compress",
                "6",
                "--output-dir",
                @output_dir
              ])
            end)

          time_us / 1000
        end

      avg_time = Enum.sum(times) / length(times)
      std_dev = calculate_std_dev(times, avg_time)
      coefficient_of_variation = (std_dev / avg_time) * 100

      IO.puts("\n")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("CONSISTENCY TEST (5 runs)")
      IO.puts("=" |> String.duplicate(50))
      IO.puts("Times: #{inspect(Enum.map(times, &Float.round(&1, 0)))}")
      IO.puts("Average: #{Float.round(avg_time, 2)} ms")
      IO.puts("Std Dev: #{Float.round(std_dev, 2)} ms")
      IO.puts("CV: #{Float.round(coefficient_of_variation, 1)}%")
      IO.puts("=" |> String.duplicate(50))

      # Coefficient of variation should be low (under 20%)
      assert coefficient_of_variation < 20, "Performance should be consistent (CV < 20%)"
    end
  end

  # Helper functions

  defp find_latest_zip(mode) do
    @output_dir
    |> File.ls!()
    |> Enum.filter(&String.match?(&1, ~r/prismatic-platform-#{mode}-.*\.zip$/))
    |> Enum.sort(:desc)
    |> List.first()
    |> case do
      nil -> nil
      file -> Path.join(@output_dir, file)
    end
  end

  defp find_parts_dir do
    @output_dir
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, "-parts"))
    |> Enum.sort(:desc)
    |> List.first()
    |> case do
      nil -> nil
      dir -> Path.join(@output_dir, dir)
    end
  end

  defp extract_file_count(nil), do: 0
  defp extract_file_count(line) do
    case Regex.run(~r/(\d+)\s+files/, line) do
      [_, count] -> String.to_integer(count)
      _ -> 0
    end
  end

  defp extract_uncompressed_size(nil), do: 0
  defp extract_uncompressed_size(line) do
    case Regex.run(~r/^\s*(\d+)/, line) do
      [_, size] -> String.to_integer(size)
      _ -> 0
    end
  end

  defp calculate_std_dev(values, mean) do
    variance =
      values
      |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    :math.sqrt(variance)
  end
end
