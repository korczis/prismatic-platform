defmodule Prismatic.Investigations.ArtifactFlow do
  @moduledoc """
  Manages IRResult artifact routing between dependent agents in DAG execution.

  Handles artifact dependencies, pipeline state tracking, and validation of
  data flow between agents in the epistemic investigation pipeline.

  ## Features

  - **Artifact Routing**: Route IRResult outputs from producer to consumer agents
  - **Dependency Resolution**: Track and validate artifact dependencies
  - **Pipeline Validation**: Ensure all required artifacts present for next phase
  - **MCP Coordination**: Real-time artifact flow monitoring via MCP blackboard
  - **Provenance Tracking**: Full lineage tracking for epistemic reasoning

  ## Integration

  Works with DAGExecutor to:
  1. Detect node completion events
  2. Extract IRResult artifacts from completed nodes
  3. Route artifacts to dependent downstream nodes
  4. Validate pipeline readiness for phase transitions

  ## Usage

      # Initialize artifact flow for run
      {:ok, flow_state} = ArtifactFlow.init_flow(run_id, execution_plan)

      # Route artifact after node completion
      {:ok, updated_flow} = ArtifactFlow.route_artifact(
        flow_state,
        "osint_collection_node",
        ir_result
      )

      # Check if dependencies satisfied
      {:ok, :ready} = ArtifactFlow.validate_dependencies(
        flow_state,
        "ir_analysis_node"
      )

      # Get artifact lineage
      lineage = ArtifactFlow.get_artifact_lineage(flow_state, artifact_id)
  """

  require Logger

  alias Prismatic.Investigations.IRResult
  alias Prismatic.Investigations.DAGExecutor

  @type run_id :: Ecto.UUID.t()
  @type node_id :: String.t()
  @type artifact_id :: String.t()
  @type flow_state :: %{
          run_id: run_id(),
          artifact_graph: %{artifact_id() => artifact_metadata()},
          node_artifacts: %{node_id() => [artifact_id()]},
          dependency_map: %{node_id() => [node_id()]},
          satisfied_nodes: MapSet.t(node_id()),
          pending_nodes: MapSet.t(node_id()),
          artifact_count: non_neg_integer(),
          validation_errors: [validation_error()]
        }
  @type artifact_metadata :: %{
          artifact_id: artifact_id(),
          producer_node: node_id(),
          consumer_nodes: [node_id()],
          ir_result_id: Ecto.UUID.t(),
          artifact_type: atom(),
          confidence: float(),
          timestamp: DateTime.t()
        }
  @type validation_error :: %{
          node_id: node_id(),
          missing_dependencies: [node_id()],
          message: String.t()
        }

  ## Client API

  @doc """
  Initialize artifact flow state for epistemic run.

  Creates artifact routing graph from DAG execution plan, establishing
  dependency relationships between nodes and expected artifact flows.

  ## Examples

      iex> plan = DAGExecutor.create_execution_plan(ir_case)
      iex> {:ok, flow} = ArtifactFlow.init_flow(run_id, plan)
      iex> flow.artifact_count
      0
  """
  @spec init_flow(run_id(), map()) :: {:ok, flow_state()}
  def init_flow(run_id, execution_plan) do
    Logger.info("Initializing artifact flow for run: #{run_id}")

    flow_state = %{
      run_id: run_id,
      artifact_graph: %{},
      node_artifacts: %{},
      dependency_map: execution_plan.dependency_map,
      satisfied_nodes: MapSet.new(),
      pending_nodes: MapSet.new(execution_plan.execution_order),
      artifact_count: 0,
      validation_errors: []
    }

    {:ok, flow_state}
  end

  @doc """
  Route artifact from producer node to consumer nodes.

  Records artifact in flow graph, establishes lineage, and checks
  if downstream dependencies are now satisfied.

  ## Examples

      iex> ir_result = %IRResult{id: "uuid", agent_id: "osint-1", ...}
      iex> {:ok, flow} = ArtifactFlow.route_artifact(flow_state, "node-1", ir_result)
      iex> flow.artifact_count
      1
  """
  @spec route_artifact(flow_state(), node_id(), struct()) ::
          {:ok, flow_state()} | {:error, term()}
  def route_artifact(flow_state, producer_node, %IRResult{} = ir_result) do
    Logger.debug("Routing artifact from node #{producer_node}: #{ir_result.id}")

    artifact_id = ir_result.id

    # Create artifact metadata
    artifact_metadata = %{
      artifact_id: artifact_id,
      producer_node: producer_node,
      consumer_nodes: find_consumer_nodes(flow_state, producer_node),
      ir_result_id: ir_result.id,
      artifact_type: ir_result.artifact_type,
      confidence: ir_result.confidence,
      timestamp: ir_result.timestamp || DateTime.utc_now()
    }

    # Update flow state
    updated_state =
      flow_state
      |> put_in([:artifact_graph, artifact_id], artifact_metadata)
      |> update_node_artifacts(producer_node, artifact_id)
      |> increment_artifact_count()
      |> check_downstream_satisfaction(producer_node)

    Logger.info(
      "Artifact routed: #{artifact_id} from #{producer_node} to #{length(artifact_metadata.consumer_nodes)} consumers"
    )

    {:ok, updated_state}
  end

  @doc """
  Validate if node dependencies are satisfied.

  Checks that all upstream nodes have completed and produced
  required artifacts before allowing node execution.

  ## Examples

      iex> ArtifactFlow.validate_dependencies(flow_state, "ir_analysis_node")
      {:ok, :ready}

      iex> ArtifactFlow.validate_dependencies(flow_state, "node_with_missing_deps")
      {:error, :dependencies_not_satisfied, ["missing_node_1", "missing_node_2"]}
  """
  @spec validate_dependencies(flow_state(), node_id()) ::
          {:ok, :ready} | {:error, :dependencies_not_satisfied, [node_id()]}
  def validate_dependencies(flow_state, node_id) do
    dependencies = Map.get(flow_state.dependency_map, node_id, [])

    missing_deps =
      Enum.reject(dependencies, fn dep_node ->
        MapSet.member?(flow_state.satisfied_nodes, dep_node)
      end)

    if Enum.empty?(missing_deps) do
      {:ok, :ready}
    else
      Logger.warning(
        "Node #{node_id} dependencies not satisfied. Missing: #{inspect(missing_deps)}"
      )

      {:error, :dependencies_not_satisfied, missing_deps}
    end
  end

  @doc """
  Track overall pipeline state and readiness for phase transitions.

  Analyzes artifact flow to determine if pipeline is ready to
  transition to next phase (e.g., OSINT collection → IR analysis).

  ## Examples

      iex> {:ok, pipeline_state} = ArtifactFlow.track_pipeline_state(flow_state)
      iex> pipeline_state
      %{
        total_nodes: 10,
        satisfied_nodes: 7,
        pending_nodes: 3,
        completion_pct: 70.0,
        ready_for_next_phase: false,
        artifacts_collected: 15
      }
  """
  @spec track_pipeline_state(flow_state()) :: {:ok, map()}
  def track_pipeline_state(flow_state) do
    total_nodes = MapSet.size(flow_state.pending_nodes) + MapSet.size(flow_state.satisfied_nodes)
    satisfied_count = MapSet.size(flow_state.satisfied_nodes)
    pending_count = MapSet.size(flow_state.pending_nodes)

    completion_pct =
      if total_nodes > 0 do
        Float.round(satisfied_count * 100.0 / total_nodes, 2)
      else
        0.0
      end

    # Check if all nodes satisfied (ready for next phase)
    ready_for_next_phase = pending_count == 0

    pipeline_state = %{
      total_nodes: total_nodes,
      satisfied_nodes: satisfied_count,
      pending_nodes: pending_count,
      completion_pct: completion_pct,
      ready_for_next_phase: ready_for_next_phase,
      artifacts_collected: flow_state.artifact_count,
      validation_errors: flow_state.validation_errors
    }

    Logger.debug("Pipeline state: #{inspect(pipeline_state)}")

    {:ok, pipeline_state}
  end

  @doc """
  Get full artifact lineage for provenance tracking.

  Returns complete chain of artifact dependencies from source
  nodes through all transformations to final report synthesis.

  ## Examples

      iex> lineage = ArtifactFlow.get_artifact_lineage(flow_state, artifact_id)
      iex> lineage
      %{
        artifact_id: "uuid",
        producer_node: "osint_node",
        producer_agent: "email-intelligence-specialist",
        consumer_nodes: ["risk_analysis_node"],
        dependencies: [],
        depth: 0,
        provenance_chain: []
      }
  """
  @spec get_artifact_lineage(flow_state(), artifact_id()) :: map() | nil
  def get_artifact_lineage(flow_state, artifact_id) do
    case Map.get(flow_state.artifact_graph, artifact_id) do
      nil ->
        nil

      artifact_metadata ->
        # Build provenance chain by recursively traversing dependencies
        producer_deps = get_producer_dependencies(flow_state, artifact_metadata.producer_node)

        provenance_chain = build_provenance_chain(flow_state, producer_deps)

        %{
          artifact_id: artifact_id,
          producer_node: artifact_metadata.producer_node,
          consumer_nodes: artifact_metadata.consumer_nodes,
          artifact_type: artifact_metadata.artifact_type,
          confidence: artifact_metadata.confidence,
          timestamp: artifact_metadata.timestamp,
          dependencies: producer_deps,
          depth: length(provenance_chain),
          provenance_chain: provenance_chain
        }
    end
  end

  @doc """
  Mark node as satisfied (all artifacts produced).

  Updates flow state to indicate node has completed artifact production
  and checks if downstream nodes are now ready for execution.

  ## Examples

      iex> {:ok, flow} = ArtifactFlow.mark_node_satisfied(flow_state, "osint_node")
      iex> MapSet.member?(flow.satisfied_nodes, "osint_node")
      true
  """
  @spec mark_node_satisfied(flow_state(), node_id()) :: {:ok, flow_state()}
  def mark_node_satisfied(flow_state, node_id) do
    updated_state =
      flow_state
      |> update_in([:satisfied_nodes], &MapSet.put(&1, node_id))
      |> update_in([:pending_nodes], &MapSet.delete(&1, node_id))

    Logger.info("Node marked satisfied: #{node_id}")

    {:ok, updated_state}
  end

  ## Private Functions

  # Find consumer nodes that depend on this producer
  @spec find_consumer_nodes(flow_state(), node_id()) :: [node_id()]
  defp find_consumer_nodes(flow_state, producer_node) do
    flow_state.dependency_map
    |> Enum.filter(fn {_node, deps} -> producer_node in deps end)
    |> Enum.map(fn {node, _deps} -> node end)
  end

  # Update node artifacts mapping
  @spec update_node_artifacts(flow_state(), node_id(), artifact_id()) :: flow_state()
  defp update_node_artifacts(flow_state, node_id, artifact_id) do
    update_in(flow_state, [:node_artifacts], fn node_artifacts ->
      Map.update(node_artifacts, node_id, [artifact_id], fn artifacts ->
        [artifact_id | artifacts]
      end)
    end)
  end

  # Increment artifact count
  @spec increment_artifact_count(flow_state()) :: flow_state()
  defp increment_artifact_count(flow_state) do
    update_in(flow_state, [:artifact_count], &(&1 + 1))
  end

  # Check if downstream nodes now satisfied
  @spec check_downstream_satisfaction(flow_state(), node_id()) :: flow_state()
  defp check_downstream_satisfaction(flow_state, producer_node) do
    consumers = find_consumer_nodes(flow_state, producer_node)

    # For each consumer, check if all dependencies now satisfied
    Enum.reduce(consumers, flow_state, fn consumer_node, state ->
      case validate_dependencies(state, consumer_node) do
        {:ok, :ready} ->
          # Consumer is now ready (though still pending execution)
          Logger.debug("Consumer node #{consumer_node} dependencies satisfied")
          state

        {:error, :dependencies_not_satisfied, _missing} ->
          state
      end
    end)
  end

  # Get dependencies for producer node
  @spec get_producer_dependencies(flow_state(), node_id()) :: [node_id()]
  defp get_producer_dependencies(flow_state, node_id) do
    Map.get(flow_state.dependency_map, node_id, [])
  end

  # Build provenance chain recursively
  @spec build_provenance_chain(flow_state(), [node_id()]) :: [map()]
  defp build_provenance_chain(flow_state, dependency_nodes) do
    Enum.flat_map(dependency_nodes, fn dep_node ->
      artifacts = Map.get(flow_state.node_artifacts, dep_node, [])

      artifact_entries =
        Enum.map(artifacts, fn artifact_id ->
          artifact_metadata = Map.get(flow_state.artifact_graph, artifact_id)

          %{
            node_id: dep_node,
            artifact_id: artifact_id,
            artifact_type: artifact_metadata.artifact_type,
            confidence: artifact_metadata.confidence
          }
        end)

      # Recursively get dependencies of dependencies
      sub_deps = get_producer_dependencies(flow_state, dep_node)
      sub_chain = build_provenance_chain(flow_state, sub_deps)

      artifact_entries ++ sub_chain
    end)
  end
end
