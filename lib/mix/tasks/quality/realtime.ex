defmodule Mix.Tasks.Quality.Realtime do
  @moduledoc """
  Real-time quality monitoring for sustained excellence.

  This task provides continuous quality monitoring to ensure
  perfect quality score is maintained during development.

  ## Usage

      mix quality.realtime
      mix quality.realtime --watch
      mix quality.realtime --threshold 95  # Custom threshold

  ## Features

  - Real-time quality score monitoring
  - Instant alerts on quality degradation
  - Visual dashboard in terminal
  - Automatic quality recovery suggestions
  - Integration with pre-commit hooks

  ## Sustained Excellence Integration

  Part of ARCHER SUPREME Sustained Excellence Framework.
  Ensures 100/100 quality score is maintained indefinitely.
  """

  use Mix.Task

  @shortdoc "Real-time quality monitoring for sustained excellence"

  @switches [
    watch: :boolean,
    threshold: :integer,
    interval: :integer,
    alert: :boolean,
    dashboard: :boolean
  ]

  def run(args) do
    {opts, _} = OptionParser.parse!(args, switches: @switches)

    threshold = Keyword.get(opts, :threshold, 100)
    interval = Keyword.get(opts, :interval, 5000)  # 5 seconds
    watch = Keyword.get(opts, :watch, false)
    alert = Keyword.get(opts, :alert, true)
    dashboard = Keyword.get(opts, :dashboard, true)

    Mix.shell().info("🏆 ARCHER SUPREME Real-Time Quality Monitoring")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("Threshold: #{threshold}/100")
    Mix.shell().info("Interval: #{interval}ms")
    Mix.shell().info("Watch mode: #{if watch, do: "ENABLED", else: "DISABLED"}")
    Mix.shell().info("")

    if watch do
      start_watch_mode(threshold, interval, alert, dashboard)
    else
      run_single_check(threshold, alert, dashboard)
    end
  end

  defp start_watch_mode(threshold, interval, alert, dashboard) do
    Mix.shell().info("🔄 Starting real-time monitoring (Ctrl+C to stop)")
    Mix.shell().info("")

    # Clear screen for dashboard
    if dashboard, do: IO.write("\e[2J\e[H")

    watch_loop(threshold, interval, alert, dashboard, nil)
  end

  defp watch_loop(threshold, interval, alert, dashboard, last_score) do
    current_time = DateTime.utc_now() |> DateTime.to_string()

    # Run quality check
    score = get_current_quality_score()
    status = get_quality_status(score, threshold)

    # Clear screen and show dashboard
    if dashboard do
      IO.write("\e[H\e[2J")
      display_dashboard(current_time, score, threshold, status, last_score)
    else
      display_simple_status(current_time, score, threshold, status)
    end

    # Alert on degradation
    if alert and should_alert?(score, threshold, last_score) do
      trigger_quality_alert(score, threshold)
    end

    # Non-blocking wait using receive/after instead of Process.sleep
    receive do
      :stop -> :ok
    after
      interval -> watch_loop(threshold, interval, alert, dashboard, score)
    end
  end

  defp run_single_check(threshold, alert, dashboard) do
    current_time = DateTime.utc_now() |> DateTime.to_string()
    score = get_current_quality_score()
    status = get_quality_status(score, threshold)

    if dashboard do
      display_dashboard(current_time, score, threshold, status, nil)
    else
      display_simple_status(current_time, score, threshold, status)
    end

    if alert and score < threshold do
      trigger_quality_alert(score, threshold)
    end

    # Exit with non-zero code if below threshold
    if score < threshold do
      System.halt(1)
    end
  end

  defp get_current_quality_score do
    # Run quality gates and parse score
    try do
      {result, 0} = System.cmd("mix", ["quality.gates"], stderr_to_stdout: true)

      # Parse score from output
      case Regex.run(~r/QUALITY SCORE: (\d+)\/100/, result) do
        [_, score_str] -> String.to_integer(score_str)
        nil -> 0  # Failed to parse
      end
    rescue
      _ -> 0  # Error running quality gates
    end
  end

  defp get_quality_status(score, threshold) do
    cond do
      score >= 100 -> :perfect
      score >= threshold -> :good
      score >= threshold - 10 -> :warning
      true -> :critical
    end
  end

  defp display_dashboard(time, score, threshold, status, last_score) do
    # Dashboard header
    Mix.shell().info("🏆 ARCHER SUPREME QUALITY DASHBOARD")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("Time: #{time}")
    Mix.shell().info("")

    # Quality score display
    score_color = status_color(status)
    score_icon = status_icon(status)

    Mix.shell().info("#{score_color}#{score_icon} QUALITY SCORE: #{score}/100\e[0m")
    Mix.shell().info("Threshold: #{threshold}/100")

    if last_score do
      trend = cond do
        score > last_score -> "📈 IMPROVING (+#{score - last_score})"
        score < last_score -> "📉 DECLINING (-#{last_score - score})"
        true -> "➡️  STABLE"
      end
      Mix.shell().info("Trend: #{trend}")
    end

    Mix.shell().info("")

    # Status details
    case status do
      :perfect ->
        Mix.shell().info("🎯 STATUS: PERFECT EXCELLENCE")
        Mix.shell().info("🚀 Ready for aggressive advancement")
        Mix.shell().info("✅ All quality gates passing")

      :good ->
        Mix.shell().info("✅ STATUS: QUALITY MAINTAINED")
        Mix.shell().info("🔄 Continue current development")
        Mix.shell().info("📊 Quality within acceptable range")

      :warning ->
        Mix.shell().info("⚠️  STATUS: QUALITY WARNING")
        Mix.shell().info("🔍 Review recent changes")
        Mix.shell().info("🛡️  Consider quality restoration")

      :critical ->
        Mix.shell().info("🚨 STATUS: QUALITY CRITICAL")
        Mix.shell().info("🛑 STOP all development")
        Mix.shell().info("🔧 IMMEDIATE quality restoration required")
    end

    Mix.shell().info("")
    Mix.shell().info("📊 Quality Metrics:")
    display_detailed_metrics()

    Mix.shell().info("")
    Mix.shell().info("Press Ctrl+C to stop monitoring")
  end

  defp display_simple_status(time, score, threshold, status) do
    score_icon = status_icon(status)
    Mix.shell().info("[#{time}] #{score_icon} Quality: #{score}/100 (threshold: #{threshold})")
  end

  defp display_detailed_metrics do
    # Get detailed quality metrics
    try do
      {result, 0} = System.cmd("mix", ["quality.gates"], stderr_to_stdout: true)

      # Parse and display key metrics
      lines = String.split(result, "\n")

      Enum.each(lines, fn line ->
        cond do
          String.contains?(line, "✅") ->
            Mix.shell().info("  #{line}")
          String.contains?(line, "❌") ->
            Mix.shell().info("  #{line}")
          String.contains?(line, "violations") ->
            Mix.shell().info("  #{line}")
          true ->
            nil
        end
      end)
    rescue
      _ ->
        Mix.shell().info("  Unable to retrieve detailed metrics")
    end
  end

  defp should_alert?(score, threshold, last_score) do
    # Alert on:
    # 1. Score below threshold
    # 2. Score degradation from last check
    score < threshold or (last_score && score < last_score)
  end

  defp trigger_quality_alert(score, threshold) do
    Mix.shell().error("")
    Mix.shell().error("🚨 QUALITY ALERT!")
    Mix.shell().error("Score: #{score}/100 (threshold: #{threshold})")

    if score < threshold do
      Mix.shell().error("❌ Quality below threshold!")
      Mix.shell().error("🛑 Development should be paused")
      Mix.shell().error("🔧 Quality restoration required")
    end

    Mix.shell().error("")

    # Generate recovery suggestions
    suggest_quality_recovery(score)
  end

  defp suggest_quality_recovery(score) do
    Mix.shell().info("🔧 QUALITY RECOVERY SUGGESTIONS:")

    cond do
      score < 50 ->
        Mix.shell().info("  1. Check for compilation errors: mix compile")
        Mix.shell().info("  2. Run test suite: mix test")
        Mix.shell().info("  3. Check recent commits: git log -5")
        Mix.shell().info("  4. Consider rollback to last good state")

      score < 80 ->
        Mix.shell().info("  1. Run Credo analysis: mix credo --strict")
        Mix.shell().info("  2. Check for new TODOs: grep -r TODO")
        Mix.shell().info("  3. Verify all tests pass: mix test")

      true ->
        Mix.shell().info("  1. Minor quality issues detected")
        Mix.shell().info("  2. Run: mix quality.gates")
        Mix.shell().info("  3. Address any failing checks")
    end

    Mix.shell().info("")
  end

  defp status_color(:perfect), do: "\e[32m"  # Green
  defp status_color(:good), do: "\e[36m"     # Cyan
  defp status_color(:warning), do: "\e[33m"  # Yellow
  defp status_color(:critical), do: "\e[31m" # Red

  defp status_icon(:perfect), do: "🏆"
  defp status_icon(:good), do: "✅"
  defp status_icon(:warning), do: "⚠️"
  defp status_icon(:critical), do: "🚨"
end
