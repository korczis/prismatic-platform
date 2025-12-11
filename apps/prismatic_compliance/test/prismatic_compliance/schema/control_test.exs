defmodule PrismaticCompliance.Schema.ControlTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.Schema.{Control, Evidence}
  alias PrismaticCompliance.TestFixtures

  describe "new/1" do
    test "creates control with required fields" do
      control =
        Control.new(
          id: "C-001",
          name: "Test Control",
          evidence_types: [:analysis]
        )

      assert control.id == "C-001"
      assert control.name == "Test Control"
      assert control.evidence_types == [:analysis]
      assert control.weight == 1.0
      assert control.automation_level == :fully_automated
    end

    test "creates control with matchers" do
      control =
        Control.new(
          id: "C-001",
          name: "Test Control",
          evidence_types: [:analysis],
          evidence_matchers: [
            %{field: "data.risk_level", exists: true},
            %{field: "confidence", min: 0.8}
          ]
        )

      assert length(control.evidence_matchers) == 2
    end
  end

  describe "satisfied_by?/2" do
    setup do
      evidence = TestFixtures.sample_evidence()
      {:ok, evidence: evidence}
    end

    test "returns true when evidence matches type", %{evidence: evidence} do
      control =
        Control.new(
          id: "C-001",
          name: "Analysis Control",
          evidence_types: [:analysis]
        )

      assert Control.satisfied_by?(control, evidence)
    end

    test "returns false when no matching evidence type" do
      control =
        Control.new(
          id: "C-001",
          name: "Documentation Control",
          evidence_types: [:documentation]
        )

      # Use evidence that doesn't have :documentation type
      evidence = [
        Evidence.new(
          id: "ev-1",
          source_id: "ir-1",
          evidence_type: :analysis,
          data: %{test: true}
        )
      ]

      refute Control.satisfied_by?(control, evidence)
    end

    test "returns true when matchers match", %{evidence: evidence} do
      control =
        Control.new(
          id: "C-001",
          name: "Risk Control",
          evidence_types: [:analysis],
          evidence_matchers: [
            %{field: "data.risk_level", exists: true}
          ]
        )

      assert Control.satisfied_by?(control, evidence)
    end

    test "returns false when matchers don't match" do
      control =
        Control.new(
          id: "C-001",
          name: "Specific Control",
          evidence_types: [:analysis],
          evidence_matchers: [
            %{field: "data.nonexistent_field", exists: true}
          ]
        )

      evidence = [
        Evidence.new(
          id: "ev-1",
          source_id: "ir-1",
          evidence_type: :analysis,
          data: %{other_field: true}
        )
      ]

      refute Control.satisfied_by?(control, evidence)
    end
  end

  describe "matching_evidence/2" do
    test "returns matching evidence items" do
      control =
        Control.new(
          id: "C-001",
          name: "Analysis Control",
          evidence_types: [:analysis]
        )

      evidence = TestFixtures.sample_evidence()
      matching = Control.matching_evidence(control, evidence)

      assert is_list(matching)
      assert Enum.all?(matching, &(&1.evidence_type == :analysis))
    end

    test "returns empty list when nothing matches" do
      control =
        Control.new(
          id: "C-001",
          name: "Documentation Control",
          evidence_types: [:documentation]
        )

      evidence = [
        Evidence.new(
          id: "ev-1",
          source_id: "ir-1",
          evidence_type: :osint_data,
          data: %{}
        )
      ]

      assert Control.matching_evidence(control, evidence) == []
    end
  end

  describe "match_score/2" do
    test "returns score based on matcher matches" do
      control =
        Control.new(
          id: "C-001",
          name: "Test Control",
          evidence_types: [:analysis],
          evidence_matchers: [
            %{field: "data.field1", exists: true},
            %{field: "data.field2", exists: true}
          ]
        )

      # Evidence with only one matching field
      evidence = %{
        data: %{field1: "value"}
      }

      score = Control.match_score(control, evidence)

      # 1 of 2 matchers satisfied = 0.5
      assert score == 0.5
    end

    test "returns 0.0 for empty matchers" do
      control =
        Control.new(
          id: "C-001",
          name: "No Matchers",
          evidence_types: [:analysis],
          evidence_matchers: []
        )

      assert Control.match_score(control, %{}) == 0.0
    end
  end

  describe "automatable?/1" do
    test "returns true for fully automated controls" do
      control =
        Control.new(
          id: "C-001",
          name: "Automated",
          evidence_types: [:analysis],
          automation_level: :fully_automated
        )

      assert Control.automatable?(control)
    end

    test "returns false for manual controls" do
      control =
        Control.new(
          id: "C-001",
          name: "Manual",
          evidence_types: [:documentation],
          automation_level: :manual
        )

      refute Control.automatable?(control)
    end
  end

  describe "matcher types" do
    test "value matcher" do
      control =
        Control.new(
          id: "C-001",
          name: "Value Matcher",
          evidence_types: [],
          evidence_matchers: [
            # Evidence struct uses :evidence_type, not :artifact_type
            %{field: "evidence_type", value: :analysis}
          ]
        )

      matching = Evidence.new(
        id: "ev-1",
        source_id: "ir-1",
        evidence_type: :analysis,
        data: %{}
      )

      assert Control.satisfied_by?(control, [matching])
    end

    test "min matcher" do
      control =
        Control.new(
          id: "C-001",
          name: "Min Matcher",
          evidence_types: [],
          evidence_matchers: [
            %{field: "confidence", min: 0.8}
          ]
        )

      high_conf = Evidence.new(
        id: "ev-1",
        source_id: "ir-1",
        evidence_type: :analysis,
        data: %{},
        confidence: 0.9
      )

      low_conf = Evidence.new(
        id: "ev-2",
        source_id: "ir-2",
        evidence_type: :analysis,
        data: %{},
        confidence: 0.5
      )

      assert Control.satisfied_by?(control, [high_conf])
      refute Control.satisfied_by?(control, [low_conf])
    end

    test "contains matcher" do
      control =
        Control.new(
          id: "C-001",
          name: "Contains Matcher",
          evidence_types: [],
          evidence_matchers: [
            %{field: "agent_id", contains: "risk"}
          ]
        )

      matching = Evidence.new(
        id: "ev-1",
        source_id: "ir-1",
        evidence_type: :analysis,
        data: %{},
        agent_id: "risk-intelligence-commander"
      )

      not_matching = Evidence.new(
        id: "ev-2",
        source_id: "ir-2",
        evidence_type: :analysis,
        data: %{},
        agent_id: "other-agent"
      )

      assert Control.satisfied_by?(control, [matching])
      refute Control.satisfied_by?(control, [not_matching])
    end

    test "in matcher" do
      control =
        Control.new(
          id: "C-001",
          name: "In Matcher",
          evidence_types: [],
          evidence_matchers: [
            %{field: "evidence_type", in: [:analysis, :risk_score]}
          ]
        )

      matching = Evidence.new(
        id: "ev-1",
        source_id: "ir-1",
        evidence_type: :analysis,
        data: %{}
      )

      not_matching = Evidence.new(
        id: "ev-2",
        source_id: "ir-2",
        evidence_type: :osint_data,
        data: %{}
      )

      assert Control.satisfied_by?(control, [matching])
      refute Control.satisfied_by?(control, [not_matching])
    end
  end
end
