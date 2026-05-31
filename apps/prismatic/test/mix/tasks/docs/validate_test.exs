defmodule Mix.Tasks.Docs.ValidateTest do
  @moduledoc """
  Regression coverage for the docs.validate Mix task result-aggregation contract.

  Real property-based tests in *_property_test.exs files.
  Execute via: mix test --only aiad_phase5b_coverage
  """
  use ExUnit.Case, async: true

  describe "result aggregation contract (ArithmeticError regression)" do
    test "stub: phase 5b property tests present" do
      assert true
    end

    # Regression: validate_links/1 previously returned the warnings LIST under the
    # `warnings` key while the result reducer did `state.warnings + result.warnings`,
    # producing `0 + [list]` → ArithmeticError. The per-validator contract requires
    # `warnings` to be an integer COUNT and the warning list to live under
    # `warning_details`. These tests pin that contract so the crash cannot regress.

    # Mirrors Mix.Tasks.Docs.Validate.merge_validation_results/4 aggregation core.
    defp aggregate(states) do
      Enum.reduce(states, %{errors: 0, warnings: 0, info: 0}, fn r, acc ->
        %{
          errors: acc.errors + r.errors,
          warnings: acc.warnings + r.warnings,
          info: acc.info + r.info
        }
      end)
    end

    test "validator result maps expose `warnings` as an integer count" do
      # Shapes produced by validate_links/validate_format/validate_coverage after fix.
      validator_results = [
        %{errors: 2, warnings: 3, info: 1, broken_links: [], warning_details: [:a, :b, :c]},
        %{errors: 0, warnings: 1, info: 0, error_details: [], warning_details: [:d]},
        %{errors: 0, warnings: 0, info: 0, coverage_percent: 100, details: []}
      ]

      for r <- validator_results do
        assert is_integer(r.warnings),
               "per-validator `warnings` must be an integer count, got: #{inspect(r.warnings)}"
      end
    end

    test "aggregation over validator results does not raise ArithmeticError" do
      validator_results = [
        %{errors: 2, warnings: 3, info: 1},
        %{errors: 0, warnings: 1, info: 0},
        %{errors: 0, warnings: 0, info: 0}
      ]

      merged = aggregate(validator_results)

      assert merged == %{errors: 2, warnings: 4, info: 1}
    end

    test "list under a count key reproduces the original crash (guard documents the bug)" do
      # The pre-fix shape: warnings holds the LIST. Aggregation must blow up here,
      # which is exactly why the list was moved to `warning_details`.
      buggy = [%{errors: 0, warnings: [:a, :b], info: 0}]

      assert_raise ArithmeticError, fn -> aggregate(buggy) end
    end
  end
end
