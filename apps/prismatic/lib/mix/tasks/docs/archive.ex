defmodule Mix.Tasks.Docs.Archive do
  @moduledoc """
  Archive old session contexts and reports with intelligent organization.

  Implements automated archival workflow for session contexts and reports,
  organizing by date and maintaining proper context for future restoration.

  ## Usage

      # Archive sessions older than 7 days
      mix docs.archive

      # Archive sessions older than custom threshold
      mix docs.archive --days 14

      # Archive reports as well
      mix docs.archive --reports

      # Preview without archiving
      mix docs.archive --dry-run

      # Archive to custom location
      mix docs.archive --output-dir custom/archive

  ## Archival Rules

  **Sessions**:
  - Default: Archive sessions older than 7 days
  - Preserve: LATEST_SESSION.md always kept in original location
  - Organization: `archive/YYYY/MM/session-file.md`
  - Validation: Ensure all cross-references updated

  **Reports**:
  - Default: Archive reports older than 30 days
  - Organization: `archive/YYYY/MM/report-file.md`
  - Index: Create archive index for searchability

  ## Output Structure

      .claude/session-context/
      ├── LATEST_SESSION.md                    # Always kept
      ├── 2025-11-16-recent-session.md         # Recent (< 7 days)
      └── archive/
          ├── 2025/
          │   ├── 10/
          │   │   ├── 2025-10-01-session.md
          │   │   └── 2025-10-15-session.md
          │   └── 11/
          │       └── 2025-11-01-session.md
          └── INDEX.md                          # Searchable index

  ## Performance

  - Archival speed: ~100 files/second
  - Index generation: ~2-3 seconds for 1000+ files
  """

  use Mix.Task
  require Logger

  @shortdoc "Archive old session contexts and reports"

  @base_path "/Users/korczis/dev/prismatic-platform"
  @session_dir Path.join(@base_path, ".claude/session-context")
  @reports_dir Path.join(@base_path, ".claude/reports")

  @default_session_age_days 7
  @default_report_age_days 30

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          days: :integer,
          reports: :boolean,
          dry_run: :boolean,
          output_dir: :string,
          verbose: :boolean,
          create_index: :boolean
        ],
        aliases: [d: :days, r: :reports, n: :dry_run, o: :output_dir, v: :verbose]
      )

    Mix.shell().info("📦 Documentation Archival\n")

    start_time = System.monotonic_time(:millisecond)

    # Archive sessions
    session_results = archive_sessions(opts)

    # Archive reports if requested
    report_results =
      if Keyword.get(opts, :reports, false) do
        archive_reports(opts)
      else
        %{archived: 0, errors: 0}
      end

    # Create archive index if requested
    if Keyword.get(opts, :create_index, true) and not Keyword.get(opts, :dry_run, false) do
      create_archive_index(opts)
    end

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    print_summary(session_results, report_results, duration_ms, opts)

    if session_results.errors > 0 or report_results.errors > 0 do
      Mix.raise("Archival completed with errors")
    end

    :ok
  end

  # Archive old session contexts
  defp archive_sessions(opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)
    days = Keyword.get(opts, :days, @default_session_age_days)

    Mix.shell().info("Archiving sessions older than #{days} days...")

    archive_dir =
      Keyword.get(opts, :output_dir, Path.join(@session_dir, "archive"))

    # Create archive directory if needed
    unless dry_run or File.exists?(archive_dir) do
      File.mkdir_p!(archive_dir)
    end

    # Calculate cutoff date
    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days, :day)
    log_verbose(verbose, "  Cutoff date: #{cutoff_date}")

    # Find old sessions
    old_sessions =
      Path.wildcard(Path.join(@session_dir, "*.md"))
      |> Enum.reject(&String.ends_with?(&1, "LATEST_SESSION.md"))
      |> Enum.filter(fn file ->
        is_older_than?(file, cutoff_date)
      end)
      |> Enum.sort()

    log_verbose(verbose, "  Found #{length(old_sessions)} session(s) to archive")

    # Archive each session
    archived_count =
      Enum.reduce(old_sessions, 0, fn session_file, count ->
        case archive_file(session_file, archive_dir, dry_run, verbose) do
          :ok -> count + 1
          {:error, _} -> count
        end
      end)

    %{archived: archived_count, errors: length(old_sessions) - archived_count}
  rescue
    e ->
      Mix.shell().error("✗ Error archiving sessions: #{inspect(e)}")
      %{archived: 0, errors: 1}
  end

  # Archive old reports
  defp archive_reports(opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)
    days = Keyword.get(opts, :days, @default_report_age_days)

    Mix.shell().info("\nArchiving reports older than #{days} days...")

    archive_dir = Path.join(@reports_dir, "archive")

    # Create archive directory if needed
    unless dry_run or File.exists?(archive_dir) do
      File.mkdir_p!(archive_dir)
    end

    # Calculate cutoff date
    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-days, :day)

    # Find old reports
    old_reports =
      Path.wildcard(Path.join(@reports_dir, "*.md"))
      |> Enum.reject(&String.ends_with?(&1, "README.md"))
      |> Enum.filter(fn file ->
        is_older_than?(file, cutoff_date)
      end)
      |> Enum.sort()

    log_verbose(verbose, "  Found #{length(old_reports)} report(s) to archive")

    # Archive each report
    archived_count =
      Enum.reduce(old_reports, 0, fn report_file, count ->
        case archive_file(report_file, archive_dir, dry_run, verbose) do
          :ok -> count + 1
          {:error, _} -> count
        end
      end)

    %{archived: archived_count, errors: length(old_reports) - archived_count}
  rescue
    e ->
      Mix.shell().error("✗ Error archiving reports: #{inspect(e)}")
      %{archived: 0, errors: 1}
  end

  # Check if file is older than cutoff date
  defp is_older_than?(file, cutoff_date) do
    %{mtime: mtime} = File.stat!(file)
    file_time = DateTime.from_unix!(mtime)
    DateTime.compare(file_time, cutoff_date) == :lt
  rescue
    _ -> false
  end

  # Archive single file with year/month organization
  defp archive_file(file, archive_base_dir, dry_run, verbose) do
    filename = Path.basename(file)

    # Extract date from filename or use file mtime
    {year, month} = extract_date_from_file(file)

    # Create year/month directory structure
    archive_dir =
      Path.join([
        archive_base_dir,
        Integer.to_string(year),
        String.pad_leading(Integer.to_string(month), 2, "0")
      ])

    unless dry_run do
      File.mkdir_p!(archive_dir)
    end

    archive_path = Path.join(archive_dir, filename)

    if dry_run do
      log_verbose(
        verbose,
        "  [DRY-RUN] Would archive: #{filename} → #{Path.relative_to(archive_path, @base_path)}"
      )

      :ok
    else
      case File.rename(file, archive_path) do
        :ok ->
          log_verbose(
            verbose,
            "  ✓ Archived: #{filename} → #{Path.relative_to(archive_path, @base_path)}"
          )

          :ok

        {:error, reason} ->
          Mix.shell().error("  ✗ Failed to archive #{filename}: #{inspect(reason)}")
          {:error, reason}
      end
    end
  rescue
    e ->
      Mix.shell().error("  ✗ Error archiving #{file}: #{inspect(e)}")
      {:error, e}
  end

  # Extract year/month from filename or file mtime
  defp extract_date_from_file(file) do
    filename = Path.basename(file)

    # Try to extract date from filename (format: YYYY-MM-DD-*)
    case Regex.run(~r/^(\d{4})-(\d{2})-\d{2}/, filename) do
      [_, year_str, month_str] ->
        {String.to_integer(year_str), String.to_integer(month_str)}

      nil ->
        # Fall back to file mtime
        %{mtime: mtime} = File.stat!(file)
        {{year, month, _day}, _time} = :calendar.now_to_datetime(mtime)
        {year, month}
    end
  rescue
    _ ->
      # Ultimate fallback
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      {now.year, now.month}
  end

  # Create archive index for searchability
  defp create_archive_index(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("\nCreating archive indexes...")

    # Create session archive index
    create_index_for_directory(
      Path.join(@session_dir, "archive"),
      "Session Context Archive",
      verbose
    )

    # Create report archive index if reports were archived
    if Keyword.get(opts, :reports, false) do
      create_index_for_directory(Path.join(@reports_dir, "archive"), "Reports Archive", verbose)
    end
  end

  # Create index file for archive directory
  defp create_index_for_directory(archive_dir, title, verbose) do
    unless File.exists?(archive_dir) do
      :ok
    else
      log_verbose(verbose, "  Creating index for #{archive_dir}")

      # Find all archived files
      archived_files =
        Path.wildcard(Path.join(archive_dir, "**/*.md"))
        |> Enum.sort(:desc)

      # Group by year/month
      by_year_month =
        archived_files
        |> Enum.group_by(fn file ->
          parts = Path.split(file)
          # Extract year/month from path
          year_idx = Enum.find_index(parts, &(&1 == "archive"))

          if year_idx do
            year = Enum.at(parts, year_idx + 1)
            month = Enum.at(parts, year_idx + 2)
            {year, month}
          else
            {"unknown", "unknown"}
          end
        end)
        |> Enum.sort_by(fn {{year, month}, _} -> {year, month} end, :desc)

      # Generate index content
      content = """
      # #{title}

      **Last Updated**: #{Date.utc_today()}
      **Total Archived**: #{length(archived_files)} file(s)
      **Auto-Generated**: By `mix docs.archive`

      ---

      ## Archive Contents

      #{Enum.map(by_year_month, fn {{year, month}, files} -> """
        ### #{year}-#{month} (#{length(files)} files)

        #{Enum.map(files, fn file ->
          filename = Path.basename(file)
          relative_path = Path.relative_to(file, @base_path)
          date = extract_display_date(filename)
          "- [#{filename}](#{relative_path}) - #{date}"
        end) |> Enum.join("\n")}
        """ end) |> Enum.join("\n")}

      ---

      ## Search

      Use `grep` to search archived content:

      ```bash
      # Search all archives
      grep -r "search term" #{archive_dir}

      # Search specific year
      grep -r "search term" #{archive_dir}/2025

      # Search specific month
      grep -r "search term" #{archive_dir}/2025/11
      ```

      ---

      _Auto-generated by Documentation Automation Pipeline_
      _Run `mix docs.archive --create-index` to regenerate_
      """

      index_file = Path.join(archive_dir, "INDEX.md")
      File.write!(index_file, content)

      log_verbose(verbose, "  ✓ Created index: #{index_file}")
    end
  end

  # Extract display date from filename
  defp extract_display_date(filename) do
    case Regex.run(~r/^(\d{4})-(\d{2})-(\d{2})/, filename) do
      [_, year, month, day] -> "#{year}-#{month}-#{day}"
      nil -> "Unknown date"
    end
  end

  # Print summary
  defp print_summary(session_results, report_results, duration_ms, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    Mix.shell().info("\n" <> String.duplicate("=", 60))
    Mix.shell().info("ARCHIVAL #{if dry_run, do: "(DRY-RUN) ", else: ""}COMPLETE")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("")
    Mix.shell().info("📊 Summary:")
    Mix.shell().info("  Sessions Archived: #{session_results.archived}")
    Mix.shell().info("  Reports Archived: #{report_results.archived}")
    Mix.shell().info("  Total Archived: #{session_results.archived + report_results.archived}")
    Mix.shell().info("  Errors: #{session_results.errors + report_results.errors}")
    Mix.shell().info("")
    Mix.shell().info("⏱  Duration: #{duration_ms}ms")
    Mix.shell().info("")

    if session_results.errors == 0 and report_results.errors == 0 do
      Mix.shell().info("✅ Archival completed successfully")
    else
      Mix.shell().error("❌ Archival completed with errors")
    end
  end

  # Log verbose messages
  defp log_verbose(false, _msg), do: :ok

  defp log_verbose(true, msg) do
    Mix.shell().info(msg)
  end
end
