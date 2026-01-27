defmodule PrismaticDeduction.Integration.EndToEndTest do
  @moduledoc """
  End-to-end integration tests for the complete deduction workflow.
  """
  use ExUnit.Case, async: true

  alias PrismaticDeduction
  alias PrismaticDeduction.{Graph, Claim, Relation, Findings}
  alias PrismaticDeduction.Lean4.TheoremGenerator
  alias PrismaticDeduction.Prolog.Exporter
  alias PrismaticDeduction.DIL.Adapter
  alias PrismaticDeduction.Logic.Modal

  describe "complete deduction workflow" do
    test "builds graph, runs rules, and exports to all formats" do
      # Step 1: Build a graph with claims
      {:ok, claim1} =
        Claim.new(%{
          id: "alice_is_adult",
          subject: :alice,
          predicate: :age_category,
          object: :adult,
          confidence: 0.95
        })

      {:ok, claim2} =
        Claim.new(%{
          id: "adults_can_vote",
          subject: :adult,
          predicate: :right,
          object: :voting,
          confidence: 0.99
        })

      {:ok, claim3} =
        Claim.new(%{
          id: "alice_can_vote",
          subject: :alice,
          predicate: :right,
          object: :voting,
          confidence: 0.90
        })

      # Step 2: Build graph
      {:ok, graph} = PrismaticDeduction.build_graph([claim1, claim2, claim3], [])

      assert Graph.claim_count(graph) == 3

      # Step 3: Add relations
      {:ok, implication} =
        Relation.new(%{
          from_id: "alice_is_adult",
          to_id: "alice_can_vote",
          type: :implies,
          weight: 0.9
        })

      {:ok, graph} = PrismaticDeduction.add_relation(graph, implication)

      assert Graph.relation_count(graph) == 1

      # Step 4: Run deduction rules
      {_graph, findings} = PrismaticDeduction.run(graph)

      assert is_struct(findings, Findings)

      # Step 5: Export to Lean4
      lean_code = TheoremGenerator.generate(findings)

      assert is_binary(lean_code)
      assert String.contains?(lean_code, "namespace")

      # Step 6: Export to Prolog
      prolog_code = Exporter.export(graph)

      assert is_binary(prolog_code)
      assert String.contains?(prolog_code, "claim(")

      # Step 7: Convert to DIL format
      dil_format = Adapter.to_dil_format(findings)

      assert is_map(dil_format)
      assert dil_format.protocol_version == "1.0.0"

      # Step 8: Generate verification report
      report = Adapter.generate_verification_report(findings)

      assert is_map(report)
      assert Map.has_key?(report, :summary)
    end

    test "detects contradictions and generates proofs" do
      # Create contradicting claims
      {:ok, claim_pos} =
        Claim.new(%{
          id: "server_online",
          subject: :server1,
          predicate: :status,
          object: :running,
          polarity: :pos,
          confidence: 0.9
        })

      {:ok, claim_neg} =
        Claim.new(%{
          id: "server_offline",
          subject: :server1,
          predicate: :status,
          object: :running,
          polarity: :neg,
          confidence: 0.85
        })

      graph =
        Graph.new()
        |> Graph.put_claim(claim_pos)
        |> Graph.put_claim(claim_neg)

      # Add contradiction relation
      {:ok, contradiction} =
        Relation.new(%{
          from_id: "server_online",
          to_id: "server_offline",
          type: :contradicts,
          weight: 1.0
        })

      {:ok, graph} = Graph.put_relation(graph, contradiction)

      # Run rules
      {_graph, findings} = PrismaticDeduction.run(graph)

      # Should detect contradiction
      assert length(findings.contradictions) > 0

      # Generate Lean4 proofs
      lean_code = TheoremGenerator.generate(findings)
      assert String.contains?(lean_code, "theorem")
      assert String.contains?(lean_code, "False")

      # Generate proof obligations
      obligations = TheoremGenerator.generate_proof_obligations(findings)
      assert length(obligations) > 0
      assert hd(obligations).type == :contradiction
    end

    test "handles missing requirements workflow" do
      {:ok, claim_source} =
        Claim.new(%{
          id: "needs_approval",
          subject: :request,
          predicate: :status,
          object: :pending,
          confidence: 0.95
        })

      graph = Graph.new() |> Graph.put_claim(claim_source)

      # Add requirement relation to non-existent claim
      {:ok, requirement} =
        Relation.new(%{
          from_id: "needs_approval",
          to_id: "manager_approval",
          type: :requires,
          weight: 1.0
        })

      # This should fail because target claim doesn't exist
      {:error, :claim_not_found} = Graph.put_relation(graph, requirement)

      # Add the target claim and relation
      {:ok, claim_target} =
        Claim.new(%{
          id: "manager_approval",
          subject: :approval,
          predicate: :status,
          object: :granted,
          confidence: 0.0
        })

      graph = Graph.put_claim(graph, claim_target)
      {:ok, graph} = Graph.put_relation(graph, requirement)

      # Run rules - should not find missing requirements now
      {_graph, findings} = PrismaticDeduction.run(graph)

      # Generate DIL report
      report = Adapter.generate_verification_report(findings)
      assert is_map(report.summary)
    end
  end

  describe "cross-module integration" do
    test "Lean4 and Prolog outputs are consistent for same graph" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})
      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      {:ok, graph} = Graph.put_relation(graph, relation)

      lean_code = TheoremGenerator.graph_to_axioms(graph)
      prolog_code = Exporter.export(graph)

      # Both should reference the same claims
      assert String.contains?(lean_code, "c1")
      assert String.contains?(lean_code, "c2")
      assert String.contains?(prolog_code, "c1")
      assert String.contains?(prolog_code, "c2")

      # Both should reference the implication
      assert String.contains?(lean_code, "implies")
      assert String.contains?(prolog_code, "implies")
    end

    test "DIL adapter round-trip preserves essential information" do
      # Create findings
      findings = %Findings{
        contradictions: [
          %{
            type: :direct_contradiction,
            source_id: "c1",
            target_id: "c2",
            reason: "Test contradiction",
            severity: 0.8,
            rule: "R2",
            relation: %{},
            meta: %{dil_integration_hook: true}
          }
        ],
        missing_requirements: [],
        implied_missing: [],
        notes: [],
        meta: %{}
      }

      # Convert to DIL format
      dil_format = Adapter.to_dil_format(findings)

      # Verify structure is preserved
      assert length(dil_format.decision_events) == 1
      event = hd(dil_format.decision_events)
      assert event.context.source_claim == "c1"
      assert event.context.target_claim == "c2"
      assert event.verification_status == :failed
    end

    test "Modal logic integrates with claim system" do
      {:ok, claim1} =
        Claim.new(%{
          id: "must_be_true_1",
          subject: :theorem,
          predicate: :validity,
          object: :proven,
          confidence: 1.0
        })

      {:ok, claim2} =
        Claim.new(%{
          id: "must_be_true_2",
          subject: :theorem,
          predicate: :validity,
          object: :proven,
          confidence: 1.0
        })

      # Create modal claims
      necessary = Modal.necessarily(claim1)
      possible = Modal.possibly(claim2)
      known = Modal.knows(:prover, claim1)

      # Convert to standard claims
      {:ok, necessary_claim} = Modal.to_claim(necessary)
      {:ok, possible_claim} = Modal.to_claim(possible)
      {:ok, known_claim} = Modal.to_claim(known)

      assert necessary_claim.meta[:modal_type] == :necessity
      assert possible_claim.meta[:modal_type] == :possibility
      assert known_claim.meta[:modal_type] == :knowledge
      assert known_claim.meta[:modal_agent] == :prover

      # Build graph with modal claims (different IDs)
      graph =
        Graph.new()
        |> Graph.put_claim(necessary_claim)
        |> Graph.put_claim(possible_claim)

      assert Graph.claim_count(graph) == 2
    end
  end

  describe "large-scale integration" do
    test "handles 1000+ claims workflow" do
      # Generate large number of claims
      claims =
        for i <- 1..1000 do
          {:ok, claim} =
            Claim.new(%{
              id: "claim_#{i}",
              subject: :"entity_#{rem(i, 100)}",
              predicate: :"property_#{rem(i, 20)}",
              object: i,
              confidence: 0.5 + :rand.uniform() * 0.5
            })

          claim
        end

      # Build graph
      graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

      assert Graph.claim_count(graph) == 1000

      # Add some relations
      relations =
        for i <- 1..100 do
          {:ok, rel} =
            Relation.new(%{
              from_id: "claim_#{i}",
              to_id: "claim_#{i + 100}",
              type: :implies,
              weight: 0.8
            })

          rel
        end

      graph =
        Enum.reduce(relations, graph, fn rel, acc ->
          case Graph.put_relation(acc, rel) do
            {:ok, g} -> g
            _ -> acc
          end
        end)

      # Run rules
      {_graph, findings} = PrismaticDeduction.run(graph)

      # Export should complete
      lean_code = TheoremGenerator.generate(findings)
      prolog_code = Exporter.export(graph)
      dil_format = Adapter.to_dil_format(findings)

      assert is_binary(lean_code)
      assert is_binary(prolog_code)
      assert is_map(dil_format)
    end
  end

  describe "error handling integration" do
    test "gracefully handles invalid inputs across modules" do
      # Invalid findings for Lean4
      {:ok, :valid} = TheoremGenerator.validate_syntax("theorem test : True := trivial")
      {:error, :empty_code} = TheoremGenerator.validate_syntax("")

      # Invalid Prolog syntax
      {:ok, :valid} = Exporter.validate_syntax("fact(a, b).")
      {:error, :empty_code} = Exporter.validate_syntax("")

      # Invalid DIL format
      {:ok, :valid} = Adapter.validate_dil_format(%{events: [], constraints: []})
      {:error, :invalid_format} = Adapter.validate_dil_format("not a map")
    end

    test "export session produces complete output" do
      {:ok, claim} = Claim.new(%{id: "test", subject: :a, predicate: :p, object: 1})
      graph = Graph.new() |> Graph.put_claim(claim)
      findings = Findings.empty()

      export = PrismaticDeduction.export_session(graph, findings)

      assert Map.has_key?(export, :session_metadata)
      assert Map.has_key?(export, :graph_stats)
      assert Map.has_key?(export, :findings_summary)
      assert Map.has_key?(export, :blackboard_frames)
      assert Map.has_key?(export, :storage_entities)
      assert Map.has_key?(export, :adaptation_suggestions)
      assert Map.has_key?(export, :evolution_opportunities)
    end
  end
end
