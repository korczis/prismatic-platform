defmodule Mix.Tasks.Session.Health do
  @moduledoc """
  Session health monitoring dashboard for PLAT-103 enforcement.

  Provides real-time monitoring of session context directory health with
  automatic recommendations for maintenance actions.

  ## Usage

      # Show session health dashboard
      mix session.health

      # Show with auto-fix recommendations
      mix session.health --recommend

      # Run in watch mode (refresh every 30s)
      mix session.health --watch

      # Output as JSON for integration
      mix session.health --json

  ## Health Score Calculation

  The health score (0-100) is calculated based on:
  - Session sizes (critical >100KB, warning >75KB)
  - Session count (max 50 active)
  - Session ages (archive after 30 days)
  - Total directory size (max 50MB)

  ## Exit Codes

  - 0: Health score >= 80 (healthy)
  - 1: Health score 50-79 (warning)
  - 2: Health score < 50 (critical)
  """

  use Mix.Task

  @shortdoc "Monitor session context health (PLAT-103)"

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
          recommend: :boolean,
          watch: :boolean,
          json: :boolean,
          interval: :integer
        ]
      )

    if Map.get(opts, :watch) do
      run_watch_mode(opts)
    else
      run_single(opts)
    end
  end

  defp run_single(opts) do
    health_data = gather_health_data()

    if Map.get(opts, :json) do
      output_json(health_data)
    else
      display_dashboard(health_data, opts)
    end

    # Exit code based on health score
    cond do
      health_data.health_score >= 80 -> :ok
      health_data.health_score >= 50 -> exit({:shutdown, 1})
      true -> exit({:shutdown, 2})
    end
  end

  defp run_watch_mode(opts) do
    interval = Keyword.get(opts, :interval, 30) * 1000

    Mix.shell().info("🔄 Watch mode enabled (refresh every #{div(interval, 1000)}s)")
    Mix.shell().info("   Press Ctrl+C to stop")
    Mix.shell().info("")

    watch_loop(opts, interval)
  end

  defp watch_loop(opts, interval) do
    # Clear screen
    IO.write("\e[2J\e[H")

    health_data = gather_health_data()
    display_dashboard(health_data, opts)

    Mix.shell().info("")
    Mix.shell().info("🔄 Next refresh in #{div(interval, 1000)}s...")

    Process.send_after(self(), :refresh, interval)

    receive do
      :refresh -> watch_loop(opts, interval)
    end
  end

  defp gather_health_data do
    ensure_directories()

    sessions = list_session_files()

    # Analyze sessions
    session_analysis =
      sessions
      |> Enum.map(fn file ->
        stat = File.stat!(file)
        size_kb = div(stat.size, 1024)
        age_days = calculate_age_days(stat.mtime)

        status =
          cond do
            size_kb > @size_threshold_kb -> :critical
            size_kb > @warn_threshold_kb -> :warning
            age_days > @session_age_days -> :old
            true -> :ok
          end

        %{
          file: Path.basename(file),
          size_bytes: stat.size,
          size_kb: size_kb,
          age_days: age_days,
          status: status
        }
      end)
      |> Enum.sort_by(& &1.size_bytes, :desc)

    # Calculate metrics
    total_sessions = length(session_analysis)
    total_bytes = Enum.sum(Enum.map(session_analysis, & &1.size_bytes))
    total_mb = Float.round(total_bytes / 1_048_576, 2)

    critical_count = Enum.count(session_analysis, &(&1.status == :critical))
    warning_count = Enum.count(session_analysis, &(&1.status == :warning))
    old_count = Enum.count(session_analysis, &(&1.status == :old))
    ok_count = Enum.count(session_analysis, &(&1.status == :ok))

    # Archive and compressed counts
    archive_count = count_files(@archive_dir, "**/*.{md,gz}")
    compressed_count = count_files(@compressed_dir, "*")

    # Calculate health score
    health_score =
      calculate_health_score(%{
        critical_count: critical_count,
        warning_count: warning_count,
        old_count: old_count,
        total_sessions: total_sessions,
        total_mb: total_mb
      })

    # Generate recommendations
    recommendations =
      generate_recommendations(%{
        critical_count: critical_count,
        warning_count: warning_count,
        old_count: old_count,
        total_sessions: total_sessions,
        total_mb: total_mb
      })

    %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      health_score: health_score,
      status: health_status(health_score),
      sessions: session_analysis,
      metrics: %{
        total_sessions: total_sessions,
        total_bytes: total_bytes,
        total_mb: total_mb,
        critical_count: critical_count,
        warning_count: warning_count,
        old_count: old_count,
        ok_count: ok_count,
        archive_count: archive_count,
        compressed_count: compressed_count
      },
      thresholds: %{
        size_warning_kb: @warn_threshold_kb,
        size_critical_kb: @size_threshold_kb,
        max_sessions: @max_active_sessions,
        max_age_days: @session_age_days,
        max_total_mb: @total_dir_size_mb
      },
      recommendations: recommendations
    }
  end

  defp display_dashboard(data, opts) do
    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("🗜️  SESSION HEALTH DASHBOARD (PLAT-103)")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Health Score with visual indicator
    score_bar = generate_score_bar(data.health_score)
    status_emoji = status_emoji(data.status)

    Mix.shell().info("📊 Health Score: #{status_emoji} #{data.health_score}/100 (#{data.status})")
    Mix.shell().info("   #{score_bar}")
    Mix.shell().info("")

    # Session Overview
    Mix.shell().info("📁 Session Overview:")
    Mix.shell().info("   Total Active: #{data.metrics.total_sessions}")

    Mix.shell().info(
      "   Total Size:   #{data.metrics.total_mb}MB / #{data.thresholds.max_total_mb}MB"
    )

    Mix.shell().info("   Archived:     #{data.metrics.archive_count}")
    Mix.shell().info("   Compressed:   #{data.metrics.compressed_count}")
    Mix.shell().info("")

    # Status Breakdown
    Mix.shell().info("📈 Status Breakdown:")

    Mix.shell().info(
      "   ❌ Critical (>#{data.thresholds.size_critical_kb}KB): #{data.metrics.critical_count}"
    )

    Mix.shell().info(
      "   ⚠️  Warning (>#{data.thresholds.size_warning_kb}KB):  #{data.metrics.warning_count}"
    )

    Mix.shell().info(
      "   📅 Old (>#{data.thresholds.max_age_days} days):        #{data.metrics.old_count}"
    )

    Mix.shell().info("   ✅ OK:                       #{data.metrics.ok_count}")
    Mix.shell().info("")

    # Top 5 largest sessions
    if data.sessions != [] do
      Mix.shell().info("📏 Largest Sessions:")

      data.sessions
      |> Enum.take(5)
      |> Enum.each(fn session ->
        status_icon = status_icon(session.status)

        Mix.shell().info(
          "   #{status_icon} #{session.file} (#{session.size_kb}KB, #{session.age_days}d)"
        )
      end)

      Mix.shell().info("")
    end

    # Recommendations
    if Keyword.get(opts, :recommend, false) and data.recommendations != [] do
      Mix.shell().info("💡 Recommendations:")

      data.recommendations
      |> Enum.with_index(1)
      |> Enum.each(fn {rec, idx} ->
        Mix.shell().info("   #{idx}. #{rec}")
      end)

      Mix.shell().info("")
    end

    # Timestamp
    Mix.shell().info("⏰ Last Updated: #{DateTime.to_iso8601(data.timestamp)}")
    Mix.shell().info("")
  end

  defp output_json(data) do
    json_data = %{
      timestamp: DateTime.to_iso8601(data.timestamp),
      health_score: data.health_score,
      status: data.status,
      metrics: data.metrics,
      thresholds: data.thresholds,
      recommendations: data.recommendations,
      sessions:
        Enum.map(data.sessions, fn s ->
          %{
            file: s.file,
            size_kb: s.size_kb,
            age_days: s.age_days,
            status: s.status
          }
        end)
    }

    IO.puts(Jason.encode!(json_data, pretty: true))
  end

  # ===========================================================================
  # Utility Functions
  # ===========================================================================

  defp ensure_directories do
    File.mkdir_p!(@session_dir)
    File.mkdir_p!(@archive_dir)
    File.mkdir_p!(@compressed_dir)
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

  defp count_files(dir, pattern) do
    if File.dir?(dir) do
      Path.wildcard(Path.join(dir, pattern)) |> length()
    else
      0
    end
  end

  defp calculate_age_days(mtime) when is_tuple(mtime) do
    {:ok, mtime_dt} = NaiveDateTime.from_erl(mtime)
    now = NaiveDateTime.utc_now()
    NaiveDateTime.diff(now, mtime_dt, :day)
  end

  defp calculate_health_score(metrics) do
    deductions = 0

    # Critical sessions: -10 points each
    deductions = deductions + metrics.critical_count * 10

    # Warning sessions: -3 points each
    deductions = deductions + metrics.warning_count * 3

    # Old sessions: -2 points each
    deductions = deductions + metrics.old_count * 2

    # Too many sessions: -10 points
    deductions =
      if metrics.total_sessions > @max_active_sessions do
        deductions + 10
      else
        deductions
      end

    # Directory too large: -15 points
    deductions =
      if metrics.total_mb > @total_dir_size_mb do
        deductions + 15
      else
        deductions
      end

    max(0, 100 - deductions)
  end

  defp health_status(score) when score >= 80, do: "healthy"
  defp health_status(score) when score >= 50, do: "warning"
  defp health_status(_score), do: "critical"

  defp status_emoji("healthy"), do: "✅"
  defp status_emoji("warning"), do: "⚠️"
  defp status_emoji("critical"), do: "❌"

  defp status_icon(:critical), do: "❌"
  defp status_icon(:warning), do: "⚠️"
  defp status_icon(:old), do: "📅"
  defp status_icon(:ok), do: "✅"

  defp generate_score_bar(score) do
    filled = div(score, 5)
    empty = 20 - filled

    bar =
      String.duplicate("█", filled) <>
        String.duplicate("░", empty)

    "[#{bar}]"
  end

  defp generate_recommendations(metrics) do
    recommendations = []

    recommendations =
      if metrics.critical_count > 0 do
        recommendations ++
          [
            "Compress #{metrics.critical_count} critical sessions: mix quality.session_hygiene --auto-compress"
          ]
      else
        recommendations
      end

    recommendations =
      if metrics.old_count > 0 do
        recommendations ++
          [
            "Archive #{metrics.old_count} old sessions: mix quality.session_hygiene --auto-archive"
          ]
      else
        recommendations
      end

    recommendations =
      if metrics.total_sessions > @max_active_sessions do
        recommendations ++
          ["Reduce active sessions (#{metrics.total_sessions}/#{@max_active_sessions})"]
      else
        recommendations
      end

    recommendations =
      if metrics.total_mb > @total_dir_size_mb do
        recommendations ++
          ["Reduce total size (#{metrics.total_mb}MB/#{@total_dir_size_mb}MB)"]
      else
        recommendations
      end

    if recommendations == [] do
      ["Session hygiene is healthy - no action needed"]
    else
      recommendations
    end
  end
end
