defmodule AIAD.SixSigma.Reporter do
  @moduledoc """
  AIAD SIX SIGMA Report Generation.

  Generates structured reports in JSON and Markdown formats.
  All reports include complete audit information.

  ## Report Formats

  - **JSON**: Machine-readable, CI integration, artifact storage
  - **Markdown**: Human-readable, PR comments, documentation

  ## Usage

      # Generate JSON report
      AIAD.SixSigma.Reporter.generate(results, :json, "report.json")

      # Generate Markdown report
      AIAD.SixSigma.Reporter.generate(results, :markdown, "report.md")

      # Get report as string
      {:ok, json} = AIAD.SixSigma.Reporter.to_json(results)
      {:ok, md} = AIAD.SixSigma.Reporter.to_markdown(results)
  """

  @version "1.0.0"

  @type gate_result :: AIAD.SixSigma.Gate.gate_result()
  @type report :: %{
          version: String.t(),
          timestamp: String.t(),
          mode: String.t(),
          duration_ms: non_neg_integer(),
          gates: list(gate_result()),
          summary: map(),
          audit: map()
        }

  @doc """
  Generate a report and write to file.
  """
  @spec generate(list(gate_result()), atom(), String.t(), keyword()) :: :ok | {:error, term()}
  def generate(results, format, file_path, opts \\ []) do
    mode = Keyword.get(opts, :mode, "unknown")
    duration_ms = Keyword.get(opts, :duration_ms, 0)

    report = build_report(results, mode, duration_ms)

    content =
      case format do
        :json -> Jason.encode!(report, pretty: true)
        :markdown -> to_markdown_string(report)
      end

    File.write(file_path, content)
  end

  @doc """
  Build a complete report structure.
  """
  @spec build_report(list(gate_result()), String.t(), non_neg_integer()) :: report()
  def build_report(results, mode, duration_ms) do
    summary = calculate_summary(results)
    audit = collect_audit_info()

    %{
      version: @version,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      mode: mode,
      duration_ms: duration_ms,
      gates: results,
      summary: summary,
      audit: audit
    }
  end

  @doc """
  Convert report to JSON string.
  """
  @spec to_json(report()) :: {:ok, String.t()} | {:error, term()}
  def to_json(report) do
    {:ok, Jason.encode!(report, pretty: true)}
  rescue
    e -> {:error, e}
  end

  @doc """
  Convert report to Markdown string.
  """
  @spec to_markdown(report()) :: {:ok, String.t()}
  def to_markdown(report) do
    {:ok, to_markdown_string(report)}
  end

  # ===========================================================================
  # Report Building
  # ===========================================================================

  defp calculate_summary(results) do
    total = length(results)
    passed = Enum.count(results, &(&1.status == :pass))
    failed = Enum.count(results, &(&1.status == :fail))
    skipped = Enum.count(results, &(&1.status == :skip))
    warnings = Enum.count(results, &(&1.status == :warning))

    # Calculate score based on gate severities
    max_score = results |> Enum.map(& &1.severity) |> Enum.sum()

    earned_score =
      results
      |> Enum.filter(&(&1.status == :pass))
      |> Enum.map(& &1.severity)
      |> Enum.sum()

    score =
      if max_score > 0 do
        round(earned_score / max_score * 100)
      else
        100
      end

    # Determine exit code
    exit_code =
      cond do
        Enum.any?(results, &(&1.status == :fail && &1.category == :critical)) -> 2
        failed > 0 -> 1
        true -> 0
      end

    # Determine verdict
    verdict =
      cond do
        failed == 0 && warnings == 0 -> "PERFECT"
        failed == 0 -> "PASS"
        exit_code == 2 -> "CRITICAL"
        true -> "FAIL"
      end

    %{
      total_gates: total,
      passed: passed,
      failed: failed,
      skipped: skipped,
      warnings: warnings,
      score: score,
      exit_code: exit_code,
      verdict: verdict
    }
  end

  defp collect_audit_info do
    %{
      user: System.get_env("USER", "unknown"),
      hostname: get_hostname(),
      git_branch: get_git_branch(),
      git_commit: get_git_commit(),
      elixir_version: System.version(),
      otp_version: :erlang.system_info(:otp_release) |> to_string()
    }
  end

  defp get_hostname do
    case :inet.gethostname() do
      {:ok, hostname} -> to_string(hostname)
      _ -> "unknown"
    end
  end

  defp get_git_branch do
    case System.cmd("git", ["branch", "--show-current"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end

  defp get_git_commit do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  end

  # ===========================================================================
  # Markdown Generation
  # ===========================================================================

  defp to_markdown_string(report) do
    """
    # AIAD SIX SIGMA Quality Report

    **Mode**: #{report.mode}
    **Timestamp**: #{report.timestamp}
    **Duration**: #{report.duration_ms}ms
    **Version**: #{report.version}

    ---

    ## Summary

    | Metric | Value |
    |--------|-------|
    | Total Gates | #{report.summary.total_gates} |
    | Passed | #{report.summary.passed} |
    | Failed | #{report.summary.failed} |
    | Skipped | #{report.summary.skipped} |
    | Warnings | #{report.summary.warnings} |
    | Score | #{report.summary.score}/100 |
    | Verdict | **#{report.summary.verdict}** |

    ---

    ## Gate Results

    #{gates_to_markdown(report.gates)}

    ---

    ## Audit Trail

    | Field | Value |
    |-------|-------|
    | User | #{report.audit.user} |
    | Host | #{report.audit.hostname} |
    | Branch | #{report.audit.git_branch} |
    | Commit | #{report.audit.git_commit} |
    | Elixir | #{report.audit.elixir_version} |
    | OTP | #{report.audit.otp_version} |

    ---

    *Generated by AIAD SIX SIGMA v#{@version}*
    *NO MERCY, NO DOUBTS*
    """
  end

  defp gates_to_markdown(gates) do
    Enum.map(gates, &gate_to_markdown/1) |> Enum.join("\n")
  end

  defp gate_to_markdown(gate) do
    status_icon = status_icon(gate.status)
    violations_section = violations_to_markdown(gate.violations)

    """
    ### #{status_icon} #{gate.name}

    - **ID**: `#{gate.id}`
    - **Status**: #{gate.status}
    - **Duration**: #{gate.duration_ms}ms
    - **Category**: #{gate.category}
    - **Message**: #{gate.message}
    #{violations_section}
    """
  end

  defp violations_to_markdown([]), do: ""

  defp violations_to_markdown(violations) when length(violations) > 10 do
    shown = Enum.take(violations, 10)
    remaining = length(violations) - 10

    """

    #### Violations (showing 10 of #{length(violations)})

    #{violations_table(shown)}

    *... and #{remaining} more violations*
    """
  end

  defp violations_to_markdown(violations) do
    """

    #### Violations

    #{violations_table(violations)}
    """
  end

  defp violations_table(violations) do
    header = "| File | Line | Message |\n|------|------|---------|"

    rows =
      Enum.map(violations, fn v ->
        file = Map.get(v, :file, "-")
        line = Map.get(v, :line, "-")
        message = Map.get(v, :message, "-") |> String.slice(0..80)
        "| `#{file}` | #{line} | #{message} |"
      end)
      |> Enum.join("\n")

    header <> "\n" <> rows
  end

  defp status_icon(:pass), do: "[PASS]"
  defp status_icon(:fail), do: "[FAIL]"
  defp status_icon(:skip), do: "[SKIP]"
  defp status_icon(:warning), do: "[WARN]"
end
