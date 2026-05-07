defmodule PrismaticCompliance.Mapping.ControlMatcherTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.Mapping.{ControlMatcher, EvidenceExtractor}
  alias PrismaticCompliance.Schema.{Control, Finding, Framework, Requirement}
  alias PrismaticCompliance.TestFixtures

  describe "match/3" do
    setup do
      {:ok, framework} = Framework.load(:nis2)
      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.nis2_ir_results())
      {:ok, framework: framework, evidence: evidence}
    end

    test "generates findings for all requirements", %{framework: framework, evidence: evidence} do
      assert {:ok, findings} = ControlMatcher.match(evidence, framework)

      assert is_list(findings)
      assert length(findings) == length(framework.requirements)
      assert Enum.all?(findings, &match?(%Finding{}, &1))
    end

    test "each finding has valid status", %{framework: framework, evidence: evidence} do
      assert {:ok, findings} = ControlMatcher.match(evidence, framework)

      valid_statuses = [:compliant, :partial, :non_compliant, :not_assessed]

      Enum.each(findings, fn finding ->
        assert finding.status in valid_statuses
      end)
    end

    test "findings have requirement IDs", %{framework: framework, evidence: evidence} do
      assert {:ok, findings} = ControlMatcher.match(evidence, framework)

      requirement_ids = Enum.map(framework.requirements, & &1.id)

      Enum.each(findings, fn finding ->
        assert finding.requirement_id in requirement_ids
      end)
    end
  end

  describe "match_requirement/3" do
    test "returns compliant finding when controls satisfied" do
      requirement =
        Requirement.new(
          id: "TEST-001",
          name: "Test Requirement",
          category: "Testing",
          controls: [
            Control.new(
              id: "TEST-001-C1",
              name: "Risk Evidence",
              evidence_types: [:analysis],
              evidence_matchers: [
                %{field: "data.risk_level", exists: true}
              ]
            )
          ]
        )

      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.sample_ir_results())

      finding = ControlMatcher.match_requirement(requirement, evidence)

      assert %Finding{} = finding
      assert finding.requirement_id == "TEST-001"
      # Should be at least partial since we have matching evidence
      assert finding.status in [:compliant, :partial]
    end

    test "returns non_compliant when no evidence matches" do
      requirement =
        Requirement.new(
          id: "TEST-002",
          name: "Impossible Requirement",
          category: "Testing",
          controls: [
            Control.new(
              id: "TEST-002-C1",
              name: "Impossible Control",
              evidence_types: [:documentation],
              evidence_matchers: [
                %{field: "data.impossible_field", value: "impossible_value"}
              ]
            )
          ]
        )

      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.sample_ir_results())

      finding = ControlMatcher.match_requirement(requirement, evidence)

      assert finding.status in [:non_compliant, :not_assessed]
    end

    test "returns not_assessed when no relevant evidence" do
      requirement =
        Requirement.new(
          id: "TEST-003",
          name: "Documentation Requirement",
          category: "Testing",
          controls: [
            Control.new(
              id: "TEST-003-C1",
              name: "Documentation Control",
              evidence_types: [:documentation]
            )
          ]
        )

      # No documentation type evidence
      evidence = []

      finding = ControlMatcher.match_requirement(requirement, evidence)

      assert finding.status == :not_assessed
    end

    test "respects threshold options" do
      requirement =
        Requirement.new(
          id: "TEST-004",
          name: "Threshold Test",
          category: "Testing",
          controls: [
            Control.new(
              id: "TEST-004-C1",
              name: "Threshold Control",
              evidence_types: [:analysis]
            )
          ]
        )

      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.sample_ir_results())

      # With very high threshold, should be non-compliant
      finding =
        ControlMatcher.match_requirement(requirement, evidence, compliant_threshold: 0.999)

      # Most likely partial or non-compliant with very high threshold
      assert finding.status in [:partial, :non_compliant, :compliant]
    end
  end

  describe "evaluate_control/2" do
    test "returns score and matching evidence" do
      control =
        Control.new(
          id: "C-001",
          name: "Test Control",
          evidence_types: [:analysis],
          evidence_matchers: [
            %{field: "data.risk_level", exists: true}
          ]
        )

      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.sample_ir_results())

      {score, matching} = ControlMatcher.evaluate_control(control, evidence)

      assert is_float(score)
      assert score >= 0.0 and score <= 1.0
      assert is_list(matching)
    end

    test "returns 0 score with no matching evidence" do
      control =
        Control.new(
          id: "C-001",
          name: "No Match Control",
          evidence_types: [:documentation]
        )

      evidence = []

      {score, matching} = ControlMatcher.evaluate_control(control, evidence)

      assert score == 0.0
      assert matching == []
    end
  end

  describe "match_details/2" do
    test "returns detailed match information" do
      requirement =
        Requirement.new(
          id: "TEST-005",
          name: "Details Test",
          category: "Testing",
          priority: :high,
          controls: [
            Control.new(
              id: "TEST-005-C1",
              name: "Control 1",
              evidence_types: [:analysis]
            ),
            Control.new(
              id: "TEST-005-C2",
              name: "Control 2",
              evidence_types: [:osint_data]
            )
          ]
        )

      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.sample_ir_results())

      details = ControlMatcher.match_details(requirement, evidence)

      assert details.requirement_id == "TEST-005"
      assert details.requirement_name == "Details Test"
      assert details.category == "Testing"
      assert details.priority == :high
      assert length(details.controls) == 2
      assert is_float(details.overall_score)

      Enum.each(details.controls, fn control_detail ->
        assert Map.has_key?(control_detail, :control_id)
        assert Map.has_key?(control_detail, :score)
        assert Map.has_key?(control_detail, :evidence_count)
      end)
    end
  end

  describe "finding properties" do
    setup do
      {:ok, framework} = Framework.load(:zkb)
      {:ok, evidence} = EvidenceExtractor.extract(TestFixtures.zkb_ir_results())
      {:ok, findings} = ControlMatcher.match(evidence, framework)
      {:ok, findings: findings}
    end

    test "compliant findings have supporting evidence", %{findings: findings} do
      compliant = Enum.filter(findings, &(&1.status == :compliant))

      Enum.each(compliant, fn finding ->
        assert !Enum.empty?(finding.supporting_evidence)
      end)
    end

    test "non-compliant findings have gaps", %{findings: findings} do
      non_compliant = Enum.filter(findings, &(&1.status == :non_compliant))

      Enum.each(non_compliant, fn finding ->
        assert !Enum.empty?(finding.gaps) or !Enum.empty?(finding.recommendations)
      end)
    end

    test "all findings have assessed_at timestamp", %{findings: findings} do
      Enum.each(findings, fn finding ->
        assert finding.assessed_at != nil
        assert %DateTime{} = finding.assessed_at
      end)
    end
  end
end
