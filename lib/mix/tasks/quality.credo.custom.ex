defmodule Mix.Tasks.Quality.Credo.Custom do
  @moduledoc """
  Check custom Credo P0 violations with zero-tolerance enforcement.

  ## Usage

      # Run custom P0 checks
      mix quality.credo.custom

      # Run with verbose output
      mix quality.credo.custom --verbose

      # Save baseline
      mix quality.credo.custom --save-baseline

  ## Custom P0 Checks

  This task runs platform-specific critical checks:

  - LLMAdapterEnforcement: Enforce proper LLM adapter usage
  - MemorySafety: String.to_atom violations (currently disabled in .credo.exs)
  - TimingPatterns: Process.sleep violations (currently disabled in .credo.exs)

  Note: MemorySafety and TimingPatterns are currently disabled in .credo.exs
  due to compatibility issues. They are checked separately via:
  - mix quality.memory_safety
  - mix quality.timing_patterns

  ## Progressive Enforcement

  - TRACK: Never (zero tolerance for custom checks)
  - WARN: Never (zero tolerance for custom checks)
  - BLOCK: Always (any violation blocks CI/CD)

  ## Quality Debt Points (QDP)

  - Each custom violation = 2.0 QDP
  - Priority: Critical (5/5)
  - Zero tolerance policy
  """

  use Mix.Task

  @shortdoc "Check custom P0 Credo violations (zero tolerance)"

  @requirements ["app.config"]

  # Progressive enforcement thresholds (zero tolerance)
  @warn_threshold 0
  @block_threshold 0  # Block on ANY violation
  @qdp_weight 2.0
  @priority 5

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
    Mix.shell().info("🎯 CREDO CUSTOM P0 CHECKS (ZERO TOLERANCE)")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")

    start_time = System.monotonic_time(:millisecond)
    result = check_custom_violations()
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    display_results(result, duration, opts)

    if opts[:save_baseline], do: save_baseline(result)
    if opts[:compare_baseline], do: compare_with_baseline(result)

    emit_telemetry(result, duration)

    exit_code = calculate_exit_code(result)
    if exit_code != 0, do: exit({:shutdown, exit_code})
  end

  defp check_custom_violations do
    {output, exit_code} = System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true)

    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} ->
        # Filter for custom checks (Prismatic.* namespace)
        custom_issues =
          Enum.filter(issues, fn issue ->
            check = Map.get(issue, "check", "")
            String.starts_with?(check, "Prismatic.") ||
            String.starts_with?(check, "Elixir.Prismatic.")
          end)

        violation_count = length(custom_issues)
        qdp = violation_count * @qdp_weight

        %{
          status: determine_status(violation_count),
          violation_count: violation_count,
          violations: custom_issues,
          qdp: qdp,
          priority: @priority,
          category: "custom"
        }

      {:error, _} ->
        %{
          status: if(exit_code == 0, do: :pass, else: :fail),
          violation_count: 0,
          violations: [],
          qdp: 0.0,
          priority: @priority,
          category: "custom",
          error: "Could not parse Credo JSON output"
        }
    end
  end

  defp determine_status(violation_count) do
    # Zero tolerance - any violation is a failure
    if violation_count > 0 do
      :fail
    else
      :pass
    end
  end

  defp display_results(result, duration, opts) do
    Mix.shell().info("Duration: #{duration}ms")
    Mix.shell().info("")

    case result.status do
      :pass ->
        Mix.shell().info("✅ PASS - No custom P0 violations")
        Mix.shell().info("")
        Mix.shell().info("Note: MemorySafety and TimingPatterns are checked separately:")
        Mix.shell().info("  - mix quality.memory_safety")
        Mix.shell().info("  - mix quality.timing_patterns")

      :fail ->
        Mix.shell().error("❌ FAIL - #{result.violation_count} custom P0 violations (ZERO TOLERANCE)")
        Mix.shell().error("   QDP: #{result.qdp}")
        Mix.shell().error("   Policy: Zero tolerance - ANY violation blocks CI/CD")
    end

    Mix.shell().info("")

    if opts[:verbose] && !Enum.empty?(result.violations) do
      Mix.shell().info("Custom P0 Violations:")
      Mix.shell().info("")

      result.violations
      |> Enum.each(fn issue ->
        Mix.shell().info("  #{Map.get(issue, "filename")}:#{Map.get(issue, "line_no")}")
        Mix.shell().info("  #{Map.get(issue, "message")}")
        Mix.shell().info("  Check: #{Map.get(issue, "check")}")
        Mix.shell().info("  Priority: #{Map.get(issue, "priority")} (CRITICAL)")
        Mix.shell().info("")
      end)
    end

    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    Mix.shell().info("")
  end

  @baseline_file ".quality_credo_custom_baseline.json"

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
      [:prismatic, :quality, :credo, :custom],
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
      :fail -> 2  # Exit code 2 for critical violations
      _ -> 0
    end
  end
end
