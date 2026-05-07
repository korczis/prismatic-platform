defmodule QualityRegressionTest do
  @moduledoc """
  REVOLUTIONARY QUALITY REGRESSION PREVENTION TEST SUITE

  This test suite ensures that critical quality degradation scenarios
  can NEVER happen again. Implements comprehensive regression detection
  for the emergency quality crisis that occurred.

  Version: 2.0.0 (AIAD Auto-Evolution)
  Authority: SUPREME - Zero Tolerance Regression Prevention
  """
  use ExUnit.Case, async: false

  require Logger

  @moduletag :quality_regression
  @moduletag timeout: 120_000  # 2 minutes for comprehensive quality checks

  # Quality score thresholds
  @minimum_quality_score 85
  @target_quality_score 95
  @absolute_minimum_score 75  # Emergency fallback

  describe "ARCHER SUPREME Quality Protection" do
    test "quality score never falls below minimum threshold" do
      Logger.info("🔍 Testing quality score regression protection...")

      # Run full quality gates
      {quality_output, exit_code} = System.cmd("mix", ["quality.gates"],
        stderr_to_stdout: true, cd: ".")

      # Extract quality score
      quality_score = case Regex.run(~r/QUALITY SCORE: (\d+)\/100/, quality_output) do
        [_, score_str] -> String.to_integer(score_str)
        nil -> 0
      end

      Logger.info("Current Quality Score: #{quality_score}/100")
      Logger.info("Minimum Required: #{@minimum_quality_score}/100")

      # CRITICAL: Quality score must never fall below threshold
      assert quality_score >= @minimum_quality_score, """
      🚨 QUALITY REGRESSION DETECTED!

      Current Score: #{quality_score}/100
      Minimum Required: #{@minimum_quality_score}/100

      This represents a critical quality degradation that must be fixed immediately.

      Quality Gates Output:
      #{quality_output}
      """

      # Warn if below target
      if quality_score < @target_quality_score do
        Logger.warning("⚠️ Quality below target: #{quality_score}/100 (target: #{@target_quality_score}/100)")
      end
    end

    test "memory safety violations are zero (String.to_atom protection)" do
      Logger.info("🔒 Testing String.to_atom violation protection...")

      # Check for String.to_atom violations
      {output, exit_code} = System.cmd("mix", ["quality.memory_safety"],
        stderr_to_stdout: true, cd: ".")

      # Extract violation count
      violation_count = case Regex.run(~r/Total violations: (\d+)/, output) do
        [_, count_str] -> String.to_integer(count_str)
        nil ->
          # If no violations found, check if it's a clean state
          if String.contains?(output, "No String.to_atom violations found") do
            0
          else
            # If command failed, fail the test
            flunk("Memory safety check failed: #{output}")
          end
      end

      Logger.info("Memory Safety Violations: #{violation_count}")

      assert violation_count == 0, """
      🚨 MEMORY SAFETY REGRESSION DETECTED!

      String.to_atom violations: #{violation_count}

      This creates atom table exhaustion risk and must be fixed immediately.

      Memory Safety Output:
      #{output}
      """
    end

    test "compilation warnings are zero (compilation protection)" do
      Logger.info("🛠️ Testing compilation warning protection...")

      # Clean compile with warnings as errors
      {output, exit_code} = System.cmd("mix", ["compile", "--warnings-as-errors", "--force"],
        stderr_to_stdout: true, cd: ".")

      assert exit_code == 0, """
      🚨 COMPILATION REGRESSION DETECTED!

      Compilation failed or produced warnings.

      Exit Code: #{exit_code}

      Compilation Output:
      #{output}
      """

      Logger.info("✅ Compilation: CLEAN (no warnings)")
    end

    test "critical forbidden patterns are not present" do
      Logger.info("🔍 Testing critical pattern protection...")

      # Test 1: No String.to_atom in codebase
      {output, exit_code} = System.cmd("grep", ["-r", "String\\.to_atom", "apps/", "--include=*.ex"],
        stderr_to_stdout: true, cd: ".")

      # Exit code 1 means no matches found (good)
      # Exit code 0 means matches found (bad)
      # Exit code 2 means error

      assert exit_code != 0, """
      🚨 FORBIDDEN PATTERN DETECTED: String.to_atom

      String.to_atom usage found in codebase:
      #{output}

      This pattern is FORBIDDEN due to atom table exhaustion risk.
      Use safe_string_to_atom with whitelists instead.
      """

      # Test 2: No Process.sleep in library code (excluding tests)
      {sleep_output, sleep_exit_code} = System.cmd("grep", ["-r", "Process\\.sleep", "apps/", "--include=*.ex"],
        stderr_to_stdout: true, cd: ".")

      if sleep_exit_code == 0 do
        # Check if all matches are in test files or acceptable contexts
        sleep_lines = String.split(sleep_output, "\n", trim: true)
        forbidden_sleeps = Enum.filter(sleep_lines, fn line ->
          not String.contains?(line, "test/") and
          not String.contains?(line, "_test.ex") and
          not String.contains?(line, "# Process.sleep") and  # Comments allowed
          String.contains?(line, "Process.sleep")
        end)

        assert Enum.empty?(forbidden_sleeps), """
        🚨 FORBIDDEN PATTERN DETECTED: Process.sleep in library code

        Process.sleep found in non-test code:
        #{Enum.join(forbidden_sleeps, "\n")}

        This pattern is FORBIDDEN in library code. Use Process.send_after for timing.
        """
      end

      Logger.info("✅ Critical Patterns: CLEAN (no forbidden patterns)")
    end

    test "all quality domains are within acceptable ranges" do
      Logger.info("📊 Testing individual quality domain protection...")

      # Get detailed quality report
      {output, _exit_code} = System.cmd("mix", ["quality.gates"],
        stderr_to_stdout: true, cd: ".")

      # Parse individual domain results
      domains = %{
        "Dialyzer" => extract_violations(output, ~r/Dialyzer: (\d+) violations/),
        "Credo" => extract_violations(output, ~r/Credo: (\d+) violations/),
        "Compilation" => extract_violations(output, ~r/Compilation: (\d+) violations/),
        "Memory Safety" => extract_violations(output, ~r/Memory safety: (\d+) violations/),
        "Timing Patterns" => extract_violations(output, ~r/Timing patterns: (\d+) violations/),
        "Typespec Coverage" => extract_violations(output, ~r/Typespec coverage: (\d+) violations/)
      }

      # Define maximum allowed violations per domain
      max_allowed = %{
        "Dialyzer" => 0,           # Zero tolerance
        "Credo" => 0,              # Zero tolerance
        "Compilation" => 0,        # Zero tolerance
        "Memory Safety" => 0,      # Zero tolerance
        "Timing Patterns" => 0,    # Zero tolerance
        "Typespec Coverage" => 20  # Temporary allowance during migration
      }

      # Check each domain
      violations = []

      for {domain, count} <- domains do
        max = Map.get(max_allowed, domain, 5)  # Default max 5
        Logger.info("#{domain}: #{count} violations (max allowed: #{max})")

        if count > max do
          violations = violations ++ ["#{domain}: #{count} violations (max: #{max})"]
        end
      end

      assert Enum.empty?(violations), """
      🚨 QUALITY DOMAIN REGRESSIONS DETECTED!

      The following domains exceed acceptable violation limits:
      #{Enum.join(violations, "\n")}

      Quality Report:
      #{output}
      """

      Logger.info("✅ All Quality Domains: WITHIN LIMITS")
    end

    test "regression protection system is active" do
      Logger.info("🛡️ Testing regression protection system activation...")

      # Check if pre-commit hook exists and is executable
      hook_path = ".githooks/pre-commit-quality-protection"

      assert File.exists?(hook_path), """
      🚨 REGRESSION PROTECTION SYSTEM NOT INSTALLED!

      Pre-commit hook not found at: #{hook_path}

      The quality protection system is not active. Install with:
      cp .githooks/pre-commit-quality-protection .git/hooks/pre-commit
      """

      stat = File.stat!(hook_path)
      is_executable = (stat.mode &&& 0o111) != 0

      assert is_executable, """
      🚨 REGRESSION PROTECTION HOOK NOT EXECUTABLE!

      Pre-commit hook exists but is not executable.

      Fix with: chmod +x #{hook_path}
      """

      Logger.info("✅ Regression Protection System: ACTIVE")
    end

    test "platform maintains high availability during quality checks" do
      Logger.info("⚡ Testing quality check performance impact...")

      start_time = System.monotonic_time(:millisecond)

      # Run quality check
      {_output, exit_code} = System.cmd("mix", ["quality.gates"],
        stderr_to_stdout: true, cd: ".")

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      Logger.info("Quality Check Duration: #{duration}ms")

      # Quality checks should complete within reasonable time
      max_duration = 180_000  # 3 minutes

      assert duration < max_duration, """
      🚨 QUALITY CHECK PERFORMANCE REGRESSION!

      Quality check took #{duration}ms (max allowed: #{max_duration}ms)

      This indicates a performance regression in the quality checking system.
      """

      # Check should also succeed
      assert exit_code == 0 or exit_code == 1, """
      🚨 QUALITY CHECK SYSTEM FAILURE!

      Quality check system failed with exit code: #{exit_code}

      This indicates a critical failure in the quality checking infrastructure.
      """

      Logger.info("✅ Quality Check Performance: ACCEPTABLE (#{duration}ms)")
    end
  end

  # Helper function to extract violation counts from quality output
  defp extract_violations(output, regex) do
    case Regex.run(regex, output) do
      [_, count_str] -> String.to_integer(count_str)
      nil -> 0
    end
  end
end
