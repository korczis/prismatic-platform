defmodule PrismaticDeduction.FindingsTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import StreamData

  doctest PrismaticDeduction.Findings

  alias PrismaticDeduction.{Findings, Claim, Relation}

  setup do
    # Sample contradiction
    contradiction = %{
      type: :direct_contradiction,
      source_id: "c1",
      target_id: "c2",
      conflict_id: nil,
      reason: "Claims contradict each other",
      severity: 0.8,
      rule: "R2",
      relation: %{from_id: "c1", to_id: "c2", type: :contradicts},
      meta: %{evolution_pattern: :direct_conflict, dil_integration_hook: true}
    }

    # Sample missing requirement
    missing_req = %{
      type: :missing_requirement,
      source_id: "c3",
      missing_id: "c4",
      reason: "Required claim is missing",
      severity: 0.6,
      rule: "R3",
      relation: %{from_id: "c3", to_id: "c4", type: :requires},
      meta: %{mycelial_growth_hint: true, evolution_pattern: :requirement_gap}
    }

    # Sample implied missing
    implied_missing = %{
      type: :implied_missing,
      source_id: "c5",
      missing_id: "c6",
      reason: "Implied claim is missing",
      severity: 0.4,
      rule: "R4",
      relation: %{from_id: "c5", to_id: "c6", type: :implies},
      meta: %{evolution_pattern: :implication_gap}
    }

    %{
      contradiction: contradiction,
      missing_req: missing_req,
      implied_missing: implied_missing
    }
  end

  describe "empty/0" do
    test "creates empty findings structure" do
      findings = Findings.empty()

      assert findings.contradictions == []
      assert findings.missing_requirements == []
      assert findings.implied_missing == []
      assert findings.notes == []
      assert is_map(findings.meta)
      assert findings.meta.evolution_ready == true
    end
  end

  describe "merge/2" do
    test "merges two findings structures", %{
      contradiction: contradiction,
      missing_req: missing_req
    } do
      findings1 = %Findings{contradictions: [contradiction]}
      findings2 = %Findings{missing_requirements: [missing_req]}

      merged = Findings.merge(findings1, findings2)

      assert length(merged.contradictions) == 1
      assert length(merged.missing_requirements) == 1
      assert List.first(merged.contradictions) == contradiction
      assert List.first(merged.missing_requirements) == missing_req
    end

    test "merges metadata maps" do
      findings1 = %Findings{meta: %{key1: "value1", shared: "original"}}
      findings2 = %Findings{meta: %{key2: "value2", shared: "updated"}}

      merged = Findings.merge(findings1, findings2)

      assert merged.meta.key1 == "value1"
      assert merged.meta.key2 == "value2"
      # Second value wins
      assert merged.meta.shared == "updated"
    end
  end

  describe "total_count/1" do
    test "counts all findings across categories", %{
      contradiction: contradiction,
      missing_req: missing_req,
      implied_missing: implied_missing
    } do
      findings = %Findings{
        contradictions: [contradiction],
        missing_requirements: [missing_req],
        implied_missing: [implied_missing]
      }

      assert Findings.total_count(findings) == 3
    end

    test "returns zero for empty findings" do
      assert Findings.total_count(Findings.empty()) == 0
    end
  end

  describe "max_severity/1" do
    test "returns highest severity across all findings", %{
      contradiction: contradiction,
      missing_req: missing_req
    } do
      findings = %Findings{
        # severity: 0.8
        contradictions: [contradiction],
        # severity: 0.6
        missing_requirements: [missing_req]
      }

      assert Findings.max_severity(findings) == 0.8
    end

    test "returns 0.0 for empty findings" do
      assert Findings.max_severity(Findings.empty()) == 0.0
    end
  end

  describe "filter_by_severity/2" do
    test "filters findings by minimum severity", %{
      contradiction: contradiction,
      missing_req: missing_req,
      implied_missing: implied_missing
    } do
      findings = %Findings{
        # severity: 0.8
        contradictions: [contradiction],
        # severity: 0.6
        missing_requirements: [missing_req],
        # severity: 0.4
        implied_missing: [implied_missing]
      }

      filtered = Findings.filter_by_severity(findings, 0.5)

      assert length(filtered.contradictions) == 1
      assert length(filtered.missing_requirements) == 1
      assert length(filtered.implied_missing) == 0
    end
  end

  describe "group_by_rule/1" do
    test "groups findings by rule", %{contradiction: contradiction, missing_req: missing_req} do
      findings = %Findings{
        # rule: "R2"
        contradictions: [contradiction],
        # rule: "R3"
        missing_requirements: [missing_req]
      }

      grouped = Findings.group_by_rule(findings)

      assert Map.has_key?(grouped, "R2")
      assert Map.has_key?(grouped, "R3")
      assert length(grouped["R2"]) == 1
      assert length(grouped["R3"]) == 1
    end
  end

  describe "add_note/5" do
    test "adds note to findings" do
      findings = Findings.empty()
      updated = Findings.add_note(findings, :info, "Test note", :warning, %{context: "test"})

      assert length(updated.notes) == 1
      note = List.first(updated.notes)
      assert note.type == :info
      assert note.message == "Test note"
      assert note.severity == :warning
      assert note.meta.context == "test"
    end

    test "uses default severity" do
      findings = Findings.empty()
      updated = Findings.add_note(findings, :debug, "Default severity")

      note = List.first(updated.notes)
      assert note.severity == :info
    end
  end

  describe "to_blackboard_frames/2" do
    test "converts findings to blackboard memory frames", %{
      contradiction: contradiction,
      missing_req: missing_req
    } do
      findings = %Findings{
        contradictions: [contradiction],
        missing_requirements: [missing_req]
      }

      frames = Findings.to_blackboard_frames(findings, session_id: "test_session")

      # Should have contradiction frame, gap frame, and summary frame
      assert length(frames) == 3

      # Check contradiction frame
      contradiction_frame = Enum.find(frames, &(&1.subtype == "contradiction"))
      assert contradiction_frame != nil
      assert contradiction_frame.type == "deduction_finding"
      assert contradiction_frame.metadata.session_id == "test_session"
      assert contradiction_frame.tier in [:hot, :warm, :cold]

      # Check gap frame
      gap_frame = Enum.find(frames, &(&1.subtype == "knowledge_gap"))
      assert gap_frame != nil

      # Check summary frame
      summary_frame = Enum.find(frames, &(&1.type == "deduction_summary"))
      assert summary_frame != nil
      assert summary_frame.tier == :pattern
    end

    test "determines memory tiers based on severity" do
      high_severity = %{
        type: :direct_contradiction,
        source_id: "c1",
        target_id: "c2",
        reason: "High severity",
        severity: 0.9,
        rule: "R2",
        relation: %{},
        meta: %{}
      }

      findings = %Findings{contradictions: [high_severity]}
      frames = Findings.to_blackboard_frames(findings)

      contradiction_frame = Enum.find(frames, &(&1.subtype == "contradiction"))
      assert contradiction_frame.tier == :hot
    end
  end

  describe "to_storage_entities/2" do
    test "converts findings to storage entities", %{
      contradiction: contradiction,
      missing_req: missing_req
    } do
      findings = %Findings{
        contradictions: [contradiction],
        missing_requirements: [missing_req]
      }

      entities = Findings.to_storage_entities(findings, namespace: "test_namespace")

      # Should have entities for contradiction and missing requirement
      assert length(entities) == 2

      # Check contradiction entity
      contradiction_entity = Enum.find(entities, &(&1.type == "deduction_contradiction"))
      assert contradiction_entity != nil
      assert contradiction_entity.metadata.namespace == "test_namespace"
      assert contradiction_entity.canonical_type == "assertion"
      assert "contradiction" in contradiction_entity.tags

      # Check gap entity
      gap_entity = Enum.find(entities, &(&1.type == "deduction_gap"))
      assert gap_entity != nil
      # From mycelial_growth_hint
      assert gap_entity.metadata.growth_potential == true
    end

    test "generates deterministic IDs" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "same_source",
            target_id: "same_target",
            reason: "Same reason",
            severity: 0.5,
            rule: "R2",
            relation: %{},
            meta: %{}
          }
        ]
      }

      entities1 = Findings.to_storage_entities(findings, namespace: "test")
      entities2 = Findings.to_storage_entities(findings, namespace: "test")

      # Should generate same IDs for same input
      assert List.first(entities1).id == List.first(entities2).id
    end
  end

  describe "generate_adaptation_suggestions/1" do
    test "generates conflict resolution suggestions", %{contradiction: contradiction} do
      findings = %Findings{contradictions: [contradiction]}

      suggestions = Findings.generate_adaptation_suggestions(findings)

      assert length(suggestions) == 1
      suggestion = List.first(suggestions)
      assert suggestion.type == :conflict_resolution
      assert suggestion.pattern == :direct_conflict
      assert suggestion.priority == 0.8
      assert suggestion.dil_integration == true
      assert is_list(suggestion.implementation_hints)
    end

    test "generates knowledge expansion suggestions", %{missing_req: missing_req} do
      findings = %Findings{missing_requirements: [missing_req]}

      suggestions = Findings.generate_adaptation_suggestions(findings)

      assert length(suggestions) == 1
      suggestion = List.first(suggestions)
      assert suggestion.type == :knowledge_expansion
      assert suggestion.pattern == :requirement_gap
      assert suggestion.priority == 0.6
      assert is_list(suggestion.implementation_hints)
    end

    test "handles findings without evolution patterns" do
      plain_contradiction = %{
        type: :direct_contradiction,
        source_id: "c1",
        target_id: "c2",
        reason: "Plain contradiction",
        severity: 0.7,
        rule: "R2",
        relation: %{},
        # No evolution patterns
        meta: %{}
      }

      findings = %Findings{contradictions: [plain_contradiction]}
      suggestions = Findings.generate_adaptation_suggestions(findings)

      # Should not generate suggestions without evolution patterns
      assert suggestions == []
    end
  end

  # Property-based tests
  property "total_count is sum of all categories" do
    check all contradictions <- list(contradiction()),
              missing_reqs <- list(missing_req()),
              implied_missing <- list(implied_missing()) do
      findings = %Findings{
        contradictions: contradictions,
        missing_requirements: missing_reqs,
        implied_missing: implied_missing
      }

      expected_count = length(contradictions) + length(missing_reqs) + length(implied_missing)
      Findings.total_count(findings) == expected_count
    end
  end

  property "merge is associative" do
    forall {f1, f2, f3} <- {findings(), findings(), findings()} do
      result1 = Findings.merge(f1, Findings.merge(f2, f3))
      result2 = Findings.merge(Findings.merge(f1, f2), f3)

      # Should be equivalent (order might differ in lists)
      Findings.total_count(result1) == Findings.total_count(result2)
    end
  end

  property "filter_by_severity reduces or maintains count" do
    forall {findings, threshold} <- {findings(), choose(0, 100) |> map(&(&1 / 100))} do
      filtered = Findings.filter_by_severity(findings, threshold)
      Findings.total_count(filtered) <= Findings.total_count(findings)
    end
  end

  # Helper generators for property tests
  defp contradiction do
    let {source_id, target_id, severity} <- {id(), id(), severity()} do
      %{
        type: :direct_contradiction,
        source_id: source_id,
        target_id: target_id,
        reason: "Generated contradiction",
        severity: severity,
        rule: "R2",
        relation: %{},
        meta: %{}
      }
    end
  end

  defp missing_req do
    let {source_id, missing_id, severity} <- {id(), id(), severity()} do
      %{
        type: :missing_requirement,
        source_id: source_id,
        missing_id: missing_id,
        reason: "Generated missing requirement",
        severity: severity,
        rule: "R3",
        relation: %{},
        meta: %{}
      }
    end
  end

  defp implied_missing do
    let {source_id, missing_id, severity} <- {id(), id(), severity()} do
      %{
        type: :implied_missing,
        source_id: source_id,
        missing_id: missing_id,
        reason: "Generated implied missing",
        severity: severity,
        rule: "R4",
        relation: %{},
        meta: %{}
      }
    end
  end

  defp findings do
    let {contradictions, missing_reqs, implied_missing} <-
          {list(contradiction()), list(missing_req()), list(implied_missing())} do
      %Findings{
        contradictions: contradictions,
        missing_requirements: missing_reqs,
        implied_missing: implied_missing
      }
    end
  end

  defp id do
    let i <- choose(1, 1000) do
      "id_#{i}"
    end
  end

  defp severity do
    choose(0, 100) |> map(&(&1 / 100))
  end
end
