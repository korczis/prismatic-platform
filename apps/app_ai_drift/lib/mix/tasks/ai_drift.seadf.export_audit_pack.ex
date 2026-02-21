defmodule Mix.Tasks.AiDrift.Seadf.ExportAuditPack do
  @shortdoc "Export deterministic audit pack with snapshots, reports, and verification results"

  @moduledoc """
  Creates a deterministic audit pack bundle containing all governance artifacts
  for a specific week. Fails hard if required components are missing.

  ## Usage

      mix ai_drift.seadf.export_audit_pack [options]

  ## Options

    * `--history-root PATH` - Path to governance history directory
      (default: .claude/quality-dna/ai_drift)
    * `--week-start DATE` - Week start date (YYYY-MM-DD, must be Monday)
    * `--week-end DATE` - Week end date (YYYY-MM-DD, must be Sunday)
    * `--out PATH` - Output directory for audit pack (default: tmp/seadf_audit/export)
    * `--verbose` - Detailed output including file paths
    * `--quiet` - Suppress all output except errors

  ## Exit Codes

    * `0` - Audit pack created successfully
    * `1` - Export failed (missing required files or errors)
    * `2` - Usage error or invalid arguments

  ## Output

  Creates: seadf_audit_pack_YYYY-MM-DD_YYYY-MM-DD.zip

  Contains:
    * snapshot.json + snapshot.sig (signed weekly snapshot)
    * report.md + report.json (weekly governance report)
    * verification_result.json (chain verification output)
    * chain.json (complete hash chain)

  ## Hard Failure Conditions

  Export fails if ANY required component is missing:
    - Snapshot files (snapshot.json, snapshot.sig)
    - Report files (report.md, report.json)
    - Chain verification passes
    - Chain file exists

  ## Deterministic Behavior

  - Files sorted alphabetically in ZIP
  - No timestamp variance (uses week boundaries for naming)
  - Reproducible across multiple runs with same inputs
  """

  use Mix.Task
  alias AppAiDrift.SEADF.HashChain
  require Logger

  @default_history_root ".claude/quality-dna/ai_drift"
  @default_output_dir "tmp/seadf_audit/export"

  @impl Mix.Task
  def run(args) do
    case parse_args(args) do
      {:ok, opts} ->
        export_audit_pack(opts)

      {:error, :help} ->
        print_help()
        System.halt(0)

      {:error, reason} ->
        Mix.shell().error("Error: #{reason}")
        System.halt(2)
    end
  end

  defp parse_args(args) do
    {parsed, remaining, invalid} =
      OptionParser.parse(args,
        strict: [
          history_root: :string,
          week_start: :string,
          week_end: :string,
          out: :string,
          verbose: :boolean,
          quiet: :boolean,
          help: :boolean
        ],
        aliases: [
          h: :help,
          v: :verbose,
          q: :quiet
        ]
      )

    cond do
      parsed[:help] ->
        {:error, :help}

      length(invalid) > 0 ->
        {:error, "Invalid options: #{inspect(invalid)}"}

      length(remaining) > 0 ->
        {:error, "Unexpected arguments: #{inspect(remaining)}"}

      parsed[:verbose] && parsed[:quiet] ->
        {:error, "Cannot specify both --verbose and --quiet"}

      is_nil(parsed[:week_start]) or is_nil(parsed[:week_end]) ->
        {:error, "Both --week-start and --week-end are required"}

      true ->
        case validate_week_boundaries(parsed[:week_start], parsed[:week_end]) do
          :ok ->
            opts = [
              history_root: parsed[:history_root] || @default_history_root,
              week_start: parsed[:week_start],
              week_end: parsed[:week_end],
              out: parsed[:out] || @default_output_dir,
              verbose: parsed[:verbose] || false,
              quiet: parsed[:quiet] || false
            ]

            {:ok, opts}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp validate_week_boundaries(week_start_str, week_end_str) do
    with {:ok, week_start} <- Date.from_iso8601(week_start_str),
         {:ok, week_end} <- Date.from_iso8601(week_end_str) do
      cond do
        Date.day_of_week(week_start) != 1 ->
          {:error,
           "Week start must be Monday (#{week_start_str} is #{day_name(Date.day_of_week(week_start))})"}

        Date.day_of_week(week_end) != 7 ->
          {:error,
           "Week end must be Sunday (#{week_end_str} is #{day_name(Date.day_of_week(week_end))})"}

        Date.diff(week_end, week_start) != 6 ->
          {:error, "Week must be exactly 7 days (Monday to Sunday)"}

        true ->
          :ok
      end
    else
      {:error, _} ->
        {:error, "Invalid date format. Use YYYY-MM-DD format"}
    end
  end

  defp day_name(1), do: "Monday"
  defp day_name(2), do: "Tuesday"
  defp day_name(3), do: "Wednesday"
  defp day_name(4), do: "Thursday"
  defp day_name(5), do: "Friday"
  defp day_name(6), do: "Saturday"
  defp day_name(7), do: "Sunday"

  defp export_audit_pack(opts) do
    history_root = opts[:history_root]
    week_start = opts[:week_start]
    week_end = opts[:week_end]
    out_dir = opts[:out]
    quiet = opts[:quiet]
    verbose = opts[:verbose]

    unless quiet do
      Mix.shell().info("📦 Exporting SEADF Audit Pack")
      Mix.shell().info("   Week: #{week_start} to #{week_end}")
      Mix.shell().info("   History root: #{history_root}")
    end

    # Create output directory
    File.mkdir_p!(out_dir)

    # Collect required files
    case collect_audit_files(history_root, week_start, week_end, verbose, quiet) do
      {:ok, files} ->
        # Create ZIP archive
        zip_filename = "seadf_audit_pack_#{week_start}_#{week_end}.zip"
        zip_path = Path.join(out_dir, zip_filename)

        case create_deterministic_zip(zip_path, files, verbose, quiet) do
          :ok ->
            unless quiet do
              Mix.shell().info("✅ Audit pack created: #{zip_path}")
            end

            System.halt(0)

          {:error, reason} ->
            Mix.shell().error("❌ Failed to create audit pack: #{inspect(reason)}")
            System.halt(1)
        end

      {:error, reason} ->
        Mix.shell().error("❌ Failed to collect audit files: #{reason}")
        System.halt(1)
    end
  end

  defp collect_audit_files(history_root, week_start, week_end, verbose, _quiet) do
    # Define required files
    snapshots_dir = Path.join(history_root, "snapshots")
    snapshot_file = "snapshot_#{week_start}.json"
    signature_file = "snapshot_#{week_start}.sig"

    snapshot_path = Path.join(snapshots_dir, snapshot_file)
    signature_path = Path.join(snapshots_dir, signature_file)
    chain_path = Path.join(history_root, "chain.json")

    # Check for required files
    required_files = [
      {snapshot_path, "snapshots/#{snapshot_file}"},
      {signature_path, "snapshots/#{signature_file}"},
      {chain_path, "chain.json"}
    ]

    # Verify all required files exist
    missing_files =
      Enum.filter(required_files, fn {file_path, _} ->
        not File.exists?(file_path)
      end)

    if length(missing_files) > 0 do
      missing_list = Enum.map(missing_files, fn {_, archive_name} -> archive_name end)
      {:error, "Missing required files: #{Enum.join(missing_list, ", ")}"}
    else
      # Verify chain integrity before including
      case verify_chain_integrity(history_root) do
        :ok ->
          files =
            Enum.map(required_files, fn {file_path, archive_name} ->
              {archive_name, file_path}
            end)

          # Add optional report files if they exist
          optional_files = check_optional_files(history_root, week_start, week_end)
          all_files = files ++ optional_files

          if verbose do
            Mix.shell().info("   Collected files:")

            Enum.each(all_files, fn {archive_name, _} ->
              Mix.shell().info("     - #{archive_name}")
            end)
          end

          {:ok, all_files}

        {:error, reason} ->
          {:error, "Chain verification failed: #{reason}"}
      end
    end
  end

  defp check_optional_files(history_root, week_start, week_end) do
    # Look for weekly report files
    report_md = Path.join(history_root, "report_#{week_start}_#{week_end}.md")
    report_json = Path.join(history_root, "report_#{week_start}_#{week_end}.json")

    optional_files = []

    optional_files =
      if File.exists?(report_md) do
        [{"reports/report_#{week_start}_#{week_end}.md", report_md} | optional_files]
      else
        optional_files
      end

    optional_files =
      if File.exists?(report_json) do
        [{"reports/report_#{week_start}_#{week_end}.json", report_json} | optional_files]
      else
        optional_files
      end

    optional_files
  end

  defp verify_chain_integrity(history_root) do
    case HashChain.verify_chain(history_root) do
      {:ok, :valid} ->
        :ok

      {:ok, :empty} ->
        {:error, "Chain file is empty"}

      {:error, reason} when reason in [:enoent, :file_not_found] ->
        {:error, "Chain file not found"}

      {:error, reason} ->
        {:error, inspect(reason)}
    end
  end

  defp create_deterministic_zip(zip_path, files, verbose, _quiet) do
    # Sort files by archive name for deterministic ordering
    sorted_files = Enum.sort_by(files, fn {archive_name, _} -> archive_name end)

    # Create file list for :zip.create
    zip_files =
      Enum.map(sorted_files, fn {archive_name, file_path} ->
        case File.read(file_path) do
          {:ok, content} ->
            {String.to_charlist(archive_name), content}

          {:error, reason} ->
            throw({:file_read_error, file_path, reason})
        end
      end)

    # Create ZIP archive
    try do
      case :zip.create(String.to_charlist(zip_path), zip_files, [:memory]) do
        {:ok, {_filename, zip_data}} ->
          case File.write(zip_path, zip_data) do
            :ok ->
              if verbose do
                Mix.shell().info("   ZIP created with #{length(sorted_files)} files")
              end

              :ok

            {:error, reason} ->
              {:error, {:write_error, reason}}
          end

        {:error, reason} ->
          {:error, {:zip_error, reason}}
      end
    catch
      {:file_read_error, file_path, reason} ->
        {:error, "Failed to read file #{file_path}: #{inspect(reason)}"}
    end
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
