defmodule AppAiTransparency.ReportingTest do
  use ExUnit.Case, async: true

  alias AppAiTransparency.Reporting

  setup do
    AppAiTransparency.DataProvenance.init()
    AppAiTransparency.DecisionAudit.init()
    :ok
  end

  defp unique_id(prefix \\ "rpt") do
    "#{prefix}_#{System.unique_integer([:positive])}"
  end

  describe "generate/1" do
    test "generates full report with all sections" do
      eid = unique_id()

      {:ok, _} =
        AppAiTransparency.DataProvenance.track(%{
          entity_id: eid,
          source: :primary_db,
          transformations: [%{type: :normalize}],
          metadata: %{team: "data"}
        })

      {:ok, _} =
        AppAiTransparency.DecisionAudit.log(%{
          decision_id: unique_id("dec"),
          system_id: eid,
          action: :process,
          reasoning: "Standard processing",
          inputs: %{features: [1, 2, 3]},
          outputs: %{result: :processed},
          confidence: 0.85
        })

      assert {:ok, report} = Reporting.generate(%{entity_id: eid})
      assert report.entity_id == eid
      assert report.format == :full
      assert report.provenance != nil
      assert is_list(report.decision_audit)
      assert is_map(report.metrics)
      assert is_list(report.data_sources)
      assert %DateTime{} = report.generated_at
    end

    test "generates report for entity without data" do
      eid = unique_id("empty")
      assert {:ok, report} = Reporting.generate(%{entity_id: eid})
      assert report.provenance == nil
      assert report.decision_audit == []
      assert report.data_sources == []
    end

    test "respects format option" do
      eid = unique_id()
      assert {:ok, report} = Reporting.generate(%{entity_id: eid, format: :summary})
      assert report.format == :summary
    end

    test "excludes provenance when not requested" do
      eid = unique_id()
      assert {:ok, report} = Reporting.generate(%{entity_id: eid, include_provenance: false})
      refute Map.has_key?(report, :provenance)
    end

    test "excludes decisions when not requested" do
      eid = unique_id()
      assert {:ok, report} = Reporting.generate(%{entity_id: eid, include_decisions: false})
      refute Map.has_key?(report, :decision_audit)
    end

    test "excludes metrics when not requested" do
      eid = unique_id()
      assert {:ok, report} = Reporting.generate(%{entity_id: eid, include_metrics: false})
      refute Map.has_key?(report, :metrics)
    end

    test "rejects missing entity_id" do
      assert {:error, :missing_entity_id} = Reporting.generate(%{})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_spec} = Reporting.generate("invalid")
    end
  end

  describe "summary/1" do
    test "generates summary with counts" do
      eid = unique_id()

      {:ok, _} =
        AppAiTransparency.DataProvenance.track(%{
          entity_id: eid,
          source: :primary_db,
          transformations: [%{type: :normalize}],
          metadata: %{team: "data"}
        })

      {:ok, _} =
        AppAiTransparency.DecisionAudit.log(%{
          decision_id: unique_id("dec"),
          system_id: eid,
          action: :process,
          reasoning: "Standard processing",
          inputs: %{features: [1, 2, 3]},
          outputs: %{result: :processed},
          confidence: 0.85
        })

      assert {:ok, summary} = Reporting.summary(%{entity_id: eid})
      assert summary.entity_id == eid
      assert summary.format == :summary
      assert summary.provenance_status == :tracked
      assert summary.decision_count == 1
      assert is_float(summary.overall_transparency_score)
      assert is_boolean(summary.all_thresholds_met)
      assert %DateTime{} = summary.generated_at
    end

    test "shows not_tracked for missing provenance" do
      eid = unique_id("missing")
      assert {:ok, summary} = Reporting.summary(%{entity_id: eid})
      assert summary.provenance_status == :not_tracked
      assert summary.decision_count == 0
    end

    test "rejects missing entity_id" do
      assert {:error, :missing_entity_id} = Reporting.summary(%{})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_spec} = Reporting.summary("invalid")
    end
  end

  describe "compliance_check/1" do
    test "returns non-compliant when no data exists" do
      eid = unique_id("empty")
      assert {:ok, result} = Reporting.compliance_check(%{entity_id: eid})
      assert result.entity_id == eid
      assert result.compliant == false
      assert result.checks.provenance_tracked == false
      assert result.checks.decisions_audited == false
      assert %DateTime{} = result.checked_at
    end

    test "checks all compliance dimensions" do
      eid = unique_id()

      {:ok, _} =
        AppAiTransparency.DataProvenance.track(%{
          entity_id: eid,
          source: :primary_db,
          transformations: [%{type: :normalize}],
          metadata: %{team: "data"}
        })

      {:ok, _} =
        AppAiTransparency.DecisionAudit.log(%{
          decision_id: unique_id("dec"),
          system_id: eid,
          action: :process,
          reasoning: "Standard processing",
          inputs: %{features: [1, 2, 3]},
          outputs: %{result: :processed},
          confidence: 0.85
        })

      assert {:ok, result} = Reporting.compliance_check(%{entity_id: eid})
      assert result.checks.provenance_tracked == true
      assert result.checks.decisions_audited == true
      assert is_boolean(result.checks.metrics_thresholds_met)
      assert is_float(result.overall_score)
    end

    test "rejects missing entity_id" do
      assert {:error, :missing_entity_id} = Reporting.compliance_check(%{})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_spec} = Reporting.compliance_check("invalid")
    end
  end
end
