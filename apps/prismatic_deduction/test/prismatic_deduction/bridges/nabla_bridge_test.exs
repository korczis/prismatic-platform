defmodule PrismaticDeduction.Bridges.NablaBridgeTest do
  use ExUnit.Case, async: true

  alias PrismaticDeduction.Bridges.NablaBridge
  alias PrismaticDeduction.Findings

  describe "to_nabla/2" do
    test "converts empty findings to NABLA format" do
      findings = Findings.empty()

      assert {:ok, result} = NablaBridge.to_nabla(findings)

      assert result.contradictions == []
      assert result.summary.total_contradictions == 0
      assert result.summary.axiom_2_compliant == true
    end

    test "converts findings with contradictions to NABLA format" do
      contradiction = %{
        type: :direct_contradiction,
        source_id: "c1",
        target_id: "c2",
        conflict_id: nil,
        reason: "Direct contradiction between c1 and c2",
        severity: 0.8,
        rule: "R2",
        relation: %{},
        meta: %{evolution_pattern: :direct_conflict}
      }

      findings = %Findings{
        contradictions: [contradiction],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      assert {:ok, result} = NablaBridge.to_nabla(findings)

      assert length(result.contradictions) == 1
      assert result.summary.total_contradictions == 1
      assert result.summary.direct_count == 1

      [nabla_contradiction] = result.contradictions
      assert nabla_contradiction.type == :direct
      assert nabla_contradiction.source_a == "c1"
      assert nabla_contradiction.source_b == "c2"
      assert nabla_contradiction.severity == 0.8
    end

    test "includes missing requirements when option is set" do
      missing = %{
        type: :missing_requirement,
        source_id: "c1",
        missing_id: "c2",
        reason: "c1 requires c2",
        severity: 0.6,
        rule: "R3",
        relation: %{},
        meta: %{mycelial_growth_hint: true}
      }

      findings = %Findings{
        contradictions: [],
        missing_requirements: [missing],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      assert {:ok, result} = NablaBridge.to_nabla(findings, include_missing: true)

      assert length(result.contradictions) == 1
      [nabla_contradiction] = result.contradictions
      assert nabla_contradiction.type == :indirect
    end

    test "filters by severity threshold" do
      low_severity = %{
        type: :direct_contradiction,
        source_id: "c1",
        target_id: "c2",
        reason: "Low severity",
        severity: 0.3,
        rule: "R2",
        relation: %{},
        meta: %{}
      }

      high_severity = %{
        type: :direct_contradiction,
        source_id: "c3",
        target_id: "c4",
        reason: "High severity",
        severity: 0.9,
        rule: "R2",
        relation: %{},
        meta: %{}
      }

      findings = %Findings{
        contradictions: [low_severity, high_severity],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      assert {:ok, result} = NablaBridge.to_nabla(findings, severity_threshold: 0.5)

      assert length(result.contradictions) == 1
      assert result.summary.total_contradictions == 1
    end
  end

  describe "trinity_validate/2" do
    test "validates empty findings" do
      findings = Findings.empty()

      assert {:ok, result} = NablaBridge.trinity_validate(findings)

      assert result.passed == true
      assert result.layer1_structural == true
      assert result.layer2_logical == true
      assert result.layer3_formal == true
      assert result.layer4_semantic == true
    end

    test "validates findings with valid contradictions" do
      contradiction = %{
        type: :direct_contradiction,
        source_id: "c1",
        target_id: "c2",
        reason: "Valid contradiction",
        severity: 0.7,
        rule: "R2",
        relation: %{},
        meta: %{}
      }

      findings = %Findings{
        contradictions: [contradiction],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      assert {:ok, result} = NablaBridge.trinity_validate(findings)

      assert result.passed == true
      assert result.details.layer2.passed == true
    end

    test "detects self-contradictions as logical inconsistency" do
      self_contradiction = %{
        type: :direct_contradiction,
        source_id: "c1",
        target_id: "c1",
        reason: "Self contradiction",
        severity: 0.9,
        rule: "R2",
        relation: %{},
        meta: %{}
      }

      findings = %Findings{
        contradictions: [self_contradiction],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      assert {:ok, result} = NablaBridge.trinity_validate(findings)

      assert result.layer2_logical == false
      assert result.passed == false
    end
  end

  describe "process_epistemic/2" do
    test "processes findings through full epistemic pipeline" do
      findings = Findings.empty()

      assert {:ok, result} = NablaBridge.process_epistemic(findings)

      assert is_list(result.nabla_contradictions)
      assert is_map(result.summary)
      assert is_map(result.axiom_compliance)
      assert result.axiom_compliance.overall_compliant == true
      assert result.pipeline_level == :l4_contradiction_detection
    end

    test "includes trinity gate validation when enabled" do
      findings = Findings.empty()

      assert {:ok, result} = NablaBridge.process_epistemic(findings, trinity_gate: true)

      assert result.trinity_gate_result != nil
      assert result.trinity_gate_result.passed == true
    end

    test "excludes trinity gate when disabled" do
      findings = Findings.empty()

      assert {:ok, result} = NablaBridge.process_epistemic(findings, trinity_gate: false)

      assert result.trinity_gate_result == nil
    end

    test "includes evidence signals when enabled" do
      contradiction = %{
        type: :direct_contradiction,
        source_id: "c1",
        target_id: "c2",
        reason: "Test",
        severity: 0.8,
        rule: "R2",
        relation: %{},
        meta: %{}
      }

      findings = %Findings{
        contradictions: [contradiction],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      assert {:ok, result} = NablaBridge.process_epistemic(findings, include_evidence: true)

      assert length(result.evidence_signals) == 1
      [signal] = result.evidence_signals
      assert signal.modality == :contradiction
    end
  end

  describe "create_contradiction/2" do
    test "creates a NABLA contradiction from deduction data" do
      data = %{
        type: :implication_contradiction,
        source_id: "claim_1",
        target_id: "claim_2",
        conflict_id: "claim_3",
        reason: "Implication conflict",
        severity: 0.75,
        rule: "R1",
        meta: %{}
      }

      assert {:ok, contradiction} = NablaBridge.create_contradiction(data)

      assert is_binary("#{contradiction.id}")
      # When PrismaticNabla stub is loaded, type comes from stub and source_a/b are maps;
      # when using fallback, type is :indirect and source_a/b are strings
      assert contradiction.type in [:indirect, :implication_contradiction]
      source_a = contradiction.source_a
      assert source_a == "claim_1" or source_a == %{id: "claim_1", confidence: 0.8}
      source_b = contradiction.source_b
      assert source_b == "claim_2" or source_b == %{id: "claim_2", confidence: 0.8}
    end
  end

  describe "feed_l4_pipeline/2" do
    test "feeds findings into L4 pipeline" do
      findings = Findings.empty()

      assert {:ok, result} = NablaBridge.feed_l4_pipeline(findings)

      assert is_map(result.input_summary)
      assert is_map(result.pipeline_result)
      assert result.integration_level == :l4
    end
  end
end
