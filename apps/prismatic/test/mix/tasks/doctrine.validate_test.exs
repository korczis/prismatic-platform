defmodule Mix.Tasks.Doctrine.ValidateTest do
  @moduledoc """
  Regression tests for `mix doctrine.validate`.

  The defect these guard against: every detector in this task was a hardcoded
  `defp contains_x?, do: false` (plus six helpers returning a bare `[]`), which
  made the task report 100% compliance for 3NL/NMND/NWB/FLLM/M5M unconditionally
  — it could not have reported a violation even in a repository made entirely of
  violations. A checker that has not been written must say so; it must never be
  mistaken for a checker that ran and found nothing.
  """
  use ExUnit.Case, async: true

  alias Mix.Tasks.Doctrine.Validate

  describe "detector registry" do
    test "every declared detector carries an explicit implementation status" do
      for {pillar, detectors} <- Validate.detectors(),
          {name, status} <- detectors do
        assert match?({:implemented, _}, status) or match?({:not_implemented, _}, status),
               "#{pillar} detector #{inspect(name)} has an uninterpretable status: #{inspect(status)}"
      end
    end

    test "covers every advertised doctrine pillar" do
      assert Map.keys(Validate.detectors()) |> Enum.sort() ==
               ~w[3NL FLLM M5M NCLB NMND NWB]
    end
  end

  describe "an unimplemented detector cannot report compliance" do
    # This is the assertion that would have caught the original defect, and the
    # one that catches its recurrence. Everything else in this file is detail.
    test "no pillar with unimplemented detectors is reported as compliant" do
      for {pillar, _detectors} <- Validate.detectors() do
        unimplemented = Validate.unimplemented_detectors(pillar)
        {:ok, result} = validate_pillar(pillar)

        if unimplemented != [] do
          refute result.status == :compliant,
                 "#{pillar} reports :compliant while #{length(unimplemented)} of its detectors " <>
                   "are unimplemented: #{inspect(unimplemented)}"

          assert result.status in [:not_implemented, :partial, :violations],
                 "#{pillar} has unimplemented detectors but status is #{inspect(result.status)}"
        end
      end
    end

    test "a pillar with unimplemented detectors has no compliance score" do
      for {pillar, _detectors} <- Validate.detectors(),
          Validate.unimplemented_detectors(pillar) != [] do
        {:ok, result} = validate_pillar(pillar)

        assert result.compliance_score == nil,
               "#{pillar} produced a compliance score of #{inspect(result.compliance_score)} " <>
                 "from detectors that never ran"
      end
    end

    test "unimplemented detectors are named in the result so they can be surfaced" do
      for {pillar, _detectors} <- Validate.detectors() do
        unimplemented = Validate.unimplemented_detectors(pillar)
        {:ok, result} = validate_pillar(pillar)

        assert Enum.map(result.unchecked, & &1.detector) |> Enum.sort() ==
                 Enum.sort(unimplemented),
               "#{pillar} does not report its unimplemented detectors"
      end
    end

    test "detectors_run counts only detectors that actually executed" do
      for {pillar, detectors} <- Validate.detectors() do
        {:ok, result} = validate_pillar(pillar)
        unimplemented = length(Validate.unimplemented_detectors(pillar))

        assert result.detectors_total == length(detectors)
        assert result.detectors_run == length(detectors) - unimplemented
      end
    end
  end

  describe "exit_code/2" do
    test "an incomplete run never exits 0" do
      results = %{
        critical_violations: 0,
        major_violations: 0,
        unchecked_detectors: 3,
        overall_compliance: nil
      }

      assert Validate.exit_code(results, []) == 4
      assert Validate.exit_code(results, strict: true) == 4
    end

    test "a fully checked, clean run exits 0" do
      results = %{
        critical_violations: 0,
        major_violations: 0,
        unchecked_detectors: 0,
        overall_compliance: 100.0
      }

      assert Validate.exit_code(results, []) == 0
    end

    test "unchecked detectors outrank a flattering compliance score" do
      # Guards the branch ordering: an incomplete run must not fall through to
      # the success path just because the (meaningless) score looks good.
      results = %{
        critical_violations: 0,
        major_violations: 0,
        unchecked_detectors: 1,
        overall_compliance: 100.0
      }

      assert Validate.exit_code(results, []) == 4
    end

    test "critical violations exit 2 and outrank incompleteness" do
      results = %{critical_violations: 1, major_violations: 0, unchecked_detectors: 5}
      assert Validate.exit_code(results, []) == 2
    end

    test "major violations exit 1 only under --strict" do
      results = %{
        critical_violations: 0,
        major_violations: 1,
        unchecked_detectors: 0,
        overall_compliance: 100.0
      }

      assert Validate.exit_code(results, strict: true) == 1
      assert Validate.exit_code(results, []) == 0
    end

    test "a missing --strict flag does not crash" do
      # `opts[:strict]` is nil when the flag is absent, and the old code wrote
      # `opts[:strict] and ...`, which raised BadBooleanError on every
      # non-strict run — including `just validate-doctrine-universal`.
      results = %{
        critical_violations: 0,
        major_violations: 1,
        unchecked_detectors: 0,
        overall_compliance: 100.0
      }

      assert Validate.exit_code(results, []) == 0
      assert Validate.exit_code(results, strict: false) == 0
    end

    test "a dry run exits 0" do
      assert Validate.exit_code(%{status: :dry_run_completed}, []) == 0
    end
  end

  defp validate_pillar(pillar), do: Validate.validate_pillar(pillar)
end
