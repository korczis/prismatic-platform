defmodule PrismaticDeduction.Prolog.ExporterTest do
  use ExUnit.Case, async: true

  alias PrismaticDeduction.Prolog.Exporter
  alias PrismaticDeduction.{Claim, Findings, Graph, Relation}

  describe "export/2" do
    test "exports empty graph" do
      graph = Graph.new()
      prolog = Exporter.export(graph)

      assert is_binary(prolog)
      assert String.contains?(prolog, "PrismaticDeduction Prolog Knowledge Base Export")
      assert String.contains?(prolog, ":- dynamic")
    end

    test "exports with custom module name" do
      graph = Graph.new()
      prolog = Exporter.export(graph, module_name: "my_knowledge_base")

      assert String.contains?(prolog, "my_knowledge_base")
      assert String.contains?(prolog, ":- module(my_knowledge_base")
    end

    test "includes header by default" do
      graph = Graph.new()
      prolog = Exporter.export(graph)

      assert String.contains?(prolog, "Generated:")
    end

    test "excludes header when disabled" do
      graph = Graph.new()
      prolog = Exporter.export(graph, include_header: false)

      refute String.contains?(prolog, "PrismaticDeduction Prolog Knowledge Base Export")
    end

    test "includes query predicates by default" do
      graph = Graph.new()
      prolog = Exporter.export(graph)

      assert String.contains?(prolog, "all_contradictions")
      assert String.contains?(prolog, "is_consistent")
    end

    test "excludes query predicates when disabled" do
      graph = Graph.new()
      prolog = Exporter.export(graph, include_queries: false)

      refute String.contains?(prolog, "all_contradictions")
    end
  end

  describe "export_claims/1" do
    test "exports claims as facts" do
      {:ok, claim} =
        Claim.new(%{
          id: "c1",
          subject: :alice,
          predicate: :age,
          object: 25,
          confidence: 0.9
        })

      graph = Graph.new() |> Graph.put_claim(claim)
      facts = Exporter.export_claims(graph)

      assert String.contains?(facts, "claim(c1,")
      assert String.contains?(facts, "alice")
      assert String.contains?(facts, "age")
      assert String.contains?(facts, "0.9")
    end

    test "handles multiple claims" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :q, object: 2})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      facts = Exporter.export_claims(graph)

      assert String.contains?(facts, "claim(c1,")
      assert String.contains?(facts, "claim(c2,")
    end
  end

  describe "export_relations/2" do
    test "exports implies relations as rules" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})
      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      {:ok, graph} = Graph.put_relation(graph, relation)

      rules = Exporter.export_relations(graph)

      assert String.contains?(rules, "implies(c1, c2, 0.8)")
      assert String.contains?(rules, "holds(c2) :-")
    end

    test "exports contradicts relations" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})
      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      {:ok, graph} = Graph.put_relation(graph, relation)

      rules = Exporter.export_relations(graph)

      assert String.contains?(rules, "contradicts(c1, c2,")
      assert String.contains?(rules, "contradiction(c1, c2)")
    end

    test "exports requires relations" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})
      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :requires})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      {:ok, graph} = Graph.put_relation(graph, relation)

      rules = Exporter.export_relations(graph)

      assert String.contains?(rules, "requires(c1, c2,")
      assert String.contains?(rules, "missing_requirement(c1, c2)")
    end

    test "exports supports relations" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})
      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :supports})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      {:ok, graph} = Graph.put_relation(graph, relation)

      rules = Exporter.export_relations(graph)

      assert String.contains?(rules, "supports(c1, c2,")
      assert String.contains?(rules, "supported(c2)")
    end
  end

  describe "claim_to_fact/1" do
    test "converts claim to Prolog fact" do
      {:ok, claim} =
        Claim.new(%{
          id: "test_claim",
          subject: :alice,
          predicate: :age,
          object: 25,
          polarity: :pos,
          confidence: 0.95,
          scope: :global
        })

      fact = Exporter.claim_to_fact(claim)

      assert String.contains?(fact, "claim(test_claim,")
      assert String.ends_with?(fact, ").")
    end

    test "sanitizes special characters in IDs" do
      {:ok, claim} =
        Claim.new(%{
          id: "Test-Claim.1",
          subject: :test,
          predicate: :value,
          object: 1
        })

      fact = Exporter.claim_to_fact(claim)

      assert String.contains?(fact, "test_claim_1")
    end
  end

  describe "relation_to_rule/2" do
    test "converts implies relation to rule" do
      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.75})
      rule = Exporter.relation_to_rule(relation)

      assert String.contains?(rule, "implies(c1, c2, 0.75)")
      assert String.contains?(rule, ":-")
    end

    test "uses negation-as-failure by default" do
      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts})
      rule = Exporter.relation_to_rule(relation, :naf)

      assert String.contains?(rule, "\\+")
    end

    test "uses classical negation when specified" do
      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :contradicts})
      rule = Exporter.relation_to_rule(relation, :classical)

      assert String.contains?(rule, "not ")
    end
  end

  describe "findings_to_queries/1" do
    test "generates queries for contradictions" do
      findings = %Findings{
        contradictions: [
          %{source_id: "c1", target_id: "c2", rule: "R2"}
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      queries = Exporter.findings_to_queries(findings)

      assert String.contains?(queries, "?- contradiction(c1, c2)")
    end

    test "generates queries for missing requirements" do
      findings = %Findings{
        contradictions: [],
        missing_requirements: [
          %{source_id: "c1", missing_id: "c2", rule: "R3"}
        ],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      queries = Exporter.findings_to_queries(findings)

      assert String.contains?(queries, "?- missing_requirement(c1, c2)")
    end
  end

  describe "generate_claim_query/1" do
    test "generates query for claim ID" do
      query = Exporter.generate_claim_query("my_claim")

      assert String.contains?(query, "?- claim(my_claim,")
      assert String.contains?(query, "Subject")
      assert String.contains?(query, "Predicate")
    end
  end

  describe "validate_syntax/1" do
    test "returns error for empty code" do
      assert Exporter.validate_syntax("") == {:error, :empty_code}
    end

    test "returns error for nil" do
      assert Exporter.validate_syntax(nil) == {:error, :nil_code}
    end

    test "detects unbalanced parentheses" do
      assert Exporter.validate_syntax("fact(a, b.") == {:error, :unbalanced_parentheses}
    end

    test "detects unmatched quotes" do
      assert Exporter.validate_syntax("fact('unclosed string).") == {:error, :unmatched_quotes}
    end

    test "accepts valid Prolog code" do
      assert Exporter.validate_syntax("fact(a, b, c).") == {:ok, :valid}
    end
  end
end
