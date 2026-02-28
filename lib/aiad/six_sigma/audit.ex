defmodule AIAD.SixSigma.Audit do
  @moduledoc """
  AIAD SIX SIGMA Audit Logging.

  Complete audit trail for all quality gate executions, bypass attempts,
  and failures. Implements NO MERCY, NO DOUBTS doctrine through
  comprehensive accountability.

  ## Audit Categories

  - **Executions**: All SIX SIGMA runs with results
  - **Bypass Attempts**: Any attempt to skip quality gates
  - **Failures**: Gate failures with violation details
  - **Alerts**: Critical issues requiring attention

  ## Log Format

  All logs are stored as JSONL (JSON Lines) for easy parsing and analysis.

  ## Usage

      # Log an execution
      AIAD.SixSigma.Audit.log_execution(report)

      # Log a bypass attempt
      AIAD.SixSigma.Audit.log_bypass_attempt("pre-commit", %{SKIP_SIX_SIGMA: "true"})

      # Log a gate failure
      AIAD.SixSigma.Audit.log_failure(:compilation, violations)

      # Get audit statistics
      AIAD.SixSigma.Audit.stats()
  """

  require Logger

  @audit_dir ".aiad/audit"

  @type entry :: %{
          type: String.t(),
          timestamp: String.t(),
          user: String.t(),
          hostname: String.t()
        }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Log a SIX SIGMA execution.
  """
  @spec log_execution(map()) :: :ok
  def log_execution(report) do
    ensure_audit_dir()

    entry = %{
      type: "execution",
      timestamp: timestamp(),
      mode: report.mode,
      score: report.summary.score,
      passed: report.summary.passed,
      failed: report.summary.failed,
      skipped: Map.get(report.summary, :skipped, 0),
      warnings: Map.get(report.summary, :warnings, 0),
      exit_code: report.summary.exit_code,
      verdict: report.summary.verdict,
      duration_ms: report.duration_ms,
      user: user(),
      hostname: hostname(),
      git_branch: git_branch(),
      git_commit: git_commit()
    }

    append_log("executions.jsonl", entry)

    # Log failures separately for quick analysis
    if report.summary.failed > 0 do
      failed_gates =
        report.gates
        |> Enum.filter(&(&1.status == :fail))
        |> Enum.map(& &1.id)

      Enum.each(failed_gates, fn gate_id ->
        gate = Enum.find(report.gates, &(&1.id == gate_id))
        log_failure(gate_id, gate.violations)
      end)
    end

    :ok
  end

  @doc """
  Log a bypass attempt.

  Bypass attempts are always logged and optionally alerted.
  NO MERCY, NO DOUBTS - all bypasses are tracked.
  """
  @spec log_bypass_attempt(String.t(), map()) :: :ok
  def log_bypass_attempt(hook, env_vars) do
    ensure_audit_dir()

    entry = %{
      type: "bypass_attempt",
      timestamp: timestamp(),
      hook: hook,
      env_vars: format_env_vars(env_vars),
      user: user(),
      hostname: hostname(),
      git_branch: git_branch(),
      git_commit: git_commit(),
      working_dir: File.cwd!()
    }

    append_log("bypass-attempts.jsonl", entry)

    # Alert on bypass attempt
    alert_bypass_attempt(entry)

    :ok
  end

  @doc """
  Log a gate failure.
  """
  @spec log_failure(atom(), list(map())) :: :ok
  def log_failure(gate_id, violations) do
    ensure_audit_dir()

    entry = %{
      type: "gate_failure",
      timestamp: timestamp(),
      gate_id: to_string(gate_id),
      violation_count: length(violations),
      violations: Enum.take(violations, 5),
      user: user(),
      hostname: hostname(),
      git_branch: git_branch(),
      git_commit: git_commit()
    }

    append_log("failures.jsonl", entry)

    :ok
  end

  @doc """
  Log an alert.
  """
  @spec log_alert(String.t(), String.t(), map()) :: :ok
  def log_alert(level, message, metadata \\ %{}) do
    ensure_audit_dir()

    entry = %{
      type: "alert",
      timestamp: timestamp(),
      level: level,
      message: message,
      metadata: metadata,
      user: user(),
      hostname: hostname()
    }

    append_log("alerts.jsonl", entry)

    # Also log to system logger
    case level do
      "critical" -> Logger.error("[SIX SIGMA ALERT] #{message}")
      "warning" -> Logger.warning("[SIX SIGMA ALERT] #{message}")
      _ -> Logger.info("[SIX SIGMA ALERT] #{message}")
    end

    :ok
  end

  @doc """
  Get audit statistics.
  """
  @spec stats() :: map()
  def stats do
    %{
      executions: count_entries("executions.jsonl"),
      bypass_attempts: count_entries("bypass-attempts.jsonl"),
      failures: count_entries("failures.jsonl"),
      alerts: count_entries("alerts.jsonl"),
      last_execution: last_entry("executions.jsonl"),
      last_bypass_attempt: last_entry("bypass-attempts.jsonl")
    }
  end

  @doc """
  Get recent bypass attempts.
  """
  @spec recent_bypass_attempts(non_neg_integer()) :: list(map())
  def recent_bypass_attempts(limit \\ 10) do
    read_entries("bypass-attempts.jsonl")
    |> Enum.take(-limit)
    |> Enum.reverse()
  end

  @doc """
  Get recent failures.
  """
  @spec recent_failures(non_neg_integer()) :: list(map())
  def recent_failures(limit \\ 10) do
    read_entries("failures.jsonl")
    |> Enum.take(-limit)
    |> Enum.reverse()
  end

  @doc """
  Clear old audit logs (retention: 90 days by default).
  """
  @spec cleanup(non_neg_integer()) :: {:ok, non_neg_integer()}
  def cleanup(retention_days \\ 90) do
    ensure_audit_dir()

    cutoff =
      DateTime.utc_now()
      |> DateTime.add(-retention_days * 24 * 60 * 60, :second)
      |> DateTime.to_iso8601()

    files = ["executions.jsonl", "bypass-attempts.jsonl", "failures.jsonl", "alerts.jsonl"]

    total_removed =
      Enum.reduce(files, 0, fn file, acc ->
        path = Path.join(@audit_dir, file)

        if File.exists?(path) do
          entries = read_entries(file)

          kept =
            Enum.filter(entries, fn entry ->
              entry["timestamp"] >= cutoff
            end)

          removed = length(entries) - length(kept)

          if removed > 0 do
            content = Enum.map(kept, &Jason.encode!/1) |> Enum.join("\n")
            File.write!(path, content <> "\n")
          end

          acc + removed
        else
          acc
        end
      end)

    {:ok, total_removed}
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  defp ensure_audit_dir do
    File.mkdir_p!(@audit_dir)

    # Add .gitignore if not present
    gitignore_path = Path.join(@audit_dir, ".gitignore")

    unless File.exists?(gitignore_path) do
      File.write!(gitignore_path, """
      # AIAD SIX SIGMA Audit Logs
      # These files contain sensitive execution data and should not be committed
      *.jsonl
      """)
    end
  end

  defp append_log(filename, entry) do
    path = Path.join(@audit_dir, filename)
    line = Jason.encode!(entry) <> "\n"
    File.write!(path, line, [:append])
  end

  defp read_entries(filename) do
    path = Path.join(@audit_dir, filename)

    if File.exists?(path) do
      path
      |> File.read!()
      |> String.split("\n", trim: true)
      |> Enum.map(fn line ->
        case Jason.decode(line) do
          {:ok, entry} -> entry
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  defp count_entries(filename) do
    length(read_entries(filename))
  end

  defp last_entry(filename) do
    entries = read_entries(filename)

    case List.last(entries) do
      nil -> nil
      entry -> entry
    end
  end

  defp timestamp do
    DateTime.utc_now() |> DateTime.to_iso8601()
  end

  defp user do
    System.get_env("USER", "unknown")
  end

  defp hostname do
    case :inet.gethostname() do
      {:ok, hostname} -> to_string(hostname)
      _ -> "unknown"
    end
  end

  defp git_branch do
    case System.cmd("git", ["branch", "--show-current"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end

  defp git_commit do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  end

  defp format_env_vars(env_vars) when is_map(env_vars) do
    Enum.map(env_vars, fn {k, v} -> "#{k}=#{v}" end) |> Enum.join(",")
  end

  defp format_env_vars(env_vars), do: to_string(env_vars)

  defp alert_bypass_attempt(entry) do
    IO.puts("")
    IO.puts("========================================")
    IO.puts("AIAD SIX SIGMA BYPASS ATTEMPT DETECTED")
    IO.puts("========================================")
    IO.puts("")
    IO.puts("  Hook: #{entry.hook}")
    IO.puts("  User: #{entry.user}")
    IO.puts("  Host: #{entry.hostname}")
    IO.puts("  Time: #{entry.timestamp}")
    IO.puts("  Env:  #{entry.env_vars}")
    IO.puts("")
    IO.puts("  This attempt has been logged to audit trail.")
    IO.puts("  NO MERCY, NO DOUBTS - bypasses are not allowed.")
    IO.puts("")
    IO.puts("========================================")
    IO.puts("")

    # Log as critical alert
    log_alert("critical", "Bypass attempt detected", %{
      hook: entry.hook,
      user: entry.user,
      env_vars: entry.env_vars
    })
  end
end
