defmodule Mix.Tasks.SessionContext.Compress do
  @moduledoc """
  Production-grade Mix task for compressing old session context files.

  Automatically compresses session context files older than a configurable threshold,
  preserving key information while archiving full content for restoration.

  ## Usage

      # Compress all sessions older than 7 days (default)
      mix session_context.compress

      # Compress sessions older than N days
      mix session_context.compress --days 14

      # Compress a specific file
      mix session_context.compress --file .claude/session-context/2025-01-01-session.md

      # Preview what would be compressed (dry run)
      mix session_context.compress --dry-run

      # Force compression without confirmation
      mix session_context.compress --force

      # Verbose output with detailed progress
      mix session_context.compress --verbose

      # Show compression statistics only
      mix session_context.compress --stats

      # Restore a compressed session
      mix session_context.compress --restore .claude/session-context/2025-01-01-session.md

      # Validate archive integrity
      mix session_context.compress --validate

  ## Options

    * `--days N` - Compress sessions older than N days (default: 7)
    * `--file PATH` - Compress a specific file
    * `--dry-run` - Preview compression without making changes
    * `--force` - Skip confirmation prompts
    * `--verbose` - Show detailed progress
    * `--stats` - Show compression statistics only
    * `--restore PATH` - Restore a compressed session from archive
    * `--validate` - Validate archive integrity
    * `--exclude PATTERN` - Exclude files matching pattern (can be used multiple times)
    * `--include-latest` - Include LATEST_SESSION.md in compression (normally excluded)

  ## Archive Structure

  Compressed sessions are stored in `.claude/session-context-archive/` with full content.
  The original location retains a summary with:
  - Key achievements and deliverables
  - Files modified during session
  - Restoration instructions
  - Original metadata (size, date)

  ## Integration

  This task integrates with:
  - Pre-commit hooks for automatic cleanup
  - Quality gates for session hygiene
  - AIAD session context management

  ## PLAT-102 Implementation

  This task implements ticket PLAT-102 for automated session context compression
  with full restoration capabilities and quality gate integration.
  """

  use Mix.Task
  require Logger

  @shortdoc "Compress old session context files"

  @default_days 7
  @session_dir ".claude/session-context"
  @archive_dir ".claude/session-context-archive"
  @excluded_files ["LATEST_SESSION.md", "README.md", ".gitkeep"]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _args, _invalid} =
      OptionParser.parse(args,
        strict: [
          days: :integer,
          file: :string,
          dry_run: :boolean,
          force: :boolean,
          verbose: :boolean,
          stats: :boolean,
          restore: :string,
          validate: :boolean,
          exclude: :keep,
          include_latest: :boolean
        ],
        aliases: [
          d: :days,
          f: :file,
          n: :dry_run,
          v: :verbose,
          s: :stats,
          r: :restore
        ]
      )

    config = build_config(opts)
    project_root = find_project_root()

    cond do
      config.restore_path -> perform_restore(config.restore_path, project_root, config)
      config.validate -> perform_validation(project_root, config)
      config.stats_only -> show_statistics(project_root, config)
      config.file_path -> compress_single_file(config.file_path, project_root, config)
      true -> compress_old_sessions(project_root, config)
    end
  end

  # ============================================================================
  # Configuration
  # ============================================================================

  defp build_config(opts) do
    %{
      days: Keyword.get(opts, :days, @default_days),
      file_path: Keyword.get(opts, :file),
      dry_run: Keyword.get(opts, :dry_run, false),
      force: Keyword.get(opts, :force, false),
      verbose: Keyword.get(opts, :verbose, false),
      stats_only: Keyword.get(opts, :stats, false),
      restore_path: Keyword.get(opts, :restore),
      validate: Keyword.get(opts, :validate, false),
      exclude_patterns: Keyword.get_values(opts, :exclude),
      include_latest: Keyword.get(opts, :include_latest, false)
    }
  end

  # ============================================================================
  # Main Compression Logic
  # ============================================================================

  defp compress_old_sessions(project_root, config) do
    session_dir = Path.join(project_root, @session_dir)
    archive_dir = Path.join(project_root, @archive_dir)

    unless File.dir?(session_dir) do
      Mix.raise("Session context directory not found: #{session_dir}")
    end

    print_header(config)

    # Find old session files
    cutoff_time = DateTime.utc_now() |> DateTime.add(-config.days * 24 * 60 * 60, :second)

    old_sessions =
      session_dir
      |> list_session_files()
      |> filter_by_age(cutoff_time)
      |> filter_excluded(config)

    case old_sessions do
      [] ->
        Mix.shell().info(
          "\n#{IO.ANSI.green()}No sessions older than #{config.days} days found.#{IO.ANSI.reset()}\n"
        )

        :ok

      [_ | _] ->
        total_size = calculate_total_size(old_sessions)

        Mix.shell().info(
          "\n#{IO.ANSI.cyan()}Found #{length(old_sessions)} sessions to compress#{IO.ANSI.reset()}"
        )

        Mix.shell().info("Total size: #{format_size(total_size)}\n")

        if config.verbose do
          display_session_list(old_sessions)
        end

        if config.dry_run do
          Mix.shell().info(
            "\n#{IO.ANSI.yellow()}DRY RUN - No changes will be made#{IO.ANSI.reset()}\n"
          )

          preview_compression(old_sessions)
        else
          if config.force or confirm_compression(length(old_sessions)) do
            ensure_archive_dir(archive_dir)
            perform_compression(old_sessions, archive_dir, config)
          else
            Mix.shell().info("\n#{IO.ANSI.yellow()}Compression cancelled.#{IO.ANSI.reset()}\n")
          end
        end
    end
  end

  defp compress_single_file(file_path, project_root, config) do
    full_path =
      if Path.type(file_path) == :absolute do
        file_path
      else
        Path.join(project_root, file_path)
      end

    unless File.exists?(full_path) do
      Mix.raise("File not found: #{full_path}")
    end

    archive_dir = Path.join(project_root, @archive_dir)
    print_header(config)

    file_info = %{
      path: full_path,
      size: File.stat!(full_path).size,
      mtime: File.stat!(full_path).mtime
    }

    Mix.shell().info("\n#{IO.ANSI.cyan()}Compressing single file:#{IO.ANSI.reset()}")
    Mix.shell().info("  #{Path.basename(full_path)} (#{format_size(file_info.size)})\n")

    if config.dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN - No changes will be made#{IO.ANSI.reset()}\n")
      preview_single_compression(file_info)
    else
      if config.force or confirm_single_compression() do
        ensure_archive_dir(archive_dir)
        result = compress_file(file_info, archive_dir, config)
        display_single_result(result)
      else
        Mix.shell().info("\n#{IO.ANSI.yellow()}Compression cancelled.#{IO.ANSI.reset()}\n")
      end
    end
  end

  # ============================================================================
  # Restore Logic
  # ============================================================================

  defp perform_restore(file_path, project_root, config) do
    full_path =
      if Path.type(file_path) == :absolute do
        file_path
      else
        Path.join(project_root, file_path)
      end

    filename = Path.basename(full_path)
    archive_path = Path.join([project_root, @archive_dir, filename])

    print_header(config)
    Mix.shell().info("\n#{IO.ANSI.cyan()}Restoring session:#{IO.ANSI.reset()} #{filename}\n")

    unless File.exists?(archive_path) do
      Mix.raise(
        "Archive not found: #{archive_path}\nThe session may not have been compressed, or the archive was deleted."
      )
    end

    if config.dry_run do
      Mix.shell().info("#{IO.ANSI.yellow()}DRY RUN - Would restore from:#{IO.ANSI.reset()}")
      Mix.shell().info("  #{archive_path}")
      Mix.shell().info("#{IO.ANSI.yellow()}To:#{IO.ANSI.reset()}")
      Mix.shell().info("  #{full_path}\n")
    else
      case File.cp(archive_path, full_path) do
        :ok ->
          restored_size = File.stat!(full_path).size
          Mix.shell().info("#{IO.ANSI.green()}Session restored successfully!#{IO.ANSI.reset()}")
          Mix.shell().info("  Size: #{format_size(restored_size)}")
          Mix.shell().info("  Location: #{full_path}\n")

        {:error, reason} ->
          Mix.raise("Failed to restore: #{inspect(reason)}")
      end
    end
  end

  # ============================================================================
  # Validation Logic
  # ============================================================================

  defp perform_validation(project_root, config) do
    session_dir = Path.join(project_root, @session_dir)
    archive_dir = Path.join(project_root, @archive_dir)

    print_header(config)
    Mix.shell().info("\n#{IO.ANSI.cyan()}Validating archive integrity...#{IO.ANSI.reset()}\n")

    # Check archive directory exists
    unless File.dir?(archive_dir) do
      Mix.shell().info(
        "#{IO.ANSI.yellow()}Archive directory not found - no archives to validate.#{IO.ANSI.reset()}\n"
      )

      :ok
    else
      archive_files = list_archive_files(archive_dir)

      case archive_files do
        [] ->
          Mix.shell().info("#{IO.ANSI.yellow()}No archives found.#{IO.ANSI.reset()}\n")

        [_ | _] ->
          {valid, invalid} = validate_archives(archive_files, session_dir, config)

          Mix.shell().info("#{IO.ANSI.cyan()}Validation Results:#{IO.ANSI.reset()}")

          Mix.shell().info(
            "  #{IO.ANSI.green()}Valid archives:#{IO.ANSI.reset()} #{length(valid)}"
          )

          Mix.shell().info(
            "  #{IO.ANSI.red()}Invalid archives:#{IO.ANSI.reset()} #{length(invalid)}"
          )

          if config.verbose and invalid != [] do
            Mix.shell().info("\n#{IO.ANSI.red()}Invalid archives:#{IO.ANSI.reset()}")

            Enum.each(invalid, fn {path, reason} ->
              Mix.shell().info("  - #{Path.basename(path)}: #{reason}")
            end)
          end

          total_archive_size = Enum.sum(Enum.map(valid, fn path -> File.stat!(path).size end))
          Mix.shell().info("\n  Total archive size: #{format_size(total_archive_size)}\n")

          if invalid != [] do
            Mix.raise("Archive validation failed: #{length(invalid)} invalid archive(s) found")
          end
      end
    end
  end

  defp validate_archives(archive_files, session_dir, _config) do
    Enum.reduce(archive_files, {[], []}, fn archive_path, {valid_acc, invalid_acc} ->
      case validate_single_archive(archive_path, session_dir) do
        :valid -> {[archive_path | valid_acc], invalid_acc}
        {:invalid, reason} -> {valid_acc, [{archive_path, reason} | invalid_acc]}
      end
    end)
  end

  defp validate_single_archive(archive_path, session_dir) do
    filename = Path.basename(archive_path)
    session_path = Path.join(session_dir, filename)

    cond do
      not File.exists?(archive_path) ->
        {:invalid, "Archive file missing"}

      File.stat!(archive_path).size == 0 ->
        {:invalid, "Archive file is empty"}

      File.exists?(session_path) ->
        # Check if session file references this archive
        content = File.read!(session_path)

        if String.contains?(content, "COMPRESSED") or
             String.contains?(content, "session-context-archive") do
          :valid
        else
          {:invalid, "Session file exists but is not a compressed stub"}
        end

      true ->
        :valid
    end
  end

  # ============================================================================
  # Statistics
  # ============================================================================

  defp show_statistics(project_root, config) do
    session_dir = Path.join(project_root, @session_dir)
    archive_dir = Path.join(project_root, @archive_dir)

    print_header(config)
    Mix.shell().info("\n#{IO.ANSI.cyan()}Session Context Statistics#{IO.ANSI.reset()}\n")

    # Session directory stats
    if File.dir?(session_dir) do
      sessions = list_session_files(session_dir)
      session_size = calculate_total_size(sessions)
      compressed_count = count_compressed_sessions(sessions)

      Mix.shell().info("#{IO.ANSI.cyan()}Active Sessions:#{IO.ANSI.reset()}")
      Mix.shell().info("  Total files: #{length(sessions)}")
      Mix.shell().info("  Compressed stubs: #{compressed_count}")
      Mix.shell().info("  Full sessions: #{length(sessions) - compressed_count}")
      Mix.shell().info("  Total size: #{format_size(session_size)}")

      # Age distribution
      {old, recent} = partition_by_age(sessions, config.days)
      Mix.shell().info("  Older than #{config.days} days: #{length(old)}")
      Mix.shell().info("  Recent (< #{config.days} days): #{length(recent)}")
    else
      Mix.shell().info("#{IO.ANSI.yellow()}Session directory not found.#{IO.ANSI.reset()}")
    end

    # Archive stats
    Mix.shell().info("")

    if File.dir?(archive_dir) do
      archives = list_archive_files(archive_dir)
      archive_size = calculate_total_size(archives)

      Mix.shell().info("#{IO.ANSI.cyan()}Archive:#{IO.ANSI.reset()}")
      Mix.shell().info("  Total archives: #{length(archives)}")
      Mix.shell().info("  Total size: #{format_size(archive_size)}")

      if archives != [] do
        avg_size = div(archive_size, length(archives))
        Mix.shell().info("  Average size: #{format_size(avg_size)}")
      end
    else
      Mix.shell().info("#{IO.ANSI.yellow()}Archive directory not found.#{IO.ANSI.reset()}")
    end

    Mix.shell().info("")
  end

  # ============================================================================
  # File Operations
  # ============================================================================

  defp list_session_files(session_dir) do
    session_dir
    |> Path.join("*.md")
    |> Path.wildcard()
    |> Enum.reject(fn path -> Path.basename(path) in @excluded_files end)
    |> Enum.map(fn path ->
      stat = File.stat!(path)

      %{
        path: path,
        size: stat.size,
        mtime: stat.mtime
      }
    end)
  end

  defp list_archive_files(archive_dir) do
    archive_dir
    |> Path.join("*.md")
    |> Path.wildcard()
  end

  defp filter_by_age(files, cutoff_time) do
    cutoff_naive = cutoff_time |> DateTime.to_naive()

    Enum.filter(files, fn file ->
      file_time = file.mtime |> NaiveDateTime.from_erl!()
      NaiveDateTime.compare(file_time, cutoff_naive) == :lt
    end)
  end

  defp filter_excluded(files, config) do
    excluded =
      if config.include_latest do
        @excluded_files -- ["LATEST_SESSION.md"]
      else
        @excluded_files
      end

    files
    |> Enum.reject(fn file ->
      filename = Path.basename(file.path)

      filename in excluded or
        Enum.any?(config.exclude_patterns, fn pattern ->
          String.match?(filename, ~r/#{pattern}/)
        end)
    end)
  end

  defp partition_by_age(files, days) do
    cutoff_time = DateTime.utc_now() |> DateTime.add(-days * 24 * 60 * 60, :second)
    cutoff_naive = cutoff_time |> DateTime.to_naive()

    Enum.split_with(files, fn file ->
      file_time = file.mtime |> NaiveDateTime.from_erl!()
      NaiveDateTime.compare(file_time, cutoff_naive) == :lt
    end)
  end

  defp count_compressed_sessions(files) do
    Enum.count(files, fn file ->
      content = File.read!(file.path)

      String.contains?(content, "COMPRESSED") and
        String.contains?(content, "session-context-archive")
    end)
  end

  defp calculate_total_size(files) when is_list(files) do
    Enum.reduce(files, 0, fn
      %{size: size}, acc -> acc + size
      path, acc when is_binary(path) -> acc + File.stat!(path).size
    end)
  end

  defp ensure_archive_dir(archive_dir) do
    unless File.dir?(archive_dir) do
      File.mkdir_p!(archive_dir)
    end
  end

  # ============================================================================
  # Compression Implementation
  # ============================================================================

  defp perform_compression(sessions, archive_dir, config) do
    Mix.shell().info("\n#{IO.ANSI.cyan()}Starting compression...#{IO.ANSI.reset()}\n")

    results =
      sessions
      |> Enum.with_index(1)
      |> Enum.map(fn {file, index} ->
        if config.verbose do
          Mix.shell().info(
            "[#{index}/#{length(sessions)}] Compressing: #{Path.basename(file.path)}"
          )
        end

        result = compress_file(file, archive_dir, config)

        if config.verbose do
          case result do
            {:ok, stats} ->
              Mix.shell().info(
                "  #{IO.ANSI.green()}Done#{IO.ANSI.reset()} - #{stats.compression_ratio}% reduction"
              )

            {:skip, reason} ->
              Mix.shell().info("  #{IO.ANSI.yellow()}Skipped#{IO.ANSI.reset()} - #{reason}")

            {:error, reason} ->
              Mix.shell().info("  #{IO.ANSI.red()}Error#{IO.ANSI.reset()} - #{reason}")
          end
        end

        result
      end)

    display_compression_summary(results, config)
  end

  defp compress_file(file, archive_dir, _config) do
    filename = Path.basename(file.path)
    archive_path = Path.join(archive_dir, filename)

    # Skip if already archived
    if File.exists?(archive_path) do
      {:skip, "Already archived"}
    else
      try do
        # Read original content
        original_content = File.read!(file.path)

        # Generate compressed summary
        compressed_content = generate_compressed_summary(original_content, filename)

        # Archive original
        File.cp!(file.path, archive_path)

        # Write compressed version
        File.write!(file.path, compressed_content)

        original_size = file.size
        compressed_size = byte_size(compressed_content)
        ratio = round((1 - compressed_size / original_size) * 100)

        {:ok,
         %{
           filename: filename,
           original_size: original_size,
           compressed_size: compressed_size,
           compression_ratio: ratio,
           archived_to: archive_path
         }}
      rescue
        e ->
          {:error, Exception.message(e)}
      end
    end
  end

  defp generate_compressed_summary(content, filename) do
    """
    # #{filename}

    **Status**: COMPRESSED (Original archived to `.claude/session-context-archive/#{filename}`)

    #{extract_headers(content)}

    ## Key Achievements

    #{extract_section(content, "Key Achievements", "Achievements", "Deliverables", "Summary")}

    ## Deliverables

    #{extract_section(content, "Deliverables")}

    ## Files Modified

    #{extract_files_modified(content)}

    ---

    ## Restoration

    **Full session content archived to**: `.claude/session-context-archive/#{filename}`

    To restore full context:
    ```bash
    mix session_context.compress --restore .claude/session-context/#{filename}
    ```

    Or manually:
    ```bash
    cp .claude/session-context-archive/#{filename} .claude/session-context/#{filename}
    ```

    **Compression Date**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    **Original Size**: #{format_size(byte_size(content))}
    """
  end

  defp extract_headers(content) do
    content
    |> String.split("\n")
    |> Enum.filter(fn line ->
      Regex.match?(~r/^#+ |^\*\*Mission\*\*:|^\*\*Objective\*\*:|^\*\*Status\*\*:/, line)
    end)
    |> Enum.take(20)
    |> Enum.join("\n")
  end

  defp extract_section(content, primary, alt1 \\ nil, alt2 \\ nil, alt3 \\ nil) do
    patterns = [primary, alt1, alt2, alt3] |> Enum.reject(&is_nil/1)

    pattern_regex =
      patterns
      |> Enum.map(&Regex.escape/1)
      |> Enum.join("|")

    regex = ~r/^## (?:#{pattern_regex})\s*\n([\s\S]*?)(?=\n## |\n---|\z)/m

    case Regex.run(regex, content) do
      [_, section] ->
        section
        |> String.split("\n")
        |> Enum.take(20)
        |> Enum.join("\n")
        |> String.trim()

      nil ->
        "- See archived version for details"
    end
  end

  defp extract_files_modified(content) do
    content
    |> String.split("\n")
    |> Enum.filter(fn line ->
      Regex.match?(~r/^- `.*\.(ex|exs|md|sh|yml|toml|json)`|^  - |^    - /, line)
    end)
    |> Enum.take(30)
    |> Enum.join("\n")
    |> case do
      "" -> "- See archived version for details"
      files -> files
    end
  end

  # ============================================================================
  # Display Functions
  # ============================================================================

  defp print_header(config) do
    Mix.shell().info("")

    Mix.shell().info(
      "#{IO.ANSI.yellow()}======================================================#{IO.ANSI.reset()}"
    )

    Mix.shell().info(
      "#{IO.ANSI.yellow()}       Session Context Compression Tool                #{IO.ANSI.reset()}"
    )

    Mix.shell().info(
      "#{IO.ANSI.yellow()}======================================================#{IO.ANSI.reset()}"
    )

    if config.dry_run do
      Mix.shell().info("#{IO.ANSI.cyan()}Mode: DRY RUN#{IO.ANSI.reset()}")
    end
  end

  defp display_session_list(sessions) do
    Mix.shell().info("#{IO.ANSI.cyan()}Sessions to compress:#{IO.ANSI.reset()}")

    Enum.each(sessions, fn file ->
      filename = Path.basename(file.path)
      age_days = calculate_age_days(file.mtime)
      Mix.shell().info("  - #{filename} (#{format_size(file.size)}, #{age_days} days old)")
    end)
  end

  defp preview_compression(sessions) do
    total_size = calculate_total_size(sessions)
    # Estimate ~90% compression ratio for typical sessions
    estimated_savings = round(total_size * 0.9)

    Mix.shell().info("\n#{IO.ANSI.cyan()}Compression Preview:#{IO.ANSI.reset()}")
    Mix.shell().info("  Files to compress: #{length(sessions)}")
    Mix.shell().info("  Current total size: #{format_size(total_size)}")
    Mix.shell().info("  Estimated savings: ~#{format_size(estimated_savings)}")
    Mix.shell().info("\nRun without --dry-run to perform compression.\n")
  end

  defp preview_single_compression(file_info) do
    estimated_compressed = round(file_info.size * 0.1)

    Mix.shell().info("\n#{IO.ANSI.cyan()}Compression Preview:#{IO.ANSI.reset()}")
    Mix.shell().info("  Original size: #{format_size(file_info.size)}")
    Mix.shell().info("  Estimated compressed: ~#{format_size(estimated_compressed)}")

    Mix.shell().info(
      "  Estimated savings: ~#{format_size(file_info.size - estimated_compressed)}"
    )

    Mix.shell().info("\nRun without --dry-run to perform compression.\n")
  end

  defp display_single_result({:ok, stats}) do
    Mix.shell().info("\n#{IO.ANSI.green()}Compression successful!#{IO.ANSI.reset()}")
    Mix.shell().info("  Original size: #{format_size(stats.original_size)}")
    Mix.shell().info("  Compressed size: #{format_size(stats.compressed_size)}")
    Mix.shell().info("  Reduction: #{stats.compression_ratio}%")
    Mix.shell().info("  Archived to: #{stats.archived_to}\n")
  end

  defp display_single_result({:skip, reason}) do
    Mix.shell().info("\n#{IO.ANSI.yellow()}Compression skipped:#{IO.ANSI.reset()} #{reason}\n")
  end

  defp display_single_result({:error, reason}) do
    Mix.raise("Compression failed: #{reason}")
  end

  defp display_compression_summary(results, _config) do
    successful = Enum.filter(results, &match?({:ok, _}, &1))
    skipped = Enum.filter(results, &match?({:skip, _}, &1))
    failed = Enum.filter(results, &match?({:error, _}, &1))

    total_original =
      Enum.reduce(successful, 0, fn {:ok, stats}, acc -> acc + stats.original_size end)

    total_compressed =
      Enum.reduce(successful, 0, fn {:ok, stats}, acc -> acc + stats.compressed_size end)

    total_saved = total_original - total_compressed

    Mix.shell().info("")

    Mix.shell().info(
      "#{IO.ANSI.cyan()}======================================================#{IO.ANSI.reset()}"
    )

    Mix.shell().info("#{IO.ANSI.cyan()}Compression Summary#{IO.ANSI.reset()}")

    Mix.shell().info(
      "#{IO.ANSI.cyan()}======================================================#{IO.ANSI.reset()}"
    )

    Mix.shell().info("  #{IO.ANSI.green()}Compressed:#{IO.ANSI.reset()} #{length(successful)}")
    Mix.shell().info("  #{IO.ANSI.yellow()}Skipped:#{IO.ANSI.reset()} #{length(skipped)}")
    Mix.shell().info("  #{IO.ANSI.red()}Failed:#{IO.ANSI.reset()} #{length(failed)}")
    Mix.shell().info("")
    Mix.shell().info("  Space saved: #{format_size(total_saved)}")

    if total_original > 0 do
      overall_ratio = round((1 - total_compressed / total_original) * 100)
      Mix.shell().info("  Overall reduction: #{overall_ratio}%")
    end

    Mix.shell().info(
      "#{IO.ANSI.cyan()}======================================================#{IO.ANSI.reset()}\n"
    )

    if failed != [] do
      Mix.raise("Some files failed to compress: #{length(failed)} failure(s)")
    end
  end

  # ============================================================================
  # User Interaction
  # ============================================================================

  defp confirm_compression(count) do
    case Mix.shell().prompt("Compress #{count} sessions? [y/N]") do
      :eof ->
        # Non-interactive mode (piped input, CI, etc.)
        false

      response when is_binary(response) ->
        normalized = response |> String.trim() |> String.downcase()
        normalized in ["y", "yes"]

      _ ->
        false
    end
  end

  defp confirm_single_compression do
    case Mix.shell().prompt("Compress this session? [y/N]") do
      :eof ->
        # Non-interactive mode (piped input, CI, etc.)
        false

      response when is_binary(response) ->
        normalized = response |> String.trim() |> String.downcase()
        normalized in ["y", "yes"]

      _ ->
        false
    end
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp format_size(bytes) when bytes < 1024, do: "#{bytes} B"

  defp format_size(bytes) when bytes < 1024 * 1024,
    do: "#{Float.round(bytes / 1024, 2)} KB"

  defp format_size(bytes) when bytes < 1024 * 1024 * 1024,
    do: "#{Float.round(bytes / (1024 * 1024), 2)} MB"

  defp format_size(bytes),
    do: "#{Float.round(bytes / (1024 * 1024 * 1024), 2)} GB"

  defp calculate_age_days(mtime) do
    now = DateTime.utc_now() |> DateTime.to_naive()
    file_time = mtime |> NaiveDateTime.from_erl!()
    diff_seconds = NaiveDateTime.diff(now, file_time, :second)
    div(diff_seconds, 86_400)
  end

  # Find the umbrella project root (where mix.exs has apps_path: "apps")
  defp find_project_root do
    cwd = File.cwd!()
    parent = Path.dirname(cwd)
    grandparent = Path.dirname(parent)

    cond do
      # Check if .claude directory exists in cwd (we're at project root)
      File.dir?(Path.join(cwd, ".claude")) ->
        cwd

      # Check if we're in an apps/app_name directory
      Path.basename(parent) == "apps" ->
        grandparent

      # Check parent directories for .claude
      File.dir?(Path.join(parent, ".claude")) ->
        parent

      # Check grandparent (apps/prismatic -> project_root)
      File.dir?(Path.join(grandparent, ".claude")) ->
        grandparent

      # Fallback: use Mix.Project.deps_paths to find umbrella root
      true ->
        case Mix.Project.config()[:apps_path] do
          nil ->
            # Not an umbrella, or single-app project
            cwd

          apps_path ->
            # We're in an umbrella app, go up to find root
            cwd
            |> String.split(apps_path)
            |> List.first()
            |> String.trim_trailing("/")
        end
    end
  end
end
