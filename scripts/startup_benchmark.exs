#!/usr/bin/env elixir
# Prismatic Startup Benchmark Script
#
# Usage:
#   elixir scripts/startup_benchmark.exs [--detailed] [--json]
#
# This script measures application startup performance without the Mix
# infrastructure, avoiding OTP 28 compatibility issues with timeout.

# Set environment if not already set
unless System.get_env("MIX_ENV") do
  System.put_env("MIX_ENV", "dev")
end

defmodule StartupBenchmark do
  def main(args) do
    opts = parse_args(args)

    IO.puts("\n" <> String.duplicate("=", 60))
    IO.puts("Prismatic Startup Benchmark")
    IO.puts("Timestamp: #{DateTime.utc_now()}")
    IO.puts(String.duplicate("=", 60) <> "\n")

    # Pre-startup state
    pre_memory = :erlang.memory()
    pre_processes = length(Process.list())
    pre_modules = length(:code.all_loaded())

    IO.puts("Pre-startup state:")
    IO.puts("  Memory: #{format_bytes(pre_memory[:total])}")
    IO.puts("  Processes: #{pre_processes}")
    IO.puts("  Modules: #{pre_modules}\n")

    # Measure startup
    start_mono = System.monotonic_time(:millisecond)

    result = Application.ensure_all_started(:prismatic)

    init_time_ms = System.monotonic_time(:millisecond) - start_mono

    case result do
      {:ok, apps} ->
        IO.puts("✅ Application started successfully")
        IO.puts("   Apps: #{apps |> length} (#{apps |> Enum.map(&to_string/1) |> Enum.join(", ")})\n")

        # Post-startup state (immediate)
        post_memory = :erlang.memory()
        post_processes = length(Process.list())
        post_modules = length(:code.all_loaded())

        IO.puts("Post-startup state (immediate):")
        IO.puts("  Memory: #{format_bytes(post_memory[:total])}")
        IO.puts("  Processes: #{post_processes}")
        IO.puts("  Modules: #{post_modules}\n")

        IO.puts("Δ (delta):")
        IO.puts("  Memory: #{format_bytes(post_memory[:total] - pre_memory[:total])}")
        IO.puts("  Processes: #{post_processes - pre_processes}")
        IO.puts("  Modules: #{post_modules - pre_modules}\n")

        IO.puts("Timing:")
        IO.puts("  Init time: #{init_time_ms}ms")
        IO.puts("  Per-app avg: #{Float.round(init_time_ms / length(apps), 2)}ms\n")

        # Memory breakdown
        IO.puts("Memory breakdown (post-startup):")
        IO.puts("  Total: #{format_bytes(post_memory[:total])}")
        IO.puts("  Processes: #{format_bytes(post_memory[:processes])}")
        IO.puts("  Atoms: #{format_bytes(post_memory[:atom])}")
        IO.puts("  Binary: #{format_bytes(post_memory[:binary])}")
        IO.puts("  ETS: #{format_bytes(post_memory[:ets])}\n")

        # Detailed metrics if requested
        if opts[:detailed] do
          detailed_metrics()
        end

        # JSON output if requested
        if opts[:json] do
          output_json(%{
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            init_time_ms: init_time_ms,
            apps_started: length(apps),
            memory: %{
              total: post_memory[:total],
              delta: post_memory[:total] - pre_memory[:total],
              processes: post_memory[:processes],
              atoms: post_memory[:atom],
              binary: post_memory[:binary],
              ets: post_memory[:ets]
            },
            processes: %{
              total: post_processes,
              delta: post_processes - pre_processes
            },
            modules: %{
              total: post_modules,
              delta: post_modules - pre_modules
            }
          })
        end

        IO.puts("✅ Benchmark complete\n")

      {:error, reason} ->
        IO.puts("❌ Application failed to start: #{inspect(reason)}\n")
    end
  end

  defp parse_args(args) do
    %{
      detailed: Enum.member?(args, "--detailed"),
      json: Enum.member?(args, "--json")
    }
  end

  defp format_bytes(bytes) when is_integer(bytes) do
    cond do
      bytes > 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 2)} GB"
      bytes > 1_000_000 -> "#{Float.round(bytes / 1_000_000, 2)} MB"
      bytes > 1_000 -> "#{Float.round(bytes / 1_000, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp detailed_metrics do
    IO.puts("Detailed Metrics:\n")

    # Check registry status if available
    if Code.ensure_loaded?(Prismatic.UnifiedRegistry) do
      try do
        agent_count = Prismatic.UnifiedRegistry.get_agent_count()
        command_count = Prismatic.UnifiedRegistry.get_command_count()

        IO.puts("Unified Registry (may be loading async):")
        IO.puts("  Agents: #{agent_count}")
        IO.puts("  Commands: #{command_count}\n")
      rescue
        _ -> IO.puts("Registry not yet initialized\n")
      end
    end

    # Check for DynamicStatisticsEngine
    if Code.ensure_loaded?(Prismatic.DynamicStatisticsEngine) do
      try do
        case :erlang.whereis(Prismatic.DynamicStatisticsEngine) do
          :undefined ->
            IO.puts("DynamicStatisticsEngine: not yet running\n")

          pid when is_pid(pid) ->
            IO.puts("DynamicStatisticsEngine: running (pid: #{inspect(pid)})\n")
        end
      rescue
        _ -> IO.puts("DynamicStatisticsEngine: not available\n")
      end
    end
  end

  defp output_json(data) do
    IO.puts("\n--- JSON Output (for CI integration) ---")
    IO.puts(Jason.encode!(data, pretty: true))
    IO.puts("--- End JSON ---\n")
  end
end

# Run the benchmark
StartupBenchmark.main(System.argv())
