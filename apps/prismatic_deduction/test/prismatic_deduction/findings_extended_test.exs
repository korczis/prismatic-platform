defmodule PrismaticDeduction.FindingsExtendedTest do
  @moduledoc """
  Extended unit tests for PrismaticDeduction.Findings to boost coverage.
  """
  use ExUnit.Case, async: true

  alias PrismaticDeduction.Findings

  describe "merge/2" do
    test "merges two empty findings" do
      f1 = Findings.empty()
      f2 = Findings.empty()

      merged = Findings.merge(f1, f2)

      assert merged.contradictions == []
      assert merged.missing_requirements == []
      assert merged.implied_missing == []
    end

    test "merges findings with contradictions" do
      f1 = %Findings{
        contradictions: [%{id: "c1", severity: 0.8}],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{source: :f1}
      }

      f2 = %Findings{
        contradictions: [%{id: "c2", severity: 0.6}],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{source: :f2}
      }

      merged = Findings.merge(f1, f2)

      assert length(merged.contradictions) == 2
    end

    test "merges meta maps" do
      f1 = %Findings{
        contradictions: [],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{key1: "value1"}
      }

      f2 = %Findings{
        contradictions: [],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{key2: "value2"}
      }

      merged = Findings.merge(f1, f2)

      assert merged.meta[:key1] == "value1"
      assert merged.meta[:key2] == "value2"
    end
  end

  describe "add_note/5" do
    test "adds a note with all parameters" do
      findings = Findings.empty()

      updated =
        Findings.add_note(
          findings,
          :observation,
          "Test message",
          :warning,
          %{extra: "data"}
        )

      assert length(updated.notes) == 1
      [note] = updated.notes
      assert note.type == :observation
      assert note.message == "Test message"
      assert note.severity == :warning
      assert note.meta.extra == "data"
    end

    test "adds note with default severity" do
      findings = Findings.empty()

      updated = Findings.add_note(findings, :info, "Info message")

      [note] = updated.notes
      assert note.severity == :info
    end

    test "prepends notes (most recent first)" do
      findings = Findings.empty()

      updated =
        findings
        |> Findings.add_note(:first, "First message")
        |> Findings.add_note(:second, "Second message")

      assert length(updated.notes) == 2
      [most_recent | _] = updated.notes
      assert most_recent.type == :second
    end
  end

  describe "sorted_by_severity/1" do
    test "sorts all findings by severity descending" do
      findings = %Findings{
        contradictions: [
          %{id: "c1", severity: 0.3},
          %{id: "c2", severity: 0.9}
        ],
        missing_requirements: [
          %{id: "m1", severity: 0.6}
        ],
        implied_missing: [
          %{id: "i1", severity: 0.1}
        ],
        notes: [],
        meta: %{}
      }

      sorted = Findings.sorted_by_severity(findings)

      severities = Enum.map(sorted, & &1.severity)
      assert severities == [0.9, 0.6, 0.3, 0.1]
    end

    test "handles empty findings" do
      findings = Findings.empty()

      sorted = Findings.sorted_by_severity(findings)

      assert sorted == []
    end
  end

  describe "to_blackboard_frames/2" do
    test "generates contradiction frames" do
      findings = %Findings{
        contradictions: [
          %{
            id: "c1",
            severity: 0.8,
            rule: "R2",
            meta: %{evolution_pattern: :direct_conflict}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      frames = Findings.to_blackboard_frames(findings, session_id: "test_session")

      contradiction_frames =
        Enum.filter(frames, &(Map.get(&1, :subtype) == "contradiction"))

      assert length(contradiction_frames) == 1
      [frame] = contradiction_frames
      assert frame.metadata.session_id == "test_session"
      assert frame.tier == :hot
    end

    test "generates gap frames" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{
            id: "m1",
            severity: 0.5,
            rule: "R3",
            meta: %{mycelial_growth_hint: true}
          }
        ],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      frames = Findings.to_blackboard_frames(findings)

      gap_frames = Enum.filter(frames, &(Map.get(&1, :subtype) == "knowledge_gap"))

      assert length(gap_frames) == 1
      [frame] = gap_frames
      assert frame.tier == :warm
    end

    test "generates summary frame" do
      findings = %Findings{
        contradictions: [%{severity: 0.8, rule: "R2", meta: %{}}],
        missing_requirements: [%{severity: 0.5, rule: "R3", meta: %{}}],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      frames = Findings.to_blackboard_frames(findings)

      summary_frames = Enum.filter(frames, &(&1.type == "deduction_summary"))

      assert length(summary_frames) == 1
      [summary] = summary_frames
      assert summary.content.total_contradictions == 1
      assert summary.content.total_gaps == 1
    end
  end

  describe "to_storage_entities/2" do
    test "generates contradiction entities" do
      findings = %Findings{
        contradictions: [
          %{
            source_id: "c1",
            target_id: "c2",
            severity: 0.8,
            rule: "R2",
            meta: %{dil_integration_hook: true, lean_proof_hook: true}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      entities = Findings.to_storage_entities(findings, namespace: "test")

      contradiction_entities =
        Enum.filter(entities, &(&1.type == "deduction_contradiction"))

      assert length(contradiction_entities) == 1
      [entity] = contradiction_entities
      assert entity.metadata.namespace == "test"
      assert :dil_integration in entity.metadata.evolution_hooks
      assert :lean_proof in entity.metadata.evolution_hooks
    end

    test "generates gap entities" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{
            source_id: "m1",
            missing_id: "m2",
            severity: 0.6,
            rule: "R3",
            meta: %{mycelial_growth_hint: true}
          }
        ],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      entities = Findings.to_storage_entities(findings)

      gap_entities = Enum.filter(entities, &(&1.type == "deduction_gap"))

      assert length(gap_entities) == 1
      [entity] = gap_entities
      assert entity.metadata.growth_potential == true
    end

    test "generates deterministic IDs" do
      findings = %Findings{
        contradictions: [
          %{source_id: "c1", target_id: "c2", severity: 0.8, rule: "R2", meta: %{}}
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      entities1 = Findings.to_storage_entities(findings, namespace: "test")
      entities2 = Findings.to_storage_entities(findings, namespace: "test")

      # Same input should produce same IDs
      assert hd(entities1).id == hd(entities2).id
    end
  end

  describe "generate_adaptation_suggestions/1" do
    test "generates conflict resolution suggestions" do
      findings = %Findings{
        contradictions: [
          %{
            source_id: "c1",
            target_id: "c2",
            severity: 0.8,
            rule: "R2",
            meta: %{evolution_pattern: :direct_conflict, dil_integration_hook: true}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      suggestions = Findings.generate_adaptation_suggestions(findings)

      conflict_suggestions =
        Enum.filter(suggestions, &(&1.type == :conflict_resolution))

      assert length(conflict_suggestions) == 1
      [suggestion] = conflict_suggestions
      assert suggestion.dil_integration == true
      assert is_list(suggestion.implementation_hints)
    end

    test "generates knowledge expansion suggestions" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{
            source_id: "c1",
            missing_id: "c2",
            severity: 0.6,
            rule: "R3",
            meta: %{evolution_pattern: :requirement_gap, mycelial_growth_hint: true}
          }
        ],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      suggestions = Findings.generate_adaptation_suggestions(findings)

      expansion_suggestions =
        Enum.filter(suggestions, &(&1.type == :knowledge_expansion))

      assert length(expansion_suggestions) == 1
      [suggestion] = expansion_suggestions
      assert suggestion.growth_potential == 0.6
    end

    test "returns empty list for findings without evolution hints" do
      findings = %Findings{
        contradictions: [
          %{source_id: "c1", target_id: "c2", severity: 0.8, rule: "R2", meta: %{}}
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      suggestions = Findings.generate_adaptation_suggestions(findings)

      # No evolution patterns in meta, so no suggestions
      assert suggestions == []
    end
  end

  describe "memory tier determination" do
    test "high severity maps to :hot tier" do
      findings = %Findings{
        contradictions: [
          %{severity: 0.9, rule: "R2", meta: %{}}
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      frames = Findings.to_blackboard_frames(findings)
      contradiction_frame = Enum.find(frames, &(&1.subtype == "contradiction"))

      assert contradiction_frame.tier == :hot
    end

    test "medium severity maps to :warm tier" do
      findings = %Findings{
        contradictions: [
          %{severity: 0.6, rule: "R2", meta: %{}}
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      frames = Findings.to_blackboard_frames(findings)
      contradiction_frame = Enum.find(frames, &(&1.subtype == "contradiction"))

      assert contradiction_frame.tier == :warm
    end

    test "low severity maps to :cold tier" do
      findings = %Findings{
        contradictions: [
          %{severity: 0.3, rule: "R2", meta: %{}}
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      frames = Findings.to_blackboard_frames(findings)
      contradiction_frame = Enum.find(frames, &(&1.subtype == "contradiction"))

      assert contradiction_frame.tier == :cold
    end
  end
end
