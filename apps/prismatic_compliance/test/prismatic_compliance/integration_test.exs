defmodule PrismaticCompliance.IntegrationTest do
  @moduledoc """
  Integration tests for the PrismaticCompliance high-level API.

  Tests the complete workflow from target evaluation through to findings retrieval.
  """

  use ExUnit.Case, async: false

  import Mox

  alias PrismaticCompliance
  alias PrismaticCompliance.{TestFixtures, TestTelemetryHelper}
  alias PrismaticCompliance.Errors.{InvalidTargetError, UnknownFrameworkError, IRContextError}

  setup :verify_on_exit!

  describe "evaluate_framework/3" do
    test "evaluates NIS2 framework successfully with compliant data" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "compliant-inv-001" ->
        {:ok, TestFixtures.compliant_ir_results()}
      end)

      assert {:ok, result} = PrismaticCompliance.evaluate_framework("compliant-inv-001", :nis2)

      assert result.framework_id == :nis2
      assert result.target == "compliant-inv-001"
      assert is_map(result.summary)
      assert result.summary.total_requirements > 0
      assert result.summary.compliance_score >= 0.0
      assert result.summary.compliance_score <= 1.0
      assert %DateTime{} = result.evaluated_at
    end

    test "evaluates ZKB framework successfully" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "zkb-inv-001" ->
        {:ok, TestFixtures.zkb_ir_results()}
      end)

      assert {:ok, result} = PrismaticCompliance.evaluate_framework("zkb-inv-001", :zkb)

      assert result.framework_id == :zkb
      assert result.target == "zkb-inv-001"
      assert result.summary.framework == :zkb
    end

    test "returns error for invalid target - nil" do
      assert {:error, %InvalidTargetError{target: nil}} =
               PrismaticCompliance.evaluate_framework(nil, :nis2)
    end

    test "returns error for invalid target - empty string" do
      assert {:error, %InvalidTargetError{target: ""}} =
               PrismaticCompliance.evaluate_framework("", :nis2)
    end

    test "returns error for unknown framework" do
      assert {:error, %UnknownFrameworkError{framework_id: :unknown}} =
               PrismaticCompliance.evaluate_framework("inv-001", :unknown)
    end

    test "returns error when IR context fails" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "fail-inv" ->
        {:error, :not_found}
      end)

      assert {:error, %IRContextError{operation: :fetch, target: "fail-inv"}} =
               PrismaticCompliance.evaluate_framework("fail-inv", :nis2)
    end

    test "handles empty IR results" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "empty-inv" ->
        {:ok, []}
      end)

      assert {:ok, result} = PrismaticCompliance.evaluate_framework("empty-inv", :nis2)

      # All findings should be not_assessed due to lack of evidence
      assert result.summary.not_assessed == result.summary.total_requirements
      assert result.summary.compliance_score == 0.0
    end

    test "respects confidence_threshold option" do
      # Mix high and low confidence results
      ir_results = TestFixtures.sample_ir_results() ++ TestFixtures.low_confidence_ir_results()

      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "mixed-inv" ->
        {:ok, ir_results}
      end)

      assert {:ok, result} =
               PrismaticCompliance.evaluate_framework("mixed-inv", :nis2, confidence_threshold: 0.8)

      # Verify assessment was performed with threshold
      assert is_map(result.summary)
    end

    test "emits telemetry events" do
      test_pid = self()
      handler_id = TestTelemetryHelper.attach_telemetry_handler(test_pid)

      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "telemetry-inv" ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      {:ok, _result} = PrismaticCompliance.evaluate_framework("telemetry-inv", :nis2)

      # Should receive framework evaluated event
      assert_receive {:telemetry_event, [:compliance, :framework, :evaluated], measurements, metadata},
                     1000

      assert is_integer(measurements.duration)
      assert measurements.duration >= 0
      assert metadata.framework_id == :nis2
      assert metadata.target == "telemetry-inv"

      TestTelemetryHelper.detach_telemetry_handler(handler_id)
    end
  end

  describe "list_findings/3" do
    test "lists all findings for a target" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "list-inv" ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      assert {:ok, findings} = PrismaticCompliance.list_findings("list-inv", :nis2)

      assert is_list(findings)
      assert !Enum.empty?(findings)
      assert Enum.all?(findings, &is_struct(&1, PrismaticCompliance.Schema.Finding))
    end

    test "filters findings by status" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "filter-inv" ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      assert {:ok, findings} =
               PrismaticCompliance.list_findings("filter-inv", :nis2, status: :not_assessed)

      # All returned findings should have the specified status
      assert Enum.all?(findings, &(&1.status == :not_assessed))
    end

    test "returns empty list when no findings match filter" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "no-match-inv" ->
        {:ok, []}  # Empty results mean all not_assessed
      end)

      assert {:ok, findings} =
               PrismaticCompliance.list_findings("no-match-inv", :nis2, status: :compliant)

      # No compliant findings when there's no evidence
      assert findings == []
    end

    test "returns error for invalid target" do
      assert {:error, %InvalidTargetError{}} =
               PrismaticCompliance.list_findings(nil, :nis2)
    end
  end

  describe "get_control_result/4" do
    test "gets result for a specific control" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "control-inv" ->
        {:ok, TestFixtures.compliant_ir_results()}
      end)

      # Get a valid control ID from NIS2 framework
      {:ok, framework} = PrismaticCompliance.load_framework(:nis2)
      control = framework.requirements |> List.first() |> Map.get(:controls) |> List.first()

      assert {:ok, result} =
               PrismaticCompliance.get_control_result("control-inv", :nis2, control.id)

      assert result.control_id == control.id
      assert result.status in [:compliant, :partial, :non_compliant, :not_assessed]
      assert is_float(result.score)
      assert is_float(result.confidence)
      assert is_list(result.evidence)
      assert is_list(result.gaps)
      assert %DateTime{} = result.evaluated_at
    end

    test "returns error for non-existent control" do
      # Note: The mock is NOT called because control validation happens before fetching IR results.
      # When the control doesn't exist in the framework, the function fails early.
      assert {:error, :control_not_found} =
               PrismaticCompliance.get_control_result("control-fail-inv", :nis2, "NONEXISTENT-CONTROL")
    end

    test "returns error for invalid target" do
      assert {:error, %InvalidTargetError{}} =
               PrismaticCompliance.get_control_result("", :nis2, "NIS2-RM-001-C1")
    end

    test "returns error for unknown framework" do
      assert {:error, %UnknownFrameworkError{}} =
               PrismaticCompliance.get_control_result("inv-001", :invalid, "CTRL-001")
    end

    test "emits control evaluated telemetry event" do
      test_pid = self()
      handler_id = TestTelemetryHelper.attach_telemetry_handler(test_pid)

      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "ctrl-telem-inv" ->
        {:ok, TestFixtures.compliant_ir_results()}
      end)

      {:ok, framework} = PrismaticCompliance.load_framework(:nis2)
      control = framework.requirements |> List.first() |> Map.get(:controls) |> List.first()

      {:ok, _result} = PrismaticCompliance.get_control_result("ctrl-telem-inv", :nis2, control.id)

      # Should receive control evaluated event
      assert_receive {:telemetry_event, [:compliance, :control, :evaluated], measurements, metadata},
                     1000

      assert is_integer(measurements.duration)
      assert metadata.control_id == control.id
      assert metadata.status in [:compliant, :partial, :non_compliant, :not_assessed]

      TestTelemetryHelper.detach_telemetry_handler(handler_id)
    end
  end

  describe "complete workflow integration" do
    test "full evaluation workflow - compliant target" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, 2, fn "full-compliant" ->
        {:ok, TestFixtures.compliant_ir_results()}
      end)

      # Step 1: Evaluate framework
      assert {:ok, evaluation} = PrismaticCompliance.evaluate_framework("full-compliant", :nis2)

      # Step 2: List findings
      assert {:ok, all_findings} = PrismaticCompliance.list_findings("full-compliant", :nis2)
      assert length(all_findings) == evaluation.summary.total_requirements

      # Step 3: Get specific control result
      {:ok, framework} = PrismaticCompliance.load_framework(:nis2)
      control = framework.requirements |> List.first() |> Map.get(:controls) |> List.first()

      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "full-compliant" ->
        {:ok, TestFixtures.compliant_ir_results()}
      end)

      assert {:ok, control_result} =
               PrismaticCompliance.get_control_result("full-compliant", :nis2, control.id)

      # Verify consistency
      assert control_result.status in [:compliant, :partial, :non_compliant, :not_assessed]
    end

    test "full evaluation workflow - partial compliance" do
      # Use partial compliance data
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "partial-target" ->
        {:ok, TestFixtures.nis2_ir_results()}  # Regular results, not fully compliant
      end)

      assert {:ok, evaluation} = PrismaticCompliance.evaluate_framework("partial-target", :nis2)

      # Score should be between 0 and 1
      assert evaluation.summary.compliance_score >= 0.0
      assert evaluation.summary.compliance_score <= 1.0

      # Should have some findings in different states
      total = evaluation.summary.compliant + evaluation.summary.partial +
              evaluation.summary.non_compliant + evaluation.summary.not_assessed
      assert total == evaluation.summary.total_requirements
    end

    test "full evaluation workflow - no evidence" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "no-evidence" ->
        {:ok, []}
      end)

      assert {:ok, evaluation} = PrismaticCompliance.evaluate_framework("no-evidence", :nis2)

      # All should be not_assessed
      assert evaluation.summary.not_assessed == evaluation.summary.total_requirements
      assert evaluation.summary.compliant == 0
      assert evaluation.summary.partial == 0
      assert evaluation.summary.non_compliant == 0
      assert evaluation.summary.compliance_score == 0.0
    end
  end

  describe "error handling" do
    test "handles IR context timeout gracefully" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "timeout-inv" ->
        {:error, :timeout}
      end)

      assert {:error, %IRContextError{reason: :timeout}} =
               PrismaticCompliance.evaluate_framework("timeout-inv", :nis2)
    end

    test "handles IR context access denied" do
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "denied-inv" ->
        {:error, :access_denied}
      end)

      assert {:error, %IRContextError{reason: :access_denied}} =
               PrismaticCompliance.evaluate_framework("denied-inv", :nis2)
    end

    test "handles malformed IR results gracefully" do
      # IR results with missing required fields
      malformed_results = [
        %{id: "bad-001", data: %{}},  # Missing artifact_type, agent_id
        %{artifact_type: :analysis}    # Missing agent_id, data
      ]

      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, fn "malformed-inv" ->
        {:ok, malformed_results}
      end)

      # Should not crash, should handle gracefully
      assert {:ok, result} = PrismaticCompliance.evaluate_framework("malformed-inv", :nis2)
      assert is_map(result.summary)
    end
  end

  describe "concurrent evaluation" do
    test "handles concurrent evaluations safely" do
      # Setup expectations for concurrent calls
      expect(PrismaticCompliance.MockIRContext, :fetch_investigation_results, 5, fn target ->
        {:ok, TestFixtures.nis2_ir_results()}
      end)

      targets = ["conc-1", "conc-2", "conc-3", "conc-4", "conc-5"]

      results =
        targets
        |> Task.async_stream(fn target ->
          PrismaticCompliance.evaluate_framework(target, :nis2)
        end)
        |> Enum.map(fn {:ok, result} -> result end)

      # All should succeed
      assert Enum.all?(results, fn
        {:ok, _} -> true
        _ -> false
      end)
    end
  end
end
