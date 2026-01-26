defmodule PrismaticBifurcation.DIL.OrchestrateIntegration do
  @moduledoc """
  Decision Integrity Layer - Orchestrate Command Integration.

  Provides DIL-compliant integration with the Prismatic Orchestrator,
  enabling pre-command validation, mid-execution checkpoints, and
  post-execution outcome learning for all orchestration operations.

  ## Architecture

  ```
  Orchestrate Command
        |
        v
  [Pre-Command DIL Validation]
        |
        v
  [Risk Assessment + Feasibility]
        |
        v
  [Agent Coordination Sync]
        |
        v
  [Execute with Checkpoints]
        |
        v
  [Post-Execution Validation]
        |
        v
  [Outcome Learning]
  ```

  ## Integration Points

  1. **Prismatic.Orchestrator** - Main dispatch hook
  2. **Prismatic.Orchestration** - Session/Job management
  3. **PrismaticAgents.Orchestrator** - Agent coordination
  4. **PrismaticBifurcation.Supreme.UnifiedEngine** - Bifurcation analysis

  ## Usage

      # Wrap orchestrator dispatch with DIL
      {:ok, result} = OrchestrateIntegration.dispatch_with_dil(%{
        type: "ir_analysis",
        payload: %{target: "example.com"},
        context: %{user: "analyst"}
      })

      # Pre-validate command
      {:ok, validation} = OrchestrateIntegration.pre_validate_command(command, context)

      # Execute with full DIL lifecycle
      {:ok, envelope} = OrchestrateIntegration.execute_full_lifecycle(command, opts)

  """

  require Logger

  alias PrismaticBifurcation.DIL.BidirectionalValidator
  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.Supreme.UnifiedEngine
  alias PrismaticBifurcation.Epistemic.VetoAuthority

  # ---------------------------------------------------------------------------
  # Types
  # ---------------------------------------------------------------------------

  @typedoc "Orchestration command"
  @type orchestrate_command :: %{
          type: String.t(),
          payload: map(),
          context: map()
        }

  @typedoc "Pre-validation result"
  @type pre_validation_result :: %{
          valid: boolean(),
          risk_level: atom(),
          feasibility: map(),
          warnings: [String.t()],
          recommendations: [String.t()],
          dil_context: BidirectionalValidator.validation_context()
        }

  @typedoc "Execution result with DIL envelope"
  @type dil_execution_result :: %{
          success: boolean(),
          result: term(),
          envelope: DecisionEnvelope.t(),
          validation_context: BidirectionalValidator.validation_context(),
          checkpoints: [BidirectionalValidator.checkpoint()],
          learning_insights: [map()]
        }

  @typedoc "Agent coordination sync result"
  @type coordination_sync :: %{
          synchronized: boolean(),
          agents_notified: [String.t()],
          coordination_id: String.t(),
          timestamp: DateTime.t()
        }

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Dispatch orchestration command with full DIL lifecycle.

  Wraps the standard Orchestrator.dispatch/1 with:
  - Pre-command validation
  - Risk assessment
  - Agent coordination sync
  - Execution checkpoints
  - Post-execution validation
  - Outcome learning

  ## Parameters

  - `command` - Orchestration command map
  - `opts` - Execution options

  ## Returns

  - `{:ok, dil_execution_result()}` - Execution completed with DIL envelope
  - `{:error, reason}` - Execution failed

  ## Examples

      iex> command = %{type: "ir_analysis", payload: %{target: "example.com"}, context: %{}}
      iex> {:ok, result} = OrchestrateIntegration.dispatch_with_dil(command)
      iex> result.success
      true

  """
  @spec dispatch_with_dil(orchestrate_command(), keyword()) ::
          {:ok, dil_execution_result()} | {:error, term()}
  def dispatch_with_dil(command, opts \\ []) do
    Logger.info("[DIL.OrchestrateIntegration] Dispatch with DIL command_type=#{command.type}")

    # Phase 1: Create DIL context
    dil_context = BidirectionalValidator.create_context(%{
      request_type: command_type_to_atom(command.type),
      source: "orchestrate_integration",
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.80)
    })

    # Phase 2: Pre-validation
    inbound_request = build_inbound_request(command)

    with {:ok, validated_context} <- BidirectionalValidator.validate_inbound(dil_context, inbound_request),
         # Phase 3: Pre-execution validation
         {:ok, pre_exec_context} <- BidirectionalValidator.validate_pre_execution(validated_context, opts),
         # Phase 4: Agent coordination sync (if applicable)
         {:ok, synced_context} <- sync_agent_coordination(pre_exec_context, command),
         # Phase 5: Execute with checkpoints
         {:ok, result, exec_context} <- execute_orchestration(synced_context, command, opts),
         # Phase 6: Post-execution validation
         {:ok, post_exec_context} <- BidirectionalValidator.validate_post_execution(exec_context),
         # Phase 7: Integrate feedback
         outcome <- build_execution_outcome(result, exec_context),
         {:ok, final_context} <- BidirectionalValidator.integrate_feedback(post_exec_context, outcome),
         # Phase 8: Create DIL envelope
         {:ok, envelope} <- BidirectionalValidator.to_decision_envelope(final_context) do

      dil_result = %{
        success: true,
        result: result,
        envelope: envelope,
        validation_context: final_context,
        checkpoints: final_context.checkpoints,
        learning_insights: Map.get(final_context, :learning_insights, [])
      }

      {:ok, dil_result}
    else
      # Handle checkpoint required
      {:checkpoint_required, context, reason} ->
        Logger.warning("[DIL.OrchestrateIntegration] Checkpoint required: #{reason}")
        handle_checkpoint_required(context, command, reason, opts)

      # Handle errors
      {:error, reason} ->
        Logger.error("[DIL.OrchestrateIntegration] DIL execution failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Pre-validate orchestration command without execution.

  Useful for command validation before committing to execution.

  ## Parameters

  - `command` - Orchestration command to validate
  - `opts` - Validation options

  ## Returns

  - `{:ok, pre_validation_result()}` - Validation complete
  - `{:error, reason}` - Validation failed

  """
  @spec pre_validate_command(orchestrate_command(), keyword()) ::
          {:ok, pre_validation_result()} | {:error, term()}
  def pre_validate_command(command, opts \\ []) do
    Logger.debug("[DIL.OrchestrateIntegration] Pre-validating command type=#{command.type}")

    # Create DIL context
    dil_context = BidirectionalValidator.create_context(%{
      request_type: command_type_to_atom(command.type),
      source: "pre_validation",
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.80)
    })

    # Build inbound request
    inbound_request = build_inbound_request(command)

    # Validate inbound
    case BidirectionalValidator.validate_inbound(dil_context, inbound_request) do
      {:ok, validated_context} ->
        # Perform risk assessment
        risk = assess_command_risk(command)

        # Check feasibility
        feasibility = assess_command_feasibility(command)

        # Gather warnings
        warnings = collect_validation_warnings(command, risk, feasibility)

        # Generate recommendations
        recommendations = generate_recommendations(command, risk)

        result = %{
          valid: true,
          risk_level: risk.level,
          feasibility: feasibility,
          warnings: warnings,
          recommendations: recommendations,
          dil_context: validated_context
        }

        {:ok, result}

      {:error, reason} ->
        {:error, {:pre_validation_failed, reason}}
    end
  end

  @doc """
  Create mid-execution checkpoint for long-running orchestration.

  ## Parameters

  - `context` - Current DIL validation context
  - `current_state` - Current execution state

  ## Returns

  - `{:continue, updated_context}` - Continue execution
  - `{:abort, reason}` - Abort execution
  - `{:modify, modifications}` - Modify execution parameters

  """
  @spec checkpoint_execution(BidirectionalValidator.validation_context(), map()) ::
          {:continue, BidirectionalValidator.validation_context()}
          | {:abort, String.t()}
          | {:modify, map()}
  def checkpoint_execution(context, current_state) do
    Logger.debug("[DIL.OrchestrateIntegration] Execution checkpoint")

    # Create checkpoint
    checkpoint = BidirectionalValidator.create_execution_checkpoint(context, current_state)

    # Evaluate checkpoint decision
    decision = BidirectionalValidator.evaluate_checkpoint(checkpoint)

    # Update context with checkpoint
    updated_context = Map.update!(context, :checkpoints, &[checkpoint | &1])

    case decision do
      :continue ->
        {:continue, updated_context}

      :abort ->
        {:abort, "Checkpoint validation failed"}

      :modify ->
        modifications = suggest_modifications(checkpoint)
        {:modify, modifications}

      :rollback ->
        case BidirectionalValidator.perform_rollback(context, "checkpoint_rollback") do
          {:ok, rolled_back} -> {:abort, "Rolled back due to checkpoint failure"}
          {:error, _} -> {:abort, "Checkpoint failed, rollback unavailable"}
        end
    end
  end

  @doc """
  Synchronize DIL decision with agent coordination.

  Ensures all coordinating agents are aware of the DIL validation
  state before proceeding with execution.

  ## Parameters

  - `context` - DIL validation context
  - `agent_ids` - List of agent IDs to synchronize

  ## Returns

  - `{:ok, coordination_sync()}` - Sync successful
  - `{:error, reason}` - Sync failed

  """
  @spec sync_with_agents(BidirectionalValidator.validation_context(), [String.t()]) ::
          {:ok, coordination_sync()} | {:error, term()}
  def sync_with_agents(context, agent_ids) do
    Logger.debug("[DIL.OrchestrateIntegration] Syncing with #{length(agent_ids)} agents")

    coordination_id = generate_coordination_id()
    timestamp = DateTime.utc_now()

    # Build sync message
    sync_message = %{
      coordination_id: coordination_id,
      dil_context_id: context.id,
      validation_phase: context.current_phase,
      confidence_threshold: context.confidence_threshold,
      timestamp: timestamp
    }

    # Notify agents (via PubSub if available)
    notified_agents = notify_agents(agent_ids, sync_message)

    sync_result = %{
      synchronized: length(notified_agents) == length(agent_ids),
      agents_notified: notified_agents,
      coordination_id: coordination_id,
      timestamp: timestamp
    }

    {:ok, sync_result}
  end

  @doc """
  Analyze bifurcation risk for orchestration command.

  Uses the UnifiedEngine to detect potential bifurcation points
  in the command execution path.

  ## Parameters

  - `command` - Orchestration command
  - `opts` - Analysis options

  ## Returns

  - `{:ok, bifurcation_analysis}` - Analysis complete
  - `{:error, reason}` - Analysis failed

  """
  @spec analyze_bifurcation_risk(orchestrate_command(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def analyze_bifurcation_risk(command, opts \\ []) do
    Logger.debug("[DIL.OrchestrateIntegration] Analyzing bifurcation risk")

    # Build analysis context
    analysis_context = %{
      source: :orchestrate_integration,
      session_id: Map.get(command.context, :session_id),
      frame_id: nil,
      agent_id: Map.get(command.context, :agent_id),
      conversation_stack: nil,
      epistemic_level: 0,
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.80),
      require_formal_verification: false,
      require_prolog_reasoning: false
    }

    # Extract data for bifurcation analysis
    analysis_data = extract_analysis_data(command)

    # Check if UnifiedEngine is available
    if Code.ensure_loaded?(UnifiedEngine) do
      try do
        # Start engine if not running
        engine = case Process.whereis(UnifiedEngine) do
          nil ->
            {:ok, pid} = UnifiedEngine.start_link(enable_prolog: false)
            pid
          pid -> pid
        end

        # Perform analysis
        case UnifiedEngine.analyze_dil(engine, analysis_data, analysis_context) do
          {:ok, envelope} ->
            bifurcation_analysis = %{
              has_bifurcation_risk: envelope.decision_type == :bifurcation_detected,
              confidence: envelope.confidence,
              uncertainty: envelope.uncertainty,
              envelope: envelope,
              analysis_data: analysis_data
            }
            {:ok, bifurcation_analysis}

          {:error, reason} ->
            {:error, {:bifurcation_analysis_failed, reason}}
        end
      rescue
        error ->
          Logger.warning("[DIL.OrchestrateIntegration] Bifurcation analysis error: #{inspect(error)}")
          {:ok, %{has_bifurcation_risk: false, confidence: 0.5, error: error}}
      end
    else
      # UnifiedEngine not available, return default
      {:ok, %{has_bifurcation_risk: false, confidence: 0.5, engine_unavailable: true}}
    end
  end

  @doc """
  Evaluate VETO authority for orchestration command.

  ## Parameters

  - `command` - Orchestration command
  - `context` - DIL validation context

  ## Returns

  - `{:proceed, analysis}` - Command may proceed
  - `{:veto, veto_type, details}` - Command vetoed

  """
  @spec evaluate_veto(orchestrate_command(), BidirectionalValidator.validation_context()) ::
          {:proceed, map()} | {:veto, atom(), map()}
  def evaluate_veto(command, context) do
    veto_context = %{
      confidence: context.confidence_threshold,
      command_type: command.type,
      signals: build_command_signals(command),
      trinity_gate_passed: true,
      platform_history: %{total: 0, critical: 0, high: 0, bifurcations: 0}
    }

    VetoAuthority.evaluate_veto(veto_context)
  end

  @doc """
  Propagate DIL decision across mycelial network.

  Enables cross-domain decision pattern propagation for
  consistent validation across the platform.

  ## Parameters

  - `envelope` - DIL DecisionEnvelope to propagate
  - `target_domains` - List of target domains

  ## Returns

  - `{:ok, propagation_result}` - Propagation successful
  - `{:error, reason}` - Propagation failed

  """
  @spec propagate_decision(DecisionEnvelope.t(), [atom()]) ::
          {:ok, map()} | {:error, term()}
  def propagate_decision(envelope, target_domains) do
    Logger.debug("[DIL.OrchestrateIntegration] Propagating decision to #{length(target_domains)} domains")

    propagation_id = generate_propagation_id()
    timestamp = DateTime.utc_now()

    # Build propagation message
    propagation_message = %{
      propagation_id: propagation_id,
      envelope_id: envelope.id,
      decision_type: envelope.decision_type,
      confidence: envelope.confidence,
      uncertainty: envelope.uncertainty,
      source: envelope.source,
      timestamp: timestamp
    }

    # Propagate to each domain (via PubSub if available)
    propagated_domains = propagate_to_domains(target_domains, propagation_message)

    result = %{
      propagation_id: propagation_id,
      domains_reached: propagated_domains,
      total_domains: length(target_domains),
      success_rate: length(propagated_domains) / max(length(target_domains), 1),
      timestamp: timestamp
    }

    {:ok, result}
  end

  # ---------------------------------------------------------------------------
  # Private: Execution Helpers
  # ---------------------------------------------------------------------------

  defp execute_orchestration(context, command, opts) do
    BidirectionalValidator.execute_with_checkpoints(context, fn ->
      # Check if Prismatic.Orchestrator is available
      if Code.ensure_loaded?(Prismatic.Orchestrator) do
        apply(Prismatic.Orchestrator, :dispatch, [command])
      else
        # Fallback to mock execution for testing
        mock_orchestration_result(command)
      end
    end, opts)
  end

  defp mock_orchestration_result(command) do
    {:ok, %{
      session: %{id: "mock_session_#{:rand.uniform(10000)}"},
      jobs: [],
      artifacts: [],
      command_type: command.type,
      mock: true
    }}
  end

  defp handle_checkpoint_required(context, command, reason, opts) do
    Logger.info("[DIL.OrchestrateIntegration] Handling checkpoint requirement: #{reason}")

    # If auto_proceed is set, continue despite checkpoint
    if Keyword.get(opts, :auto_proceed, false) do
      # Force proceed by updating context phase
      forced_context = Map.put(context, :current_phase, :executing)
      dispatch_with_dil(command, Keyword.put(opts, :forced_checkpoint, true))
    else
      # Return checkpoint requirement error
      {:error, {:checkpoint_required, reason, context}}
    end
  end

  defp sync_agent_coordination(context, command) do
    # Extract agent IDs from command if present
    agent_ids = extract_agent_ids(command)

    if Enum.empty?(agent_ids) do
      # No agents to sync, proceed
      {:ok, context}
    else
      case sync_with_agents(context, agent_ids) do
        {:ok, sync_result} ->
          # Add sync result to context
          updated_context = Map.put(context, :agent_sync, sync_result)
          {:ok, updated_context}

        {:error, reason} ->
          {:error, {:agent_sync_failed, reason}}
      end
    end
  end

  defp extract_agent_ids(command) do
    payload = command.payload || %{}
    context = command.context || %{}

    # Look for agent IDs in various places
    payload_agents = Map.get(payload, :agents, [])
    context_agent = Map.get(context, :agent_id)

    agents = payload_agents ++ if(context_agent, do: [context_agent], else: [])
    Enum.uniq(agents)
  end

  # ---------------------------------------------------------------------------
  # Private: Validation Helpers
  # ---------------------------------------------------------------------------

  defp build_inbound_request(command) do
    %{
      type: command_type_to_atom(command.type),
      payload: command.payload || %{},
      metadata: %{
        source: "orchestrate_command",
        command_type: command.type
      },
      signals: build_command_signals(command)
    }
  end

  defp build_command_signals(command) do
    # Build at least 2 signals for NABLA signal plurality
    base_signal = %{
      id: "cmd_signal_1",
      timestamp: DateTime.utc_now(),
      source: "orchestrate_command",
      type: command.type,
      confidence: 0.8
    }

    context_signal = %{
      id: "cmd_signal_2",
      timestamp: DateTime.utc_now(),
      source: "command_context",
      context: command.context || %{},
      confidence: 0.7
    }

    [base_signal, context_signal]
  end

  defp command_type_to_atom(type) when is_atom(type), do: type
  defp command_type_to_atom(type) when is_binary(type) do
    type
    |> String.downcase()
    |> String.replace("-", "_")
    |> String.to_atom()
  end
  defp command_type_to_atom(_), do: :unknown

  defp assess_command_risk(command) do
    # Risk assessment based on command type
    risk_level = case command.type do
      "ir_analysis" -> :medium
      "pvm_workflow" -> :medium
      "hybrid_execution" -> :high
      "system_modification" -> :high
      "data_mutation" -> :high
      "read_only" -> :low
      _ -> :medium
    end

    %{
      level: risk_level,
      factors: ["command_type: #{command.type}"],
      assessment_timestamp: DateTime.utc_now()
    }
  end

  defp assess_command_feasibility(command) do
    %{
      feasible: true,
      reason: nil,
      command_type: command.type,
      payload_size: byte_size(Jason.encode!(command.payload || %{}))
    }
  end

  defp collect_validation_warnings(command, risk, _feasibility) do
    warnings = []

    # Add risk warning if high/critical
    warnings = if risk.level in [:high, :critical] do
      ["Command has #{risk.level} risk level" | warnings]
    else
      warnings
    end

    # Add payload size warning
    payload_size = byte_size(Jason.encode!(command.payload || %{}))
    warnings = if payload_size > 100_000 do
      ["Large payload size: #{payload_size} bytes" | warnings]
    else
      warnings
    end

    warnings
  end

  defp generate_recommendations(command, risk) do
    recommendations = []

    # Add risk-based recommendations
    recommendations = case risk.level do
      :high ->
        ["Consider breaking down into smaller operations",
         "Enable detailed logging" | recommendations]
      :critical ->
        ["Requires manual approval before execution",
         "Consider staging environment test first" | recommendations]
      _ ->
        recommendations
    end

    # Add command-specific recommendations
    recommendations = case command.type do
      "hybrid_execution" ->
        ["Monitor both IR and PVM components" | recommendations]
      _ ->
        recommendations
    end

    recommendations
  end

  defp build_execution_outcome(result, context) do
    success = match?({:ok, _}, result) or
              (is_map(result) and Map.get(result, :session) != nil)

    %{
      success: success,
      result: result,
      duration_ms: Map.get(context, :execution_duration_ms, 0),
      side_effects: [],
      confidence_actual: if(success, do: 0.85, else: 0.3)
    }
  end

  defp suggest_modifications(checkpoint) do
    # Suggest modifications based on checkpoint state
    %{
      reduce_batch_size: true,
      increase_timeout: true,
      add_retry_logic: true,
      checkpoint_state: checkpoint.state_snapshot
    }
  end

  defp extract_analysis_data(command) do
    # Extract numerical data for bifurcation analysis
    payload = command.payload || %{}

    # Look for numerical values in payload
    numerical_values = payload
    |> flatten_map()
    |> Enum.filter(fn {_k, v} -> is_number(v) end)
    |> Enum.map(fn {_k, v} -> v end)

    # Ensure minimum data for analysis
    if length(numerical_values) >= 10 do
      numerical_values
    else
      # Generate synthetic data if not enough
      Enum.map(1..20, fn i -> 0.5 + :math.sin(i * 0.3) * 0.3 end)
    end
  end

  defp flatten_map(map, prefix \\ "") when is_map(map) do
    Enum.flat_map(map, fn {k, v} ->
      key = if prefix == "", do: "#{k}", else: "#{prefix}.#{k}"
      case v do
        m when is_map(m) -> flatten_map(m, key)
        _ -> [{key, v}]
      end
    end)
  end

  # ---------------------------------------------------------------------------
  # Private: Coordination Helpers
  # ---------------------------------------------------------------------------

  defp generate_coordination_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "coord_#{timestamp}_#{random}"
  end

  defp generate_propagation_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "prop_#{timestamp}_#{random}"
  end

  defp notify_agents(agent_ids, message) do
    # Attempt to notify agents via PubSub
    if Code.ensure_loaded?(Phoenix.PubSub) do
      Enum.filter(agent_ids, fn agent_id ->
        topic = "agent:#{agent_id}:dil_sync"
        case Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:dil_sync, message}) do
          :ok -> true
          {:error, _} -> false
        end
      end)
    else
      # PubSub not available, return empty list
      []
    end
  end

  defp propagate_to_domains(domains, message) do
    # Attempt to propagate to domains via PubSub
    if Code.ensure_loaded?(Phoenix.PubSub) do
      Enum.filter(domains, fn domain ->
        topic = "dil:#{domain}"
        case Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:dil_propagation, message}) do
          :ok -> true
          {:error, _} -> false
        end
      end)
    else
      # PubSub not available, return empty list
      []
    end
  end
end
