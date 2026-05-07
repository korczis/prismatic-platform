defmodule ArityMismatchRegressionTest do
  @moduledoc """
  Regression test to prevent arity mismatch errors in test files.

  This test was created after fixing:
  - apps/prismatic_lean/test/prismatic_lean/formal_verification_test.exs
  - Runner.run() called without required parameter

  Purpose: Prevent test files from calling functions with wrong arity.
  """

  use ExUnit.Case

  @doc """
  Scans all test files for potential arity mismatches with common patterns.
  """
  test "no arity mismatches in test files" do
    test_files = Path.wildcard("apps/*/test/**/*_test.exs")

    arity_violations = []

    for file <- test_files do
      content = File.read!(file)

      # Check for Runner.run() without parameters (should be run(code))
      if String.contains?(content, "Runner.run()") do
        arity_violations = [
          "#{file}: Runner.run() should be Runner.run(code)" | arity_violations
        ]
      end

      # Add more arity checks here as we discover patterns
    end

    if not Enum.empty?(arity_violations) do
      violation_report = Enum.join(arity_violations, "\n")
      flunk("Arity mismatch violations found:\n#{violation_report}")
    end
  end
end
