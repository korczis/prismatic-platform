defmodule PrismaticBifurcation.Supreme.AIADIntegration do
  @moduledoc """
  AIAD (AI-Assisted Development) Agent Integration for Bifurcation Detection.

  This module enables bifurcation-aware agent coordination across the entire
  Prismatic Platform, allowing 393+ agents to leverage bifurcation intelligence
  in their decision-making processes.

  ## Philosophy

  > "Every agent must know when the system approaches a bifurcation point.
  >  Collective intelligence requires collective awareness of critical transitions."

  ## Integration Capabilities

  1. **Agent Decision Validation** - Validate agent decisions against bifurcation risks
  2. **Swarm Coordination** - Coordinate multi-agent responses to bifurcations
  3. **Quality Gate Integration** - Block quality-impacting decisions at bifurcation points
  4. **Mycelial Network Broadcast** - Propagate bifurcation awareness across agent network
  5. **Emergency Protocol Activation** - Trigger emergency responses for critical bifurcations

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────┐
  │                    AIAD INTEGRATION LAYER                           │
  ├─────────────────────────────────────────────────────────────────────┤
  │ Agent Layer: 393+ agents with bifurcation awareness                │
  │                          ↓                                          │
  │ Coordination Layer: Swarm intelligence + emergency protocols       │
  │                          ↓                                          │
  │ Detection Layer: UnifiedEngine + NABLA + Trinity Gate              │
  │                          ↓                                          │
  │ Response Layer: Quality gates + Stack mode + VETO/HALT             │
  └─────────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Validate agent decision
      {:ok, :proceed} = AIADIntegration.validate_agent_decision(agent_id, decision)

      # Broadcast bifurcation alert
      :ok = AIADIntegration.broadcast_bifurcation_alert(alert)

      # Check quality gate with bifurcation awareness
      {:ok, :pass} = AIADIntegration.check_quality_gate(context)

  """

  require Logger

  alias PrismaticBifurcation.Supreme.UnifiedEngine

  # ============================================================================
  # Types
  # ============================================================================

  @type agent_id :: String.t()
  @type decision_type :: atom()

  @type agent_decision :: %{
          agent_id: agent_id(),
          decision_type: decision_type(),
          action: term(),
          confidence: float(),
          context: map(),
          timestamp: DateTime.t()
        }

  @type validation_result ::
          {:ok, :proceed}
          | {:ok, :proceed_with_caution, list()}
          | {:blocked, :veto, String.t()}
          | {:blocked, :halt_recommended, String.t()}
          | {:blocked, :bifurcation_detected, map()}

  @type bifurcation_alert :: %{
          type: atom(),
          severity: atom(),
          source: atom(),
          message: String.t(),
          detection: map(),
          timestamp: DateTime.t()
        }

  @type quality_gate_context :: %{
          agent_id: agent_id(),
          operation: atom(),
          affected_files: list(),
          test_results: map() | nil,
          compilation_status: atom()
        }

  # ============================================================================
  # Agent Decision Validation
  # ============================================================================

  @doc """
  Validate an agent's decision against bifurcation risks.

  This should be called by agents before executing significant decisions
  to ensure they are not acting during a critical system transition.

  ## Parameters

  - `agent_id` - Identifier of the agent making the decision
  - `decision` - The decision to validate

  ## Returns

  - `{:ok, :proceed}` - Safe to proceed
  - `{:ok, :proceed_with_caution, warnings}` - Proceed with listed warnings
  - `{:blocked, reason, message}` - Decision blocked

  """
  @spec validate_agent_decision(agent_id(), agent_decision()) :: validation_result()
  def validate_agent_decision(agent_id, decision) do
    Logger.debug("[AIADIntegration] Validating decision from agent #{agent_id}")

    engine = ensure_engine()

    # Build analysis context
    analysis_context = %{
      source: :aiad_agent,
      session_id: nil,
      frame_id: nil,
      agent_id: agent_id,
      conversation_stack: nil,
      epistemic_level: 0,
      confidence_threshold: 0.80,
      require_formal_verification: decision_requires_verification?(decision),
      require_prolog_reasoning: true
    }

    # Extract decision signals as time series proxy
    signals = extract_decision_signals(decision)

    case UnifiedEngine.analyze(engine, signals, analysis_context) do
      {:ok, result} ->
        evaluate_decision_result(agent_id, decision, result)

      {:error, reason} ->
        Logger.warning(
          "[AIADIntegration] Analysis failed for agent #{agent_id}: #{inspect(reason)}"
        )

        # Fail open with warning
        {:ok, :proceed_with_caution, ["Analysis failed: #{inspect(reason)}"]}
    end
  end

  @doc """
  Register an agent for bifurcation notifications.

  Registered agents will receive real-time bifurcation alerts
  through the mycelial network.

  """
  @spec register_agent(agent_id(), keyword()) :: :ok
  def register_agent(agent_id, opts \\ []) do
    Logger.info("[AIADIntegration] Registering agent #{agent_id} for bifurcation alerts")

    agent_config = %{
      id: agent_id,
      notification_level: Keyword.get(opts, :notification_level, :high),
      domains: Keyword.get(opts, :domains, [:all]),
      callback: Keyword.get(opts, :callback),
      registered_at: DateTime.utc_now()
    }

    :ets.insert(registered_agents_table(), {agent_id, agent_config})
    :ok
  end

  @doc """
  Unregister an agent from bifurcation notifications.
  """
  @spec unregister_agent(agent_id()) :: :ok
  def unregister_agent(agent_id) do
    :ets.delete(registered_agents_table(), agent_id)
    :ok
  end

  @doc """
  Get list of all registered agents.
  """
  @spec list_registered_agents() :: list()
  def list_registered_agents do
    :ets.tab2list(registered_agents_table())
    |> Enum.map(fn {_id, config} -> config end)
  end

  # ============================================================================
  # Swarm Coordination
  # ============================================================================

  @doc """
  Coordinate swarm response to a bifurcation event.

  When a critical bifurcation is detected, this function coordinates
  the response across multiple agents, ensuring coherent collective action.

  ## Parameters

  - `event` - The bifurcation event requiring response
  - `participating_agents` - List of agent IDs to coordinate

  """
  @spec coordinate_swarm_response(map(), list()) ::
          {:ok, map()} | {:error, term()}
  def coordinate_swarm_response(event, participating_agents) do
    Logger.info(
      "[AIADIntegration] Coordinating swarm response with #{length(participating_agents)} agents"
    )

    # Determine response strategy based on event severity
    strategy = determine_response_strategy(event)

    # Assign roles to agents
    role_assignments = assign_agent_roles(participating_agents, strategy)

    # Execute coordinated response
    responses =
      role_assignments
      |> Task.async_stream(
        fn {agent_id, role} ->
          execute_agent_role(agent_id, role, event)
        end,
        max_concurrency: 10,
        timeout: :timer.seconds(30)
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, reason}
      end)

    # Aggregate results
    successful = Enum.count(responses, &match?({:ok, _}, &1))
    failed = length(responses) - successful

    {:ok,
     %{
       event: event,
       strategy: strategy,
       total_agents: length(participating_agents),
       successful_responses: successful,
       failed_responses: failed,
       role_assignments: role_assignments,
       timestamp: DateTime.utc_now()
     }}
  end

  # ============================================================================
  # Quality Gate Integration
  # ============================================================================

  @doc """
  Check quality gate with bifurcation awareness.

  This integrates with the platform's quality gate system to block
  quality-impacting operations during bifurcation events.

  ## Parameters

  - `context` - Quality gate context including operation details

  ## Returns

  - `{:ok, :pass}` - Quality gate passes
  - `{:ok, :pass_with_warnings, warnings}` - Passes with warnings
  - `{:blocked, reason}` - Blocked due to bifurcation

  """
  @spec check_quality_gate(quality_gate_context()) ::
          {:ok, :pass}
          | {:ok, :pass_with_warnings, list()}
          | {:blocked, String.t()}
  def check_quality_gate(context) do
    Logger.debug("[AIADIntegration] Checking quality gate for #{context.operation}")

    engine = ensure_engine()

    # Get current platform status
    status = UnifiedEngine.platform_status(engine)

    cond do
      # Block during critical platform state
      status.overall_health == :critical ->
        {:blocked,
         "Quality gate blocked: Platform in CRITICAL state with #{status.critical_alerts} critical alerts"}

      # Warn during degraded state
      status.overall_health == :degraded ->
        {:ok, :pass_with_warnings,
         [
           "Platform in DEGRADED state",
           "#{status.active_bifurcations} active bifurcations detected",
           "Proceed with caution"
         ]}

      # Check specific operation risks
      operation_blocked?(context.operation, status) ->
        {:blocked,
         "Operation #{context.operation} blocked during bifurcation event"}

      # Normal pass
      true ->
        {:ok, :pass}
    end
  end

  # ============================================================================
  # Mycelial Network Broadcast
  # ============================================================================

  @doc """
  Broadcast a bifurcation alert to all registered agents.

  This propagates bifurcation awareness across the entire agent network,
  enabling collective response to critical system transitions.

  """
  @spec broadcast_bifurcation_alert(bifurcation_alert()) :: :ok
  def broadcast_bifurcation_alert(alert) do
    Logger.info(
      "[AIADIntegration] Broadcasting #{alert.severity} bifurcation alert: #{alert.message}"
    )

    # Get registered agents that should receive this alert
    recipients = get_alert_recipients(alert)

    # Broadcast to each recipient
    Enum.each(recipients, fn {agent_id, config} ->
      notify_agent(agent_id, config, alert)
    end)

    # Also broadcast via PubSub if available
    broadcast_via_pubsub(alert)

    :ok
  end

  @doc """
  Trigger emergency protocol for critical bifurcation.

  This activates platform-wide emergency response, notifying all
  agents and potentially halting non-critical operations.

  """
  @spec trigger_emergency_protocol(map()) :: {:ok, map()}
  def trigger_emergency_protocol(event) do
    Logger.warning("[AIADIntegration] EMERGENCY PROTOCOL ACTIVATED")

    # Create emergency alert
    alert = %{
      type: :emergency,
      severity: :critical,
      source: :bifurcation_engine,
      message: "EMERGENCY: Critical bifurcation detected - #{inspect(event.type)}",
      detection: event,
      timestamp: DateTime.utc_now()
    }

    # Broadcast to all agents regardless of notification level
    broadcast_bifurcation_alert(alert)

    # Get all registered agents for emergency response
    all_agents =
      list_registered_agents()
      |> Enum.map(& &1.id)

    # Coordinate emergency response
    {:ok, response} = coordinate_swarm_response(event, all_agents)

    {:ok,
     %{
       protocol: :emergency,
       alert: alert,
       swarm_response: response,
       activated_at: DateTime.utc_now()
     }}
  end

  # ============================================================================
  # Agent Communication
  # ============================================================================

  @doc """
  Send a direct bifurcation notification to a specific agent.
  """
  @spec notify_agent(agent_id(), map()) :: :ok | {:error, term()}
  def notify_agent(agent_id, notification) do
    case :ets.lookup(registered_agents_table(), agent_id) do
      [{^agent_id, config}] ->
        notify_agent(agent_id, config, notification)

      [] ->
        {:error, :agent_not_registered}
    end
  end

  defp notify_agent(agent_id, config, notification) do
    Logger.debug("[AIADIntegration] Notifying agent #{agent_id}")

    # Use callback if provided
    if Map.get(config, :callback) do
      try do
        Map.get(config, :callback).(notification)
      rescue
        e ->
          Logger.warning(
            "[AIADIntegration] Callback failed for agent #{agent_id}: #{inspect(e)}"
          )
      end
    end

    # Store in agent's notification queue
    notification_record = %{
      agent_id: agent_id,
      notification: notification,
      delivered_at: DateTime.utc_now(),
      acknowledged: false
    }

    :ets.insert(agent_notifications_table(), {agent_id, notification_record})

    :ok
  end

  @doc """
  Get pending notifications for an agent.
  """
  @spec get_agent_notifications(agent_id()) :: list()
  def get_agent_notifications(agent_id) do
    :ets.lookup(agent_notifications_table(), agent_id)
    |> Enum.map(fn {_id, record} -> record end)
  end

  @doc """
  Acknowledge a notification.
  """
  @spec acknowledge_notification(agent_id(), DateTime.t()) :: :ok
  def acknowledge_notification(agent_id, notification_time) do
    # Update acknowledgment status
    notifications = get_agent_notifications(agent_id)

    updated =
      notifications
      |> Enum.map(fn n ->
        if n.delivered_at == notification_time do
          %{n | acknowledged: true}
        else
          n
        end
      end)

    # Re-insert updated notifications
    Enum.each(updated, fn n ->
      :ets.insert(agent_notifications_table(), {agent_id, n})
    end)

    :ok
  end

  # ============================================================================
  # Decision Evaluation
  # ============================================================================

  defp evaluate_decision_result(_agent_id, _decision, result) do
    cond do
      # VETO triggered - block decision
      result.veto_decision.should_veto ->
        {:blocked, :veto, result.veto_decision.reasoning}

      # HALT recommended - block decision
      result.halt_recommendation.halt_recommended ->
        {:blocked, :halt_recommended,
         "HALT recommended: #{inspect(result.halt_recommendation.halt_type)}"}

      # Critical bifurcation detected - block decision
      result.platform_impact.severity == :critical ->
        {:blocked, :bifurcation_detected, result.detection}

      # High severity - proceed with caution
      result.platform_impact.severity == :high ->
        {:ok, :proceed_with_caution, result.platform_impact.recommended_actions}

      # NABLA violations - proceed with warnings
      result.epistemic_analysis.axioms_violated != [] ->
        violations =
          Enum.map(result.epistemic_analysis.axioms_violated, &Atom.to_string/1)

        {:ok, :proceed_with_caution, ["NABLA axiom violations: #{inspect(violations)}"]}

      # Normal proceed
      true ->
        {:ok, :proceed}
    end
  end

  defp decision_requires_verification?(decision) do
    # High-impact decisions require formal verification
    decision.decision_type in [
      :code_change,
      :deployment,
      :configuration_change,
      :security_operation,
      :data_migration
    ]
  end

  defp extract_decision_signals(decision) do
    # Convert decision context to analyzable signals
    confidence = decision.confidence || 0.5

    # Generate synthetic time series around the confidence value
    [
      confidence - 0.1,
      confidence - 0.05,
      confidence,
      confidence + 0.02,
      confidence - 0.03,
      confidence + 0.01,
      confidence,
      confidence - 0.02,
      confidence + 0.03,
      confidence
    ]
    |> Enum.map(&max(0.0, min(1.0, &1)))
  end

  # ============================================================================
  # Swarm Coordination Helpers
  # ============================================================================

  defp determine_response_strategy(event) do
    case Map.get(event, :severity, :medium) do
      :critical ->
        %{
          type: :defensive,
          halt_operations: true,
          require_acknowledgment: true,
          timeout: :timer.seconds(30)
        }

      :high ->
        %{
          type: :cautious,
          halt_operations: false,
          require_acknowledgment: true,
          timeout: :timer.seconds(60)
        }

      _ ->
        %{
          type: :monitoring,
          halt_operations: false,
          require_acknowledgment: false,
          timeout: :timer.seconds(120)
        }
    end
  end

  defp assign_agent_roles(agents, strategy) do
    # Assign roles based on strategy and agent count
    roles =
      case strategy.type do
        :defensive ->
          [:coordinator, :monitor, :responder, :validator]

        :cautious ->
          [:coordinator, :monitor, :observer]

        :monitoring ->
          [:observer]
      end

    agents
    |> Enum.with_index()
    |> Enum.map(fn {agent_id, idx} ->
      role = Enum.at(roles, rem(idx, length(roles)))
      {agent_id, role}
    end)
  end

  defp execute_agent_role(agent_id, role, _event) do
    Logger.debug("[AIADIntegration] Agent #{agent_id} executing role #{role}")

    # Simulate role execution (in production, this would dispatch to actual agents)
    case role do
      :coordinator ->
        {:ok, %{role: :coordinator, action: :coordinating, agent_id: agent_id}}

      :monitor ->
        {:ok, %{role: :monitor, action: :monitoring, agent_id: agent_id}}

      :responder ->
        {:ok, %{role: :responder, action: :responding, agent_id: agent_id}}

      :validator ->
        {:ok, %{role: :validator, action: :validating, agent_id: agent_id}}

      :observer ->
        {:ok, %{role: :observer, action: :observing, agent_id: agent_id}}

      _ ->
        {:ok, %{role: role, action: :standby, agent_id: agent_id}}
    end
  end

  # ============================================================================
  # Quality Gate Helpers
  # ============================================================================

  defp operation_blocked?(operation, status) do
    # Operations that should be blocked during active bifurcations
    blocked_during_bifurcation = [
      :deployment,
      :major_refactor,
      :schema_migration,
      :security_update
    ]

    status.active_bifurcations > 0 and operation in blocked_during_bifurcation
  end

  # ============================================================================
  # Notification Helpers
  # ============================================================================

  defp get_alert_recipients(alert) do
    registered_agents_table()
    |> :ets.tab2list()
    |> Enum.filter(fn {_agent_id, config} ->
      should_receive_alert?(config, alert)
    end)
  end

  defp should_receive_alert?(config, alert) do
    # Check notification level
    level_ok =
      case {config.notification_level, alert.severity} do
        {:critical, :critical} -> true
        {:high, severity} when severity in [:critical, :high] -> true
        {:medium, severity} when severity in [:critical, :high, :medium] -> true
        {:low, _} -> true
        _ -> false
      end

    # Check domain match
    domain_ok =
      :all in config.domains or alert.type in config.domains

    level_ok and domain_ok
  end

  defp broadcast_via_pubsub(alert) do
    if Code.ensure_loaded?(Phoenix.PubSub) do
      try do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "aiad:bifurcation_alerts",
          {:bifurcation_alert, alert}
        )
      rescue
        ArgumentError -> :ok
        _ -> :ok
      end
    end
  end

  # ============================================================================
  # Infrastructure
  # ============================================================================

  defp ensure_engine do
    case Process.whereis(PrismaticBifurcation.Supreme.UnifiedEngine) do
      nil ->
        {:ok, pid} = UnifiedEngine.start_link(name: UnifiedEngine)
        pid

      pid ->
        pid
    end
  end

  defp registered_agents_table do
    table_name = :bifurcation_registered_agents

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _ ->
        table_name
    end
  end

  defp agent_notifications_table do
    table_name = :bifurcation_agent_notifications

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:bag, :public, :named_table])

      _ ->
        table_name
    end
  end
end
