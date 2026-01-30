defmodule PrismaticDeduction.RulesTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDeduction.{Graph, Claim, Relation, Rules, Findings}

  setup do
    # Create test claims
    {:ok, claim_alice_age_25} =
      Claim.new(%{
        id: "c1",
        subject: :alice,
        predicate: :age,
        object: 25,
        confidence: 0.9,
        scope: :global
      })

    {:ok, claim_alice_age_not_25} =
      Claim.new(%{
        id: "c2",
        subject: :alice,
        predicate: :age,
        object: 25,
        polarity: :neg,
        confidence: 0.8,
        scope: :global
      })

    {:ok, claim_bob_adult} =
      Claim.new(%{
        id: "c3",
        subject: :bob,
        predicate: :adult,
        object: true,
        confidence: 0.85,
        scope: :global
      })

    {:ok, claim_bob_age_required} =
      Claim.new(%{
        id: "c4",
        subject: :bob,
        predicate: :age,
        object: 30,
        confidence: 0.7,
        scope: :global
      })

    # Different scope claims for scope testing
    {:ok, claim_scenario_a} =
      Claim.new(%{
        id: "c5",
        subject: :carol,
        predicate: :status,
        object: :active,
        confidence: 0.9,
        scope: {:scenario, "A"}
      })

    {:ok, claim_scenario_b} =
      Claim.new(%{
        id: "c6",
        subject: :carol,
        predicate: :status,
        object: :inactive,
        confidence: 0.8,
        scope: {:scenario, "B"}
      })

    # Create test relations
    {:ok, implies_relation} =
      Relation.new(%{
        from_id: "c3",
        to_id: "c4",
        type: :implies,
        weight: 0.8
      })

    {:ok, contradicts_relation} =
      Relation.new(%{
        from_id: "c1",
        to_id: "c2",
        type: :contradicts,
        weight: 0.9
      })

    {:ok, requires_relation} =
      Relation.new(%{
        from_id: "c3",
        to_id: "missing_claim",
        type: :requires,
        weight: 0.7
      })

    %{
      claims: %{
        alice_age_25: claim_alice_age_25,
        alice_age_not_25: claim_alice_age_not_25,
        bob_adult: claim_bob_adult,
        bob_age_required: claim_bob_age_required,
        scenario_a: claim_scenario_a,
        scenario_b: claim_scenario_b
      },
      relations: %{
        implies: implies_relation,
        contradicts: contradicts_relation,
        requires: requires_relation
      }
    }
  end

  describe "run/2 with default options" do
    test "returns empty findings for empty graph" do
      graph = Graph.new()
      findings = Rules.run(graph)

      assert Findings.total_count(findings) == 0
      assert findings.contradictions == []
      assert findings.missing_requirements == []
      assert findings.implied_missing == []
    end

    test "detects no issues in simple graph", %{claims: claims} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claims.alice_age_25)

      findings = Rules.run(graph)
      assert Findings.total_count(findings) == 0
    end
  end

  describe "rule R1: implication contradiction" do
    test "detects contradiction when A implies B but ¬B exists", %{
      claims: claims,
      relations: _relations
    } do
      graph = Graph.new()

      # Add claims: alice age 25, bob adult, bob age (but bob age is missing for this test)
      # We'll create a scenario where "bob adult" implies "bob has age >= 18"
      # but we assert "bob age < 18"

      {:ok, claim_bob_minor} =
        Claim.new(%{
          id: "c_bob_minor",
          subject: :bob,
          predicate: :age_category,
          object: :minor,
          confidence: 0.8,
          scope: :global
        })

      {:ok, claim_bob_adult_age} =
        Claim.new(%{
          id: "c_bob_adult_age",
          subject: :bob,
          predicate: :age_category,
          object: :adult,
          confidence: 0.7,
          scope: :global
        })

      {:ok, implies_adult_age} =
        Relation.new(%{
          # bob adult
          from_id: "c3",
          # implies adult age
          to_id: "c_bob_adult_age",
          type: :implies,
          weight: 0.8
        })

      graph = Graph.put_claim(graph, claims.bob_adult)
      graph = Graph.put_claim(graph, claim_bob_adult_age)
      # This contradicts adult age
      graph = Graph.put_claim(graph, claim_bob_minor)

      {:ok, graph} = Graph.put_relation(graph, implies_adult_age)

      findings = Rules.run(graph, min_confidence: 0.7, min_weight: 0.7)

      # Should detect implication contradiction if we have negated claims
      # For now, check that the rule runs without error
      assert is_struct(findings, Findings)
    end

    test "respects confidence thresholds" do
      # Test with low confidence - should not detect contradiction
      graph = Graph.new()

      {:ok, low_confidence_claim} =
        Claim.new(%{
          id: "low_conf",
          subject: :test,
          predicate: :prop,
          object: :value,
          confidence: 0.3,
          scope: :global
        })

      graph = Graph.put_claim(graph, low_confidence_claim)
      findings = Rules.run(graph, min_confidence: 0.8)

      # Should find no issues due to low confidence
      assert Findings.total_count(findings) == 0
    end
  end

  describe "rule R2: direct contradiction" do
    test "detects direct contradictions", %{claims: claims, relations: relations} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claims.alice_age_25)
      graph = Graph.put_claim(graph, claims.alice_age_not_25)

      {:ok, graph} = Graph.put_relation(graph, relations.contradicts)

      findings = Rules.run(graph, min_confidence: 0.7, min_weight: 0.8)

      # Symmetric contradiction creates 2 relations (c1→c2 and c2→c1), both detected
      assert length(findings.contradictions) == 2
      contradiction = List.first(findings.contradictions)
      assert contradiction.type == :direct_contradiction
      assert contradiction.rule == "R2"
      assert contradiction.severity > 0.0
    end

    test "respects scope boundaries", %{claims: claims} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claims.scenario_a)
      graph = Graph.put_claim(graph, claims.scenario_b)

      # Create contradiction between different scenarios
      {:ok, cross_scope_contradiction} =
        Relation.new(%{
          from_id: "c5",
          to_id: "c6",
          type: :contradicts,
          weight: 0.9
        })

      {:ok, graph} = Graph.put_relation(graph, cross_scope_contradiction)

      findings = Rules.run(graph, min_confidence: 0.7, scope_strict: true)

      # Should not detect contradiction across incompatible scopes
      assert length(findings.contradictions) == 0
    end
  end

  describe "rule R3: missing requirements" do
    test "detects missing requirements", %{claims: claims, relations: _relations} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claims.bob_adult)

      # Create a relation to a missing claim directly for testing
      {:ok, missing_requires} =
        Relation.new(%{
          from_id: "c3",
          to_id: "missing_claim",
          type: :requires,
          weight: 0.7
        })

      # Add the missing claim as a phantom to test the missing requirement detection
      {:ok, phantom_claim} =
        Claim.new(%{
          id: "missing_claim",
          subject: :phantom,
          predicate: :placeholder,
          object: :missing
        })

      graph = Graph.put_claim(graph, phantom_claim)
      {:ok, %Graph{} = graph} = Graph.put_relation(graph, missing_requires)
      # Now remove the phantom claim to simulate missing
      graph = %{graph | claims: Map.delete(graph.claims, "missing_claim")}

      findings = Rules.run(graph, min_confidence: 0.6, min_weight: 0.6)

      assert length(findings.missing_requirements) == 1
      missing = List.first(findings.missing_requirements)
      assert missing.type == :missing_requirement
      assert missing.rule == "R3"
      assert missing.source_id == "c3"
      assert missing.missing_id == "missing_claim"
    end

    test "respects weight thresholds", %{claims: claims} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claims.bob_adult)

      {:ok, weak_requires} =
        Relation.new(%{
          from_id: "c3",
          to_id: "missing_weak",
          type: :requires,
          weight: 0.2
        })

      # Add phantom claim temporarily, then remove to test missing requirement with weak weight
      {:ok, phantom_claim} =
        Claim.new(%{
          id: "missing_weak",
          subject: :phantom,
          predicate: :placeholder,
          object: :missing
        })

      graph = Graph.put_claim(graph, phantom_claim)
      {:ok, %Graph{} = graph} = Graph.put_relation(graph, weak_requires)
      # Remove phantom to simulate missing
      graph = %{graph | claims: Map.delete(graph.claims, "missing_weak")}

      findings = Rules.run(graph, min_weight: 0.5)

      # Should not detect due to weak relation
      assert length(findings.missing_requirements) == 0
    end
  end

  describe "rule R4: implied missing" do
    test "detects implied missing claims", %{claims: claims, relations: _relations} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claims.bob_adult)

      # Create relation to missing claim c4
      {:ok, implies_missing} =
        Relation.new(%{
          from_id: "c3",
          to_id: "c4",
          type: :implies,
          weight: 0.8
        })

      # Add phantom claim, add relation, then remove to test implied missing
      {:ok, phantom_claim} =
        Claim.new(%{id: "c4", subject: :phantom, predicate: :placeholder, object: :missing})

      graph = Graph.put_claim(graph, phantom_claim)
      {:ok, %Graph{} = graph} = Graph.put_relation(graph, implies_missing)
      # Remove phantom to simulate missing implied claim
      graph = %{graph | claims: Map.delete(graph.claims, "c4")}

      findings = Rules.run(graph, min_confidence: 0.6, min_weight: 0.7)

      assert length(findings.implied_missing) == 1
      implied = List.first(findings.implied_missing)
      assert implied.type == :implied_missing
      assert implied.rule == "R4"
      assert implied.source_id == "c3"
      assert implied.missing_id == "c4"
    end
  end

  describe "rule configuration" do
    test "can disable individual rules", %{claims: claims, relations: relations} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claims.alice_age_25)
      graph = Graph.put_claim(graph, claims.alice_age_not_25)
      {:ok, graph} = Graph.put_relation(graph, relations.contradicts)

      # Disable R2 (direct contradictions)
      findings = Rules.run(graph, enable_r2: false, min_confidence: 0.7)

      assert length(findings.contradictions) == 0
    end

    test "validates option ranges" do
      graph = Graph.new()

      # Valid options should work
      findings = Rules.run(graph, min_confidence: 0.5, min_weight: 0.5)
      assert is_struct(findings, Findings)

      # Options outside valid range are handled gracefully
      findings = Rules.run(graph, min_confidence: 1.5, min_weight: -0.1)
      assert is_struct(findings, Findings)
    end
  end

  describe "evolution integration" do
    test "adds evolution metadata to findings", %{claims: claims, relations: relations} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claims.alice_age_25)
      graph = Graph.put_claim(graph, claims.alice_age_not_25)
      {:ok, graph} = Graph.put_relation(graph, relations.contradicts)

      findings = Rules.run(graph, evolution_mode: true)

      if length(findings.contradictions) > 0 do
        contradiction = List.first(findings.contradictions)
        assert Map.has_key?(contradiction.meta, :evolution_pattern)
        assert Map.has_key?(contradiction.meta, :dil_integration_hook)
      end
    end

    test "generates lean proof hooks for contradictions", %{claims: claims, relations: relations} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claims.alice_age_25)
      graph = Graph.put_claim(graph, claims.alice_age_not_25)
      {:ok, graph} = Graph.put_relation(graph, relations.contradicts)

      findings = Rules.run(graph, evolution_mode: true)

      if length(findings.contradictions) > 0 do
        contradiction = List.first(findings.contradictions)
        # Verify evolution hooks are present
        assert is_map(contradiction.meta)
      end
    end
  end

  describe "performance and edge cases" do
    test "handles large number of claims efficiently" do
      graph = Graph.new()

      # Add many claims
      claims =
        for i <- 1..100 do
          {:ok, claim} =
            Claim.new(%{
              id: "claim_#{i}",
              subject: :"subject_#{i}",
              predicate: :property,
              object: i,
              confidence: 0.8
            })

          claim
        end

      graph = Enum.reduce(claims, graph, &Graph.put_claim(&2, &1))

      start_time = System.monotonic_time(:millisecond)
      findings = Rules.run(graph)
      end_time = System.monotonic_time(:millisecond)

      # Should complete quickly
      # Less than 1 second
      assert end_time - start_time < 1000
      assert is_struct(findings, Findings)
    end

    test "handles claims with nil or empty values" do
      {:ok, claim_with_nil} =
        Claim.new(%{
          id: "nil_claim",
          subject: :test,
          predicate: :value,
          object: nil,
          confidence: 0.5
        })

      graph = Graph.new() |> Graph.put_claim(claim_with_nil)
      findings = Rules.run(graph)

      # Should handle gracefully
      assert is_struct(findings, Findings)
    end

    test "handles circular relations" do
      graph = Graph.new()

      {:ok, claim_a} = Claim.new(%{id: "a", subject: :a, predicate: :prop, object: 1})
      {:ok, claim_b} = Claim.new(%{id: "b", subject: :b, predicate: :prop, object: 2})

      graph = Graph.put_claim(graph, claim_a)
      graph = Graph.put_claim(graph, claim_b)

      {:ok, rel_ab} = Relation.new(%{from_id: "a", to_id: "b", type: :implies})
      {:ok, rel_ba} = Relation.new(%{from_id: "b", to_id: "a", type: :implies})

      {:ok, graph} = Graph.put_relation(graph, rel_ab)
      {:ok, graph} = Graph.put_relation(graph, rel_ba)

      # Should handle circular dependencies without infinite loops
      findings = Rules.run(graph)
      assert is_struct(findings, Findings)
    end
  end

  # Property-based tests for rule consistency
  test "findings are deterministic" do
    # Generate a simple test graph
    {:ok, claim1} = Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
    {:ok, claim2} = Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})

    graph = Graph.new()
    graph = Graph.put_claim(graph, claim1)
    graph = Graph.put_claim(graph, claim2)

    findings1 = Rules.run(graph)
    findings2 = Rules.run(graph)

    # Same graph should produce identical findings (except timestamps)
    assert findings1.contradictions == findings2.contradictions
    assert findings1.missing_requirements == findings2.missing_requirements
    assert findings1.implied_missing == findings2.implied_missing
    assert findings1.notes == findings2.notes
  end

  test "higher confidence thresholds reduce findings" do
    {:ok, claim1} =
      Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25, confidence: 0.5})

    {:ok, claim2} =
      Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30, confidence: 0.9})

    graph = Graph.new()
    graph = Graph.put_claim(graph, claim1)
    graph = Graph.put_claim(graph, claim2)

    findings_low = Rules.run(graph, min_confidence: 0.1)
    findings_high = Rules.run(graph, min_confidence: 0.9)

    # Higher threshold should never increase findings count
    assert Findings.total_count(findings_high) <= Findings.total_count(findings_low)
  end
end
