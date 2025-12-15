defmodule Mix.Tasks.Warnings do
  @shortdoc "Runtime warning management - list, fix, stats, export"

  @moduledoc """
  Runtime warning management commands.

  ## Commands

      mix warnings              # Show summary
      mix warnings.list         # List all stored warnings
      mix warnings.fix          # Auto-fix all fixable warnings
      mix warnings.stats        # Show statistics
      mix warnings.export       # Export warnings to JSON

  ## Options

      --status STATUS    Filter by status (new, acknowledged, fixing, fixed, wont_fix)
      --category CAT     Filter by category (compile, credo, runtime, etc.)
      --limit N          Limit number of results (default: 100)
      --auto-commit      Auto-commit fixes (default: true)
      --no-auto-commit   Disable auto-commit

  ## Examples

      # List all new warnings
      mix warnings.list --status new

      # Fix compilation warnings only
      mix warnings.fix --category compile

      # Export warnings to JSON
      mix warnings.export --output warnings.json

  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {opts, remaining, _} =
      OptionParser.parse(args,
        strict: [
          status: :string,
          category: :string,
          limit: :integer,
          output: :string,
          auto_commit: :boolean
        ],
        aliases: [s: :status, c: :category, l: :limit, o: :output]
      )

    # Start application for database access
    Mix.Task.run("app.start", ["--no-start"])
    Application.ensure_all_started(:prismatic)

    case remaining do
      [] -> show_summary(opts)
      ["list" | _] -> list_warnings(opts)
      ["fix" | _] -> fix_warnings(opts)
      ["stats" | _] -> show_stats(opts)
      ["export" | _] -> export_warnings(opts)
      _ -> Mix.shell().info("Unknown command. Use: list, fix, stats, export")
    end
  end

  defp show_summary(_opts) do
    alias Prismatic.Healing.WarningStore

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════╗
    ║              RUNTIME WARNING MANAGEMENT                      ║
    ╚══════════════════════════════════════════════════════════════╝

    Commands:
      mix warnings.list         List all stored warnings
      mix warnings.fix          Auto-fix all fixable warnings
      mix warnings.stats        Show warning statistics
      mix warnings.export       Export warnings to JSON

    Options:
      --status STATUS    Filter by status
      --category CAT     Filter by category
      --limit N          Limit results
      --auto-commit      Auto-commit fixes (default)
      --no-auto-commit   Disable auto-commit
    """)

    # Show quick stats
    case WarningStore.get_stats() do
      {:ok, stats} ->
        Mix.shell().info("""

        Quick Stats:
          Total warnings:     #{stats.total}
          New (unfixed):      #{Map.get(stats.by_status, :new, 0)}
          Fixed:              #{Map.get(stats.by_status, :fixed, 0)}
          Auto-fixable:       #{count_auto_fixable()}

        Use 'mix warnings.stats' for detailed statistics.
        """)

      {:error, _} ->
        Mix.shell().info("\nNo warnings stored yet.")
    end
  end

  defp list_warnings(opts) do
    alias Prismatic.Healing.WarningStore

    status = Map.get(opts, :status) && String.to_existing_atom(Map.get(opts, :status))
    limit = Map.get(opts, :limit, 100)

    warnings =
      if status do
        WarningStore.get_warnings_by_status(status)
      else
        WarningStore.list_warnings(limit: limit)
      end

    if Enum.empty?(warnings) do
      Mix.shell().info("No warnings found.")
    else
      Mix.shell().info("""

      ╔══════════════════════════════════════════════════════════════╗
      ║                    STORED WARNINGS                           ║
      ╚══════════════════════════════════════════════════════════════╝
      """)

      Enum.each(warnings, fn warning ->
        display_warning(warning)
      end)

      Mix.shell().info("\nTotal: #{length(warnings)} warnings")
    end
  end

  defp fix_warnings(opts) do
    alias Prismatic.Healing.AutoFixer

    auto_commit = Keyword.get(opts, :auto_commit, true)
    category = Map.get(opts, :category) && String.to_existing_atom(Map.get(opts, :category))

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════╗
    ║                    AUTO-FIX WARNINGS                         ║
    ╚══════════════════════════════════════════════════════════════╝

    Mode: #{if auto_commit, do: "FULL AUTO (fix + commit)", else: "Fix only"}
    Category: #{category || "all"}

    Starting auto-fix...
    """)

    results =
      case category do
        :compile ->
          AutoFixer.fix_compilation_warnings()

        :credo ->
          AutoFixer.fix_credo_violations()

        nil ->
          if auto_commit do
            AutoFixer.fix_all_and_commit()
          else
            AutoFixer.fix_all_warnings()
          end

        _ ->
          Mix.shell().error("Unknown category: #{category}")
          %{fixed: 0, skipped: 0, errors: 0}
      end

    Mix.shell().info("""

    ════════════════════════════════════════════════════════════════
    RESULTS
    ════════════════════════════════════════════════════════════════

    ✅ Fixed:    #{results.fixed}
    ⏭️  Skipped:  #{results.skipped}
    ❌ Errors:   #{results.errors}

    #{if Map.get(results, :committed, 0) > 0, do: "📝 Committed: #{results.committed}", else: ""}
    """)
  end

  defp show_stats(_opts) do
    alias Prismatic.Healing.WarningStore

    case WarningStore.get_stats() do
      {:ok, stats} ->
        Mix.shell().info("""

        ╔══════════════════════════════════════════════════════════════╗
        ║                  WARNING STATISTICS                          ║
        ╚══════════════════════════════════════════════════════════════╝

        OVERVIEW
        ────────────────────────────────────────────────────────────────
        Total Warnings:       #{stats.total}
        Auto-Fixable:         #{count_auto_fixable()}
        Fix Success Rate:     #{calculate_fix_rate(stats)}%

        BY STATUS
        ────────────────────────────────────────────────────────────────
        #{format_status_stats(stats.by_status)}

        BY CATEGORY
        ────────────────────────────────────────────────────────────────
        #{format_category_stats(stats.by_category)}

        RECENT ACTIVITY
        ────────────────────────────────────────────────────────────────
        Last 24h:             #{stats.recent_24h || 0} new warnings
        Last 7d:              #{stats.recent_7d || 0} new warnings

        """)

      {:error, _} ->
        Mix.shell().info("No statistics available. No warnings have been stored yet.")
    end
  end

  defp export_warnings(opts) do
    alias Prismatic.Healing.WarningStore

    output_file = opts[:output] || "warnings_export_#{Date.utc_today()}.json"

    warnings = WarningStore.list_warnings(limit: 10_000)

    export_data = %{
      exported_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      total_count: length(warnings),
      warnings:
        Enum.map(warnings, fn w ->
          %{
            id: w.id,
            message: w.message,
            category: w.category,
            status: w.status,
            source_file: w.source_file,
            source_line: w.source_line,
            count: w.count,
            first_seen_at: w.first_seen_at && DateTime.to_iso8601(w.first_seen_at),
            last_seen_at: w.last_seen_at && DateTime.to_iso8601(w.last_seen_at),
            fix_attempts: w.fix_attempts,
            fixed_by: w.fixed_by,
            fix_commit: w.fix_commit
          }
        end)
    }

    json = Jason.encode!(export_data, pretty: true)
    File.write!(output_file, json)

    Mix.shell().info("""

    ✅ Exported #{length(warnings)} warnings to: #{output_file}
    """)
  end

  # Helper functions

  defp display_warning(warning) do
    status_icon =
      case warning.status do
        :new -> "🆕"
        :acknowledged -> "👁️"
        :fixing -> "🔧"
        :fixed -> "✅"
        :wont_fix -> "⏭️"
        _ -> "❓"
      end

    Mix.shell().info("""
    #{status_icon} [#{warning.category}] #{truncate(warning.message, 60)}
       File: #{warning.source_file || "unknown"}:#{warning.source_line || "?"}
       Count: #{warning.count} | Status: #{warning.status}
       First seen: #{format_datetime(warning.first_seen_at)}
    """)
  end

  defp truncate(str, max_len) when is_binary(str) do
    if String.length(str) > max_len do
      String.slice(str, 0, max_len) <> "..."
    else
      str
    end
  end

  defp truncate(_, _), do: ""

  defp format_datetime(nil), do: "unknown"

  defp format_datetime(dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M")
  end

  defp count_auto_fixable do
    alias Prismatic.Healing.WarningStore

    WarningStore.get_warnings_by_status(:new)
    |> Enum.count(fn w ->
      category = w.category
      category in [:compile, :credo, :deprecation]
    end)
  end

  defp calculate_fix_rate(stats) do
    fixed = Map.get(stats.by_status, :fixed, 0)
    total = stats.total

    if total > 0 do
      round(fixed / total * 100)
    else
      0
    end
  end

  defp format_status_stats(by_status) do
    by_status
    |> Enum.map(fn {status, count} ->
      icon =
        case status do
          :new -> "🆕"
          :acknowledged -> "👁️"
          :fixing -> "🔧"
          :fixed -> "✅"
          :wont_fix -> "⏭️"
          _ -> "❓"
        end

      "  #{icon} #{status}: #{count}"
    end)
    |> Enum.join("\n")
  end

  defp format_category_stats(by_category) do
    by_category
    |> Enum.map(fn {category, count} ->
      "  • #{category}: #{count}"
    end)
    |> Enum.join("\n")
  end
end
