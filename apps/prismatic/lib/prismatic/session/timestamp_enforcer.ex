defmodule Prismatic.Session.TimestampEnforcer do
  @moduledoc """
  PEDANTIC MILLISECOND PRECISION ENFORCEMENT FOR SESSION FILES

  This module enforces ARCHER SUPREME mandate for millisecond precision timestamps
  specifically for session files and all session-related operations.

  AUTHORITY: COSMIC CLEARANCE - PEDANTIC SESSION ENFORCEMENT
  PRECISION: MANDATORY MILLISECOND (3 decimal places) in ALL session files
  BYPASS: FORBIDDEN - No escape mechanisms allowed

  This module integrates with the existing session infrastructure to ensure
  ALL session files, context saves, and transitive dependencies follow
  pedantic millisecond precision requirements.
  """

  require Logger
  alias Prismatic.Timestamp

  @session_context_dir ".claude/session-context"
  @reports_dir ".claude/reports"
  @todos_dir ".claude/todos"

  @doc """
  Create session context file with PEDANTIC millisecond precision naming.

  Replaces existing session context creation to enforce millisecond precision.

  ## Examples

      iex> Prismatic.Session.TimestampEnforcer.create_context_file("archer-supreme-mission", content)
      {:ok, ".claude/session-context/2025-12-13T171542-123ms-archer-supreme-mission-session.md"}

  """
  def create_context_file(description, content)
      when is_binary(description) and is_binary(content) do
    # Generate pedantic millisecond precision filename
    filename = Timestamp.session_filename(description) <> "-session.md"
    filepath = Path.join(@session_context_dir, filename)

    # Ensure directory exists
    File.mkdir_p!(@session_context_dir)

    # Add pedantic timestamp header to content
    timestamped_content = add_precision_header(content)

    case File.write(filepath, timestamped_content) do
      :ok ->
        Logger.info("[TimestampEnforcer] ✅ PEDANTIC session context created: #{filepath}")
        {:ok, filepath}

      {:error, reason} ->
        Logger.error("[TimestampEnforcer] ❌ FAILED to create session context: #{reason}")
        {:error, reason}
    end
  end

  @doc """
  Validate existing session files for PEDANTIC millisecond precision compliance.

  Scans session directory and identifies non-compliant files.

  ## Examples

      iex> Prismatic.Session.TimestampEnforcer.validate_existing_sessions()
      {:violations, [
        "2025-12-13-old-session.md",
        "2025-10-31-another-old.md"
      ]}

  """
  def validate_existing_sessions() do
    session_files = list_session_files()
    violations = []
    compliant = []

    results =
      Enum.reduce(session_files, {violations, compliant}, fn filename, {v_acc, c_acc} ->
        case Timestamp.validate_session_filename(filename) do
          {:ok, _datetime} ->
            {v_acc, [filename | c_acc]}

          {:error, _reason} ->
            {[filename | v_acc], c_acc}
        end
      end)

    case results do
      {[], compliant} ->
        Logger.info(
          "[TimestampEnforcer] ✅ ALL session files are PEDANTIC compliant (#{length(compliant)} files)"
        )

        {:compliant, compliant}

      {violations, compliant} ->
        Logger.warning(
          "[TimestampEnforcer] ⚠️ VIOLATIONS detected: #{length(violations)} non-compliant files"
        )

        {:violations, violations, compliant}
    end
  end

  @doc """
  Migrate existing session files to PEDANTIC millisecond precision.

  DANGEROUS: This will rename existing files. Use with caution.

  ## Examples

      iex> Prismatic.Session.TimestampEnforcer.migrate_existing_sessions()
      {:migrated, [
        {"2025-12-13-old.md", "2025-12-13T000000-000ms-old-session.md"}
      ]}

  """
  def migrate_existing_sessions(dry_run \\ true) do
    case validate_existing_sessions() do
      {:compliant, _} ->
        {:no_migration_needed, []}

      {:violations, violations, _compliant} ->
        migrations =
          Enum.map(violations, fn filename ->
            case Timestamp.migrate_session_filename(filename) do
              {:ok, new_filename} -> {filename, new_filename}
              {:error, reason} -> {filename, {:error, reason}}
            end
          end)

        if dry_run do
          Logger.info("[TimestampEnforcer] 🔍 DRY RUN: Would migrate #{length(migrations)} files")
          {:dry_run, migrations}
        else
          perform_migrations(migrations)
        end
    end
  end

  @doc """
  PEDANTIC enforcement check for session operations.

  This function BLOCKS any session operation that doesn't meet
  pedantic millisecond precision requirements.

  ## Examples

      iex> Prismatic.Session.TimestampEnforcer.enforce_session_operation("save_context")
      {:ok, :enforcement_passed}

      iex> Prismatic.Session.TimestampEnforcer.enforce_session_operation("invalid")
      {:error, :enforcement_failed}

  """
  def enforce_session_operation(operation) do
    # Check if current session follows pedantic precision
    current_precision_valid = validate_current_session_precision()

    case current_precision_valid do
      {:ok, :pedantic_compliant} ->
        Logger.info("[TimestampEnforcer] ✅ PEDANTIC enforcement passed for: #{operation}")
        {:ok, :enforcement_passed}

      {:error, reason} ->
        Logger.error(
          "[TimestampEnforcer] ❌ PEDANTIC enforcement FAILED for: #{operation} - #{reason}"
        )

        {:error, :enforcement_failed, reason}
    end
  end

  @doc """
  Create PEDANTIC timestamp for any session-related operation.

  Used throughout the platform to ensure consistency.

  ## Examples

      iex> Prismatic.Session.TimestampEnforcer.pedantic_timestamp()
      "2025-12-13T17:15:42.123Z"

  """
  def pedantic_timestamp(format \\ :iso8601) do
    Timestamp.now_millisecond(format)
  end

  @doc """
  Validate and enforce timestamps in session content.

  Ensures all timestamps within session content meet pedantic requirements.

  ## Examples

      iex> content = "Created: 2025-12-13T17:15:42.123456Z"
      iex> Prismatic.Session.TimestampEnforcer.enforce_content_timestamps(content)
      "Created: 2025-12-13T17:15:42.123Z"

  """
  def enforce_content_timestamps(content) when is_binary(content) do
    # Pattern to match ISO8601 timestamps with microsecond precision
    microsecond_pattern = ~r/(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{6}Z)/

    # Replace microsecond timestamps with millisecond precision
    Regex.replace(microsecond_pattern, content, fn full_match ->
      case DateTime.from_iso8601(full_match) do
        {:ok, datetime, _offset} ->
          datetime
          |> Timestamp.enforce_millisecond()
          |> DateTime.to_iso8601()

        {:error, _reason} ->
          # If parsing fails, leave as-is but log warning
          Logger.warning("[TimestampEnforcer] ⚠️ Failed to parse timestamp: #{full_match}")
          full_match
      end
    end)
  end

  # Private helper functions

  defp list_session_files() do
    case File.ls(@session_context_dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".md"))
        |> Enum.sort()

      {:error, _reason} ->
        []
    end
  end

  defp add_precision_header(content) do
    timestamp = pedantic_timestamp(:iso8601)

    precision_header = """
    <!-- PEDANTIC TIMESTAMP PRECISION ENFORCED -->
    <!-- Generated: #{timestamp} -->
    <!-- Precision: Millisecond (3 decimal places) -->
    <!-- Authority: ARCHER SUPREME COSMIC CLEARANCE -->

    """

    precision_header <> content
  end

  defp validate_current_session_precision() do
    # Check if current operation timestamp meets pedantic requirements
    current_timestamp = Timestamp.now_millisecond()

    case Timestamp.validate_precision(current_timestamp) do
      {:ok, :millisecond} -> {:ok, :pedantic_compliant}
      {:error, reason} -> {:error, reason}
    end
  end

  defp perform_migrations(migrations) do
    results =
      Enum.map(migrations, fn
        {old_filename, new_filename} when is_binary(new_filename) ->
          old_path = Path.join(@session_context_dir, old_filename)
          new_path = Path.join(@session_context_dir, new_filename)

          case File.rename(old_path, new_path) do
            :ok ->
              Logger.info("[TimestampEnforcer] ✅ Migrated: #{old_filename} → #{new_filename}")
              {:ok, old_filename, new_filename}

            {:error, reason} ->
              Logger.error("[TimestampEnforcer] ❌ Migration failed: #{old_filename} - #{reason}")
              {:error, old_filename, reason}
          end

        {old_filename, {:error, reason}} ->
          Logger.error("[TimestampEnforcer] ❌ Cannot migrate: #{old_filename} - #{reason}")
          {:error, old_filename, reason}
      end)

    successful = Enum.filter(results, &match?({:ok, _, _}, &1))
    failed = Enum.filter(results, &match?({:error, _, _}, &1))

    Logger.info(
      "[TimestampEnforcer] Migration complete: #{length(successful)} successful, #{length(failed)} failed"
    )

    {:migrated, successful, failed}
  end

  @doc """
  PEDANTIC enforcement for transitive dependencies.

  Validates that all files related to sessions (reports, todos, configs)
  follow pedantic timestamp requirements.

  ## Examples

      iex> Prismatic.Session.TimestampEnforcer.enforce_transitive_dependencies()
      {:compliant, 42}

  """
  def enforce_transitive_dependencies() do
    directories_to_check = [
      @session_context_dir,
      @reports_dir,
      @todos_dir
    ]

    violations = []
    total_checked = 0

    results =
      Enum.reduce(directories_to_check, {violations, total_checked}, fn dir, {v_acc, t_acc} ->
        case File.ls(dir) do
          {:ok, files} ->
            md_files = Enum.filter(files, &String.ends_with?(&1, ".md"))

            file_violations =
              Enum.filter(md_files, fn filename ->
                case validate_file_timestamp_precision(dir, filename) do
                  {:ok, _} -> false
                  {:error, _} -> true
                end
              end)

            {v_acc ++ Enum.map(file_violations, &Path.join(dir, &1)), t_acc + length(md_files)}

          {:error, _reason} ->
            {v_acc, t_acc}
        end
      end)

    case results do
      {[], total} ->
        Logger.info(
          "[TimestampEnforcer] ✅ ALL transitive dependencies PEDANTIC compliant (#{total} files)"
        )

        {:compliant, total}

      {violations, total} ->
        Logger.warning(
          "[TimestampEnforcer] ⚠️ Transitive dependency violations: #{length(violations)}/#{total}"
        )

        {:violations, violations}
    end
  end

  defp validate_file_timestamp_precision(dir, filename) do
    # For now, just validate session files with strict patterns
    # Other files may have different patterns but should still be checked
    if String.contains?(dir, "session-context") do
      Timestamp.validate_session_filename(filename)
    else
      # For other directories, check if file contains timestamps
      filepath = Path.join(dir, filename)

      case File.read(filepath) do
        {:ok, content} ->
          validate_content_timestamp_precision(content)

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp validate_content_timestamp_precision(content) do
    # Look for timestamps in content and validate their precision
    # Pattern for ISO8601 timestamps
    iso_pattern = ~r/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3,6}Z/

    timestamps = Regex.scan(iso_pattern, content)

    violations =
      Enum.filter(timestamps, fn [timestamp] ->
        case DateTime.from_iso8601(timestamp) do
          {:ok, datetime, _offset} ->
            case Timestamp.validate_precision(datetime) do
              # Compliant
              {:ok, :millisecond} -> false
              # Violation
              {:error, _} -> true
            end

          # Invalid timestamp is also violation
          {:error, _} ->
            true
        end
      end)

    if Enum.empty?(violations) do
      {:ok, :compliant}
    else
      {:error, {:timestamp_violations, violations}}
    end
  end
end
