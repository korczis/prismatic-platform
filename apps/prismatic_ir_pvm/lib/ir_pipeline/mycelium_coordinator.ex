defmodule IRPipeline.MyceliumCoordinator do
  @moduledoc """
  Mycelium integration for IR Pipeline execution.

  Coordinates IR pipeline execution with mycelium network for:
  - Agent coordination via AgentSociety
  - MCP communication via MCPBridge
  - Resource optimization via ResourceOptimizer
  - Emergent pattern detection via Emergence
  - Signal propagation via Signals

  ## Integration Points

  ```
  IR Pipeline                    Mycelium Network
  ============                   ================
  HIR (Intent)       →          investigation_init signal
  MIR (Operations)   →          agent_required signals
  LIR (Execution)    ↔          AgentSociety coordination
  PVM (Runtime)      →          data_discovered signals
  Results            →          investigation_complete signal
  ```

  ## Usage

  ```elixir
  # Initialize coordination for investigation
  {:ok, coord_id} = MyceliumCoordinator.init_investigation(hir_workflow)

  # Allocate agents for MIR operations
  {:ok, agents} = MyceliumCoordinator.allocate_agents(mir_plan, coord_id)

  # Track execution progress
  MyceliumCoordinator.track_execution(lir_case, pvm_results, coord_id)

  # Complete investigation
  MyceliumCoordinator.complete_investigation(results, coord_id)
  ```

  ## Signals Emitted

  - `investigation_init` - When HIR workflow is created
  - `agent_required` - When MIR operations need agent allocation
  - `data_discovered` - When LIR nodes produce outputs
  - `correlation_found` - When patterns are detected
  - `investigation_complete` - When execution finishes
  """

  require Logger

  alias Prismatic.Mycelium.AgentSociety
  alias Prismatic.Mycelium.MCPBridge
  alias Prismatic.Mycelium.ResourceOptimizer
  alias Prismatic.Mycelium.Signals
  alias Prismatic.Mycelium.Emergence

  @doc """
  Initializes mycelium coordination for an investigation.

  Creates investigation context and emits `investigation_init` signal.

  Returns `{:ok, coordination_id}` or `{:error, reason}`.
  """
  @spec init_investigation(HIR.Workflow.t()) :: {:ok, String.t()} | {:error, String.t()}
  def init_investigation(%HIR.Workflow{} = hir) do
    coordination_id = generate_coordination_id()

    Logger.info("Initializing mycelium coordination: #{coordination_id} for HIR #{hir.id}")

    # Create investigation context
    investigation_context = %{
      coordination_id: coordination_id,
      hir_id: hir.id,
      goal: hir.goal,
      strategy: hir.strategy,
      started_at: DateTime.utc_now(),
      status: :initializing
    }

    # Emit investigation_init signal
    signal = %Signals.Signal{
      id: "sig_init_#{coordination_id}",
      type: :investigation_init,
      source: :ir_pipeline,
      target: :mycelium_network,
      payload: %{
        hir_id: hir.id,
        goal: hir.goal,
        strategy: hir.strategy,
        input_count: length(hir.inputs),
        output_count: length(hir.outputs),
        constraints: hir.constraints
      },
      metadata: %{
        coordination_id: coordination_id,
        timestamp: DateTime.utc_now()
      }
    }

    case Signals.emit(signal) do
      :ok ->
        # Store context in ETS for later retrieval
        store_investigation_context(coordination_id, investigation_context)

        # Notify MCP via MCPBridge
        notify_mcp_investigation_start(coordination_id, hir)

        Logger.info("Mycelium coordination initialized: #{coordination_id}")
        {:ok, coordination_id}

      {:error, reason} ->
        Logger.error("Failed to initialize mycelium coordination: #{inspect(reason)}")
        {:error, "Signal emission failed: #{inspect(reason)}"}
    end
  end

  @doc """
  Allocates agents for MIR operations.

  Uses AgentSociety for intelligent agent selection based on:
  - Operation capabilities required
  - Agent availability and health
  - Load balancing across agent pool

  Returns `{:ok, agent_allocations}` where each allocation maps operation_id → agent_id.
  """
  @spec allocate_agents(MIR.Plan.t(), String.t()) ::
          {:ok, %{String.t() => String.t()}} | {:error, String.t()}
  def allocate_agents(%MIR.Plan{} = mir, coordination_id) do
    Logger.info("Allocating agents for MIR #{mir.id} (coord: #{coordination_id})")

    # Extract capability requirements from operations
    agent_requirements =
      Enum.map(mir.operations, fn op ->
        %{
          operation_id: op.id,
          capabilities: extract_capabilities(op),
          estimated_duration_ms: op.time_estimate_ms,
          priority: infer_priority(op)
        }
      end)

    # Request agents from AgentSociety
    allocations =
      Enum.reduce(agent_requirements, %{}, fn req, acc ->
        case AgentSociety.claim_agent(req.capabilities, coordination_id) do
          {:ok, agent_id} ->
            Logger.debug("Allocated agent #{agent_id} for operation #{req.operation_id}")

            # Emit agent_required signal
            emit_agent_required_signal(coordination_id, req, agent_id)

            Map.put(acc, req.operation_id, agent_id)

          {:error, :no_available_agent} ->
            Logger.warn("No agent available for operation #{req.operation_id}, will retry")
            acc

          {:error, reason} ->
            Logger.error("Agent allocation failed for #{req.operation_id}: #{inspect(reason)}")
            acc
        end
      end)

    if map_size(allocations) > 0 do
      Logger.info("Allocated #{map_size(allocations)} agents for #{length(mir.operations)} operations")
      {:ok, allocations}
    else
      {:error, "No agents could be allocated"}
    end
  end

  @doc """
  Tracks LIR execution and emits data discovery signals.

  Called during PVM execution as nodes complete.
  """
  @spec track_execution(LIR.Case.t(), map(), String.t()) :: :ok
  def track_execution(%LIR.Case{} = lir, results, coordination_id) do
    Logger.debug("Tracking execution for LIR #{lir.id} (coord: #{coordination_id})")

    # Emit data_discovered signals for each completed node
    Enum.each(results, fn {node_id, data} ->
      emit_data_discovered_signal(coordination_id, lir, node_id, data)
    end)

    # Check for emergent patterns
    check_emergent_patterns(coordination_id, lir, results)

    # Update resource optimizer
    update_resource_metrics(coordination_id, lir, results)

    :ok
  end

  @doc """
  Completes investigation and releases resources.

  Emits `investigation_complete` signal and releases all claimed agents.
  """
  @spec complete_investigation(map(), String.t()) :: :ok
  def complete_investigation(results, coordination_id) do
    Logger.info("Completing investigation: #{coordination_id}")

    # Emit investigation_complete signal
    signal = %Signals.Signal{
      id: "sig_complete_#{coordination_id}",
      type: :investigation_complete,
      source: :ir_pipeline,
      target: :mycelium_network,
      payload: %{
        coordination_id: coordination_id,
        result_count: map_size(results),
        completed_at: DateTime.utc_now()
      },
      metadata: %{
        coordination_id: coordination_id,
        timestamp: DateTime.utc_now()
      }
    }

    Signals.emit(signal)

    # Release all agents claimed by this investigation
    release_investigation_agents(coordination_id)

    # Notify MCP of completion
    notify_mcp_investigation_complete(coordination_id, results)

    # Clean up investigation context
    cleanup_investigation_context(coordination_id)

    Logger.info("Investigation completed: #{coordination_id}")
    :ok
  end

  @doc """
  Gets current resource allocation for investigation.
  """
  @spec get_resource_allocation(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_resource_allocation(coordination_id) do
    case ResourceOptimizer.get_investigation_resources(coordination_id) do
      {:ok, resources} -> {:ok, resources}
      _ -> {:error, :not_found}
    end
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp generate_coordination_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "coord_#{timestamp}_#{random}"
  end

  defp extract_capabilities(%{type: :osint_check, op: op}) do
    # Map operation to required agent capabilities
    case op do
      :check_email_breaches -> ["osint", "breach_intelligence"]
      :check_email_reputation -> ["osint", "reputation_intelligence"]
      :whois_domain -> ["osint", "domain_intelligence"]
      :find_social_profiles -> ["osint", "social_intelligence"]
      :search_person -> ["osint", "person_intelligence"]
      :search_public_records -> ["osint", "public_records"]
      _ -> ["osint", "general"]
    end
  end

  defp extract_capabilities(%{type: :analysis}) do
    ["analysis", "correlation"]
  end

  defp extract_capabilities(%{type: :synthesis}) do
    ["synthesis", "reporting"]
  end

  defp extract_capabilities(_), do: ["general"]

  defp infer_priority(%{cost_estimate: cost}) when cost > 1.0, do: :high
  defp infer_priority(%{time_estimate_ms: time}) when time > 10_000, do: :high
  defp infer_priority(_), do: :medium

  defp emit_agent_required_signal(coordination_id, requirement, agent_id) do
    signal = %Signals.Signal{
      id: "sig_agent_#{requirement.operation_id}",
      type: :agent_required,
      source: :ir_pipeline,
      target: :agent_society,
      payload: %{
        operation_id: requirement.operation_id,
        agent_id: agent_id,
        capabilities: requirement.capabilities,
        estimated_duration_ms: requirement.estimated_duration_ms
      },
      metadata: %{
        coordination_id: coordination_id,
        timestamp: DateTime.utc_now()
      }
    }

    Signals.emit(signal)
  end

  defp emit_data_discovered_signal(coordination_id, lir, node_id, data) do
    signal = %Signals.Signal{
      id: "sig_data_#{node_id}",
      type: :data_discovered,
      source: :ir_pipeline,
      target: :mycelium_network,
      payload: %{
        lir_id: lir.id,
        node_id: node_id,
        data_type: infer_data_type(data),
        data_size: estimate_data_size(data)
      },
      metadata: %{
        coordination_id: coordination_id,
        timestamp: DateTime.utc_now()
      }
    }

    Signals.emit(signal)
  end

  defp check_emergent_patterns(coordination_id, _lir, results) do
    # Use Emergence module to detect patterns
    pattern_data = %{
      coordination_id: coordination_id,
      node_count: map_size(results),
      timestamp: DateTime.utc_now()
    }

    Emergence.detect_patterns(:investigation_workflow, pattern_data)
  end

  defp update_resource_metrics(coordination_id, lir, results) do
    metrics = %{
      node_count: length(lir.nodes),
      completed_nodes: map_size(results),
      timestamp: DateTime.utc_now()
    }

    ResourceOptimizer.update_investigation_metrics(coordination_id, metrics)
  end

  defp release_investigation_agents(coordination_id) do
    # Release all agents claimed by this coordination_id
    AgentSociety.release_all_for_investigation(coordination_id)
  end

  defp notify_mcp_investigation_start(coordination_id, hir) do
    topic = "investigation.started"

    message = %{
      coordination_id: coordination_id,
      hir_id: hir.id,
      goal: hir.goal,
      strategy: hir.strategy,
      timestamp: DateTime.utc_now()
    }

    MCPBridge.publish(topic, message)
  end

  defp notify_mcp_investigation_complete(coordination_id, results) do
    topic = "investigation.completed"

    message = %{
      coordination_id: coordination_id,
      result_count: map_size(results),
      timestamp: DateTime.utc_now()
    }

    MCPBridge.publish(topic, message)
  end

  defp store_investigation_context(coordination_id, context) do
    # Store in ETS table for later retrieval
    :ets.insert(:investigation_contexts, {coordination_id, context})
  end

  defp cleanup_investigation_context(coordination_id) do
    :ets.delete(:investigation_contexts, coordination_id)
  end

  defp infer_data_type(data) when is_map(data), do: :json
  defp infer_data_type(data) when is_list(data), do: :list
  defp infer_data_type(data) when is_binary(data), do: :text
  defp infer_data_type(_), do: :unknown

  defp estimate_data_size(data) when is_map(data), do: map_size(data)
  defp estimate_data_size(data) when is_list(data), do: length(data)
  defp estimate_data_size(data) when is_binary(data), do: byte_size(data)
  defp estimate_data_size(_), do: 0
end
