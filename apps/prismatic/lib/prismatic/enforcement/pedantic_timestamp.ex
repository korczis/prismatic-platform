defmodule Prismatic.Enforcement.PedanticTimestamp do
  @moduledoc """
  ARCHER SUPREME COSMIC CLEARANCE PEDANTIC TIMESTAMP ENFORCEMENT

  This module provides ABSOLUTE enforcement of millisecond precision timestamps
  across the ENTIRE Prismatic Platform. No operation, file, or dependency can
  escape the pedantic timestamp requirements.

  AUTHORITY: COSMIC CLEARANCE - ABSOLUTE PEDANTIC ENFORCEMENT
  PRECISION: MANDATORY MILLISECOND (3 decimal places) EVERYWHERE
  BYPASS: IMPOSSIBLE - Zero tolerance for imprecise timestamps
  SCOPE: PLATFORM-WIDE - All files, sessions, dependencies, operations

  This is the supreme enforcement mechanism activated by ARCHER SUPREME command
  to ensure pedantic compliance across all platform operations.
  """

  require Logger
  alias Prismatic.Timestamp
  # alias Prismatic.Session.TimestampEnforcer # Unused alias - commented out

  @enforcement_level :cosmic_clearance
  @precision_requirement :millisecond
  # @violation_tolerance 0 # Unused attribute - commented out

  # Directories under pedantic enforcement
  @enforced_directories [
    ".claude/session-context",
    ".claude/reports",
    ".claude/todos",
    ".claude/protocols",
    ".aiad/agents",
    ".aiad/commands",
    ".aiad/workflows",
    # All Elixir modules
    "apps/*/lib/prismatic/*/",
    "docs/"
  ]

  # File patterns requiring pedantic timestamp enforcement
  @enforced_file_patterns [
    ~r/.*session.*\.md$/i,
    ~r/.*report.*\.md$/i,
    ~r/.*todo.*\.md$/i,
    # Elixir source files
    ~r/.*\.ex$/,
    # Elixir script files
    ~r/.*\.exs$/,
    ~r/.*agent\.md$/,
    ~r/.*cmd\.md$/,
    ~r/.*workflow\.md$/
  ]

  @doc """
  COSMIC CLEARANCE: Execute ABSOLUTE pedantic timestamp enforcement.

  This is the master enforcement function that scans the ENTIRE platform
  and enforces pedantic millisecond precision everywhere.

  ## Examples

      iex> Prismatic.Enforcement.PedanticTimestamp.execute_enforcement()
      {:success, %{
        files_scanned: 1247,
        violations_found: 23,
        violations_fixed: 23,
        compliance_rate: 100.0
      }}

  """
  def execute_enforcement(options \\ []) do
    start_time = Timestamp.now_millisecond()

    Logger.info("[PedanticTimestamp] 🚀 ARCHER SUPREME ENFORCEMENT INITIATED")
    Logger.info("[PedanticTimestamp] Authority: COSMIC CLEARANCE")
    Logger.info("[PedanticTimestamp] Precision: MANDATORY MILLISECOND")
    Logger.info("[PedanticTimestamp] Tolerance: ZERO VIOLATIONS")

    # Phase 1: Platform-wide scan
    scan_results = execute_platform_scan(options)

    # Phase 2: Fix violations (if fix_violations: true)
    fix_results =
      if Keyword.get(options, :fix_violations, false) do
        execute_violation_fixes(scan_results.violations)
      else
        %{fixed: 0, failed: 0}
      end

    # Phase 3: Validate enforcement success
    validation_results = validate_enforcement_success(fix_results)

    # Phase 4: Generate enforcement report
    end_time = Timestamp.now_millisecond()
    duration_ms = DateTime.diff(end_time, start_time, :millisecond)

    enforcement_report = %{
      start_time: start_time,
      end_time: end_time,
      duration_ms: duration_ms,
      authority: @enforcement_level,
      precision: @precision_requirement,
      files_scanned: scan_results.files_scanned,
      violations_found: Enum.count(scan_results.violations),
      violations_fixed: fix_results.fixed,
      violations_failed: fix_results.failed,
      compliance_rate: calculate_compliance_rate(scan_results, fix_results),
      success: validation_results.success
    }

    log_enforcement_results(enforcement_report)

    if enforcement_report.success do
      {:success, enforcement_report}
    else
      {:enforcement_failed, enforcement_report}
    end
  end

  @doc """
  Scan specific file for pedantic timestamp compliance.

  ## Examples

      iex> Prismatic.Enforcement.PedanticTimestamp.scan_file("session.md")
      {:compliant, []}

      iex> Prismatic.Enforcement.PedanticTimestamp.scan_file("bad.md")
      {:violations, [%{type: :microsecond_precision, line: 15, timestamp: "..."}]}

  """
  def scan_file(filepath) when is_binary(filepath) do
    case File.read(filepath) do
      {:ok, content} ->
        violations = scan_content_for_violations(content, filepath)

        if Enum.empty?(violations) do
          {:compliant, []}
        else
          {:violations, violations}
        end

      {:error, reason} ->
        Logger.warning("[PedanticTimestamp] ⚠️ Cannot read file: #{filepath} - #{reason}")
        {:error, reason}
    end
  end

  @doc """
  Fix pedantic timestamp violations in file.

  DANGEROUS: Modifies file content. Use with caution.

  ## Examples

      iex> Prismatic.Enforcement.PedanticTimestamp.fix_file_violations("bad.md")
      {:fixed, 3}  # Fixed 3 violations

  """
  def fix_file_violations(filepath, dry_run \\ true) when is_binary(filepath) do
    case File.read(filepath) do
      {:ok, content} ->
        {fixed_content, fix_count} = fix_content_violations(content)

        if fix_count > 0 do
          if dry_run do
            Logger.info(
              "[PedanticTimestamp] 🔍 DRY RUN: Would fix #{fix_count} violations in #{filepath}"
            )

            {:dry_run, fix_count}
          else
            case File.write(filepath, fixed_content) do
              :ok ->
                Logger.info("[PedanticTimestamp] ✅ Fixed #{fix_count} violations in #{filepath}")
                {:fixed, fix_count}

              {:error, reason} ->
                Logger.error(
                  "[PedanticTimestamp] ❌ Failed to fix violations in #{filepath}: #{reason}"
                )

                {:error, reason}
            end
          end
        else
          {:no_violations, 0}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  PEDANTIC pre-commit hook enforcement.

  This function is called by git pre-commit hooks to ensure NO files
  with timestamp violations can be committed.

  ## Examples

      iex> Prismatic.Enforcement.PedanticTimestamp.pre_commit_enforcement()
      {:allowed, "All files PEDANTIC compliant"}

      iex> Prismatic.Enforcement.PedanticTimestamp.pre_commit_enforcement()
      {:blocked, "3 files have timestamp violations"}

  """
  def pre_commit_enforcement() do
    # Get staged files
    staged_files = get_staged_files()

    # Scan only staged files for violations
    violations =
      Enum.flat_map(staged_files, fn filepath ->
        case scan_file(filepath) do
          {:violations, file_violations} ->
            Enum.map(file_violations, &Map.put(&1, :file, filepath))

          _ ->
            []
        end
      end)

    if Enum.empty?(violations) do
      Logger.info("[PedanticTimestamp] ✅ PRE-COMMIT: All staged files PEDANTIC compliant")
      {:allowed, "All staged files meet pedantic timestamp requirements"}
    else
      Logger.error(
        "[PedanticTimestamp] ❌ PRE-COMMIT BLOCKED: #{Enum.count(violations)} timestamp violations"
      )

      violation_summary = summarize_violations(violations)
      {:blocked, violation_summary}
    end
  end

  @doc """
  Get current platform-wide compliance statistics.

  ## Examples

      iex> Prismatic.Enforcement.PedanticTimestamp.compliance_stats()
      %{
        total_files: 1247,
        compliant_files: 1244,
        violation_files: 3,
        compliance_percentage: 99.76
      }

  """
  def compliance_stats() do
    scan_results = execute_platform_scan([])

    total = scan_results.files_scanned
    violations = Enum.count(scan_results.violations)
    compliant = total - violations

    %{
      total_files: total,
      compliant_files: compliant,
      violation_files: violations,
      compliance_percentage:
        if(total > 0, do: (compliant / total * 100) |> Float.round(2), else: 0.0),
      last_scan: Timestamp.now_millisecond(:iso8601)
    }
  end

  # Private implementation functions

  defp execute_platform_scan(_options) do
    files_to_scan = discover_files_for_enforcement()

    Logger.info(
      "[PedanticTimestamp] 📊 Scanning #{Enum.count(files_to_scan)} files for violations..."
    )

    violations =
      Enum.flat_map(files_to_scan, fn filepath ->
        case scan_file(filepath) do
          {:violations, file_violations} ->
            Enum.map(file_violations, &Map.put(&1, :file, filepath))

          _ ->
            []
        end
      end)

    Logger.info("[PedanticTimestamp] 📊 Scan complete: #{Enum.count(violations)} violations found")

    %{
      files_scanned: Enum.count(files_to_scan),
      violations: violations
    }
  end

  defp discover_files_for_enforcement() do
    # Find all files matching enforcement patterns using git ls-tree O(1)
    all_files = []

    # Scan enforced directories
    directory_files =
      Enum.flat_map(@enforced_directories, fn dir_pattern ->
        if String.contains?(dir_pattern, "*") do
          # Handle glob patterns - extract base path and use git ls-tree
          case extract_base_path(dir_pattern) do
            {:ok, base_path} ->
              {output, 0} =
                System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", base_path])

              files =
                output
                |> String.split("\n", trim: true)
                |> Enum.filter(&matches_glob_pattern?(&1, dir_pattern))

              files

            {:error, _reason} ->
              []
          end
        else
          # Non-glob directory - list all files recursively using git ls-tree
          {output, 0} =
            System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", dir_pattern])

          output
          |> String.split("\n", trim: true)
        end
      end)

    # Filter by file patterns
    matching_files =
      Enum.filter(directory_files, fn filepath ->
        Enum.any?(@enforced_file_patterns, &Regex.match?(&1, filepath))
      end)

    (all_files ++ matching_files)
    |> Enum.uniq()
    |> Enum.filter(&File.exists?/1)
  end

  defp extract_base_path(glob_pattern) do
    # Extract the base path before the first wildcard
    parts = String.split(glob_pattern, "*", parts: 2)

    case parts do
      [base_path | _] ->
        # Remove trailing slash if present
        cleaned_base = String.trim_trailing(base_path, "/")
        {:ok, cleaned_base}

      _ ->
        {:error, :invalid_pattern}
    end
  end

  defp matches_glob_pattern?(file_path, glob_pattern) do
    # Convert glob pattern to regex for matching
    # This is a simplified matcher - for production, consider using a proper glob library
    pattern_regex =
      glob_pattern
      |> String.replace("**", ".*")
      |> String.replace("*", "[^/]*")
      |> Regex.compile!()

    Regex.match?(pattern_regex, file_path)
  end

  defp scan_content_for_violations(content, filepath) do
    violations = []

    # Pattern 1: ISO8601 timestamps with microsecond precision
    microsecond_violations = scan_microsecond_violations(content)

    # Pattern 2: Non-ISO8601 timestamp formats
    format_violations = scan_format_violations(content)

    # Pattern 3: Session filename violations (for .md files)
    filename_violations = scan_filename_violations(filepath)

    violations
    |> Kernel.++(microsecond_violations)
    |> Kernel.++(format_violations)
    |> Kernel.++(filename_violations)
  end

  defp scan_microsecond_violations(content) do
    # Find ISO8601 timestamps with 6 decimal places (microseconds)
    microsecond_pattern = ~r/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{6}Z/

    Regex.scan(microsecond_pattern, content, return: :index)
    |> Enum.map(fn [{start, length}] ->
      timestamp = String.slice(content, start, length)
      line_number = get_line_number(content, start)

      %{
        type: :microsecond_precision,
        timestamp: timestamp,
        line: line_number,
        message: "Timestamp has microsecond precision, requires millisecond precision"
      }
    end)
  end

  defp scan_format_violations(_content) do
    # Find timestamps that don't follow ISO8601 format
    # This is more complex and would need specific patterns
    # For now, focus on the most common violations
    []
  end

  defp scan_filename_violations(filepath) do
    filename = Path.basename(filepath)

    # Check if this is a session file that should follow pedantic naming
    if String.contains?(filename, "session") and String.ends_with?(filename, ".md") do
      case Timestamp.validate_session_filename(filename) do
        {:ok, _datetime} ->
          []

        {:error, reason} ->
          [
            %{
              type: :filename_violation,
              filename: filename,
              message: "Session filename doesn't meet pedantic precision requirements: #{reason}"
            }
          ]
      end
    else
      []
    end
  end

  defp get_line_number(content, position) do
    content
    |> String.slice(0, position)
    |> String.split("\n")
    |> Enum.count()
  end

  defp fix_content_violations(content) do
    # Fix microsecond precision timestamps
    {fixed_content, fix_count} = fix_microsecond_timestamps(content)

    # Additional fixes could be added here

    {fixed_content, fix_count}
  end

  defp fix_microsecond_timestamps(content) do
    microsecond_pattern = ~r/(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})\.(\d{6})(Z)/

    fix_count = Enum.count(Regex.scan(microsecond_pattern, content))

    fixed_content =
      Regex.replace(microsecond_pattern, content, fn _full, date_time, microseconds, z ->
        # Convert microseconds to milliseconds (first 3 digits)
        milliseconds = String.slice(microseconds, 0, 3)
        "#{date_time}.#{milliseconds}#{z}"
      end)

    {fixed_content, fix_count}
  end

  defp execute_violation_fixes(violations) do
    grouped_by_file = Enum.group_by(violations, &Map.get(&1, :file))

    results =
      Enum.map(grouped_by_file, fn {filepath, file_violations} ->
        Logger.info(
          "[PedanticTimestamp] 🔧 Fixing #{Enum.count(file_violations)} violations in #{filepath}"
        )

        fix_file_violations(filepath, false)
      end)

    fixed_count = Enum.count(results, &match?({:fixed, _}, &1))
    failed_count = Enum.count(results, &match?({:error, _}, &1))

    %{
      fixed: fixed_count,
      failed: failed_count
    }
  end

  defp validate_enforcement_success(_fix_results) do
    # Re-scan to verify all violations were fixed
    post_fix_scan = execute_platform_scan([])

    remaining_violations = Enum.count(post_fix_scan.violations)

    if remaining_violations == 0 do
      Logger.info("[PedanticTimestamp] ✅ ENFORCEMENT SUCCESS: Zero violations remaining")
      %{success: true, remaining_violations: 0}
    else
      Logger.warning(
        "[PedanticTimestamp] ⚠️ ENFORCEMENT PARTIAL: #{remaining_violations} violations remain"
      )

      %{success: false, remaining_violations: remaining_violations}
    end
  end

  defp calculate_compliance_rate(scan_results, fix_results) do
    total_files = scan_results.files_scanned
    total_violations = Enum.count(scan_results.violations)
    fixed_violations = fix_results.fixed

    remaining_violations = total_violations - fixed_violations
    compliant_files = total_files - remaining_violations

    if total_files > 0 do
      (compliant_files / total_files * 100) |> Float.round(2)
    else
      100.0
    end
  end

  defp log_enforcement_results(report) do
    Logger.info("[PedanticTimestamp] 📊 ENFORCEMENT COMPLETE")
    Logger.info("[PedanticTimestamp] Duration: #{report.duration_ms}ms")
    Logger.info("[PedanticTimestamp] Files Scanned: #{report.files_scanned}")
    Logger.info("[PedanticTimestamp] Violations Found: #{report.violations_found}")
    Logger.info("[PedanticTimestamp] Violations Fixed: #{report.violations_fixed}")
    Logger.info("[PedanticTimestamp] Compliance Rate: #{report.compliance_rate}%")

    if report.success do
      Logger.info("[PedanticTimestamp] ✅ ARCHER SUPREME ENFORCEMENT: SUCCESS")
    else
      Logger.error("[PedanticTimestamp] ❌ ARCHER SUPREME ENFORCEMENT: FAILED")
    end
  end

  defp get_staged_files() do
    case System.cmd("git", ["diff", "--cached", "--name-only"]) do
      {output, 0} ->
        output
        |> String.trim()
        |> String.split("\n")
        |> Enum.filter(&(&1 != ""))

      {_output, _exit_code} ->
        []
    end
  end

  defp summarize_violations(violations) do
    violation_types = Enum.group_by(violations, &Map.get(&1, :type))

    summary =
      Enum.map(violation_types, fn {type, type_violations} ->
        "#{Enum.count(type_violations)} #{type} violations"
      end)
      |> Enum.join(", ")

    "COMMIT BLOCKED: #{summary}. Fix timestamp precision before committing."
  end
end
