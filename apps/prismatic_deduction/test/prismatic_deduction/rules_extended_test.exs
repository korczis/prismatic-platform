defmodule PrismaticDeduction.RulesExtendedTest do
  @moduledoc """
  Extended unit tests for PrismaticDeduction.Rules to boost coverage.
  """
  use ExUnit.Case, async: true

  alias PrismaticDeduction.{Graph, Claim, Relation, Rules, Findings}

  describe "to_dil_format/1" do
    test "converts empty findings" do
      findings = Findings.empty()
      dil = Rules.to_dil_format(findings)

      assert is_map(dil)
      assert dil.decision_conflicts == []
      assert dil.integrity_gaps == []
      assert dil.meta.source == :prismatic_deduction
    end

    test "includes contradictions in decision_conflicts" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
            reason: "Test",
            severity: 0.8,
            rule: "R2",
            relation: %{},
            meta: %{}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      dil = Rules.to_dil_format(findings)

      assert length(dil.decision_conflicts) == 1
    end

    test "includes all gaps in integrity_gaps" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{
            type: :missing_requirement,
            source_id: "c1",
            missing_id: "c2",
            rule: "R3",
            meta: %{}
          }
        ],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "c3",
            missing_id: "c4",
            rule: "R4",
            meta: %{}
          }
        ],
        notes: [],
        meta: %{}
      }

      dil = Rules.to_dil_format(findings)

      assert length(dil.integrity_gaps) == 2
    end
  end

  describe "generate_lean_proofs/1" do
    test "generates proofs for contradictions with lean_proof_hook" do
      findings = %Findings{
        contradictions: [
          %{
            type: :implication_contradiction,
            source_id: "c1",
            target_id: "c2",
            rule: "R1",
            meta: %{lean_proof_hook: true}
          },
          %{
            type: :direct_contradiction,
            source_id: "c3",
            target_id: "c4",
            rule: "R2",
            meta: %{lean_proof_hook: false}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      proofs = Rules.generate_lean_proofs(findings)

      # Only the first contradiction has lean_proof_hook: true
      assert length(proofs) == 1
      [proof] = proofs
      assert proof.type == :contradiction_proof
      assert "c1" in proof.premises
      assert proof.conclusion == false
    end

    test "returns empty list when no lean hooks" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
            rule: "R2",
            meta: %{}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      proofs = Rules.generate_lean_proofs(findings)

      assert proofs == []
    end
  end

  describe "identify_evolution_patterns/1" do
    test "identifies contradiction patterns" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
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

      patterns = Rules.identify_evolution_patterns(findings)

      contradiction_patterns =
        Enum.filter(patterns, &(&1.opportunity == :conflict_resolution))

      assert length(contradiction_patterns) == 1
      [pattern] = contradiction_patterns
      assert pattern.pattern == :direct_conflict
    end

    test "identifies gap patterns" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{
            type: :missing_requirement,
            source_id: "c1",
            missing_id: "c2",
            severity: 0.6,
            rule: "R3",
            meta: %{evolution_pattern: :requirement_gap}
          }
        ],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "c3",
            missing_id: "c4",
            severity: 0.4,
            rule: "R4",
            meta: %{evolution_pattern: :implication_gap}
          }
        ],
        notes: [],
        meta: %{}
      }

      patterns = Rules.identify_evolution_patterns(findings)

      expansion_patterns =
        Enum.filter(patterns, &(&1.opportunity == :knowledge_expansion))

      assert length(expansion_patterns) == 2
    end

    test "returns empty list for empty findings" do
      findings = Findings.empty()

      patterns = Rules.identify_evolution_patterns(findings)

      assert patterns == []
    end
  end

  describe "rule options" do
    test "disabling all rules returns empty findings" do
      {:ok, c1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1, confidence: 0.9})
      {:ok, c2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2, confidence: 0.9})
      {:ok, rel} = Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts})

      graph = Graph.new() |> Graph.put_claim(c1) |> Graph.put_claim(c2)
      {:ok, graph} = Graph.put_relation(graph, rel)

      findings =
        Rules.run(graph,
          enable_r1: false,
          enable_r2: false,
          enable_r3: false,
          enable_r4: false
        )

      assert length(findings.contradictions) == 0
      assert length(findings.missing_requirements) == 0
      assert length(findings.implied_missing) == 0
    end

    test "high confidence threshold filters out low-confidence findings" do
      {:ok, c1} =
        Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1, confidence: 0.5})

      {:ok, c2} =
        Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2, confidence: 0.5})

      {:ok, rel} = Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts, weight: 0.9})

      graph = Graph.new() |> Graph.put_claim(c1) |> Graph.put_claim(c2)
      {:ok, graph} = Graph.put_relation(graph, rel)

      # With default confidence (0.7), should find nothing
      findings_high = Rules.run(graph, min_confidence: 0.7)
      assert length(findings_high.contradictions) == 0

      # With low confidence (0.3), should find contradiction
      findings_low = Rules.run(graph, min_confidence: 0.3)
      assert length(findings_low.contradictions) > 0
    end

    test "high weight threshold filters out low-weight relations" do
      {:ok, c1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1, confidence: 0.9})
      {:ok, c2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2, confidence: 0.9})
      {:ok, rel} = Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts, weight: 0.3})

      graph = Graph.new() |> Graph.put_claim(c1) |> Graph.put_claim(c2)
      {:ok, graph} = Graph.put_relation(graph, rel)

      # With high weight threshold, should find nothing
      findings_high = Rules.run(graph, min_weight: 0.5)
      assert length(findings_high.contradictions) == 0

      # With low weight threshold, should find contradiction
      findings_low = Rules.run(graph, min_weight: 0.2)
      assert length(findings_low.contradictions) > 0
    end
  end

  describe "scope handling" do
    test "claims with different scopes don't trigger contradictions" do
      {:ok, c1} =
        Claim.new(%{
          id: "c1",
          subject: :a,
          predicate: :p,
          object: 1,
          confidence: 0.9,
          scope: {:scenario, 1}
        })

      {:ok, c2} =
        Claim.new(%{
          id: "c2",
          subject: :b,
          predicate: :p,
          object: 2,
          confidence: 0.9,
          scope: {:scenario, 2}
        })

      {:ok, rel} = Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts})

      graph = Graph.new() |> Graph.put_claim(c1) |> Graph.put_claim(c2)
      {:ok, graph} = Graph.put_relation(graph, rel)

      findings = Rules.run(graph)

      # Different scopes should not be compatible, so no contradiction
      assert length(findings.contradictions) == 0
    end

    test "claims with global scope trigger contradictions with any scope" do
      {:ok, c1} =
        Claim.new(%{
          id: "c1",
          subject: :a,
          predicate: :p,
          object: 1,
          confidence: 0.9,
          scope: :global
        })

      {:ok, c2} =
        Claim.new(%{
          id: "c2",
          subject: :b,
          predicate: :p,
          object: 2,
          confidence: 0.9,
          scope: {:scenario, 1}
        })

      {:ok, rel} = Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts})

      graph = Graph.new() |> Graph.put_claim(c1) |> Graph.put_claim(c2)
      {:ok, graph} = Graph.put_relation(graph, rel)

      findings = Rules.run(graph)

      # Global scope is compatible with any scope
      assert length(findings.contradictions) > 0
    end
  end
end
