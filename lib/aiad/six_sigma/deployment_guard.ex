defmodule AIAD.SixSigma.DeploymentGuard do
  @moduledoc """
  Deployment guard ensuring SIX SIGMA gates pass before deployment.

  Used by Fly.io, Docker, and other deployment pipelines to enforce
  quality gates before production deployment.

  ## Usage

      # In release configuration
      defmodule MyApp.Release do
        def pre_deploy do
          AIAD.SixSigma.DeploymentGuard.verify!()
        end
      end

      # In deployment script
      iex -S mix run -e "AIAD.SixSigma.DeploymentGuard.verify!"

  ## Modes

  - `:strict` - All CI gates must pass (default)
  - `:essential` - Only critical gates (compilation, tests)
  - `:full` - All gates including optional

  ## NO MERCY, NO DOUBTS

  Deployment is BLOCKED if any gate fails. No exceptions, no bypass flags.
  This ensures production quality at all times.
  """

  alias AIAD.SixSigma.Gate
  alias AIAD.SixSigma.Reporter
  alias AIAD.SixSigma.Audit

  @ci_gates [
    :compilation,
    :credo_strict,
    :dialyzer,
    :memory_safety,
    :timing_patterns,
    :format,
    :tests,
    :coverage,
    :ir_linting,
    :trinity_bridge,
    :epistemic,
    :session_hygiene
  ]

  @essential_gates [
    :compilation,
    :tests,
    :memory_safety
  ]

  @type mode :: :strict | :essential | :full

  @doc """
  Verify all deployment gates pass, raising on failure.

  This is the recommended entry point for deployment scripts.
  """
  @spec verify!(mode()) :: :ok
  def verify!(mode \\ :strict) do
    case verify(mode) do
      {:ok, _report} ->
        :ok

      {:error, report} ->
        raise_deployment_blocked(report)
    end
  end

  @doc """
  Verify all deployment gates pass.

  Returns `{:ok, report}` or `{:error, report}`.
  """
  @spec verify(mode()) :: {:ok, map()} | {:error, map()}
  def verify(mode \\ :strict) do
    gates = gates_for_mode(mode)

    IO.puts("")
    IO.puts("========================================")
    IO.puts("AIAD SIX SIGMA Deployment Guard")
    IO.puts("========================================")
    IO.puts("")
    IO.puts("Mode: #{mode}")
    IO.puts("Gates: #{length(gates)}")
    IO.puts("")

    start_time = System.monotonic_time(:millisecond)

    # Run all gates (no fail-fast for deployment - we want full report)
    results = Gate.run_all(gates, fail_fast: false, verbose: true)

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Build report
    report = Reporter.build_report(results, "deployment:#{mode}", duration_ms)

    # Save report
    ensure_reports_dir()
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601() |> String.replace(~r/[:\.]/, "-")
    report_path = ".aiad/reports/deployment-#{timestamp}.json"
    Reporter.generate(results, :json, report_path, mode: "deployment:#{mode}", duration_ms: duration_ms)

    # Audit
    Audit.log_execution(report)

    # Display summary
    display_summary(report)

    if report.summary.failed == 0 do
      IO.puts("")
      IO.puts("DEPLOYMENT AUTHORIZED")
      IO.puts("")
      {:ok, report}
    else
      {:error, report}
    end
  end

  @doc """
  Get gates for a specific mode.
  """
  @spec gates_for_mode(mode()) :: list(atom())
  def gates_for_mode(:strict), do: @ci_gates
  def gates_for_mode(:essential), do: @essential_gates
  def gates_for_mode(:full), do: Gate.list_gates()

  @doc """
  Check if deployment would be allowed without blocking.

  Useful for CI status checks.
  """
  @spec can_deploy?(mode()) :: boolean()
  def can_deploy?(mode \\ :strict) do
    case verify(mode) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  # ===========================================================================
  # Private Functions
  # ===========================================================================

  defp ensure_reports_dir do
    File.mkdir_p!(".aiad/reports")
  end

  defp display_summary(report) do
    IO.puts("")
    IO.puts("========================================")
    IO.puts("Summary")
    IO.puts("========================================")
    IO.puts("")
    IO.puts("  Total Gates: #{report.summary.total_gates}")
    IO.puts("  Passed:      #{report.summary.passed}")
    IO.puts("  Failed:      #{report.summary.failed}")
    IO.puts("  Score:       #{report.summary.score}/100")
    IO.puts("  Verdict:     #{report.summary.verdict}")
    IO.puts("  Duration:    #{report.duration_ms}ms")
    IO.puts("")

    if report.summary.failed > 0 do
      IO.puts("Failed Gates:")

      report.gates
      |> Enum.filter(&(&1.status == :fail))
      |> Enum.each(fn gate ->
        IO.puts("  - #{gate.name}: #{gate.message}")
      end)

      IO.puts("")
    end
  end

  defp raise_deployment_blocked(report) do
    failures =
      report.gates
      |> Enum.filter(&(&1.status == :fail))
      |> Enum.map(fn gate ->
        "  - #{gate.name}: #{gate.message}"
      end)
      |> Enum.join("\n")

    raise """

    ========================================
    DEPLOYMENT BLOCKED - AIAD SIX SIGMA
    ========================================

    Quality gates failed:
    #{failures}

    Score: #{report.summary.score}/100
    Exit Code: #{report.summary.exit_code}

    ========================================
    NO MERCY, NO DOUBTS
    ========================================

    Fix all violations before deploying.
    Report saved to: .aiad/reports/

    """
  end
end
