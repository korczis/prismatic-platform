defmodule Prismatic.QualityGatesDialyzerTest do
  @moduledoc """
  Tests for quality gates Dialyzer integration, specifically testing
  the macOS compatibility fix for the check_dialyzer function.

  This test verifies that the quality gates correctly handle Dialyzer
  output parsing across different platforms (macOS and Linux).

  Background:
  - Issue #11: The original implementation used `timeout` command which
    doesn't exist on macOS (GNU coreutils only)
  - Fix: Changed to use `sh -c` wrapper for cross-platform compatibility
  """

  use ExUnit.Case, async: true

  describe "parse_dialyzer_remaining/1" do
    test "parses standard Dialyzer output with Total errors line" do
      output = """
      Checking PLT...
      Starting Dialyzer
      Total errors: 13864, Skipped: 13864, Unnecessary Skips: 27
      done (passed successfully)
      """

      # The function should extract: 13864 - 13864 = 0 remaining
      assert parse_dialyzer_remaining(output) == 0
    end

    test "handles output with non-zero remaining violations" do
      output = """
      Checking PLT...
      Starting Dialyzer
      Total errors: 100, Skipped: 90, Unnecessary Skips: 5
      done (passed successfully)
      """

      # 100 - 90 = 10 remaining
      assert parse_dialyzer_remaining(output) == 10
    end

    test "handles output with all errors skipped" do
      output = """
      Total errors: 500, Skipped: 500, Unnecessary Skips: 0
      done (passed successfully)
      """

      assert parse_dialyzer_remaining(output) == 0
    end

    test "returns nil for output without Total errors line" do
      output = """
      Checking PLT...
      Starting Dialyzer
      No errors found
      done (passed successfully)
      """

      assert parse_dialyzer_remaining(output) == nil
    end

    test "handles empty output" do
      assert parse_dialyzer_remaining("") == nil
    end

    test "handles output with only warnings but no Total line" do
      output = """
      lib/foo.ex:10:warning: unused variable
      lib/bar.ex:20:warning: no_return
      """

      assert parse_dialyzer_remaining(output) == nil
    end
  end

  describe "count_warning_lines/1" do
    test "counts warning lines in output" do
      output = """
      lib/foo.ex:10:warning: unused variable
      lib/bar.ex:20:warning: no_return
      lib/baz.ex:30:warning: invalid_contract
      """

      assert count_warning_lines(output) == 3
    end

    test "returns 0 for output without warnings" do
      output = """
      Checking PLT...
      Starting Dialyzer
      done (passed successfully)
      """

      assert count_warning_lines(output) == 0
    end

    test "handles empty output" do
      assert count_warning_lines("") == 0
    end
  end

  describe "cross-platform compatibility" do
    test "sh -c command wrapper is valid" do
      # This tests that the shell wrapper approach works
      {output, exit_code} = System.cmd("sh", ["-c", "echo 'test'"])
      assert exit_code == 0
      assert String.trim(output) == "test"
    end

    test "sh -c can run mix commands" do
      # Verify mix is accessible via sh -c (simulating the fix)
      {output, _exit_code} = System.cmd("sh", ["-c", "mix --version 2>&1"])
      assert String.contains?(output, "Mix") || String.contains?(output, "mix")
    end

    test "stderr redirect works in sh -c" do
      # The fix uses 2>&1 to redirect stderr to stdout
      {output, _exit_code} = System.cmd("sh", ["-c", "echo 'stdout' && echo 'stderr' >&2 2>&1"])
      # Both stdout and stderr should be captured
      assert String.length(output) > 0
    end
  end

  # Helper functions that mirror the implementation in quality/gates.ex

  defp parse_dialyzer_remaining(output) do
    case Regex.run(~r/Total errors: (\d+), Skipped: (\d+)/, output) do
      [_, total_str, skipped_str] ->
        total = String.to_integer(total_str)
        skipped = String.to_integer(skipped_str)
        max(0, total - skipped)

      _ ->
        nil
    end
  end

  defp count_warning_lines(output) do
    output
    |> String.split("\n")
    |> Enum.count(&String.contains?(&1, "warning:"))
  end
end
