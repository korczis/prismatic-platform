defmodule Mix.Tasks.Cache.Smart do
  @moduledoc """
  Intelligent cache and build artifact cleanup.

  Analyzes cache usage and selectively cleans stale or oversized
  artifacts while preserving frequently-used cached data.

  ## Usage

      mix cache.smart              # Analyze and suggest cleanup
      mix cache.smart --execute    # Actually perform cleanup
      mix cache.smart --force      # Deep clean (include PLTs)
      mix cache.smart --dry-run    # Show what would be cleaned
      mix cache.smart --json       # JSON output

  ## Cleanup Targets

  1. **Build artifacts** - _build/ stale compilation
  2. **Dependency cache** - deps/ outdated packages
  3. **Dialyzer PLTs** - priv/plts/ (--force only)
  4. **Test artifacts** - cover/, doc/ generated files
  5. **Editor artifacts** - .elixir_ls/, .lexical/

  ## Cleanup Strategies

  - **Selective**: Only remove stale/unused artifacts
  - **Aggressive**: Remove all caches (fresh build)
  - **Safe**: Preserve PLTs and frequently-used caches

  ## Exit Codes

  - 0: Cleanup successful or nothing to clean
  - 1: Cleanup errors occurred
  """

  use Mix.Task

  @shortdoc "Intelligent cache and build artifact cleanup"

  @switches [
    execute: :boolean,
    force: :boolean,
    dry_run: :boolean,
    json: :boolean,
    verbose: :boolean,
    aggressive: :boolean
  ]

  @cleanup_targets [
    %{
      name: :build_stale,
      path: "_build",
      pattern: "**/*.beam",
      description: "Stale BEAM files",
      priority: :high,
      force_only: false
    },
    %{
      name: :build_dev,
      path: "_build/dev",
      pattern: nil,
      description: "Development build",
      priority: :medium,
      force_only: false
    },
    %{
      name: :build_test,
      path: "_build/test",
      pattern: nil,
      description: "Test build",
      priority: :medium,
      force_only: false
    },
    %{
      name: :deps,
      path: "deps",
      pattern: nil,
      description: "Dependencies cache",
      priority: :low,
      force_only: false
    },
    %{
      name: :dialyzer_plt,
      path: "priv/plts",
      pattern: "*.plt*",
      description: "Dialyzer PLT cache",
      priority: :low,
      force_only: true
    },
    %{
      name: :cover,
      path: "cover",
      pattern: nil,
      description: "Coverage reports",
      priority: :high,
      force_only: false
    },
    %{
      name: :doc,
      path: "doc",
      pattern: nil,
      description: "Generated documentation",
      priority: :high,
      force_only: false
    },
    %{
      name: :elixir_ls,
      path: ".elixir_ls",
      pattern: nil,
      description: "ElixirLS cache",
      priority: :medium,
      force_only: false
    },
    %{
      name: :lexical,
      path: ".lexical",
      pattern: nil,
      description: "Lexical LSP cache",
      priority: :medium,
      force_only: false
    }
  ]

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    unless Map.get(opts, :json) do
      IO.puts("")
      IO.puts("\e[1;36m🧹 SMART CACHE CLEANUP\e[0m")
      IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
      IO.puts("")
    end

    # Analyze current cache state
    analysis = analyze_caches(opts)

    if Map.get(opts, :json) do
      IO.puts(Jason.encode!(analysis, pretty: true))
    else
      output_analysis(analysis, opts)

      if opts[:execute] || Map.get(opts, :dry_run) do
        perform_cleanup(analysis, opts)
      else
        IO.puts("")
        IO.puts("\e[33m💡 Run with --execute to perform cleanup\e[0m")
        IO.puts("\e[90m   Or --dry-run to preview changes\e[0m")
        IO.puts("")
      end
    end
  end

  defp analyze_caches(opts) do
    force = Map.get(opts, :force, false)

    targets =
      @cleanup_targets
      |> Enum.reject(fn t -> t.force_only && not force end)
      |> Enum.map(fn target ->
        path = Path.join(File.cwd!(), target.path)
        size = calculate_size(path, target.pattern)
        age = calculate_age(path)
        stale = is_stale?(path, age)

        Map.merge(target, %{
          full_path: path,
          exists: File.exists?(path),
          size_bytes: size,
          size_human: format_size(size),
          age_hours: age,
          stale: stale,
          recommended: should_clean?(target, size, stale, opts)
        })
      end)

    total_size =
      targets
      |> Enum.filter(& &1.recommended)
      |> Enum.map(& &1.size_bytes)
      |> Enum.sum()

    reclaimable =
      targets
      |> Enum.filter(& &1.exists)
      |> Enum.map(& &1.size_bytes)
      |> Enum.sum()

    %{
      targets: targets,
      total_reclaimable_bytes: reclaimable,
      total_reclaimable_human: format_size(reclaimable),
      recommended_cleanup_bytes: total_size,
      recommended_cleanup_human: format_size(total_size),
      force_mode: force,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp calculate_size(path, nil) do
    if File.dir?(path) do
      {output, 0} = System.cmd("du", ["-sb", path], stderr_to_stdout: true)

      output
      |> String.split()
      |> List.first()
      |> String.to_integer()
    else
      0
    end
  rescue
    _ -> 0
  end

  defp calculate_size(path, pattern) do
    if File.dir?(path) do
      Path.join(path, pattern)
      |> Path.wildcard()
      |> Enum.reduce(0, fn file, acc ->
        case File.stat(file) do
          {:ok, %{size: size}} -> acc + size
          _ -> acc
        end
      end)
    else
      0
    end
  rescue
    _ -> 0
  end

  defp calculate_age(path) do
    case File.stat(path) do
      {:ok, %{mtime: mtime}} ->
        mtime_unix = to_unix(mtime)
        now_unix = System.os_time(:second)
        div(now_unix - mtime_unix, 3600)

      _ ->
        0
    end
  rescue
    _ -> 0
  end

  defp to_unix({{y, m, d}, {h, min, s}}) do
    NaiveDateTime.new!(y, m, d, h, min, s)
    |> DateTime.from_naive!("Etc/UTC")
    |> DateTime.to_unix()
  end

  defp is_stale?(path, age_hours) do
    # Older than 1 week
    File.exists?(path) && age_hours > 168
  end

  defp should_clean?(target, size, stale, opts) do
    cond do
      # Always recommend if aggressive mode
      Map.get(opts, :aggressive) && size > 0 -> true
      # Skip if doesn't exist or empty
      size == 0 -> false
      # High priority stale targets
      target.priority == :high && stale -> true
      # Medium priority if large (>100MB) and stale
      target.priority == :medium && size > 100_000_000 && stale -> true
      # Generated files (cover, doc) always cleanable
      target.name in [:cover, :doc] && size > 0 -> true
      # Editor caches if stale
      target.name in [:elixir_ls, :lexical] && stale -> true
      # Default: don't recommend
      true -> false
    end
  end

  defp output_analysis(analysis, _opts) do
    IO.puts("\e[1m📊 CACHE ANALYSIS\e[0m")
    IO.puts("")

    analysis.targets
    |> Enum.filter(& &1.exists)
    |> Enum.sort_by(&(-&1.size_bytes))
    |> Enum.each(fn target ->
      status =
        cond do
          target.recommended -> "\e[33m⚠️ \e[0m"
          target.stale -> "\e[90m⏰\e[0m"
          true -> "\e[32m✓\e[0m"
        end

      rec_marker = if target.recommended, do: " \e[33m[RECOMMEND]\e[0m", else: ""

      name = String.pad_trailing(target.description, 25)
      size = String.pad_leading(target.size_human, 10)

      age_str =
        if target.age_hours > 0 do
          cond do
            target.age_hours < 24 -> "#{target.age_hours}h"
            target.age_hours < 168 -> "#{div(target.age_hours, 24)}d"
            true -> "#{div(target.age_hours, 168)}w"
          end
        else
          "-"
        end

      IO.puts("  #{status} #{name} #{size}  \e[90m(#{age_str})\e[0m#{rec_marker}")
    end)

    IO.puts("")
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")
    IO.puts("  Total reclaimable:     #{analysis.total_reclaimable_human}")
    IO.puts("  Recommended cleanup:   \e[33m#{analysis.recommended_cleanup_human}\e[0m")

    if analysis.force_mode do
      IO.puts("  \e[31mForce mode: PLT caches included\e[0m")
    end
  end

  defp perform_cleanup(analysis, opts) do
    targets_to_clean =
      analysis.targets
      |> Enum.filter(& &1.recommended)

    if Enum.empty?(targets_to_clean) do
      IO.puts("")
      IO.puts("\e[32m✅ Nothing to clean!\e[0m")
      IO.puts("")
    else
      do_cleanup(targets_to_clean, opts)
    end
  end

  defp do_cleanup(targets_to_clean, opts) do
    dry_run = Map.get(opts, :dry_run, false)

    IO.puts("")

    if dry_run do
      IO.puts("\e[36m🔍 DRY RUN - No changes will be made\e[0m")
    else
      IO.puts("\e[33m🧹 Performing cleanup...\e[0m")
    end

    IO.puts("")

    results =
      Enum.map(targets_to_clean, fn target ->
        if dry_run do
          IO.puts("  Would clean: #{target.description} (#{target.size_human})")
          {:ok, target}
        else
          case clean_target(target) do
            :ok ->
              IO.puts("  \e[32m✓\e[0m Cleaned: #{target.description} (#{target.size_human})")
              {:ok, target}

            {:error, reason} ->
              IO.puts("  \e[31m✗\e[0m Failed: #{target.description} - #{reason}")
              {:error, target, reason}
          end
        end
      end)

    successful =
      Enum.count(results, fn
        {:ok, _} -> true
        _ -> false
      end)

    failed =
      Enum.count(results, fn
        {:error, _, _} -> true
        _ -> false
      end)

    cleaned_size =
      results
      |> Enum.filter(fn
        {:ok, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:ok, t} -> t.size_bytes end)
      |> Enum.sum()

    IO.puts("")
    IO.puts("\e[90m━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\e[0m")

    if dry_run do
      IO.puts("  Would free: #{format_size(cleaned_size)}")
    else
      if failed > 0 do
        IO.puts(
          "  \e[33m#{successful} cleaned, #{failed} failed\e[0m - Freed #{format_size(cleaned_size)}"
        )
      else
        IO.puts(
          "  \e[32m✅ #{successful} targets cleaned\e[0m - Freed #{format_size(cleaned_size)}"
        )
      end
    end

    IO.puts("")

    if failed > 0 && not dry_run do
      System.halt(1)
    end
  end

  defp clean_target(%{full_path: path, pattern: nil}) do
    if File.dir?(path) do
      File.rm_rf!(path)
      :ok
    else
      :ok
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp clean_target(%{full_path: path, pattern: pattern}) do
    if File.dir?(path) do
      Path.join(path, pattern)
      |> Path.wildcard()
      |> Enum.each(&File.rm!/1)

      :ok
    else
      :ok
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"
  defp format_size(bytes) when bytes < 1_048_576, do: "#{Float.round(bytes / 1024, 1)} KB"

  defp format_size(bytes) when bytes < 1_073_741_824,
    do: "#{Float.round(bytes / 1_048_576, 1)} MB"

  defp format_size(bytes), do: "#{Float.round(bytes / 1_073_741_824, 2)} GB"
end
