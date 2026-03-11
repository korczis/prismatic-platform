defmodule Mix.Tasks.Performance.Cleanup do
  @shortdoc "Clean up build artifacts and temporary files"

  @moduledoc """
  Clean up build artifacts, caches, and temporary files to free disk space
  and optimize system performance.

  ## Examples

      mix performance.cleanup                    # Standard cleanup
      mix performance.cleanup --aggressive       # Aggressive cleanup
      mix performance.cleanup --dry-run          # Show what would be cleaned
      mix performance.cleanup --cache-only       # Only cache cleanup
      mix performance.cleanup --build-only       # Only build artifacts

  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {options, _, _} =
      OptionParser.parse(args,
        switches: [
          aggressive: :boolean,
          dry_run: :boolean,
          cache_only: :boolean,
          build_only: :boolean,
          help: :boolean
        ],
        aliases: [
          a: :aggressive,
          d: :dry_run,
          c: :cache_only,
          b: :build_only,
          h: :help
        ]
      )

    if Map.get(options, :help) do
      show_help()
    else
      perform_cleanup(options)
    end
  end

  defp perform_cleanup(options) do
    dry_run = Map.get(options, :dry_run, false)

    Mix.Shell.IO.info("🧹 Starting Performance Cleanup")
    Mix.Shell.IO.info("Mode: #{if dry_run, do: "DRY RUN", else: "EXECUTION"}")
    Mix.Shell.IO.info("")

    # Calculate initial disk usage
    initial_usage = calculate_disk_usage()
    show_initial_usage(initial_usage)

    # Plan cleanup operations
    cleanup_plan = plan_cleanup(options, initial_usage)
    show_cleanup_plan(cleanup_plan, dry_run)

    # Execute cleanup if not dry run
    unless dry_run do
      execute_cleanup(cleanup_plan)

      # Show results
      final_usage = calculate_disk_usage()
      show_cleanup_results(initial_usage, final_usage)
    end

    Mix.Shell.IO.info("✅ Performance cleanup completed")
  end

  defp calculate_disk_usage do
    project_root = File.cwd!()

    directories = %{
      build: "_build",
      deps: "deps",
      node_modules: "sites/promo/node_modules",
      promo_public: "sites/promo/public",
      logs: "_build/dev/log",
      dialyzer: "priv/plts",
      temp: "tmp"
    }

    Enum.reduce(directories, %{}, fn {name, path}, acc ->
      full_path = Path.join(project_root, path)
      size = get_directory_size(full_path)
      Map.put(acc, name, %{path: full_path, size: size})
    end)
  end

  defp get_directory_size(path) do
    if File.exists?(path) do
      case System.cmd("du", ["-sh", path], stderr_to_stdout: true) do
        {output, 0} ->
          output
          |> String.trim()
          |> String.split("\t")
          |> List.first()
          |> parse_size_string()

        _ ->
          0
      end
    else
      0
    end
  end

  defp parse_size_string(size_str) when is_binary(size_str) do
    case Regex.run(~r/^([\d.]+)([KMGT]?)/, size_str) do
      [_, number_str, unit] ->
        {number, _} = Float.parse(number_str)

        case unit do
          "K" -> round(number * 1024)
          "M" -> round(number * 1024 * 1024)
          "G" -> round(number * 1024 * 1024 * 1024)
          "T" -> round(number * 1024 * 1024 * 1024 * 1024)
          _ -> round(number)
        end

      _ ->
        0
    end
  end

  defp parse_size_string(_), do: 0

  defp show_initial_usage(usage) do
    Mix.Shell.IO.info("💾 CURRENT DISK USAGE")

    total_size = Map.values(usage) |> Enum.map(& &1.size) |> Enum.sum()

    Enum.each(usage, fn {name, info} ->
      if info.size > 0 do
        Mix.Shell.IO.info(
          "  #{String.pad_trailing(to_string(name), 15)} #{format_bytes(info.size)}"
        )
      end
    end)

    Mix.Shell.IO.info("")
    Mix.Shell.IO.info("  Total tracked: #{format_bytes(total_size)}")
    Mix.Shell.IO.info("")
  end

  defp plan_cleanup(options, usage) do
    cleanup_operations = []

    cleanup_operations =
      if Map.get(options, :cache_only) do
        cleanup_operations ++ [:clean_deps_cache, :clean_hex_cache, :clean_npm_cache]
      else
        cleanup_operations ++
          [:clean_build, :clean_deps_cache, :clean_logs, :clean_dialyzer, :clean_temp]
      end

    cleanup_operations =
      if Map.get(options, :build_only) do
        [:clean_build, :clean_promo_build]
      else
        cleanup_operations
      end

    cleanup_operations =
      if Map.get(options, :aggressive) do
        cleanup_operations ++ [:clean_deps, :clean_npm_deps, :clean_hex_cache, :clean_git_cache]
      else
        cleanup_operations
      end

    # Filter operations based on what exists
    filter_applicable_operations(cleanup_operations, usage)
  end

  defp filter_applicable_operations(operations, usage) do
    Enum.filter(operations, fn op ->
      case op do
        :clean_build -> usage.build.size > 0
        :clean_deps -> usage.deps.size > 0
        :clean_deps_cache -> usage.deps.size > 0
        :clean_npm_deps -> usage.node_modules.size > 0
        :clean_promo_build -> usage.promo_public.size > 0
        :clean_logs -> usage.logs.size > 0
        :clean_dialyzer -> usage.dialyzer.size > 0
        :clean_temp -> usage.temp.size > 0
        # Always include cache cleanups
        _ -> true
      end
    end)
    |> Enum.uniq()
  end

  defp show_cleanup_plan(plan, dry_run) do
    Mix.Shell.IO.info("📋 CLEANUP PLAN:")

    Enum.each(plan, fn operation ->
      Mix.Shell.IO.info("  • #{operation_description(operation)}")
    end)

    Mix.Shell.IO.info("")

    if dry_run do
      Mix.Shell.IO.info("🔍 DRY RUN - No files will be deleted")
    else
      Mix.Shell.IO.info("⚠️  EXECUTION MODE - Files will be permanently deleted")
    end

    Mix.Shell.IO.info("")
  end

  defp operation_description(operation) do
    case operation do
      :clean_build -> "Remove _build directory (compiled artifacts)"
      :clean_deps -> "Remove deps directory (downloaded dependencies)"
      :clean_deps_cache -> "Clean dependency cache files"
      :clean_npm_deps -> "Remove node_modules directories"
      :clean_npm_cache -> "Clean npm cache"
      :clean_hex_cache -> "Clean Hex package cache"
      :clean_promo_build -> "Remove promo site build output"
      :clean_logs -> "Clean log files"
      :clean_dialyzer -> "Remove Dialyzer PLT files"
      :clean_temp -> "Clean temporary files"
      :clean_git_cache -> "Clean Git object cache"
    end
  end

  defp execute_cleanup(plan) do
    Enum.each(plan, fn operation ->
      Mix.Shell.IO.info("⚡ Executing: #{operation_description(operation)}")

      case execute_operation(operation) do
        :ok -> Mix.Shell.IO.info("  ✅ Completed")
        {:error, reason} -> Mix.Shell.IO.info("  ❌ Failed: #{reason}")
      end
    end)
  end

  defp execute_operation(operation) do
    try do
      case operation do
        :clean_build ->
          File.rm_rf("_build")
          :ok

        :clean_deps ->
          File.rm_rf("deps")
          :ok

        :clean_deps_cache ->
          File.rm_rf(".mix")
          :ok

        :clean_npm_deps ->
          File.rm_rf("sites/promo/node_modules")
          :ok

        :clean_npm_cache ->
          System.cmd("npm", ["cache", "clean", "--force"], stderr_to_stdout: true)
          :ok

        :clean_hex_cache ->
          System.cmd("mix", ["hex.clean"], stderr_to_stdout: true)
          :ok

        :clean_promo_build ->
          File.rm_rf("sites/promo/public")
          :ok

        :clean_logs ->
          File.rm_rf("_build/dev/log")
          File.rm_rf("_build/test/log")
          :ok

        :clean_dialyzer ->
          File.rm_rf("priv/plts")
          :ok

        :clean_temp ->
          File.rm_rf("tmp")
          File.rm_rf(".tmp")
          :ok

        :clean_git_cache ->
          System.cmd("git", ["gc", "--aggressive", "--prune=now"], stderr_to_stdout: true)
          :ok

        _ ->
          {:error, "Unknown operation"}
      end
    rescue
      error -> {:error, inspect(error)}
    end
  end

  defp show_cleanup_results(initial_usage, final_usage) do
    Mix.Shell.IO.info("📊 CLEANUP RESULTS")
    Mix.Shell.IO.info("")

    total_initial = Map.values(initial_usage) |> Enum.map(& &1.size) |> Enum.sum()
    total_final = Map.values(final_usage) |> Enum.map(& &1.size) |> Enum.sum()
    total_cleaned = total_initial - total_final

    # Show per-directory changes
    Enum.each(initial_usage, fn {name, initial_info} ->
      final_info = Map.get(final_usage, name, %{size: 0})

      if initial_info.size > 0 or final_info.size > 0 do
        change = initial_info.size - final_info.size
        show_directory_change(name, initial_info.size, final_info.size, change)
      end
    end)

    Mix.Shell.IO.info("")
    Mix.Shell.IO.info("💾 TOTAL SPACE FREED: #{format_bytes(total_cleaned)}")

    if total_cleaned > 0 do
      percentage = Float.round(total_cleaned / total_initial * 100, 1)
      Mix.Shell.IO.info("📈 Space reduction: #{percentage}%")
    end
  end

  defp show_directory_change(name, initial, final, change) do
    direction = if change > 0, do: "↓", else: "↑"
    color = if change > 0, do: :green, else: :yellow

    initial_str = format_bytes(initial)
    final_str = format_bytes(final)
    change_str = format_bytes(abs(change))

    message = "  #{String.pad_trailing(to_string(name), 15)} #{initial_str} → #{final_str}"

    if change != 0 do
      _updated_message = message <> " (#{direction} #{change_str})"
    end

    Mix.Shell.IO.info([color, message])
  end

  defp format_bytes(bytes) when is_integer(bytes) and bytes >= 0 do
    cond do
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 2)} GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 2)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 2)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_bytes(_), do: "0 B"

  defp show_help do
    Mix.Shell.IO.info("""
    Performance Cleanup - Build Artifacts and Cache Cleanup Tool

    USAGE:
        mix performance.cleanup [options]

    OPTIONS:
        --aggressive, -a     Perform aggressive cleanup (includes dependencies)
        --dry-run, -d        Show what would be cleaned without executing
        --cache-only, -c     Only clean cache files
        --build-only, -b     Only clean build artifacts
        --help, -h           Show this help message

    CLEANUP CATEGORIES:

        Build Artifacts:
        • _build directory (compiled Elixir code)
        • sites/promo/public (Zola build output)
        • Log files

        Cache Files:
        • Hex package cache
        • npm cache
        • Mix dependency cache
        • Dialyzer PLT files

        Dependencies (aggressive mode):
        • deps directory
        • node_modules directories
        • Git object cache

        Temporary Files:
        • tmp directories
        • Temporary build files

    EXAMPLES:
        mix performance.cleanup                    # Standard cleanup
        mix performance.cleanup --dry-run          # Preview cleanup
        mix performance.cleanup --aggressive       # Full cleanup including deps
        mix performance.cleanup --cache-only       # Only cache cleanup
        mix performance.cleanup --build-only       # Only build artifacts

    SAFETY:
        • Standard mode is safe for active development
        • Aggressive mode removes dependencies (requires re-download)
        • Always use --dry-run first to preview changes
        • Build artifacts can be recreated with mix compile

    SPACE SAVINGS:
        • Build cleanup: 100-500MB typical
        • Cache cleanup: 50-200MB typical
        • Aggressive mode: 500MB-2GB typical
    """)
  end
end
