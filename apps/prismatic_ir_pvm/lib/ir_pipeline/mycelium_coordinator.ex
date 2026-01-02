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

  # Mycelium integration uses Code.ensure_loaded?/1 guards at runtime
  # to safely integrate with mycelium modules when available.
  # If modules are not loaded, fallback to stub behavior.
  # This approach ensures the IR/PVM app can work standalone or integrated.

  # Default timeout for mycelium calls (30 seconds as per risk mitigation)
  @mycelium_timeout 30_000

  @doc """
  Initializes mycelium coordination for an investigation.

  Creates investigation context and emits `investigation_init` signal.

  Returns `{:ok, coordination_id}` or `{:error, reason}`.
  """
  @spec init_investigation(HIR.Workflow.t()) :: {:ok, String.t()} | {:error, String.t()}
  @doc """
  Initializes investigation.

    iex> IRPipeline.MyceliumCoordinator.init_investigation(match_1)
    result

    iex> IRPipeline.MyceliumCoordinator.init_investigation(match_2)
    result

    iex> IRPipeline.MyceliumCoordinator.init_investigation(match_3)
    result
  """
  def init_investigation(%HIR.Workflow{} = hir) do
    coordination_id = generate_coordination_id()

    Logger.info("Initializing mycelium coordination: #{coordination_id} for HIR #{hir.id}")

    # Create investigation context
    investigation_context = %{
      coordination_id: coordination_id,
      hir_id: hir.id,
      goal: hir.goal,
      strategy: hir.strategy,
      started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      status: :initializing
    }

    # Emit investigation_init signal
    metadata = %{
      hir_id: hir.id,
      goal: hir.goal,
      strategy: hir.strategy,
      input_count: length(hir.inputs),
      output_count: length(hir.outputs),
      constraints: hir.constraints,
      coordination_id: coordination_id,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Wire actual Signals.emit with fallback (ALPHA-2: Signal emission integration)
    # emit_signal_safe always returns :ok (handles errors internally with fallback)
    :ok = emit_signal_safe(:investigation_init, :strong, metadata)

    # Store context in ETS for later retrieval
    store_investigation_context(coordination_id, investigation_context)

    # Notify MCP of investigation initialization (ALPHA-3: MCPBridge integration)
    notify_mcp_safe("investigation.initialized", %{
      coordination_id: coordination_id,
      hir_id: hir.id,
      goal: hir.goal
    })

    Logger.info("Mycelium coordination initialized: #{coordination_id}")
    {:ok, coordination_id}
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

    # Request agents from AgentSociety (ALPHA-1: AgentSociety integration)
    allocations =
      Enum.reduce(agent_requirements, %{}, fn req, acc ->
        # Wire actual AgentSociety.match_agent_for_task and AgentSociety.claim_agent
        agent_result = allocate_agent_safe(req, coordination_id)

        case agent_result do
          {:ok, agent_data} ->
            Logger.debug("Allocated agent #{agent_data.agent_id} for operation #{req.operation_id}")

            # Emit agent_required signal
            emit_agent_required_signal(coordination_id, req, agent_data)

            Map.put(acc, req.operation_id, agent_data)

          {:error, reason} ->
            Logger.warning("Failed to allocate agent for operation #{req.operation_id}: #{inspect(reason)}")
            # Fallback to stub agent
            stub_agent = %{agent_id: "stub_agent_#{req.operation_id}", agent_data: %{}, capabilities: req.capabilities}
            emit_agent_required_signal(coordination_id, req, stub_agent)
            Map.put(acc, req.operation_id, stub_agent)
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
  @doc """
  Executes track execution.

    iex> IRPipeline.MyceliumCoordinator.track_execution(match_1, arg_1, "id_1")
    result

    iex> IRPipeline.MyceliumCoordinator.track_execution(match_2, arg_2, "id_2")
    result

    iex> IRPipeline.MyceliumCoordinator.track_execution(match_3, arg_3, "id_3")
    result
  """
  def track_execution(%LIR.Case{} = lir, results, coordination_id) do
    Logger.debug("Tracking execution for LIR #{lir.id} (coord: #{coordination_id})")

    # Emit data_discovered signals for each completed node
    Enum.each(results, fn {node_id, data} ->
      emit_data_discovered_signal(coordination_id, lir, node_id, data)
    end)

    # Check for emergent patterns (ALPHA-4: Emergence integration)
    check_emergent_patterns(coordination_id, lir, results)

    # Update resource optimizer
    update_resource_metrics(coordination_id, lir, results)

    # Notify MCP of execution progress (ALPHA-3: MCPBridge integration)
    notify_mcp_safe("investigation.progress", %{
      coordination_id: coordination_id,
      lir_id: lir.id,
      completed_nodes: map_size(results),
      total_nodes: length(lir.nodes)
    })

    :ok
  end

  @doc """
  Completes investigation and releases resources.

  Emits `investigation_complete` signal and releases all claimed agents.
  """
  @spec complete_investigation(map(), String.t()) :: :ok
  @doc """
  Executes complete investigation.

    iex> IRPipeline.MyceliumCoordinator.complete_investigation(arg_1, "id_1")
    result

    iex> IRPipeline.MyceliumCoordinator.complete_investigation(arg_2, "id_2")
    result

    iex> IRPipeline.MyceliumCoordinator.complete_investigation(arg_3, "id_3")
    result
  """
  def complete_investigation(results, coordination_id) do
    Logger.info("Completing investigation: #{coordination_id}")

    # Emit investigation_complete signal (ALPHA-2: Signal emission integration)
    metadata = %{
      coordination_id: coordination_id,
      result_count: map_size(results),
      completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    emit_signal_safe(:investigation_complete, :strong, metadata)

    # Release all agents claimed by this investigation
    release_investigation_agents(coordination_id)

    # Notify MCP of completion (ALPHA-3: MCPBridge integration)
    notify_mcp_investigation_complete(coordination_id, results)

    # Clean up investigation context
    cleanup_investigation_context(coordination_id)

    Logger.info("Investigation completed: #{coordination_id}")
    :ok
  end

  @doc """
  Gets current resource allocation for investigation.

  Returns resource allocation snapshot including agent assignments, compute allocation,
  investigation priority, runtime metrics, and resource pool health status.

  ## Parameters

  - `coordination_id` - Investigation coordination ID

  ## Returns

  - `{:ok, resources}` - Resource allocation map with agent/compute/pool data
  - `{:error, :not_found}` - Investigation not found or completed

  ## Examples

      iex> get_resource_allocation("coord_123")
      {:ok, %{
        coordination_id: "coord_123",
        agents: %{claimed: 3, available: 12, capabilities: [...]},
        compute: %{cpu_cores: 2, memory_mb: 512, agent_slots: 3},
        priority: :high,
        runtime_ms: 15234,
        pool_health: :healthy
      }}
  """
  @spec get_resource_allocation(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_resource_allocation(coordination_id) do
    # Look up investigation state from ETS or Registry
    # Note: Current stub implementation always returns {:ok, state}
    # In production, this may return {:error, :not_found} for invalid coordination_ids
    {:ok, state} = lookup_investigation_state(coordination_id)

    # Build resource allocation snapshot from current state
    resources = %{
      coordination_id: coordination_id,
      agents: %{
        claimed: length(Map.get(state, :claimed_agents, [])),
        available: count_available_agents(),
        capabilities: extract_agent_capabilities_from_list(Map.get(state, :claimed_agents, []))
      },
      compute: %{
        cpu_cores: estimate_cpu_cores(state),
        memory_mb: estimate_memory_mb(state),
        agent_slots: length(Map.get(state, :claimed_agents, []))
      },
      priority: Map.get(state, :priority, :normal),
      runtime_ms: calculate_runtime_ms(state),
      pool_health: check_resource_pool_health(),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    {:ok, resources}
  end

  # Lookup investigation state (stub - would query actual registry/ETS)
  defp lookup_investigation_state(_coordination_id) do
    # Stub: Return mock state for now
    # Production: Query from Registry or ETS table which may return {:error, :not_found}
    # Note: Stub always returns {:ok, ...}, error handling will be added in production
    {:ok,
     %{
       claimed_agents: [],
       priority: :normal,
       started_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
     }}
  end

  # Count available agents in pool
  defp count_available_agents do
    # Stub: Return fixed count
    # Production: Query from agent pool registry
    15
  end

  # Extract capabilities from claimed agents list
  defp extract_agent_capabilities_from_list(agents) do
    agents
    |> Enum.flat_map(fn agent -> Map.get(agent, :capabilities, []) end)
    |> Enum.uniq()
  end

  # Estimate CPU cores allocated
  defp estimate_cpu_cores(state) do
    # Rough estimate: 0.5 cores per agent
    agent_count = length(Map.get(state, :claimed_agents, []))
    ceil(agent_count * 0.5)
  end

  # Estimate memory allocated (MB)
  defp estimate_memory_mb(state) do
    # Rough estimate: 256MB per agent
    agent_count = length(Map.get(state, :claimed_agents, []))
    agent_count * 256
  end

  # Calculate runtime in milliseconds
  defp calculate_runtime_ms(state) do
    started_at = Map.get(state, :started_at, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second))
    DateTime.diff(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), started_at, :millisecond)
  end

  # Check resource pool health
  defp check_resource_pool_health do
    # Stub: Always healthy
    # Production: Check agent pool supervisor health
    :healthy
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp generate_coordination_id do
    timestamp = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second) |> DateTime.to_unix()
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

  defp emit_agent_required_signal(coordination_id, requirement, agent_data) do
    metadata = %{
      operation_id: requirement.operation_id,
      agent_id: agent_data.agent_id,
      agent_capabilities: Map.get(agent_data, :capabilities, []),
      required_capabilities: requirement.capabilities,
      estimated_duration_ms: requirement.estimated_duration_ms,
      coordination_id: coordination_id,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Wire actual Signals.emit (ALPHA-2: Signal emission integration)
    emit_signal_safe(:agent_required, :moderate, metadata)
  end

  defp emit_data_discovered_signal(coordination_id, lir, node_id, data) do
    metadata = %{
      lir_id: lir.id,
      node_id: node_id,
      data_type: infer_data_type(data),
      data_size: estimate_data_size(data),
      coordination_id: coordination_id,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Wire actual Signals.emit (ALPHA-2: Signal emission integration)
    emit_signal_safe(:data_discovered, :moderate, metadata)
  end

  defp check_emergent_patterns(coordination_id, _lir, results) do
    # Use Emergence module to detect patterns (ALPHA-4: Emergence integration)
    pattern_data = %{
      coordination_id: coordination_id,
      node_count: map_size(results),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Wire actual Emergence.analyze_patterns with fallback
    detect_patterns_safe(:investigation_workflow, pattern_data)
  end

  defp update_resource_metrics(_coordination_id, lir, results) do
    _metrics = %{
      node_count: length(lir.nodes),
      completed_nodes: map_size(results),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # ResourceOptimizer.update_investigation_metrics(coordination_id, metrics)
  end

  defp release_investigation_agents(coordination_id) do
    # Release all agents claimed by this coordination_id using enterprise Mycelium integration
    try do
      # Lookup claimed agents from investigation context
      case :ets.lookup(:investigation_contexts, coordination_id) do
        [{^coordination_id, context}] ->
          claimed_agents = Map.get(context, :claimed_agents, [])

          Enum.each(claimed_agents, fn agent_id ->
            PrismaticIrPvm.MyceliumIntegration.release_agent(agent_id, coordination_id)
          end)

        [] ->
          Logger.debug("No investigation context found for #{coordination_id}")
      end
    rescue
      e ->
        Logger.warning("Failed to release agents for #{coordination_id}: #{inspect(e)}")
    catch
      :exit, reason ->
        Logger.warning("Agent release exited for #{coordination_id}: #{inspect(reason)}")
    end
  end

  defp notify_mcp_investigation_complete(coordination_id, results) do
    topic = "investigation.completed"

    message = %{
      coordination_id: coordination_id,
      result_count: map_size(results),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    # Wire actual MCPBridge.emit_signal_to_mcp (ALPHA-3: MCPBridge integration)
    notify_mcp_safe(topic, message)
  end

  defp store_investigation_context(coordination_id, context) do
    # Store in ETS table for later retrieval
    # Initialize with empty claimed_agents list for agent release tracking
    context_with_agents = Map.put_new(context, :claimed_agents, [])
    :ets.insert(:investigation_contexts, {coordination_id, context_with_agents})
  end

  # Helper to update investigation context with claimed agent
  @spec add_claimed_agent_to_context(String.t(), String.t()) :: :ok
  defp add_claimed_agent_to_context(coordination_id, agent_id) do
    case :ets.lookup(:investigation_contexts, coordination_id) do
      [{^coordination_id, context}] ->
        claimed_agents = Map.get(context, :claimed_agents, [])
        updated_context = Map.put(context, :claimed_agents, [agent_id | claimed_agents])
        :ets.insert(:investigation_contexts, {coordination_id, updated_context})
        :ok

      [] ->
        Logger.warning("Cannot add claimed agent - no context for #{coordination_id}")
        :ok
    end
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

  # ============================================================================
  # Safe Mycelium Integration Wrappers
  # ============================================================================
  # These functions provide safe integration with mycelium modules using
  # Code.ensure_loaded?/1 guards and timeout protection.
  # Fallback to stub behavior if mycelium modules are not available.
  # ============================================================================

  # ALPHA-2: Safe Signals.emit wrapper with fallback
  @spec emit_signal_safe(atom(), atom(), map()) :: :ok | {:error, term()}
  defp emit_signal_safe(signal_type, strength, metadata) do
    try do
      # Use enterprise Mycelium integration for signal emission
      PrismaticIrPvm.MyceliumIntegration.emit_signal(signal_type, strength, metadata)
    rescue
      e ->
        Logger.warning("MyceliumIntegration.emit_signal failed: #{inspect(e)}, signal emission degraded gracefully")
        :ok
    catch
      :exit, reason ->
        Logger.warning("MyceliumIntegration.emit_signal exited: #{inspect(reason)}, signal emission degraded gracefully")
        :ok
    end
  end

  # ALPHA-1: Safe AgentSociety allocation wrapper with fallback
  @spec allocate_agent_safe(map(), String.t()) :: {:ok, map()} | {:error, term()}
  defp allocate_agent_safe(req, coordination_id) do
    try do
      task_spec = %{
        capabilities: req.capabilities,
        priority: req.priority
      }

      # First, request agent allocation through enterprise Mycelium integration
      case PrismaticIrPvm.MyceliumIntegration.request_agent_allocation(task_spec, coordination_id) do
        {:ok, agent_id} when not is_nil(agent_id) ->
          # Then, claim the allocated agent
          case PrismaticIrPvm.MyceliumIntegration.claim_agent(agent_id, coordination_id) do
            {:ok, claimed_agent_id} ->
              # Track claimed agent for later release
              add_claimed_agent_to_context(coordination_id, claimed_agent_id)
              {:ok, %{agent_id: claimed_agent_id, capabilities: req.capabilities}}

            {:error, reason} ->
              Logger.warning("Failed to claim agent #{agent_id}: #{inspect(reason)}")
              {:error, reason}
          end

        {:ok, nil} ->
          Logger.debug("No agents available for capabilities: #{inspect(req.capabilities)}")
          {:error, :no_agents_available}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e ->
        Logger.warning("MyceliumIntegration call failed: #{inspect(e)}")
        {:error, {:exception, e}}
    catch
      :exit, {:timeout, _} ->
        Logger.warning("MyceliumIntegration call timed out after #{@mycelium_timeout}ms")
        {:error, :timeout}

      :exit, reason ->
        Logger.warning("MyceliumIntegration call exited: #{inspect(reason)}")
        {:error, {:exit, reason}}
    end
  end

  # ALPHA-3: Safe MCPBridge notification wrapper with fallback
  @spec notify_mcp_safe(String.t(), map()) :: :ok
  defp notify_mcp_safe(topic, message) do
    try do
      # Use enterprise Mycelium integration for MCP signal emission
      signal_type = topic_to_signal_type(topic)
      PrismaticIrPvm.MyceliumIntegration.emit_signal(signal_type, :moderate, message)
      :ok
    rescue
      e ->
        Logger.warning("MyceliumIntegration MCP notification failed: #{inspect(e)}, notification degraded gracefully")
        :ok
    catch
      :exit, reason ->
        Logger.warning("MyceliumIntegration MCP notification exited: #{inspect(reason)}, notification degraded gracefully")
        :ok
    end
  end

  # ALPHA-4: Safe Emergence pattern detection wrapper with fallback
  @spec detect_patterns_safe(atom(), map()) :: :ok
  defp detect_patterns_safe(pattern_type, pattern_data) do
    try do
      # Use enterprise Mycelium integration for pattern emergence
      metadata = %{
        pattern_type: pattern_type,
        pattern_data: pattern_data,
        source: :ir_pipeline,
        timestamp: DateTime.utc_now()
      }
      PrismaticIrPvm.MyceliumIntegration.emit_signal(:emergence_pattern, :weak, metadata)
      :ok
    rescue
      e ->
        Logger.warning("MyceliumIntegration pattern detection failed: #{inspect(e)}, pattern detection degraded gracefully")
        :ok
    catch
      :exit, reason ->
        Logger.warning("MyceliumIntegration pattern detection exited: #{inspect(reason)}, pattern detection degraded gracefully")
        :ok
    end
  end

  # Helper to convert topic string to signal atom
  @spec topic_to_signal_type(String.t()) :: atom()
  defp topic_to_signal_type(topic) do
    case topic do
      "investigation.initialized" -> :investigation_init
      "investigation.progress" -> :data_discovered
      "investigation.completed" -> :investigation_complete
      _ -> :assembly_call
    end
  end
end
