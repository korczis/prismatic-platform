defmodule PrismaticDeduction.Lean4.TheoremGeneratorTest do
  use ExUnit.Case, async: true

  alias PrismaticDeduction.Lean4.TheoremGenerator
  alias PrismaticDeduction.{Claim, Findings, Graph, Relation}

  describe "generate/2" do
    test "generates Lean4 code from empty findings" do
      findings = Findings.empty()
      code = TheoremGenerator.generate(findings)

      assert is_binary(code)
      assert String.contains?(code, "namespace PrismaticDeduction")
      assert String.contains?(code, "end PrismaticDeduction")
    end

    test "generates Lean4 code with custom namespace" do
      findings = Findings.empty()
      code = TheoremGenerator.generate(findings, namespace: "MyProject")

      assert String.contains?(code, "namespace MyProject")
      assert String.contains?(code, "end MyProject")
    end

    test "includes imports by default" do
      findings = Findings.empty()
      code = TheoremGenerator.generate(findings)

      assert String.contains?(code, "import Mathlib")
    end

    test "excludes imports when disabled" do
      findings = Findings.empty()
      code = TheoremGenerator.generate(findings, include_imports: false)

      refute String.contains?(code, "import Mathlib")
    end

    test "generates theorems for contradictions" do
      findings = %Findings{
        contradictions: [
          %{
            type: :implication_contradiction,
            source_id: "c1",
            target_id: "c2",
            conflict_id: "c3",
            reason: "Test contradiction",
            severity: 0.8,
            rule: "R1",
            relation: %{},
            meta: %{lean_proof_hook: true}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      code = TheoremGenerator.generate(findings)

      assert String.contains?(code, "theorem contradiction_c1_c2")
      assert String.contains?(code, "False")
    end

    test "generates lemmas for implied missing" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [],
        implied_missing: [
          %{
            type: :implied_missing,
            source_id: "c1",
            missing_id: "c2",
            reason: "Test implication",
            severity: 0.5,
            rule: "R4",
            relation: %{},
            meta: %{}
          }
        ],
        notes: [],
        meta: %{}
      }

      code = TheoremGenerator.generate(findings)

      assert String.contains?(code, "lemma implication_gap_c1_c2")
    end

    test "supports different proof styles" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "a",
            target_id: "b",
            reason: "Test",
            severity: 0.9,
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

      sorry_code = TheoremGenerator.generate(findings, proof_style: :sorry)
      assert String.contains?(sorry_code, "by sorry")

      tactic_code = TheoremGenerator.generate(findings, proof_style: :tactic)
      assert String.contains?(tactic_code, "intro")

      term_code = TheoremGenerator.generate(findings, proof_style: :term)
      assert String.contains?(term_code, "fun")
    end
  end

  describe "contradiction_to_theorem/1" do
    test "converts contradiction to theorem structure" do
      contradiction = %{
        type: :implication_contradiction,
        source_id: "claim_1",
        target_id: "claim_2",
        conflict_id: "claim_3",
        rule: "R1",
        meta: %{}
      }

      theorem = TheoremGenerator.contradiction_to_theorem(contradiction)

      assert theorem.name == "contradiction_claim_1_claim_2"
      assert theorem.conclusion == "False"
      assert theorem.rule == "R1"
      assert "claim_1" in theorem.premises
      assert "claim_2" in theorem.premises
    end

    test "handles missing conflict_id" do
      contradiction = %{
        type: :direct_contradiction,
        source_id: "a",
        target_id: "b",
        rule: "R2",
        meta: %{}
      }

      theorem = TheoremGenerator.contradiction_to_theorem(contradiction)

      assert theorem.name == "contradiction_a_b"
      assert "unknown" in theorem.premises
    end
  end

  describe "generate_proof_obligations/1" do
    test "generates obligations for contradictions" do
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
            rule: "R2",
            meta: %{lean_proof_hook: true}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      obligations = TheoremGenerator.generate_proof_obligations(findings)

      assert length(obligations) == 1
      [obligation] = obligations
      assert obligation.type == :contradiction
      assert obligation.priority == :high
      assert obligation.verification_status == :pending
    end

    test "generates obligations for missing requirements" do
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
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      obligations = TheoremGenerator.generate_proof_obligations(findings)

      assert length(obligations) == 1
      [obligation] = obligations
      assert obligation.type == :missing_requirement
      assert obligation.priority == :medium
    end
  end

  describe "graph_to_axioms/1" do
    test "generates axioms for empty graph" do
      graph = Graph.new()
      axioms = TheoremGenerator.graph_to_axioms(graph)

      assert is_binary(axioms)
      assert String.contains?(axioms, "Claim Axioms")
      assert String.contains?(axioms, "Relation Axioms")
    end

    test "generates axioms for claims" do
      {:ok, claim} =
        Claim.new(%{
          id: "test_claim",
          subject: :alice,
          predicate: :age,
          object: 25,
          confidence: 0.95
        })

      graph = Graph.new() |> Graph.put_claim(claim)
      axioms = TheoremGenerator.graph_to_axioms(graph)

      assert String.contains?(axioms, "axiom test_claim : Prop")
      assert String.contains?(axioms, "confidence: 0.95")
    end

    test "generates axioms for relations" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})
      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      {:ok, graph} = Graph.put_relation(graph, relation)

      axioms = TheoremGenerator.graph_to_axioms(graph)

      assert String.contains?(axioms, "rel_c1_implies_c2")
      assert String.contains?(axioms, "weight: 0.8")
    end
  end

  describe "validate_syntax/1" do
    test "returns error for empty code" do
      assert TheoremGenerator.validate_syntax("") == {:error, :empty_code}
    end

    test "returns error for nil" do
      assert TheoremGenerator.validate_syntax(nil) == {:error, :nil_code}
    end

    test "returns valid for proper Lean4 code" do
      code = "theorem test : True := trivial"
      assert TheoremGenerator.validate_syntax(code) == {:ok, :valid}
    end

    test "detects unbalanced delimiters" do
      code = "theorem test : (True := trivial"
      assert TheoremGenerator.validate_syntax(code) == {:error, :unbalanced_delimiters}
    end

    test "accepts balanced code" do
      code = "theorem test (h : P) : Q := by sorry"
      assert TheoremGenerator.validate_syntax(code) == {:ok, :valid}
    end
  end
end
