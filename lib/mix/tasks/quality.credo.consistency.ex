defmodule Mix.Tasks.Quality.Credo.Consistency do
  @moduledoc """
  Check Credo consistency violations with progressive enforcement.

  ## Usage

      # Run consistency checks
      mix quality.credo.consistency

      # Run with verbose output
      mix quality.credo.consistency --verbose

      # Save baseline
      mix quality.credo.consistency --save-baseline

  ## Consistency Checks

  This task runs Credo consistency-focused checks:

  - ExceptionNames: Consistent exception naming
  - LineEndings: Consistent line endings
  - SpaceAroundOperators: Consistent operator spacing
  - TabsOrSpaces: Consistent indentation
  - ParameterPatternMatching: Consistent parameter patterns
  - SpaceInParentheses: Consistent parentheses spacing

  ## Progressive Enforcement

  - TRACK: 0-29 violations (informational only)
  - WARN: 30+ violations (warning level)
  - BLOCK: Never (consistency issues don't block)

  ## Quality Debt Points (QDP)

  - Each consistency violation = 1.0 QDP
  - Priority: Low (4/5)
  """

  use Mix.Task

  @shortdoc "Check Credo consistency violations"

  @requirements ["app.config"]

  # Progressive enforcement thresholds (lenient for consistency)
  @warn_threshold 30
  @block_threshold nil  # Never block on consistency
  @qdp_weight 1.0
  @priority 4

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
    Mix.shell().info("📐 CREDO CONSISTENCY CHECK")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)
    result = check_consistency_violations()
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    display_results(result, duration, opts)

    if opts[:save_baseline], do: save_baseline(result)
    if opts[:compare_baseline], do: compare_with_baseline(result)

    emit_telemetry(result, duration)

    exit_code = calculate_exit_code(result)
    if exit_code != 0, do: exit({:shutdown, exit_code})
  end

  defp check_consistency_violations do
    {output, exit_code} = System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true)

    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} ->
        consistency_issues =
          Enum.filter(issues, fn issue ->
            String.starts_with?(Map.get(issue, "check", ""), "Credo.Check.Consistency")
          end)

        violation_count = length(consistency_issues)
        qdp = violation_count * @qdp_weight

        %{
          status: determine_status(violation_count),
          violation_count: violation_count,
          violations: consistency_issues,
          qdp: qdp,
          priority: @priority,
          category: "consistency"
        }

      {:error, _} ->
        %{
          status: if(exit_code == 0, do: :pass, else: :fail),
          violation_count: 0,
          violations: [],
          qdp: 0.0,
          priority: @priority,
          category: "consistency",
          error: "Could not parse Credo JSON output"
        }
    end
  end

  defp determine_status(violation_count) do
    cond do
      # Never block on consistency violations
      @block_threshold != nil && violation_count >= @block_threshold -> :fail
      violation_count >= @warn_threshold -> :warning
      violation_count > 0 -> :track
      true -> :pass
    end
  end

  defp display_results(result, duration, opts) do
    Mix.shell().info("Duration: #{duration}ms")
    Mix.shell().info("")

    case result.status do
      :pass -> Mix.shell().info("✅ PASS - No consistency violations")
      :track ->
        Mix.shell().info("📊 TRACK - #{result.violation_count} violations (informational)")
        Mix.shell().info("   QDP: #{result.qdp}")
      :warning ->
        Mix.shell().info("⚠️  WARN - #{result.violation_count} violations")
        Mix.shell().info("   QDP: #{result.qdp}")
        Mix.shell().info("   Threshold: #{@warn_threshold}+")
      :fail ->
        Mix.shell().error("❌ FAIL - #{result.violation_count} violations (exceeds block threshold)")
        Mix.shell().error("   QDP: #{result.qdp}")
        Mix.shell().error("   Threshold: #{@block_threshold}+")
    end

    Mix.shell().info("")

    if opts[:verbose] && !Enum.empty?(result.violations) do
      Mix.shell().info("Consistency Violations:")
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

  @baseline_file ".quality_credo_consistency_baseline.json"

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

  defp emit_telemetry(result, duration) do
    :telemetry.execute(
      [:prismatic, :quality, :credo, :consistency],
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

  defp calculate_exit_code(result) do
    case result.status do
      :fail -> 1
      _ -> 0
    end
  end
end
