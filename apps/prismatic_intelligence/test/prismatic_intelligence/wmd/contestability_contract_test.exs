defmodule PrismaticIntelligence.WMD.ContestabilityContractTest do
  @moduledoc """
  Tests for the WMD Contestability Contract.

  Verifies that the contract correctly identifies missing contestability
  metadata across all 8 failure modes and 3 validation levels.
  """

  use ExUnit.Case, async: true

  alias PrismaticIntelligence.WMD.ContestabilityContract
  alias PrismaticIntelligence.WMD.ContestabilityEnvelope

  describe "validate/2 at :minimum level" do
    test "empty envelope fails minimum validation" do
      env = ContestabilityEnvelope.new("d-001", "risk")
      {:error, result} = ContestabilityContract.validate(env, :minimum)

      assert result.status == :failed
      assert result.level == :minimum

      error_fields = Enum.map(result.violations, & &1.field)
      assert :assumptions in error_fields
      assert :uncertainty_range in error_fields
      assert :accountable_party in error_fields
    end

    test "minimum requirements satisfied" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_assumptions(["gov sources weighted 2x"])
        |> ContestabilityEnvelope.with_uncertainty(0.4, 0.8, "3 independent sources")
        |> ContestabilityEnvelope.with_accountability("analyst:jan@example.com")

      {:ok, result} = ContestabilityContract.validate(env, :minimum)

      assert result.status == :passed
      assert result.violations == []
    end

    test "empty assumptions list is a violation" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_assumptions([])
        |> ContestabilityEnvelope.with_uncertainty(0.4, 0.8, "ok")
        |> ContestabilityEnvelope.with_accountability("analyst:test")

      {:error, result} = ContestabilityContract.validate(env, :minimum)

      fm1 = Enum.find(result.violations, &(&1.failure_mode == "FM-1"))
      assert fm1 != nil
      assert fm1.severity == :error
    end

    test "empty string accountable_party is a violation" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_assumptions(["assumption"])
        |> ContestabilityEnvelope.with_uncertainty(0.4, 0.8, "ok")
        |> ContestabilityEnvelope.with_accountability("")

      {:error, result} = ContestabilityContract.validate(env, :minimum)

      fm5 = Enum.find(result.violations, &(&1.failure_mode == "FM-5"))
      assert fm5 != nil
      assert fm5.severity == :error
    end

    test "suspiciously narrow uncertainty range produces warning" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_assumptions(["ok"])
        |> ContestabilityEnvelope.with_uncertainty(0.75, 0.755, "ok")
        |> ContestabilityEnvelope.with_accountability("analyst:test")

      # Should pass (warning, not error) but have a warning
      {:ok, result} = ContestabilityContract.validate(env, :minimum)

      fm3_warning = Enum.find(result.violations, &(&1.failure_mode == "FM-3"))
      assert fm3_warning != nil
      assert fm3_warning.severity == :warning
    end
  end

  describe "validate/2 at :standard level" do
    test "standard checks include proxy and contestability path" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_assumptions(["gov sources weighted 2x"])
        |> ContestabilityEnvelope.with_uncertainty(0.4, 0.8, "3 sources")
        |> ContestabilityEnvelope.with_accountability("analyst:jan@example.com")

      # Should pass minimum but have warnings at standard
      {:ok, result} = ContestabilityContract.validate(env, :standard)

      warning_modes =
        result.violations
        |> Enum.filter(&(&1.severity == :warning))
        |> Enum.map(& &1.failure_mode)
        |> Enum.uniq()

      assert "FM-2" in warning_modes
      assert "FM-4" in warning_modes
      assert "FM-6" in warning_modes
    end

    test "fully populated standard envelope passes cleanly" do
      env =
        ContestabilityEnvelope.new("d-001", "due-diligence")
        |> ContestabilityEnvelope.with_assumptions([
          "ARES data weighted as authoritative",
          "Recency: data older than 2 years deprioritized"
        ])
        |> ContestabilityEnvelope.with_proxy_assessment(
          "actual entity risk level",
          "count of negative registry findings",
          "count does not capture severity or recency of findings"
        )
        |> ContestabilityEnvelope.with_uncertainty(0.45, 0.75, "5 sources, 3 independent")
        |> ContestabilityEnvelope.with_accountability("analyst:tomas.korcak@prismatic.io")
        |> ContestabilityEnvelope.with_contestability_path(%{
          what_can_be_contested: ["risk_score", "source_selection", "finding_classification"],
          how_to_submit_counter_evidence: "Submit via /api/v1/decisions/:id/contest",
          re_evaluation_trigger: "Any contested field with new evidence"
        })
        |> Map.put(:prior_influence, %{
          influenced_by_prior: false,
          prior_decision_ids: [],
          independence_assessment: "First assessment of this entity"
        })

      {:ok, result} = ContestabilityContract.validate(env, :standard)

      assert result.status == :passed
      errors = Enum.filter(result.violations, &(&1.severity == :error))
      assert errors == []
    end

    test "prior influence with empty independence assessment fails" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_assumptions(["ok"])
        |> ContestabilityEnvelope.with_uncertainty(0.4, 0.8, "ok")
        |> ContestabilityEnvelope.with_accountability("analyst:test")
        |> Map.put(:prior_influence, %{
          influenced_by_prior: true,
          prior_decision_ids: ["d-000"],
          independence_assessment: ""
        })

      {:error, result} = ContestabilityContract.validate(env, :standard)

      fm4 = Enum.find(result.violations, &(&1.failure_mode == "FM-4" and &1.severity == :error))
      assert fm4 != nil
    end
  end

  describe "validate/2 at :strict level" do
    test "strict requires batch context and challenge hooks" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_assumptions(["ok"])
        |> ContestabilityEnvelope.with_uncertainty(0.4, 0.8, "ok")
        |> ContestabilityEnvelope.with_accountability("analyst:test")

      {:ok, result} = ContestabilityContract.validate(env, :strict)

      warning_modes =
        result.violations
        |> Enum.filter(&(&1.severity == :warning))
        |> Enum.map(& &1.failure_mode)
        |> Enum.uniq()

      assert "FM-7" in warning_modes
      assert "FM-8" in warning_modes
    end

    test "batch without anomaly detection on many subjects fails" do
      env =
        ContestabilityEnvelope.new("d-001", "batch-screening")
        |> ContestabilityEnvelope.with_assumptions(["uniform screening criteria"])
        |> ContestabilityEnvelope.with_uncertainty(0.3, 0.7, "statistical")
        |> ContestabilityEnvelope.with_accountability("system:batch-runner")
        |> Map.put(:batch_context, %{
          subjects_affected: 500,
          shared_logic_path: "screening-pipeline-v2",
          per_source_error_rates: %{ares: 0.02, justice: 0.05},
          anomaly_detection_active: false
        })

      {:error, result} = ContestabilityContract.validate(env, :strict)

      fm7 = Enum.find(result.violations, &(&1.failure_mode == "FM-7" and &1.severity == :error))
      assert fm7 != nil
      assert fm7.message =~ "500 subjects"
    end

    test "dissent positions satisfy strict dissent check" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_assumptions(["ok"])
        |> ContestabilityEnvelope.with_uncertainty(0.4, 0.8, "ok")
        |> ContestabilityEnvelope.with_accountability("analyst:test")
        |> ContestabilityEnvelope.add_dissent(%{
          source: "agent:contrarian",
          position: "Risk is overestimated due to stale data",
          evidence: ["breach-001 is from 2019"],
          created_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })

      {:ok, result} = ContestabilityContract.validate(env, :strict)

      dissent_violations =
        Enum.filter(result.violations, &(&1.field == :dissent_positions))

      assert dissent_violations == []
    end
  end

  describe "checked_failure_modes/1" do
    test "minimum covers FM-1, FM-3, FM-5" do
      assert ContestabilityContract.checked_failure_modes(:minimum) == ["FM-1", "FM-3", "FM-5"]
    end

    test "standard covers 6 failure modes" do
      modes = ContestabilityContract.checked_failure_modes(:standard)
      assert length(modes) == 6
      assert "FM-6" in modes
    end

    test "strict covers all 8 failure modes" do
      modes = ContestabilityContract.checked_failure_modes(:strict)
      assert length(modes) == 8
    end
  end

  describe "ContestabilityEnvelope" do
    test "new/2 creates envelope with required fields" do
      env = ContestabilityEnvelope.new("d-001", "risk-assessment")

      assert env.decision_id == "d-001"
      assert env.decision_type == "risk-assessment"
      assert %DateTime{} = env.created_at
      assert env.assumptions == []
      assert env.dissent_positions == []
      assert env.evidence_lineage == []
    end

    test "with_assumptions/2 replaces assumptions" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_assumptions(["a", "b"])

      assert env.assumptions == ["a", "b"]
    end

    test "with_proxy_assessment/4 sets all three fields" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_proxy_assessment("real", "measured", "gap")

      assert env.target == "real"
      assert env.proxy == "measured"
      assert env.proxy_gap == "gap"
    end

    test "with_uncertainty/4 validates low <= high" do
      assert_raise FunctionClauseError, fn ->
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.with_uncertainty(0.9, 0.1, "invalid")
      end
    end

    test "add_dissent/2 prepends dissent positions" do
      env =
        ContestabilityEnvelope.new("d-001", "risk")
        |> ContestabilityEnvelope.add_dissent(%{
          source: "a",
          position: "first",
          evidence: [],
          created_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
        |> ContestabilityEnvelope.add_dissent(%{
          source: "b",
          position: "second",
          evidence: [],
          created_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })

      assert length(env.dissent_positions) == 2
      assert hd(env.dissent_positions).source == "b"
    end
  end
end
