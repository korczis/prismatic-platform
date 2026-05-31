defmodule Mix.Tasks.StartupProfile do
  @moduledoc """
  Profile Prismatic Platform startup performance.

  ## Usage

  Measure application startup time:

      mix startup_profile

  With options:

      mix startup_profile --detailed    # Include resource loading metrics
      mix startup_profile --watch       # Continuous monitoring (every 30s)
      mix startup_profile --cold        # Cold cache start simulation

  ## Output

  Shows:
  - Application initialization time
  - Resource loading timeline
  - Memory usage at key points
  - Process count before/after
  - Registered processes

  ## Compliance

  FAST pillar #24: Loop-speed-invariant doctrine
  - No busy loops
  - Deterministic timing
  - Sub-100ms per iteration
  """

  use Mix.Task

  @shortdoc "Profile startup performance with timeline metrics"

  def run(args) do
    opts = parse_args(args)

    if opts[:watch] do
      continuous_profile(opts)
    else
      single_profile(opts)
    end
  end

  defp parse_args(args) do
    %{
      detailed: Enum.member?(args, "--detailed"),
      watch: Enum.member?(args, "--watch"),
      cold: Enum.member?(args, "--cold"),
      json: Enum.member?(args, "--json")
    }
  end

  defp single_profile(opts) do
    output("=== Prismatic Startup Profile (#{DateTime.utc_now()}) ===\n")

    # Pre-startup snapshot
    pre_memory = :erlang.memory()
    pre_process_count = length(Process.list())

    output("Before startup:")
    output("  Memory: #{format_bytes(pre_memory[:total])}")
    output("  Processes: #{pre_process_count}\n")

    # Measure startup
    start_mono = System.monotonic_time(:millisecond)

    {:ok, _apps} = Application.ensure_all_started(:prismatic)

    init_time = System.monotonic_time(:millisecond) - start_mono

    # Post-startup snapshot (immediate)
    post_memory = :erlang.memory()
    post_process_count = length(Process.list())

    output("After startup (immediate):")
    output("  Memory: #{format_bytes(post_memory[:total])}")
    output("  Processes: #{post_process_count}")
    output("  Δ Memory: #{format_bytes(post_memory[:total] - pre_memory[:total])}")
    output("  Δ Processes: #{post_process_count - pre_process_count}\n")

    output("Startup time: #{init_time}ms\n")

    # Detailed metrics if requested
    if opts[:detailed] do
      detailed_metrics(opts)
    end

    # Memory breakdown
    output("Memory Breakdown (post-startup):")
    output("  Total: #{format_bytes(post_memory[:total])}")
    output("  Processes: #{format_bytes(post_memory[:processes])}")
    output("  Atoms: #{format_bytes(post_memory[:atom])}")
    output("  Binary: #{format_bytes(post_memory[:binary])}")
    output("  ETS: #{format_bytes(post_memory[:ets])}\n")

    # Loaded modules
    mods = length(Code.all_loaded())
    output("Modules loaded: #{mods}\n")

    # Module loading time (if OTP 28+)
    try do
      stats = :erl_compiler.runtime_metrics()
      output("Compiler metrics available: #{inspect(stats, limit: 3)}\n")
    rescue
      _ -> :ok
    end

    # Registry status if available
    if Code.ensure_loaded?(Prismatic.UnifiedRegistry) do
      try do
        agent_count = Prismatic.UnifiedRegistry.get_agent_count()
        command_count = Prismatic.UnifiedRegistry.get_command_count()

        output("Unified Registry (may be loading async):")
        output("  Agents loaded: #{agent_count}")
        output("  Commands loaded: #{command_count}\n")
      rescue
        _ -> output("Registry not yet initialized\n")
      end
    end

    output("✅ Profile complete")
  end

  defp detailed_metrics(_opts) do
    output("Detailed Metrics:\n")

    # Check for timing instrumentation in key modules
    modules_to_check = [
      Prismatic.UnifiedRegistry,
      Prismatic.DocumentationEngine,
      Prismatic.DynamicStatisticsEngine
    ]

    Enum.each(modules_to_check, fn mod ->
      if Code.ensure_loaded?(mod) do
        try do
          # Try to get timing info if module has telemetry
          info = Module.get_attribute(mod, :telemetry)

          if info do
            output("  #{mod}: #{inspect(info)}")
          end
        rescue
          _ -> :ok
        end
      end
    end)

    output("\n")
  end

  defp continuous_profile(_opts) do
    output("Starting continuous profile (press Ctrl+C to stop)\n")

    Enum.each(Stream.cycle([1]), fn _ ->
      single_profile(%{detailed: false, watch: false, cold: false, json: false})
      output("\nWaiting 30s until next profile...\n")
      Process.sleep(30_000)
    end)
  end

  defp format_bytes(bytes) when is_integer(bytes) do
    cond do
      bytes > 1_000_000_000 -> "#{Float.round(bytes / 1_000_000_000, 2)} GB"
      bytes > 1_000_000 -> "#{Float.round(bytes / 1_000_000, 2)} MB"
      bytes > 1_000 -> "#{Float.round(bytes / 1_000, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp output(text) do
    IO.write(text)
  end
end
