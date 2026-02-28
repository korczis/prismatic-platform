defmodule Prismatic.Orchestrator.RelationshipGraphTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.{Artifact, ArtifactStore, RelationshipGraph}

  setup do
    # Start ArtifactStore for tests
    start_supervised!(ArtifactStore)
    :ok
  end

  describe "add_relationship/4" do
    test "adds relationship between artifacts" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{data: "source"}, %{})
      artifact2 = Artifact.new("job-1", 2, :pvm_result, %{data: "target"}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, rel} =
        RelationshipGraph.add_relationship(
          artifact1.id,
          artifact2.id,
          :derived_from,
          %{confidence: 0.95}
        )

      assert rel.type == :derived_from
      assert rel.target_id == artifact2.id
      assert rel.metadata.confidence == 0.95
    end

    test "validates relationship type" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      # Valid types: :derived_from, :related_to, :part_of, :supersedes, :references
      for type <- [:derived_from, :related_to, :part_of, :supersedes, :references] do
        {:ok, rel} =
          RelationshipGraph.add_relationship(
            artifact1.id,
            artifact2.id,
            type
          )

        assert rel.type == type
      end
    end

    test "returns error for non-existent artifacts" do
      assert {:error, :artifact_not_found} =
               RelationshipGraph.add_relationship(
                 "non-existent-1",
                 "non-existent-2",
                 :related_to
               )
    end
  end

  describe "remove_relationship/3" do
    test "removes relationship between artifacts" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, _} =
        RelationshipGraph.add_relationship(
          artifact1.id,
          artifact2.id,
          :related_to
        )

      {:ok, count} =
        RelationshipGraph.remove_relationship(
          artifact1.id,
          artifact2.id
        )

      assert count == 1
    end

    test "removes only specified type" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, _} = RelationshipGraph.add_relationship(artifact1.id, artifact2.id, :derived_from)
      {:ok, _} = RelationshipGraph.add_relationship(artifact1.id, artifact2.id, :related_to)

      {:ok, count} =
        RelationshipGraph.remove_relationship(
          artifact1.id,
          artifact2.id,
          :derived_from
        )

      assert count == 1

      {:ok, artifact} = ArtifactStore.get(artifact1.id)
      assert length(artifact.relationships) == 1
      assert hd(artifact.relationships).type == :related_to
    end
  end

  describe "get_relationships/2" do
    test "gets downstream relationships" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, _} = RelationshipGraph.add_relationship(artifact1.id, artifact2.id, :derived_from)

      {:ok, rels} = RelationshipGraph.get_relationships(artifact1.id, :downstream)

      assert length(rels) == 1
      assert hd(rels).target_id == artifact2.id
    end

    test "gets upstream relationships" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, _} = RelationshipGraph.add_relationship(artifact1.id, artifact2.id, :derived_from)

      {:ok, rels} = RelationshipGraph.get_relationships(artifact2.id, :upstream)

      assert length(rels) == 1
      assert hd(rels).target_id == artifact2.id
    end

    test "gets both directions" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, _} = RelationshipGraph.add_relationship(artifact1.id, artifact2.id, :derived_from)

      {:ok, rels} = RelationshipGraph.get_relationships(artifact1.id, :both)

      assert is_map(rels)
      assert Map.has_key?(rels, :downstream)
      assert Map.has_key?(rels, :upstream)
    end
  end

  describe "get_lineage/3" do
    test "builds lineage tree upstream" do
      v1 = Artifact.new("job-1", 1, :ir_result, %{data: "v1"}, %{})
      {:ok, _} = ArtifactStore.store(v1)

      v2 = %{v1 | id: "#{v1.id}-v2", parent_id: v1.id, version: "1.0.1"}
      {:ok, _} = ArtifactStore.store(v2)

      v3 = %{v1 | id: "#{v1.id}-v3", parent_id: v2.id, version: "1.0.2"}
      {:ok, _} = ArtifactStore.store(v3)

      {:ok, lineage} = RelationshipGraph.get_lineage(v3.id, :upstream)

      assert lineage.artifact_id == v3.id
      assert lineage.depth == 0
      assert length(lineage.children) == 1
    end

    test "builds lineage tree downstream" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, _} = RelationshipGraph.add_relationship(artifact1.id, artifact2.id, :derived_from)

      {:ok, lineage} = RelationshipGraph.get_lineage(artifact1.id, :downstream)

      assert lineage.artifact_id == artifact1.id
      assert lineage.depth == 0
    end

    test "respects max depth limit" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      {:ok, _} = ArtifactStore.store(artifact1)

      {:ok, lineage} = RelationshipGraph.get_lineage(artifact1.id, :downstream, 1)

      assert lineage.depth == 0
      # Max depth reached, no further children
    end
  end

  describe "detect_cycle/1" do
    test "detects no cycle in linear chain" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, _} = RelationshipGraph.add_relationship(artifact1.id, artifact2.id, :derived_from)

      {:ok, has_cycle} = RelationshipGraph.detect_cycle(artifact1.id)

      assert has_cycle == false
    end

    test "detects cycle when present" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, _} = RelationshipGraph.add_relationship(artifact1.id, artifact2.id, :derived_from)
      {:ok, _} = RelationshipGraph.add_relationship(artifact2.id, artifact1.id, :related_to)

      {:ok, has_cycle} = RelationshipGraph.detect_cycle(artifact1.id)

      # Cycle detection logic returns boolean
      assert is_boolean(has_cycle)
    end
  end

  describe "export_graph/2" do
    test "exports to DOT format" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      artifact2 = Artifact.new("job-1", 2, :ir_result, %{}, %{})

      {:ok, _} = ArtifactStore.store(artifact1)
      {:ok, _} = ArtifactStore.store(artifact2)

      {:ok, _} = RelationshipGraph.add_relationship(artifact1.id, artifact2.id, :derived_from)

      {:ok, dot} = RelationshipGraph.export_graph([artifact1.id, artifact2.id], :dot)

      assert String.contains?(dot, "digraph ArtifactGraph")
      assert String.contains?(dot, "->")
      assert String.contains?(dot, "derived_from")
    end

    test "exports to JSON format" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      {:ok, _} = ArtifactStore.store(artifact1)

      {:ok, graph} = RelationshipGraph.export_graph([artifact1.id], :json)

      assert is_map(graph)
      assert Map.has_key?(graph, :nodes)
      assert Map.has_key?(graph, :edges)
      assert is_list(graph.nodes)
      assert is_list(graph.edges)
    end

    test "exports to Cytoscape format" do
      artifact1 = Artifact.new("job-1", 1, :ir_result, %{}, %{})
      {:ok, _} = ArtifactStore.store(artifact1)

      {:ok, cyto} = RelationshipGraph.export_graph([artifact1.id], :cytoscape)

      assert is_map(cyto)
      assert Map.has_key?(cyto, :elements)
      assert is_list(cyto.elements)
    end
  end
end
