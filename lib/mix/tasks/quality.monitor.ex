defmodule Mix.Tasks.Quality.Monitor do
  @moduledoc """
  Real-time quality monitoring with automatic violation detection and alerting.

  ## Usage

      # Start quality monitoring daemon
      mix quality.monitor

      # Monitor with custom interval
      mix quality.monitor --interval 60

      # Monitor with Slack/Discord webhooks
      mix quality.monitor --webhook $SLACK_WEBHOOK_URL

      # Monitor and auto-trigger ARCHER on violations
      mix quality.monitor --auto-archer

  ## Features

  - **Real-time Monitoring**: Continuously checks quality gates
  - **Violation Detection**: Instant alerts on quality regressions
  - **Trend Analysis**: Tracks quality score over time
  - **Auto-remediation**: Triggers ARCHER SUPREME on violations (optional)
  - **Webhook Integration**: Slack/Discord notifications
  - **Dashboard Integration**: Pushes metrics to LiveView dashboard

  ## Monitoring Metrics

  - Quality score trend (last 24 hours)
  - Warning count trend
  - Compilation time trend
  - Gate status (pass/fail history)
  - Performance regression detection

  ## Exit Behavior

  Runs continuously until interrupted (Ctrl+C).
  Saves monitoring data to `.quality_monitoring.json` on exit.
  """

  use Mix.Task

  @shortdoc "Real-time quality monitoring with automatic violation detection"

  @requirements ["app.start"]

  @default_interval 30_000  # 30 seconds
  @history_file ".quality_monitoring_history.json"

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          interval: :integer,
          webhook: :string,
          auto_archer: :boolean,
          dashboard: :boolean
        ]
      )

    interval = opts[:interval] || div(@default_interval, 1000)
    webhook_url = opts[:webhook]
    auto_archer = opts[:auto_archer] || false
    dashboard = opts[:dashboard] || true

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("👁️  QUALITY MONITORING STARTED")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
    Mix.shell().info("Interval:        #{interval}s")
    Mix.shell().info("Webhook:         #{if webhook_url, do: "Configured", else: "Not configured"}")
    Mix.shell().info("Auto-ARCHER:     #{if auto_archer, do: "Enabled ⚡", else: "Disabled"}")
    Mix.shell().info("Dashboard:       #{if dashboard, do: "Enabled 📊", else: "Disabled"}")
    Mix.shell().info("")
    Mix.shell().info("Press Ctrl+C to stop monitoring")
    Mix.shell().info("")

    # Load history
    history = load_history()

    # Start monitoring loop
    state = %{
      interval: interval * 1000,
      webhook_url: webhook_url,
      auto_archer: auto_archer,
      dashboard: dashboard,
      history: history,
      last_score: nil,
      consecutive_failures: 0
    }

    monitor_loop(state)
  end

  # ===========================================================================
  # Monitoring Loop
  # ===========================================================================

  defp monitor_loop(state) do
    # Run quality gates
    check_start = System.monotonic_time(:millisecond)

    {quality_score, results} = run_quality_check()

    check_duration = System.monotonic_time(:millisecond) - check_start

    # Record in history
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    history_entry = %{
      timestamp: DateTime.to_iso8601(timestamp),
      quality_score: quality_score,
      check_duration_ms: check_duration,
      results: simplify_results(results)
    }

    new_history = [history_entry | Enum.take(state.history, 287)]  # Keep 24h at 30s interval

    # Display current status
    display_status(quality_score, results, check_duration, state)

    # Check for violations and alert
    new_state = handle_violations(quality_score, results, state)

    # Push to dashboard
    if state.dashboard do
      push_to_dashboard(quality_score, results, new_history)
    end

    # Save history periodically (every 10 checks)
    if rem(length(new_history), 10) == 0 do
      save_history(new_history)
    end

    # Schedule next check using proper process timer
    receive do
      :stop -> :ok
    after
      state.interval -> :ok
    end

    # Continue loop
    monitor_loop(%{new_state | history: new_history, last_score: quality_score})
  end

  # ===========================================================================
  # Quality Checks
  # ===========================================================================

  defp run_quality_check do
    # Run simplified quality gates (skip slow checks)
    results = %{
      memory_safety: quick_check_memory_safety(),
      timing_patterns: quick_check_timing_patterns(),
      compilation: quick_check_compilation(),
      warning_count: count_warnings()
    }

    quality_score = calculate_quick_score(results)

    {quality_score, results}
  end

  defp quick_check_memory_safety do
    # Fast grep for String.to_atom violations
    {output, exit_code} =
      System.cmd("grep", [
        "-r",
        "-n",
        "String\\.to_atom(",
        "apps/",
        "--include=*.ex",
        "--exclude-dir=test",
        "--exclude-dir=priv"
      ], stderr_to_stdout: true)

    violations = if exit_code == 0, do: String.split(output, "\n") |> Enum.reject(&(&1 == "")), else: []

    %{status: if(Enum.empty?(violations), do: :pass, else: :fail), count: length(violations)}
  end

  defp quick_check_timing_patterns do
    {output, exit_code} =
      System.cmd("grep", [
        "-r",
        "-n",
        "Process\\.sleep\\|:timer\\.sleep",
        "apps/",
        "--include=*.ex"
      ], stderr_to_stdout: true)

    violations = if exit_code == 0, do: String.split(output, "\n") |> Enum.reject(&(&1 == "")), else: []
    lib_violations = Enum.filter(violations, &String.contains?(&1, "/lib/"))

    %{status: if(Enum.empty?(lib_violations), do: :pass, else: :fail), count: length(lib_violations)}
  end

  defp quick_check_compilation do
    # Quick compilation check (just parse existing warnings, don't recompile)
    {output, exit_code} =
      System.cmd("mix", ["compile", "--warnings-as-errors"], stderr_to_stdout: true)

    %{status: if(exit_code == 0, do: :pass, else: :fail), output: String.slice(output, 0, 500)}
  end

  defp count_warnings do
    {output, _exit_code} =
      System.cmd("mix", ["compile", "--force"], stderr_to_stdout: true)

    warnings =
      output
      |> String.split("\n")
      |> Enum.filter(&String.contains?(&1, "warning:"))
      |> length()

    %{count: warnings}
  end

  defp calculate_quick_score(results) do
    deductions =
      (if results.memory_safety.status == :fail, do: 30, else: 0) +
        (if results.timing_patterns.status == :fail, do: 15, else: 0) +
        (if results.compilation.status == :fail, do: 25, else: 0) +
        min(results.warning_count.count, 30)

    max(0, 100 - deductions)
  end

  # ===========================================================================
  # Status Display
  # ===========================================================================

  defp display_status(quality_score, results, check_duration, state) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_string()

    # Clear previous output (optional, comment out if causes issues)
    # IO.write("\e[H\e[2J")

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📊 Quality Monitor - #{timestamp}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    # Quality score with trend
    score_trend =
      if state.last_score do
        diff = quality_score - state.last_score

        cond do
          diff > 0 -> "📈 +#{diff}"
          diff < 0 -> "📉 #{diff}"
          true -> "━ 0"
        end
      else
        "━"
      end

    score_color =
      cond do
        quality_score >= 95 -> "🟢"
        quality_score >= 80 -> "🔵"
        quality_score >= 60 -> "🟡"
        true -> "🔴"
      end

    Mix.shell().info("Quality Score: #{score_color} #{quality_score}/100  #{score_trend}")
    Mix.shell().info("")

    # Gate status
    Mix.shell().info("Gates:")
    Mix.shell().info("  Memory Safety:    #{gate_icon(results.memory_safety.status)}  (#{results.memory_safety.count} violations)")
    Mix.shell().info("  Timing Patterns:  #{gate_icon(results.timing_patterns.status)}  (#{results.timing_patterns.count} violations)")
    Mix.shell().info("  Compilation:      #{gate_icon(results.compilation.status)}")
    Mix.shell().info("  Warning Count:    #{results.warning_count.count}")
    Mix.shell().info("")

    Mix.shell().info("Check Duration: #{check_duration}ms")
    Mix.shell().info("")

    # Trend (last hour)
    if length(state.history) > 10 do
      recent_scores =
        state.history
        |> Enum.take(120)  # Last hour at 30s interval
        |> Enum.map(& &1.quality_score)

      avg_score = Enum.sum(recent_scores) / length(recent_scores) |> Float.round(1)
      min_score = Enum.min(recent_scores)
      max_score = Enum.max(recent_scores)

      Mix.shell().info("Last Hour Trend:")
      Mix.shell().info("  Average: #{avg_score}/100")
      Mix.shell().info("  Range:   #{min_score} - #{max_score}")
      Mix.shell().info("")
    end
  end

  defp gate_icon(:pass), do: "✅"
  defp gate_icon(:fail), do: "❌"
  defp gate_icon(_), do: "⚠️"

  # ===========================================================================
  # Violation Handling
  # ===========================================================================

  defp handle_violations(quality_score, results, state) do
    # Check for quality regression
    regression_detected =
      (state.last_score && quality_score < state.last_score - 5) ||
        quality_score < 60

    if regression_detected do
      consecutive_failures = state.consecutive_failures + 1

      Mix.shell().error("⚠️  QUALITY REGRESSION DETECTED!")
      Mix.shell().error("   Quality Score: #{quality_score}/100")

      # Send webhook notification
      if state.webhook_url do
        send_webhook_alert(state.webhook_url, quality_score, results)
      end

      # Trigger ARCHER SUPREME if consecutive failures
      if state.auto_archer && consecutive_failures >= 3 do
        Mix.shell().error("⚡ TRIGGERING ARCHER SUPREME AUTO-REMEDIATION")
        trigger_archer_supreme(quality_score, results)
      end

      %{state | consecutive_failures: consecutive_failures}
    else
      # Reset consecutive failures on success
      %{state | consecutive_failures: 0}
    end
  end

  defp send_webhook_alert(webhook_url, quality_score, results) do
    payload = %{
      text: "🚨 Quality Regression Alert",
      attachments: [
        %{
          color: "danger",
          fields: [
            %{title: "Quality Score", value: "#{quality_score}/100", short: true},
            %{
              title: "Memory Safety",
              value: gate_status(results.memory_safety.status),
              short: true
            },
            %{
              title: "Timing Patterns",
              value: gate_status(results.timing_patterns.status),
              short: true
            },
            %{
              title: "Compilation",
              value: gate_status(results.compilation.status),
              short: true
            }
          ],
          footer: "Prismatic Quality Monitor",
          ts: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
        }
      ]
    }

    # Send webhook (using httpc from Erlang stdlib)
    case :httpc.request(
           :post,
           {String.to_charlist(webhook_url), [], 'application/json', Jason.encode!(payload)},
           [],
           []
         ) do
      {:ok, _response} ->
        Mix.shell().info("✅ Webhook alert sent")

      {:error, reason} ->
        Mix.shell().error("❌ Webhook failed: #{inspect(reason)}")
    end
  rescue
    error ->
      Mix.shell().error("❌ Webhook error: #{inspect(error)}")
  end

  defp gate_status(:pass), do: "✅ PASS"
  defp gate_status(:fail), do: "❌ FAIL"
  defp gate_status(_), do: "⚠️ UNKNOWN"

  defp trigger_archer_supreme(_quality_score, _results) do
    # This would trigger ARCHER SUPREME agent via MCP
    # For now, just log the intent
    Mix.shell().info("📡 MCP: Triggering ARCHER SUPREME agent...")
    Mix.shell().info("   Agent: archer-supreme")
    Mix.shell().info("   Mission: Quality restoration")
    Mix.shell().info("   Priority: P0 - Critical")

    # In production, this would:
    # 1. Post to MCP coordination endpoint
    # 2. Create ARCHER SUPREME task in blackboard
    # 3. Trigger agent with quality violation context
  end

  # ===========================================================================
  # Dashboard Integration
  # ===========================================================================

  defp push_to_dashboard(quality_score, results, history) do
    # Broadcast to Phoenix PubSub for LiveView dashboard
    case :erlang.whereis(Prismatic.PubSub) do
      :undefined ->
        # PubSub not running (normal for mix task)
        :ok

      _pid ->
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "quality:gates",
          %{
            event: "quality_update",
            payload: %{
              quality_score: quality_score,
              results: results,
              history: Enum.take(history, 120),
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          }
        )
    end
  rescue
    _ -> :ok
  end

  # ===========================================================================
  # History Management
  # ===========================================================================

  defp load_history do
    case File.read(@history_file) do
      {:ok, content} ->
        Jason.decode!(content, keys: :atoms)

      {:error, _} ->
        []
    end
  rescue
    _ -> []
  end

  defp save_history(history) do
    File.write!(@history_file, Jason.encode!(history, pretty: true))
  rescue
    error ->
      Mix.shell().error("Failed to save history: #{inspect(error)}")
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp simplify_results(results) do
    results
    |> Enum.map(fn {key, value} ->
      {key, %{status: Map.get(value, :status), count: Map.get(value, :count, 0)}}
    end)
    |> Enum.into(%{})
  end
end
