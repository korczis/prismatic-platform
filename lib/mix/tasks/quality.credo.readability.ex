defmodule Mix.Tasks.Quality.Credo.Readability do
  @moduledoc """
  Check Credo readability violations with progressive enforcement.

  ## Usage

      # Run readability checks
      mix quality.credo.readability

      # Run with verbose output
      mix quality.credo.readability --verbose

      # Save baseline
      mix quality.credo.readability --save-baseline

  ## Readability Checks

  This task runs Credo checks focused on code readability:

  - ModuleDoc: Missing module documentation
  - FunctionNames: Non-snake_case function names
  - MaxLineLength: Lines exceeding maximum length
  - VariableNames: Non-snake_case variable names
  - ModuleNames: Non-CamelCase module names
  - And 16 more readability checks

  ## Progressive Enforcement

  - TRACK: 0-19 violations (informational only)
  - WARN: 20-49 violations (warning level)
  - BLOCK: 50+ violations (CI/CD fails)

  ## Quality Debt Points (QDP)

  - Each readability violation = 1.0 QDP
  - Priority: Medium (3/5)
  """

  use Mix.Task

  @shortdoc "Check Credo readability violations"

  @requirements ["app.config"]

  # Progressive enforcement thresholds
  @warn_threshold 20
  @block_threshold 50
  @qdp_weight 1.0
  @priority 3

  @impl Mix.Task
  def run(args) do
    {opts, _rest} =
      OptionParser.parse!(args,
        strict: [
          verbose: :boolean,
          save_baseline: :boolean,
          compare_baseline: :boolean
        ]
      )

    Mix.shell().info("")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("📖 CREDO READABILITY CHECK")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)

    # Run Credo with readability-only filter
    result = check_readability_violations()

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Display results
    display_results(result, duration, opts)

    # Save baseline if requested
    if opts[:save_baseline] do
      save_baseline(result)
    end

    # Compare with baseline if requested
    if opts[:compare_baseline] do
      compare_with_baseline(result)
    end

    # Emit telemetry
    emit_telemetry(result, duration)

    # Determine exit code based on progressive enforcement
    exit_code = calculate_exit_code(result)

    if exit_code != 0 do
      exit({:shutdown, exit_code})
    end
  end

  # ===========================================================================
  # Readability Check
  # ===========================================================================

  defp check_readability_violations do
    # Run Credo and filter for readability issues
    {output, exit_code} = System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true)

    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} ->
        readability_issues =
          Enum.filter(issues, fn issue ->
            String.starts_with?(Map.get(issue, "check", ""), "Credo.Check.Readability")
          end)

        violation_count = length(readability_issues)
        qdp = violation_count * @qdp_weight

        %{
          status: determine_status(violation_count),
          violation_count: violation_count,
          violations: readability_issues,
          qdp: qdp,
          priority: @priority,
          category: "readability"
        }

      {:error, _} ->
        # Fallback to exit code interpretation
        %{
          status: if(exit_code == 0, do: :pass, else: :fail),
          violation_count: 0,
          violations: [],
          qdp: 0.0,
          priority: @priority,
          category: "readability",
          error: "Could not parse Credo JSON output"
        }
    end
  end

  defp determine_status(violation_count) do
    cond do
      violation_count >= @block_threshold -> :fail
      violation_count >= @warn_threshold -> :warning
      violation_count > 0 -> :track
      true -> :pass
    end
  end

  # ===========================================================================
  # Display Results
  # ===========================================================================

  defp display_results(result, duration, opts) do
    Mix.shell().info("Duration: #{duration}ms")
    Mix.shell().info("")

    case result.status do
      :pass ->
        Mix.shell().info("✅ PASS - No readability violations")

      :track ->
        Mix.shell().info("📊 TRACK - #{result.violation_count} violations (informational)")
        Mix.shell().info("   QDP: #{result.qdp}")

      :warning ->
        Mix.shell().info("⚠️  WARN - #{result.violation_count} violations")
        Mix.shell().info("   QDP: #{result.qdp}")
        Mix.shell().info("   Threshold: #{@warn_threshold}-#{@block_threshold - 1}")

      :fail ->
        Mix.shell().error("❌ FAIL - #{result.violation_count} violations (exceeds block threshold)")
        Mix.shell().error("   QDP: #{result.qdp}")
        Mix.shell().error("   Threshold: #{@block_threshold}+")
    end

    Mix.shell().info("")

    # Display violations if verbose
    if opts[:verbose] && !Enum.empty?(result.violations) do
      Mix.shell().info("Violations:")
      Mix.shell().info("")

      result.violations
      |> Enum.take(10)
      |> Enum.each(fn issue ->
        Mix.shell().info("  #{Map.get(issue, "filename")}:#{Map.get(issue, "line_no")}")
        Mix.shell().info("  #{Map.get(issue, "message")}")
        Mix.shell().info("  Check: #{Map.get(issue, "check")}")
        Mix.shell().info("")
      end)

      if length(result.violations) > 10 do
        Mix.shell().info("  ... and #{length(result.violations) - 10} more violations")
        Mix.shell().info("")
      end
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end

  # ===========================================================================
  # Baseline Management
  # ===========================================================================

  @baseline_file ".quality_credo_readability_baseline.json"

  defp save_baseline(result) do
    baseline = %{
      violation_count: result.violation_count,
      qdp: result.qdp,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      status: result.status
    }

    File.write!(@baseline_file, Jason.encode!(baseline, pretty: true))
    Mix.shell().info("✅ Baseline saved to #{@baseline_file}")
  end

  defp compare_with_baseline(result) do
    case File.read(@baseline_file) do
      {:ok, content} ->
        baseline = Jason.decode!(content, keys: :atoms)

        Mix.shell().info("")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("📈 BASELINE COMPARISON")
        Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        Mix.shell().info("")

        violation_diff = result.violation_count - baseline.violation_count
        qdp_diff = result.qdp - baseline.qdp
        violation_icon = if violation_diff <= 0, do: "✅", else: "❌"
        qdp_icon = if qdp_diff <= 0, do: "✅", else: "❌"

        Mix.shell().info("Violations:")
        Mix.shell().info("  Current:  #{result.violation_count}")
        Mix.shell().info("  Baseline: #{baseline.violation_count}")
        Mix.shell().info("  Change:   #{violation_icon} #{violation_diff > 0 && "+"}#{violation_diff}")
        Mix.shell().info("")

        Mix.shell().info("Quality Debt Points:")
        Mix.shell().info("  Current:  #{result.qdp}")
        Mix.shell().info("  Baseline: #{baseline.qdp}")
        Mix.shell().info("  Change:   #{qdp_icon} #{qdp_diff > 0 && "+"}#{qdp_diff}")
        Mix.shell().info("")

        Mix.shell().info("Baseline Date: #{baseline.timestamp}")
        Mix.shell().info("")

      {:error, _} ->
        Mix.shell().info("⚠️  No baseline found. Run with --save-baseline to create one.")
    end
  end

  # ===========================================================================
  # Telemetry
  # ===========================================================================

  defp emit_telemetry(result, duration) do
    :telemetry.execute(
      [:prismatic, :quality, :credo, :readability],
      %{
        violation_count: result.violation_count,
        qdp: result.qdp,
        duration_ms: duration
      },
      %{
        status: result.status,
        category: result.category,
        priority: result.priority,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    )
  end

  # ===========================================================================
  # Exit Code
  # ===========================================================================

  defp calculate_exit_code(result) do
    case result.status do
      :fail -> 1
      _ -> 0
    end
  end
end
