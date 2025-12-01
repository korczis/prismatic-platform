defmodule Prismatic.Evolution.Executor do
  @moduledoc """
  Evolution executor for /evolve command.

  Applies improvements based on analysis results:
  - Fix compilation warnings (where automatable)
  - Run formatters
  - Update AIAD index
  - Generate reports
  """

  require Logger

  @type execution_result :: %{
          phase: atom(),
          status: :success | :partial | :failed,
          actions_taken: [map()],
          duration_ms: integer()
        }

  @doc """
  Execute evolution based on analysis results.
  """
  @spec execute(map(), keyword()) :: {:ok, [execution_result()]} | {:error, term()}
  def execute(analysis, opts \\ []) do
    Logger.info("🧬 Evolution Executor: Starting evolution cycle...")

    phases = determine_phases(analysis, opts)

    results =
      Enum.map(phases, fn phase ->
        execute_phase(phase, analysis, opts)
      end)

    all_success = Enum.all?(results, &(&1.status == :success))

    Logger.info(
      "🧬 Evolution Executor: Evolution complete (#{if all_success, do: "SUCCESS", else: "PARTIAL"})"
    )

    {:ok, results}
  end

  @doc """
  Execute a single phase.
  """
  @spec execute_phase(atom(), map(), keyword()) :: execution_result()
  def execute_phase(phase, analysis, opts) do
    Logger.info("  Executing phase: #{phase}")
    start_time = System.monotonic_time(:millisecond)

    {status, actions} =
      case phase do
        :format -> execute_format(opts)
        :aiad_index -> execute_aiad_index(opts)
        :compile_check -> execute_compile_check(analysis, opts)
        :report -> execute_report(analysis, opts)
        _ -> {:skipped, []}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    %{
      phase: phase,
      status: status,
      actions_taken: actions,
      duration_ms: duration
    }
  end

  # ===========================================================================
  # Phase Determination
  # ===========================================================================

  defp determine_phases(analysis, opts) do
    phases = []

    # Always format if requested
    phases = if Keyword.get(opts, :format, true), do: [:format | phases], else: phases

    # Update AIAD if stale or missing
    phases =
      case analysis.aiad.status do
        :missing -> [:aiad_index | phases]
        :available when analysis.aiad.stale -> [:aiad_index | phases]
        _ -> phases
      end

    # Compile check if there were warnings
    phases =
      if analysis.compilation.warning_count > 0 do
        [:compile_check | phases]
      else
        phases
      end

    # Always generate report at the end
    phases = [:report | phases]

    Enum.reverse(phases)
  end

  # ===========================================================================
  # Format Phase
  # ===========================================================================

  defp execute_format(_opts) do
    Logger.debug("    Running mix format...")

    {_output, exit_code} = System.cmd("mix", ["format"], stderr_to_stdout: true)

    if exit_code == 0 do
      {:success, [%{action: "format", result: "Code formatted successfully"}]}
    else
      {:partial, [%{action: "format", result: "Format completed with issues"}]}
    end
  end

  # ===========================================================================
  # AIAD Index Phase
  # ===========================================================================

  defp execute_aiad_index(_opts) do
    Logger.debug("    Updating AIAD index...")

    aiad_bin = "./.aiad/bin/aiad"

    if File.exists?(aiad_bin) do
      {output, exit_code} = System.cmd(aiad_bin, ["index"], stderr_to_stdout: true)

      if exit_code == 0 do
        {:success,
         [%{action: "aiad_index", result: "Index updated", output: String.slice(output, 0, 200)}]}
      else
        {:failed, [%{action: "aiad_index", result: "Index update failed", output: output}]}
      end
    else
      {:skipped, [%{action: "aiad_index", result: "AIAD binary not found"}]}
    end
  end

  # ===========================================================================
  # Compile Check Phase
  # ===========================================================================

  defp execute_compile_check(analysis, _opts) do
    warning_count = analysis.compilation.warning_count

    if warning_count == 0 do
      {:success, [%{action: "compile_check", result: "No warnings"}]}
    else
      # Log warnings for visibility
      actions = [
        %{
          action: "compile_check",
          result: "#{warning_count} warnings detected",
          warnings: Enum.take(analysis.compilation.details, 5)
        }
      ]

      {:partial, actions}
    end
  end

  # ===========================================================================
  # Report Phase
  # ===========================================================================

  defp execute_report(analysis, _opts) do
    Logger.debug("    Generating evolution report...")

    report_dir = ".claude/reports/evolution"
    File.mkdir_p!(report_dir)

    timestamp =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> DateTime.to_iso8601()
      |> String.replace(":", "-")
      |> String.slice(0, 19)

    report_path = Path.join(report_dir, "#{timestamp}-evolution-report.md")

    report_content = generate_report_content(analysis)

    case File.write(report_path, report_content) do
      :ok ->
        {:success, [%{action: "report", result: "Report saved", path: report_path}]}

      {:error, reason} ->
        {:failed, [%{action: "report", result: "Failed to save report", error: inspect(reason)}]}
    end
  end

  defp generate_report_content(analysis) do
    health_pct = Float.round(analysis.overall_health * 100, 1)

    compilation_warnings =
      if length(analysis.compilation.details) > 0 do
        "\n### Sample Warnings\n\n```\n#{Enum.join(analysis.compilation.details, "\n")}\n```\n"
      else
        ""
      end

    credo_details =
      if Map.has_key?(analysis.credo, :total_issues) do
        """
        - **Total Issues**: #{analysis.credo.total_issues}
        - **High Priority**: #{Map.get(analysis.credo.by_priority || %{}, :high, 0)}
        - **Normal Priority**: #{Map.get(analysis.credo.by_priority || %{}, :normal, 0)}
        - **Low Priority**: #{Map.get(analysis.credo.by_priority || %{}, :low, 0)}
        """
      else
        "- **Error**: #{Map.get(analysis.credo, :error, "Analysis failed")}\n"
      end

    tests_details =
      if Map.has_key?(analysis.tests, :total) do
        """
        - **Total**: #{analysis.tests.total}
        - **Passed**: #{analysis.tests.passed}
        - **Failed**: #{analysis.tests.failed}
        """
      else
        "- **Error**: #{Map.get(analysis.tests, :error, "Analysis failed")}\n"
      end

    aiad_details =
      if analysis.aiad.status == :available do
        """
        - **Agents**: #{analysis.aiad.agents}
        - **Commands**: #{analysis.aiad.commands}
        - **Workflows**: #{analysis.aiad.workflows}
        - **Index Age**: #{analysis.aiad.index_age_hours}h
        """
      else
        "- **Error**: #{Map.get(analysis.aiad, :error, "Unknown")}\n"
      end

    recommendations =
      Enum.map_join(analysis.recommendations, "\n", fn rec ->
        "- **[#{rec.priority}]** #{rec.message}\n  - Action: `#{rec.action}`"
      end)

    """
    # Evolution Report

    **Generated**: #{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()}
    **Health Score**: #{health_pct}%
    **Analysis Duration**: #{analysis.duration_ms}ms

    ## Compilation

    - **Status**: #{analysis.compilation.status}
    - **Warnings**: #{analysis.compilation.warning_count}
    #{compilation_warnings}
    ## Credo Analysis

    - **Status**: #{analysis.credo.status}
    #{credo_details}
    ## Placeholder Comments

    - **Total**: #{analysis.todos.total}
    - **With Ticket**: #{analysis.todos.with_ticket}
    - **Without Ticket**: #{analysis.todos.without_ticket}

    ## Tests

    - **Status**: #{analysis.tests.status}
    #{tests_details}
    ## AIAD Registry

    - **Status**: #{analysis.aiad.status}
    #{aiad_details}
    ## Recommendations

    #{recommendations}

    ---

    *Generated by Prismatic Evolution Engine*
    """
  end
end
