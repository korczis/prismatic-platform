#!/usr/bin/env elixir

# OSINT Batch Operations Script
#
# Production-quality utility script for batch OSINT operations.
# Provides comprehensive batch creation, analysis, and export capabilities.
#
# Usage:
#   mix run apps/prismatic_web/priv/scripts/osint_batch_operations.exs --help
#   mix run apps/prismatic_web/priv/scripts/osint_batch_operations.exs create --file targets.txt
#   mix run apps/prismatic_web/priv/scripts/osint_batch_operations.exs status
#   mix run apps/prismatic_web/priv/scripts/osint_batch_operations.exs export --format json

defmodule OsintBatchOperations do
  @moduledoc """
  Batch operations for OSINT investigations.

  Supports:
  - Batch report creation from file
  - Status monitoring for all reports
  - Bulk export in multiple formats
  - Report cleanup and archival
  """

  alias PrismaticWeb.Contexts.Osint

  @doc """
  Creates batch reports from a file containing targets.

  ## Parameters

  - `file_path` - Path to file with one target per line
  - `opts` - Options
    - `:report_type` - Type of report (default: "email")
    - `:operation_profile` - Profile (default: "comprehensive")

  ## Examples

      OsintBatchOperations.create_batch_from_file("targets.txt", report_type: "domain")

  """
  @spec create_batch_from_file(String.t(), keyword()) :: {:ok, [map()]} | {:error, String.t()}
  def create_batch_from_file(file_path, opts \\ []) do
    report_type = Keyword.get(opts, :report_type, "email")
    operation_profile = Keyword.get(opts, :operation_profile, "comprehensive")

    case File.read(file_path) do
      {:ok, content} ->
        targets =
          content
          |> String.split("\n", trim: true)
          |> Enum.map(&String.trim/1)
          |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "#")))

        IO.puts("Creating #{length(targets)} reports...")

        results =
          targets
          |> Enum.with_index(1)
          |> Enum.map(fn {target, index} ->
            {:ok, report} =
              Osint.create_report(%{
                target: target,
                report_type: report_type,
                operation_profile: operation_profile
              })

            IO.puts("  [#{index}/#{length(targets)}] Created report for: #{target}")
            report
          end)

        IO.puts("\n✅ Successfully created #{length(results)} reports")
        {:ok, results}

      {:error, reason} ->
        {:error, "Failed to read file: #{inspect(reason)}"}
    end
  end

  @doc """
  Displays status summary of all reports.
  """
  @spec display_status() :: :ok
  def display_status do
    reports = Osint.list_reports()
    stats = Osint.get_system_stats()

    IO.puts("\n📊 OSINT System Status")
    "=" |> String.duplicate(60) |> IO.puts()
    IO.puts("")
    IO.puts("  Total Reports: #{stats.total_reports}")
    IO.puts("  Active Investigations: #{stats.active_analyses}")
    IO.puts("  Completed Today: #{stats.completed_today}")
    IO.puts("  Success Rate: #{Float.round(stats.success_rate, 2)}%")
    IO.puts("")

    # Status breakdown
    status_counts =
      reports
      |> Enum.group_by(& &1.status)
      |> Map.new(fn {status, reports} -> {status, length(reports)} end)

    IO.puts("Status Breakdown:")

    Enum.each(["queued", "running", "completed", "failed"], fn status ->
      count = Map.get(status_counts, status, 0)
      IO.puts("  #{String.pad_trailing(status, 12)}: #{count}")
    end)

    IO.puts("")

    # Type breakdown
    type_counts =
      reports
      |> Enum.group_by(& &1.report_type)
      |> Enum.map(fn {type, reports} -> {type, length(reports)} end)
      |> Enum.sort_by(fn {_type, count} -> count end, :desc)

    if length(type_counts) > 0 do
      IO.puts("Report Types:")

      Enum.each(type_counts, fn {type, count} ->
        IO.puts("  #{String.pad_trailing(type, 15)}: #{count}")
      end)
    end

    IO.puts("")
    "=" |> String.duplicate(60) |> IO.puts()
    :ok
  end

  @doc """
  Exports all reports to specified format.

  ## Parameters

  - `format` - Export format (:json | :csv | :markdown)
  - `output_path` - Optional output file path

  ## Examples

      OsintBatchOperations.export_reports(:json, "reports.json")

  """
  @spec export_reports(atom(), String.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def export_reports(format, output_path \\ nil) do
    reports = Osint.list_reports()

    case format do
      :json ->
        export_json(reports, output_path)

      :csv ->
        export_csv(reports, output_path)

      :markdown ->
        export_markdown(reports, output_path)

      _ ->
        {:error, "Unsupported format: #{format}"}
    end
  end

  @doc """
  Cleans up old completed reports.

  ## Parameters

  - `days` - Delete reports older than N days (default: 30)
  """
  @spec cleanup_old_reports(non_neg_integer()) :: {:ok, non_neg_integer()}
  def cleanup_old_reports(days \\ 30) do
    cutoff_date = DateTime.add(DateTime.utc_now(), -days * 24 * 3600, :second)

    reports = Osint.list_reports()

    deleted_count =
      reports
      |> Enum.filter(fn report ->
        report.status == "completed" and
          DateTime.before?(report.completed_at || report.created_at, cutoff_date)
      end)
      |> Enum.map(fn report ->
        Osint.delete_report(report.id)
        1
      end)
      |> Enum.sum()

    IO.puts("🗑️  Deleted #{deleted_count} reports older than #{days} days")
    {:ok, deleted_count}
  end

  @doc """
  Starts investigations for all queued reports.
  """
  @spec start_queued_investigations() :: {:ok, non_neg_integer()}
  def start_queued_investigations do
    reports = Osint.list_reports()

    queued = Enum.filter(reports, &(&1.status == "queued"))

    IO.puts("🚀 Starting #{length(queued)} queued investigations...")

    started_count =
      queued
      |> Enum.with_index(1)
      |> Enum.map(fn {report, index} ->
        {:ok, _started} = Osint.start_investigation(report.id)
        IO.puts("  [#{index}/#{length(queued)}] Started: #{report.target}")
        1
      end)
      |> Enum.sum()

    {:ok, started_count}
  end

  # Private helpers

  defp export_json(reports, output_path) do
    json_data = Jason.encode!(reports, pretty: true)

    case output_path do
      nil ->
        IO.puts(json_data)
        {:ok, "printed to stdout"}

      path ->
        File.write!(path, json_data)
        IO.puts("✅ Exported #{length(reports)} reports to #{path}")
        {:ok, path}
    end
  end

  defp export_csv(reports, output_path) do
    headers = ["ID", "Target", "Type", "Status", "Progress", "Created", "Completed"]

    rows =
      Enum.map(reports, fn report ->
        [
          report.id,
          report.target,
          report.report_type,
          report.status,
          "#{report.progress}%",
          DateTime.to_string(report.created_at),
          if(report.completed_at, do: DateTime.to_string(report.completed_at), else: "N/A")
        ]
      end)

    csv_content = Enum.map_join([headers | rows], "\n", &Enum.join(&1, ","))

    case output_path do
      nil ->
        IO.puts(csv_content)
        {:ok, "printed to stdout"}

      path ->
        File.write!(path, csv_content)
        IO.puts("✅ Exported #{length(reports)} reports to #{path}")
        {:ok, path}
    end
  end

  defp export_markdown(reports, output_path) do
    markdown =
      """
      # OSINT Investigation Reports

      **Generated:** #{DateTime.to_string(DateTime.utc_now())}
      **Total Reports:** #{length(reports)}

      ## Summary

      #{generate_summary_table(reports)}

      ## Detailed Reports

      #{Enum.map_join(reports, "\n\n", &format_report_markdown/1)}
      """

    case output_path do
      nil ->
        IO.puts(markdown)
        {:ok, "printed to stdout"}

      path ->
        File.write!(path, markdown)
        IO.puts("✅ Exported #{length(reports)} reports to #{path}")
        {:ok, path}
    end
  end

  defp generate_summary_table(reports) do
    status_counts = Enum.frequencies_by(reports, & &1.status)

    """
    | Status | Count |
    |--------|-------|
    | Queued | #{Map.get(status_counts, "queued", 0)} |
    | Running | #{Map.get(status_counts, "running", 0)} |
    | Completed | #{Map.get(status_counts, "completed", 0)} |
    | Failed | #{Map.get(status_counts, "failed", 0)} |
    """
  end

  defp format_report_markdown(report) do
    """
    ### #{report.target}

    - **ID:** `#{report.id}`
    - **Type:** #{report.report_type}
    - **Status:** #{report.status}
    - **Progress:** #{report.progress}%
    - **Created:** #{DateTime.to_string(report.created_at)}
    #{if report.completed_at, do: "- **Completed:** #{DateTime.to_string(report.completed_at)}\n", else: ""}
    #{if length(report.findings) > 0, do: "\n**Findings:**\n#{Enum.map_join(report.findings, "\n", &"- #{&1}")}\n", else: ""}
    """
  end
end

# CLI Interface

defmodule OsintBatchOperations.CLI do
  @moduledoc """
  Command-line interface for OSINT batch operations.
  """

  def main(args) do
    case args do
      ["--help"] ->
        print_help()

      ["create", "--file", file_path | rest] ->
        opts = parse_opts(rest)
        OsintBatchOperations.create_batch_from_file(file_path, opts)

      ["status"] ->
        OsintBatchOperations.display_status()

      ["export", "--format", format | rest] ->
        output =
          Enum.find_value(rest, fn
            "--output" <> _ -> nil
            path -> path
          end)

        format_atom = case format do
          "json" -> :json
          "csv" -> :csv
          "xml" -> :xml
          "html" -> :html
          "markdown" -> :markdown
          _ -> :json  # Default fallback
        end
        OsintBatchOperations.export_reports(format_atom, output)

      ["cleanup" | rest] ->
        days =
          case rest do
            ["--days", days_str] -> String.to_integer(days_str)
            _ -> 30
          end

        OsintBatchOperations.cleanup_old_reports(days)

      ["start-queued"] ->
        OsintBatchOperations.start_queued_investigations()

      _ ->
        IO.puts("❌ Invalid command. Use --help for usage information.")
        print_help()
    end
  end

  defp print_help do
    IO.puts("""
    OSINT Batch Operations Utility

    Usage:
      mix run osint_batch_operations.exs COMMAND [OPTIONS]

    Commands:
      create --file PATH [--type TYPE] [--profile PROFILE]
          Create batch reports from file
          Example: create --file targets.txt --type email --profile comprehensive

      status
          Display status summary of all reports

      export --format FORMAT [--output PATH]
          Export all reports (formats: json, csv, markdown)
          Example: export --format json --output reports.json

      cleanup [--days N]
          Delete completed reports older than N days (default: 30)
          Example: cleanup --days 60

      start-queued
          Start all queued investigations

      --help
          Show this help message

    Examples:
      mix run osint_batch_operations.exs create --file emails.txt
      mix run osint_batch_operations.exs status
      mix run osint_batch_operations.exs export --format json --output dump.json
      mix run osint_batch_operations.exs cleanup --days 90
    """)
  end

  defp parse_opts(args) do
    args
    |> Enum.chunk_every(2)
    |> Enum.reduce([], fn
      ["--type", type], acc -> Keyword.put(acc, :report_type, type)
      ["--profile", profile], acc -> Keyword.put(acc, :operation_profile, profile)
      _, acc -> acc
    end)
  end
end

# Execute if run as script
if System.argv() != [] do
  OsintBatchOperations.CLI.main(System.argv())
end
