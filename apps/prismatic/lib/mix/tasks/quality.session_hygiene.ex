defmodule Mix.Tasks.Quality.SessionHygiene do
  @moduledoc """
  Session hygiene quality gate for PLAT-103 enforcement.

  Checks session context files for:
  - Size thresholds (warn >75KB, require compression >100KB)
  - Age limits (archive sessions >30 days old)
  - Total directory size
  - Active session count

  ## Usage

      # Run session hygiene check
      mix quality.session_hygiene

      # Run with auto-compression
      mix quality.session_hygiene --auto-compress

      # Run with auto-archival
      mix quality.session_hygiene --auto-archive

      # Run in strict mode (fail on violations)
      mix quality.session_hygiene --strict

      # Show detailed statistics
      mix quality.session_hygiene --verbose

  ## Exit Codes

  - 0: All checks passed
  - 1: Violations found (strict mode)
  - 2: Critical violations (size limit exceeded)
  """

  use Mix.Task

  @shortdoc "Check session context hygiene (PLAT-103)"

  @session_dir ".claude/session-context"
  @archive_dir ".claude/session-context/archive"
  @compressed_dir ".claude/session-context/compressed"

  # Thresholds
  @size_threshold_kb 100
  @warn_threshold_kb 75
  @max_active_sessions 50
  @session_age_days 30
  @total_dir_size_mb 50

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          strict: :boolean,
          verbose: :boolean,
          auto_compress: :boolean,
          auto_archive: :boolean,
          json: :boolean
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🗜️  SESSION HYGIENE QUALITY GATE (PLAT-103)")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Ensure directories exist
    ensure_directories()

    # Run all checks
    results = %{
      large_sessions: check_large_sessions(),
      old_sessions: check_old_sessions(),
      session_count: check_session_count(),
      total_size: check_total_size(),
      archive_status: check_archive_status()
    }

    # Display results
    display_results(results, opts)

    # Auto-actions if requested
    if Map.get(opts, :auto_compress) do
      auto_compress(results.large_sessions)
    end

    if Map.get(opts, :auto_archive) do
      auto_archive(results.old_sessions)
    end

    # Calculate exit code
    total_violations = calculate_violations(results)
    critical_violations = calculate_critical_violations(results)

    # Output JSON if requested
    if Map.get(opts, :json) do
      output_json(results, total_violations, critical_violations)
    end

    # Exit logic
    cond do
      critical_violations > 0 and Map.get(opts, :strict) ->
        Mix.shell().error("❌ CRITICAL: #{critical_violations} critical violations found")
        exit({:shutdown, 2})

      total_violations > 0 and Map.get(opts, :strict) ->
        Mix.shell().error("❌ FAIL: #{total_violations} violations found")
        exit({:shutdown, 1})

      total_violations > 0 ->
        Mix.shell().info("⚠️  WARNING: #{total_violations} violations found (advisory)")

      true ->
        Mix.shell().info("✅ SESSION HYGIENE CHECK PASSED")
    end
  end

  # ===========================================================================
  # Check Functions
  # ===========================================================================

  defp check_large_sessions do
    sessions = list_session_files()

    sessions
    |> Enum.map(fn file ->
      size = File.stat!(file).size
      size_kb = div(size, 1024)
      {file, size_kb}
    end)
    |> Enum.filter(fn {_file, size_kb} -> size_kb > @warn_threshold_kb end)
    |> Enum.map(fn {file, size_kb} ->
      status =
        cond do
          size_kb > @size_threshold_kb -> :critical
          size_kb > @warn_threshold_kb -> :warning
          true -> :ok
        end

      %{
        file: file,
        basename: Path.basename(file),
        size_kb: size_kb,
        status: status
      }
    end)
    |> Enum.sort_by(& &1.size_kb, :desc)
  end

  defp check_old_sessions do
    sessions = list_session_files()
    now = DateTime.utc_now()

    sessions
    |> Enum.map(fn file ->
      %{mtime: mtime} = File.stat!(file, time: :posix)
      mtime_dt = DateTime.from_unix!(mtime)
      age_days = DateTime.diff(now, mtime_dt, :day)
      {file, age_days}
    end)
    |> Enum.filter(fn {_file, age_days} -> age_days > @session_age_days end)
    |> Enum.map(fn {file, age_days} ->
      %{
        file: file,
        basename: Path.basename(file),
        age_days: age_days
      }
    end)
    |> Enum.sort_by(& &1.age_days, :desc)
  end

  defp check_session_count do
    session_count = list_session_files() |> length()

    %{
      count: session_count,
      max: @max_active_sessions,
      status: if(session_count > @max_active_sessions, do: :warning, else: :ok)
    }
  end

  defp check_total_size do
    sessions = list_session_files()

    total_bytes =
      sessions
      |> Enum.map(&File.stat!(&1).size)
      |> Enum.sum()

    total_mb = div(total_bytes, 1_048_576)

    %{
      total_bytes: total_bytes,
      total_mb: total_mb,
      max_mb: @total_dir_size_mb,
      status: if(total_mb > @total_dir_size_mb, do: :warning, else: :ok)
    }
  end

  defp check_archive_status do
    archive_count =
      if File.dir?(@archive_dir) do
        Path.wildcard(Path.join(@archive_dir, "**/*.{md,gz}")) |> length()
      else
        0
      end

    compressed_count =
      if File.dir?(@compressed_dir) do
        Path.wildcard(Path.join(@compressed_dir, "*")) |> length()
      else
        0
      end

    %{
      archive_count: archive_count,
      compressed_count: compressed_count
    }
  end

  # ===========================================================================
  # Display Functions
  # ===========================================================================

  defp display_results(results, opts) do
    # Large sessions
    if results.large_sessions != [] do
      Mix.shell().info("📏 Large Sessions:")

      for session <- results.large_sessions do
        status_icon = if session.status == :critical, do: "❌", else: "⚠️"

        Mix.shell().info("   #{status_icon} #{session.basename} (#{session.size_kb}KB)")
      end

      Mix.shell().info("")
    else
      Mix.shell().info("📏 Large Sessions: ✅ None")
      Mix.shell().info("")
    end

    # Old sessions
    if results.old_sessions != [] do
      Mix.shell().info("📅 Old Sessions (>#{@session_age_days} days):")

      for session <- results.old_sessions do
        Mix.shell().info("   ⚠️  #{session.basename} (#{session.age_days} days)")
      end

      Mix.shell().info("")
    else
      Mix.shell().info("📅 Old Sessions: ✅ None")
      Mix.shell().info("")
    end

    # Session count
    count_status =
      if results.session_count.status == :ok, do: "✅", else: "⚠️"

    Mix.shell().info(
      "📊 Active Sessions: #{count_status} #{results.session_count.count}/#{results.session_count.max}"
    )

    # Total size
    size_status = if results.total_size.status == :ok, do: "✅", else: "⚠️"

    Mix.shell().info(
      "💾 Total Size: #{size_status} #{results.total_size.total_mb}MB/#{results.total_size.max_mb}MB"
    )

    # Archive status
    Mix.shell().info(
      "🗄️  Archive: #{results.archive_status.archive_count} archived, #{results.archive_status.compressed_count} compressed"
    )

    Mix.shell().info("")

    # Verbose statistics
    if Map.get(opts, :verbose) do
      display_verbose_stats(results)
    end
  end

  defp display_verbose_stats(results) do
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 DETAILED STATISTICS")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    critical_count =
      results.large_sessions
      |> Enum.count(&(&1.status == :critical))

    warning_count =
      results.large_sessions
      |> Enum.count(&(&1.status == :warning))

    Mix.shell().info("Size Analysis:")
    Mix.shell().info("   Critical (>#{@size_threshold_kb}KB): #{critical_count}")
    Mix.shell().info("   Warning (>#{@warn_threshold_kb}KB): #{warning_count}")
    Mix.shell().info("   Total bytes: #{results.total_size.total_bytes}")
    Mix.shell().info("")

    Mix.shell().info("Age Analysis:")
    Mix.shell().info("   Sessions >#{@session_age_days} days: #{length(results.old_sessions)}")
    Mix.shell().info("")

    Mix.shell().info("Thresholds:")
    Mix.shell().info("   Size warning: #{@warn_threshold_kb}KB")
    Mix.shell().info("   Size critical: #{@size_threshold_kb}KB")
    Mix.shell().info("   Max sessions: #{@max_active_sessions}")
    Mix.shell().info("   Max age: #{@session_age_days} days")
    Mix.shell().info("   Max total size: #{@total_dir_size_mb}MB")
    Mix.shell().info("")
  end

  # ===========================================================================
  # Auto Actions
  # ===========================================================================

  defp auto_compress(large_sessions) do
    critical_sessions =
      large_sessions
      |> Enum.filter(&(&1.status == :critical))

    if critical_sessions != [] do
      Mix.shell().info("🗜️  Auto-compressing #{length(critical_sessions)} large sessions...")

      for session <- critical_sessions do
        compress_session(session.file)
      end

      Mix.shell().info("✅ Auto-compression complete")
    end
  end

  defp compress_session(file) do
    basename = Path.basename(file, ".md")

    # Try to use the Elixir compressor
    case compress_with_elixir(file) do
      {:ok, ratio} ->
        Mix.shell().info("   ✅ #{basename}: #{ratio}:1 ratio")

      {:error, _reason} ->
        # Fallback to gzip
        compressed_path = Path.join(@compressed_dir, "#{basename}.md.gz")
        content = File.read!(file)
        compressed = :zlib.gzip(content)
        File.write!(compressed_path, compressed)
        ratio = Float.round(byte_size(content) / byte_size(compressed), 2)
        Mix.shell().info("   ✅ #{basename}: #{ratio}:1 (gzip)")
    end
  end

  defp compress_with_elixir(file) do
    if Code.ensure_loaded?(PrismaticClaude.SessionContext.Compressor) do
      content = File.read!(file)

      # Use gzip compression as fallback
      basename = Path.basename(file, ".md")
      compressed_path = Path.join(@compressed_dir, "#{basename}-compressed.md.gz")

      case System.cmd("gzip", ["-c", file], stderr_to_stdout: true) do
        {compressed_content, 0} ->
          File.write!(compressed_path, compressed_content)
          original_size = byte_size(content)
          compressed_size = byte_size(compressed_content)
          ratio = compressed_size / original_size
          {:ok, ratio}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :compressor_not_available}
    end
  end

  defp auto_archive(old_sessions) do
    if old_sessions != [] do
      Mix.shell().info("🗄️  Auto-archiving #{length(old_sessions)} old sessions...")

      for session <- old_sessions do
        archive_session(session.file)
      end

      Mix.shell().info("✅ Auto-archival complete")
    end
  end

  defp archive_session(file) do
    basename = Path.basename(file)

    # Extract date prefix for organization
    case Regex.run(~r/^(\d{4}-\d{2})/, basename) do
      [_, year_month] ->
        archive_subdir = Path.join(@archive_dir, year_month)
        File.mkdir_p!(archive_subdir)
        dest = Path.join(archive_subdir, basename)
        File.rename!(file, dest)
        Mix.shell().info("   ✅ #{basename} -> archive/#{year_month}/")

      nil ->
        dest = Path.join(@archive_dir, basename)
        File.rename!(file, dest)
        Mix.shell().info("   ✅ #{basename} -> archive/")
    end
  end

  # ===========================================================================
  # Utility Functions
  # ===========================================================================

  defp ensure_directories do
    File.mkdir_p!(@session_dir)
    File.mkdir_p!(@archive_dir)
    File.mkdir_p!(@compressed_dir)
    File.mkdir_p!(Path.join(@session_dir, "ir"))
    File.mkdir_p!(Path.join(@session_dir, "pvm"))
  end

  defp list_session_files do
    if File.dir?(@session_dir) do
      Path.wildcard(Path.join(@session_dir, "*.md"))
      |> Enum.reject(fn path ->
        String.contains?(path, "/archive/") or String.contains?(path, "/compressed/")
      end)
    else
      []
    end
  end

  defp calculate_violations(results) do
    large_count = length(results.large_sessions)
    old_count = length(results.old_sessions)
    count_violation = if results.session_count.status == :warning, do: 1, else: 0
    size_violation = if results.total_size.status == :warning, do: 1, else: 0

    large_count + old_count + count_violation + size_violation
  end

  defp calculate_critical_violations(results) do
    results.large_sessions
    |> Enum.count(&(&1.status == :critical))
  end

  defp output_json(results, total_violations, critical_violations) do
    json = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      total_violations: total_violations,
      critical_violations: critical_violations,
      large_sessions:
        Enum.map(results.large_sessions, fn s ->
          %{file: s.basename, size_kb: s.size_kb, status: s.status}
        end),
      old_sessions:
        Enum.map(results.old_sessions, fn s ->
          %{file: s.basename, age_days: s.age_days}
        end),
      session_count: results.session_count,
      total_size: results.total_size,
      archive_status: results.archive_status
    }

    IO.puts(Jason.encode!(json, pretty: true))
  end
end
