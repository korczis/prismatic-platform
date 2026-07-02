defmodule Prismatic.Investigations.ArtifactFlowTest do
  use ExUnit.Case, async: true
  # doctest  Prismatic.Investigations.ArtifactFlow
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.Investigations.ArtifactFlow
  alias Prismatic.Investigations.IRResult

  describe "init_flow/2" do
    test "initializes artifact flow from execution plan" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1", "node2", "node3"],
        dependency_map: %{
          "node2" => ["node1"],
          "node3" => ["node1", "node2"]
        }
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      assert flow_state.run_id == run_id
      assert flow_state.artifact_count == 0
      assert MapSet.size(flow_state.pending_nodes) == 3
      assert MapSet.size(flow_state.satisfied_nodes) == 0
      assert flow_state.dependency_map == execution_plan.dependency_map
    end
  end

  describe "route_artifact/3" do
    test "routes artifact from producer to consumers" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1", "node2"],
        dependency_map: %{"node2" => ["node1"]}
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      ir_result = %IRResult{
        id: Ecto.UUID.generate(),
        run_id: run_id,
        agent_id: "agent-1",
        artifact_type: :osint_data,
        confidence: 0.85,
        data: %{test: "data"},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, updated_flow} = ArtifactFlow.route_artifact(flow_state, "node1", ir_result)

      assert updated_flow.artifact_count == 1
      assert Map.has_key?(updated_flow.artifact_graph, ir_result.id)

      artifact_metadata = updated_flow.artifact_graph[ir_result.id]
      assert artifact_metadata.producer_node == "node1"
      assert artifact_metadata.consumer_nodes == ["node2"]
      assert artifact_metadata.confidence == 0.85
    end

    test "tracks multiple artifacts from same node" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1", "node2"],
        dependency_map: %{"node2" => ["node1"]}
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      ir_result1 = %IRResult{
        id: Ecto.UUID.generate(),
        run_id: run_id,
        agent_id: "agent-1",
        artifact_type: :osint_data,
        confidence: 0.85,
        data: %{},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      ir_result2 = %IRResult{
        id: Ecto.UUID.generate(),
        run_id: run_id,
        agent_id: "agent-1",
        artifact_type: :analysis,
        confidence: 0.75,
        data: %{},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, flow1} = ArtifactFlow.route_artifact(flow_state, "node1", ir_result1)
      {:ok, flow2} = ArtifactFlow.route_artifact(flow1, "node1", ir_result2)

      assert flow2.artifact_count == 2
      assert length(flow2.node_artifacts["node1"]) == 2
    end
  end

  describe "validate_dependencies/2" do
    test "returns :ready when all dependencies satisfied" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1", "node2"],
        dependency_map: %{"node2" => ["node1"]}
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)
      {:ok, flow_with_satisfied} = ArtifactFlow.mark_node_satisfied(flow_state, "node1")

      assert {:ok, :ready} = ArtifactFlow.validate_dependencies(flow_with_satisfied, "node2")
    end

    test "returns error when dependencies not satisfied" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1", "node2"],
        dependency_map: %{"node2" => ["node1"]}
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      assert {:error, :dependencies_not_satisfied, ["node1"]} =
               ArtifactFlow.validate_dependencies(flow_state, "node2")
    end

    test "handles multiple dependencies" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1", "node2", "node3"],
        dependency_map: %{"node3" => ["node1", "node2"]}
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      # Only node1 satisfied
      {:ok, flow1} = ArtifactFlow.mark_node_satisfied(flow_state, "node1")

      assert {:error, :dependencies_not_satisfied, ["node2"]} =
               ArtifactFlow.validate_dependencies(flow1, "node3")

      # Both dependencies satisfied
      {:ok, flow2} = ArtifactFlow.mark_node_satisfied(flow1, "node2")

      assert {:ok, :ready} = ArtifactFlow.validate_dependencies(flow2, "node3")
    end
  end

  describe "track_pipeline_state/1" do
    test "tracks pipeline completion progress" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1", "node2", "node3"],
        dependency_map: %{}
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      {:ok, pipeline_state} = ArtifactFlow.track_pipeline_state(flow_state)

      assert pipeline_state.total_nodes == 3
      assert pipeline_state.satisfied_nodes == 0
      assert pipeline_state.pending_nodes == 3
      assert pipeline_state.completion_pct == 0.0
      assert pipeline_state.ready_for_next_phase == false

      # Mark one node satisfied
      {:ok, flow1} = ArtifactFlow.mark_node_satisfied(flow_state, "node1")
      {:ok, pipeline_state1} = ArtifactFlow.track_pipeline_state(flow1)

      assert pipeline_state1.satisfied_nodes == 1
      assert pipeline_state1.pending_nodes == 2
      assert pipeline_state1.completion_pct == 33.33

      # Mark all nodes satisfied
      {:ok, flow2} = ArtifactFlow.mark_node_satisfied(flow1, "node2")
      {:ok, flow3} = ArtifactFlow.mark_node_satisfied(flow2, "node3")
      {:ok, pipeline_state3} = ArtifactFlow.track_pipeline_state(flow3)

      assert pipeline_state3.satisfied_nodes == 3
      assert pipeline_state3.pending_nodes == 0
      assert pipeline_state3.completion_pct == 100.0
      assert pipeline_state3.ready_for_next_phase == true
    end
  end

  describe "get_artifact_lineage/2" do
    test "returns artifact metadata and provenance" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1", "node2"],
        dependency_map: %{"node2" => ["node1"]}
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      ir_result = %IRResult{
        id: Ecto.UUID.generate(),
        run_id: run_id,
        agent_id: "agent-1",
        artifact_type: :osint_data,
        confidence: 0.85,
        data: %{},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, flow_with_artifact} = ArtifactFlow.route_artifact(flow_state, "node1", ir_result)

      lineage = ArtifactFlow.get_artifact_lineage(flow_with_artifact, ir_result.id)

      assert lineage.artifact_id == ir_result.id
      assert lineage.producer_node == "node1"
      assert lineage.consumer_nodes == ["node2"]
      assert lineage.artifact_type == :osint_data
      assert lineage.confidence == 0.85
      assert lineage.dependencies == []
      assert lineage.depth == 0
    end

    test "returns nil for non-existent artifact" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1"],
        dependency_map: %{}
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      lineage = ArtifactFlow.get_artifact_lineage(flow_state, "non-existent-id")

      assert lineage == nil
    end
  end

  describe "mark_node_satisfied/2" do
    test "moves node from pending to satisfied" do
      run_id = Ecto.UUID.generate()

      execution_plan = %{
        run_id: run_id,
        execution_order: ["node1"],
        dependency_map: %{}
      }

      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      assert MapSet.member?(flow_state.pending_nodes, "node1")
      refute MapSet.member?(flow_state.satisfied_nodes, "node1")

      {:ok, updated_flow} = ArtifactFlow.mark_node_satisfied(flow_state, "node1")

      refute MapSet.member?(updated_flow.pending_nodes, "node1")
      assert MapSet.member?(updated_flow.satisfied_nodes, "node1")
    end
  end
end
