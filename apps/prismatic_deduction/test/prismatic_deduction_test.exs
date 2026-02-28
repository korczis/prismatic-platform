defmodule PrismaticDeductionTest do
  use ExUnit.Case, async: true
  doctest PrismaticDeduction

  alias PrismaticDeduction.{Graph, Claim, Relation, Findings}

  setup do
    # Create test data
    {:ok, claim1} =
      Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25, confidence: 0.9})

    {:ok, claim2} =
      Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30, confidence: 0.8})

    {:ok, claim3} =
      Claim.new(%{id: "c3", subject: :alice, predicate: :name, object: "Alice", confidence: 1.0})

    {:ok, relation1} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})
    {:ok, relation2} = Relation.new(%{from_id: "c2", to_id: "c3", type: :requires, weight: 0.6})

    %{
      claims: [claim1, claim2, claim3],
      relations: [relation1, relation2]
    }
  end

  describe "new_graph/1" do
    test "creates empty graph with default options" do
      graph = PrismaticDeduction.new_graph()

      assert Graph.claim_count(graph) == 0
      assert Graph.relation_count(graph) == 0
    end

    test "creates graph with custom options" do
      graph = PrismaticDeduction.new_graph(index: %{predicate_index: true})

      assert graph.index == %{predicate_index: true}
    end
  end

  describe "add_claim/2" do
    test "adds claim to graph", %{claims: [claim1 | _]} do
      graph = PrismaticDeduction.new_graph()
      updated_graph = PrismaticDeduction.add_claim(graph, claim1)

      assert Graph.claim_count(updated_graph) == 1
      assert Graph.has_claim?(updated_graph, "c1")
    end

    test "is idempotent", %{claims: [claim1 | _]} do
      graph = PrismaticDeduction.new_graph()
      graph1 = PrismaticDeduction.add_claim(graph, claim1)
      graph2 = PrismaticDeduction.add_claim(graph1, claim1)

      assert Graph.claim_count(graph1) == Graph.claim_count(graph2)
    end
  end

  describe "add_relation/2" do
    test "adds relation between existing claims", %{
      claims: [claim1, claim2 | _],
      relations: [relation1 | _]
    } do
      graph = PrismaticDeduction.new_graph()
      graph = PrismaticDeduction.add_claim(graph, claim1)
      graph = PrismaticDeduction.add_claim(graph, claim2)

      assert {:ok, updated_graph} = PrismaticDeduction.add_relation(graph, relation1)
      assert Graph.relation_count(updated_graph) == 1
    end

    test "fails when claims don't exist", %{relations: [relation1 | _]} do
      graph = PrismaticDeduction.new_graph()

      assert {:error, :claim_not_found} = PrismaticDeduction.add_relation(graph, relation1)
    end
  end

  describe "run/2" do
    test "runs deduction rules on graph", %{claims: [claim1 | _]} do
      graph = PrismaticDeduction.new_graph()
      graph = PrismaticDeduction.add_claim(graph, claim1)

      {result_graph, findings} = PrismaticDeduction.run(graph)

      # Graph unchanged
      assert result_graph == graph
      assert is_struct(findings, Findings)
      assert Findings.total_count(findings) >= 0
    end

    test "respects configuration options", %{claims: claims, relations: relations} do
      {:ok, graph} = PrismaticDeduction.build_graph(claims, relations)

      {_graph, findings} = PrismaticDeduction.run(graph, min_confidence: 0.95, enable_r3: false)

      assert is_struct(findings, Findings)
      # With high confidence threshold and R3 disabled, should find fewer issues
    end
  end

  describe "build_graph/3" do
    test "builds graph from claims and relations", %{claims: claims, relations: relations} do
      assert {:ok, graph} = PrismaticDeduction.build_graph(claims, relations)

      assert Graph.claim_count(graph) == 3
      assert Graph.relation_count(graph) == 2
    end

    test "fails if relation references non-existent claim" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
      {:ok, bad_relation} = Relation.new(%{from_id: "c1", to_id: "nonexistent", type: :implies})

      assert {:error, :claim_not_found} = PrismaticDeduction.build_graph([claim1], [bad_relation])
    end
  end

  describe "validate_graph/1" do
    test "validates valid graph", %{claims: claims, relations: relations} do
      {:ok, graph} = PrismaticDeduction.build_graph(claims, relations)

      assert {:ok, []} = PrismaticDeduction.validate_graph(graph)
    end

    test "detects invalid relations" do
      {:ok, claim1} = Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
      {:ok, bad_relation} = Relation.new(%{from_id: "c1", to_id: "nonexistent", type: :implies})

      graph = PrismaticDeduction.new_graph()
      graph = PrismaticDeduction.add_claim(graph, claim1)

      # Force add invalid relation (bypassing normal validation)
      graph = %{graph | edges_out: Map.put(graph.edges_out, "c1", [bad_relation])}

      assert {:error, errors} = PrismaticDeduction.validate_graph(graph)
      assert length(errors) > 0
      assert List.first(errors) =~ "non-existent claim"
    end
  end

  describe "graph_stats/1" do
    test "returns graph statistics", %{claims: claims, relations: relations} do
      {:ok, graph} = PrismaticDeduction.build_graph(claims, relations)

      stats = PrismaticDeduction.graph_stats(graph)

      assert stats.claim_count == 3
      assert stats.relation_count == 2
      assert Map.has_key?(stats, :relations_by_type)
      assert Map.has_key?(stats, :avg_claim_confidence)
      assert Map.has_key?(stats, :avg_relation_weight)

      # Check averages are reasonable
      assert stats.avg_claim_confidence > 0.0
      assert stats.avg_claim_confidence <= 1.0
      assert stats.avg_relation_weight > 0.0
      assert stats.avg_relation_weight <= 1.0
    end

    test "handles empty graph" do
      graph = PrismaticDeduction.new_graph()
      stats = PrismaticDeduction.graph_stats(graph)

      assert stats.claim_count == 0
      assert stats.relation_count == 0
      assert stats.avg_claim_confidence == 0.0
      assert stats.avg_relation_weight == 0.0
    end
  end

  describe "export_session/3" do
    test "exports complete session data", %{claims: claims, relations: relations} do
      {:ok, graph} = PrismaticDeduction.build_graph(claims, relations)
      {_graph, findings} = PrismaticDeduction.run(graph)

      export = PrismaticDeduction.export_session(graph, findings, session_id: "test_export")

      # Check all expected sections
      assert Map.has_key?(export, :session_metadata)
      assert Map.has_key?(export, :graph_stats)
      assert Map.has_key?(export, :findings_summary)
      assert Map.has_key?(export, :blackboard_frames)
      assert Map.has_key?(export, :storage_entities)
      assert Map.has_key?(export, :adaptation_suggestions)
      assert Map.has_key?(export, :evolution_opportunities)

      # Check session metadata
      assert export.session_metadata.session_id == "test_export"
      assert Map.has_key?(export.session_metadata, :timestamp)
      assert export.session_metadata.version == "1.0.0"

      # Check structure integrity
      assert is_map(export.graph_stats)
      assert is_map(export.findings_summary)
      assert is_list(export.blackboard_frames)
      assert is_list(export.storage_entities)
      assert is_list(export.adaptation_suggestions)
    end
  end

  describe "complete workflow" do
    test "end-to-end deduction analysis" do
      # 1. Create graph
      graph = PrismaticDeduction.new_graph()

      # 2. Add claims
      {:ok, claim_adult} =
        Claim.new(%{
          id: "adult_claim",
          subject: :person,
          predicate: :age_category,
          object: :adult,
          confidence: 0.9
        })

      {:ok, claim_minor} =
        Claim.new(%{
          id: "minor_claim",
          subject: :person,
          predicate: :age_category,
          object: :minor,
          confidence: 0.8
        })

      graph = PrismaticDeduction.add_claim(graph, claim_adult)
      graph = PrismaticDeduction.add_claim(graph, claim_minor)

      # 3. Add contradictory relation
      {:ok, contradiction} =
        Relation.new(%{
          from_id: "adult_claim",
          to_id: "minor_claim",
          type: :contradicts,
          weight: 1.0
        })

      {:ok, graph} = PrismaticDeduction.add_relation(graph, contradiction)

      # 4. Run analysis
      {_graph, findings} = PrismaticDeduction.run(graph, min_confidence: 0.7)

      # 5. Should detect contradiction (symmetric relation creates 2 findings)
      assert length(findings.contradictions) == 2
      contradiction_finding = List.first(findings.contradictions)
      assert contradiction_finding.type == :direct_contradiction

      # 6. Export for external systems
      export = PrismaticDeduction.export_session(graph, findings)

      # 7. Verify export structure
      assert length(export.blackboard_frames) > 0
      assert length(export.storage_entities) > 0

      # 8. Check adaptation suggestions
      suggestions = export.adaptation_suggestions

      if length(suggestions) > 0 do
        assert List.first(suggestions).type == :conflict_resolution
      end
    end
  end
end
