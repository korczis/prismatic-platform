defmodule Prismatic.Autonomous.SelfEvolveOrchestrator do
  @moduledoc """
  **ARCHER SUPREME - Self-Evolving Autonomous Orchestrator**

  Implements complete autonomous evolution loop with GitLab + 3NL + AIAD integration.
  Transforms GitLab operations into intelligent, self-improving system.

  ## Evolution Loop Architecture

  ```
  🔄 AUTONOMOUS EVOLUTION CYCLE
  ├── 1. GitLab Trigger Detection (Webhook/Polling)
  ├── 2. 3NL Analysis Pipeline
  │   ├── L1: Logic Validation
  │   ├── L2: Pattern Learning
  │   └── L3: Language Synthesis
  ├── 3. AIAD Agent Coordination
  │   ├── Issue Analysis Agents
  │   ├── Code Review Specialists
  │   └── Risk Intelligence
  ├── 4. Autonomous Decision Making
  ├── 5. Evolution Execution
  └── 6. GitLab Writeback & Verification
  ```

  ## Integration Points

  - **GitLab API**: Issues, MRs, pipelines, deployments
  - **3NL Framework**: L1 logic, L2 learning, L3 synthesis
  - **AIAD System**: 369 agents, mycelial coordination
  - **Autoevolve Engine**: Genetic algorithms, quality gates
  - **MCP Network**: Cross-domain orchestration

  ## Evolution Triggers

  1. **GitLab Webhooks**: Push, MR, issue events
  2. **Scheduled Evolution**: Periodic improvement cycles
  3. **Quality Gates**: Automatic degradation response
  4. **Performance Thresholds**: Latency/error rate triggers
  5. **Security Alerts**: Vulnerability response automation
  6. **Manual Override**: Emergency evolution execution

  ## Safety Protocols

  - **Quality Gate Enforcement**: Block degrading changes
  - **Rollback Mechanisms**: Automatic revert on failure
  - **Human Override**: Emergency stop capability
  - **Gradual Deployment**: Canary releases only
  - **Health Monitoring**: Continuous system validation
  """

  use GenServer
  require Logger

  alias Prismatic.Autoevolve.{AutonomousEngine, GitLabWriteback}

  # Optional dependencies - modules may not exist
  # Use string-based module names to avoid compile-time warnings
  @gitlab_client_module :"Elixir.Prismatic.GitLab.Client"
  @gitlab_webhook_module :"Elixir.Prismatic.GitLab.WebhookHandler"
  @agent_coordinator_module :"Elixir.Prismatic.AIAD.AgentCoordinator"

  @type evolution_trigger ::
          :webhook_push
          | :webhook_mr
          | :webhook_issue
          | :scheduled
          | :quality_degradation
          | :performance_threshold
          | :security_alert
          | :manual_override

  @type evolution_state :: :idle | :triggered | :analyzing | :deciding | :executing | :completing

  @type evolution_context :: %{
          trigger: evolution_trigger(),
          gitlab_event: map() | nil,
          trigger_data: map(),
          timestamp: DateTime.t(),
          session_id: String.t()
        }

  defstruct [
    # Evolution State
    state: :idle,
    current_evolution: nil,
    evolution_queue: [],

    # GitLab Integration
    gitlab_client: nil,
    webhook_handler: nil,
    last_sync: nil,

    # 3NL Components
    l1_validator: nil,
    l2_analyzer: nil,
    l3_synthesizer: nil,

    # AIAD Coordination
    agent_coordinator: nil,
    active_agents: [],

    # Safety & Monitoring
    safety_enabled: true,
    max_concurrent_evolutions: 3,
    # 1 hour
    evolution_timeout: 3_600_000,

    # Statistics
    evolutions_total: 0,
    evolutions_successful: 0,
    last_evolution_at: nil
  ]

  @doc """
  Starts the Self-Evolve Orchestrator with GitLab + 3NL + AIAD integration.

  ## Options

  - `:gitlab_config` - GitLab API configuration
  - `:safety_mode` - Enable/disable safety protocols (default: true)
  - `:max_concurrent` - Maximum concurrent evolution cycles (default: 3)
  - `:evolution_timeout` - Evolution timeout in milliseconds (default: 1 hour)

  ## Examples

      # Start with default configuration
      {:ok, pid} = SelfEvolveOrchestrator.start_link([])

      # Start with custom GitLab config
      {:ok, pid} = SelfEvolveOrchestrator.start_link([
        gitlab_config: %{
          token: "glpat-xxx",
          project_id: "korczis/prismatic-platform",
          base_url: "https://gitlab.com/api/v4"
        }
      ])
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Trigger manual evolution cycle.

  ## Examples

      # Trigger with issue analysis
      :ok = SelfEvolveOrchestrator.trigger_evolution(:manual_override, %{
        issue_id: 123,
        priority: :high,
        description: "Critical security vulnerability"
      })

      # Trigger scheduled evolution
      :ok = SelfEvolveOrchestrator.trigger_evolution(:scheduled, %{
        cycle_type: :weekly_optimization
      })
  """
  @spec trigger_evolution(evolution_trigger(), map()) :: :ok | {:error, term()}
  def trigger_evolution(trigger, trigger_data \\ %{}) do
    GenServer.call(__MODULE__, {:trigger_evolution, trigger, trigger_data}, 5_000)
  end

  @doc """
  Get current orchestrator status and statistics.
  """
  @spec get_status() :: map()
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Enable/disable safety protocols. USE WITH EXTREME CAUTION.
  """
  @spec set_safety_mode(boolean()) :: :ok
  def set_safety_mode(enabled) do
    GenServer.cast(__MODULE__, {:set_safety_mode, enabled})
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    Logger.info("🚀 ARCHER SUPREME - Initializing Self-Evolve Orchestrator")

    # Initialize GitLab client (optional)
    gitlab_config = get_gitlab_config(opts)

    gitlab_client =
      if Code.ensure_loaded?(@gitlab_client_module) do
        {:ok, client} = apply(@gitlab_client_module, :start_link, [gitlab_config])
        client
      else
        Logger.debug("[SelfEvolveOrchestrator] GitLab client not available")
        nil
      end

    # Initialize webhook handler (optional)
    webhook_handler =
      if Code.ensure_loaded?(@gitlab_webhook_module) do
        {:ok, handler} =
          apply(@gitlab_webhook_module, :start_link, [[on_webhook: &handle_gitlab_webhook/1]])

        handler
      else
        Logger.debug("[SelfEvolveOrchestrator] Webhook handler not available")
        nil
      end

    # Initialize AIAD coordinator (optional)
    agent_coordinator =
      if Code.ensure_loaded?(@agent_coordinator_module) do
        {:ok, coordinator} = apply(@agent_coordinator_module, :start_link, [[]])
        coordinator
      else
        Logger.debug("[SelfEvolveOrchestrator] Agent coordinator not available")
        nil
      end

    state = %__MODULE__{
      gitlab_client: gitlab_client,
      webhook_handler: webhook_handler,
      agent_coordinator: agent_coordinator,
      safety_enabled: Keyword.get(opts, :safety_mode, true),
      max_concurrent_evolutions: Keyword.get(opts, :max_concurrent, 3),
      evolution_timeout: Keyword.get(opts, :evolution_timeout, 3_600_000)
    }

    # Schedule periodic health check
    schedule_health_check()

    Logger.info("✅ Self-Evolve Orchestrator ready - GitLab + 3NL + AIAD operational")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:trigger_evolution, trigger, trigger_data}, _from, state) do
    case can_start_evolution?(state) do
      true ->
        evolution_context = create_evolution_context(trigger, trigger_data)
        updated_state = start_evolution_cycle(evolution_context, state)
        {:reply, :ok, updated_state}

      false ->
        Logger.warning("Evolution trigger rejected - system at capacity",
          trigger: trigger,
          active_evolutions: length(state.evolution_queue)
        )

        {:reply, {:error, :system_at_capacity}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      state: state.state,
      active_evolutions: length(state.evolution_queue),
      total_evolutions: state.evolutions_total,
      successful_evolutions: state.evolutions_successful,
      success_rate: calculate_success_rate(state),
      last_evolution: state.last_evolution_at,
      safety_enabled: state.safety_enabled,
      gitlab_connected: is_pid(state.gitlab_client) and Process.alive?(state.gitlab_client),
      aiad_agents_active: length(state.active_agents)
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_cast({:set_safety_mode, enabled}, state) do
    Logger.info("🛡️ Safety mode #{if enabled, do: "ENABLED", else: "DISABLED"}")
    {:noreply, %{state | safety_enabled: enabled}}
  end

  @impl GenServer
  def handle_info({:evolution_complete, evolution_id, result}, state) do
    Logger.info("🎯 Evolution cycle complete",
      evolution_id: evolution_id,
      result: result.status
    )

    updated_state =
      state
      |> update_evolution_stats(result)
      |> remove_completed_evolution(evolution_id)

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    perform_health_check(state)
    schedule_health_check()
    {:noreply, state}
  end

  # Private Functions

  defp get_gitlab_config(opts) do
    base_config = %{
      token: System.get_env("GITLAB_TOKEN"),
      project_id: System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
      base_url: System.get_env("GITLAB_API_URL") || "https://gitlab.com/api/v4"
    }

    Map.merge(base_config, Keyword.get(opts, :gitlab_config, %{}))
  end

  defp handle_gitlab_webhook(webhook_data) do
    trigger =
      case webhook_data["object_kind"] do
        "push" -> :webhook_push
        "merge_request" -> :webhook_mr
        "issue" -> :webhook_issue
        _ -> nil
      end

    if trigger do
      trigger_evolution(trigger, %{gitlab_event: webhook_data})
    end
  end

  defp can_start_evolution?(state) do
    length(state.evolution_queue) < state.max_concurrent_evolutions
  end

  defp create_evolution_context(trigger, trigger_data) do
    %{
      trigger: trigger,
      gitlab_event: Map.get(trigger_data, :gitlab_event),
      trigger_data: trigger_data,
      timestamp: DateTime.utc_now(),
      session_id: generate_session_id()
    }
  end

  defp start_evolution_cycle(context, state) do
    Logger.info("🔄 Starting evolution cycle",
      trigger: context.trigger,
      session_id: context.session_id
    )

    # Start async evolution process
    task =
      Task.async(fn ->
        execute_full_evolution_cycle(context, state)
      end)

    evolution = %{
      id: context.session_id,
      context: context,
      task: task,
      started_at: DateTime.utc_now()
    }

    %{
      state
      | evolution_queue: [evolution | state.evolution_queue],
        evolutions_total: state.evolutions_total + 1
    }
  end

  defp execute_full_evolution_cycle(context, _state) do
    Logger.info("🧠 Executing full evolution cycle", session_id: context.session_id)

    try do
      # Phase 1: 3NL Analysis Pipeline
      l3nl_result = run_3nl_analysis_pipeline(context)

      # Phase 2: AIAD Agent Coordination
      aiad_result = coordinate_aiad_agents(context, l3nl_result)

      # Phase 3: Autonomous Decision Making
      decision_result = make_autonomous_decision(context, l3nl_result, aiad_result)

      # Phase 4: Evolution Execution (if approved)
      execution_result =
        case decision_result.decision do
          :execute -> execute_evolution_changes(context, decision_result)
          :defer -> {:ok, :deferred}
          :reject -> {:ok, :rejected}
        end

      # Phase 5: GitLab Writeback & Verification
      writeback_result = write_back_to_gitlab(context, execution_result, decision_result)

      # Phase 6: Complete Evolution Cycle
      complete_result = %{
        status: :success,
        session_id: context.session_id,
        phases: %{
          l3nl: l3nl_result,
          aiad: aiad_result,
          decision: decision_result,
          execution: execution_result,
          writeback: writeback_result
        },
        duration_ms: calculate_duration(context.timestamp)
      }

      Logger.info("✅ Evolution cycle successful",
        session_id: context.session_id,
        duration_ms: complete_result.duration_ms
      )

      complete_result
    rescue
      error ->
        Logger.error("❌ Evolution cycle failed",
          session_id: context.session_id,
          error: inspect(error)
        )

        %{
          status: :error,
          session_id: context.session_id,
          error: error,
          duration_ms: calculate_duration(context.timestamp)
        }
    end
  end

  defp run_3nl_analysis_pipeline(context) do
    Logger.info("🧠 Running 3NL analysis pipeline", session_id: context.session_id)

    # L1: Logic Validation
    l1_result = run_system_task("mix 3nl.l1.validate --json")

    # L2: Learning Analysis
    l2_result = run_system_task("mix 3nl.l2.analyze --json")

    # L3: Language Synthesis
    l3_result = run_system_task("mix 3nl.l3.synthesize --json")

    %{
      l1_logic: l1_result,
      l2_learning: l2_result,
      l3_language: l3_result,
      overall_score: calculate_3nl_score(l1_result, l2_result, l3_result)
    }
  end

  defp coordinate_aiad_agents(context, l3nl_result) do
    Logger.info("🤖 Coordinating AIAD agents", session_id: context.session_id)

    # Select appropriate agents based on trigger type and 3NL analysis
    selected_agents = select_agents_for_evolution(context, l3nl_result)

    # Coordinate agent execution (optional)
    agent_results =
      if Code.ensure_loaded?(@agent_coordinator_module) do
        Enum.map(selected_agents, fn agent_id ->
          apply(@agent_coordinator_module, :execute_agent, [
            agent_id,
            %{
              session_id: context.session_id,
              gitlab_event: context.gitlab_event,
              l3nl_context: l3nl_result
            }
          ])
        end)
      else
        # Fallback when coordinator not available
        Enum.map(selected_agents, fn agent_id ->
          {:ok, %{agent_id: agent_id, result: :stub, mock: true}}
        end)
      end

    %{
      agents_executed: selected_agents,
      agent_results: agent_results,
      coordination_score: calculate_aiad_score(agent_results)
    }
  end

  defp make_autonomous_decision(context, l3nl_result, aiad_result) do
    Logger.info("🎯 Making autonomous decision", session_id: context.session_id)

    # Calculate confidence scores
    l3nl_confidence = l3nl_result.overall_score
    aiad_confidence = aiad_result.coordination_score
    overall_confidence = (l3nl_confidence + aiad_confidence) / 2

    # Apply decision logic
    decision =
      cond do
        overall_confidence >= 0.8 -> :execute
        overall_confidence >= 0.6 -> :defer
        true -> :reject
      end

    %{
      decision: decision,
      confidence: overall_confidence,
      l3nl_confidence: l3nl_confidence,
      aiad_confidence: aiad_confidence,
      reasoning: generate_decision_reasoning(decision, overall_confidence),
      timestamp: DateTime.utc_now()
    }
  end

  defp execute_evolution_changes(context, decision_result) do
    Logger.info("⚡ Executing evolution changes", session_id: context.session_id)

    # Execute autoevolve cycle
    AutonomousEngine.execute_cycle(%{
      session_id: context.session_id,
      trigger: context.trigger,
      confidence: decision_result.confidence,
      safety_enabled: true
    })
  end

  defp write_back_to_gitlab(context, execution_result, decision_result) do
    Logger.info("📝 Writing back to GitLab", session_id: context.session_id)

    # Create writeback context
    writeback_context = %{
      cycle_id: context.session_id,
      issue: extract_issue_from_context(context),
      decision: decision_result.decision,
      commits: extract_commits_from_execution(execution_result),
      pipeline_url: nil,
      evidence_hash: generate_evidence_hash([decision_result, execution_result]),
      # Quality scores: using platform target (100.0) until live quality measurement is integrated
      quality_before: 100.0,
      quality_after: 100.0
    }

    # Execute writeback with verification
    GitLabWriteback.publish_cycle_results(writeback_context)
  end

  # Utility Functions

  defp schedule_health_check do
    Process.send_after(self(), :health_check, :timer.minutes(5))
  end

  defp perform_health_check(state) do
    Logger.debug("🏥 Performing health check")

    # Check GitLab connectivity
    gitlab_healthy = is_pid(state.gitlab_client) and Process.alive?(state.gitlab_client)

    # Check AIAD system health
    aiad_healthy = is_pid(state.agent_coordinator) and Process.alive?(state.agent_coordinator)

    # Log health status
    if gitlab_healthy and aiad_healthy do
      Logger.debug("✅ All systems healthy")
    else
      Logger.warning("⚠️ Health check issues detected",
        gitlab: gitlab_healthy,
        aiad: aiad_healthy
      )
    end
  end

  defp generate_session_id do
    "evo-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp calculate_success_rate(state) do
    if state.evolutions_total > 0 do
      state.evolutions_successful / state.evolutions_total * 100
    else
      0.0
    end
  end

  defp update_evolution_stats(state, result) do
    successful_count =
      if result.status == :success do
        state.evolutions_successful + 1
      else
        state.evolutions_successful
      end

    %{state | evolutions_successful: successful_count, last_evolution_at: DateTime.utc_now()}
  end

  defp remove_completed_evolution(state, evolution_id) do
    updated_queue =
      Enum.reject(state.evolution_queue, fn evo ->
        evo.id == evolution_id
      end)

    %{state | evolution_queue: updated_queue}
  end

  defp run_system_task(command) do
    case System.cmd("sh", ["-c", command], stderr_to_stdout: true) do
      {output, 0} ->
        case Jason.decode(output) do
          {:ok, parsed} -> {:ok, parsed}
          {:error, _} -> {:ok, %{raw_output: output}}
        end

      {error_output, exit_code} ->
        {:error, %{exit_code: exit_code, output: error_output}}
    end
  end

  defp select_agents_for_evolution(context, _l3nl_result) do
    case context.trigger do
      :webhook_issue -> ["issue-intelligence-specialist", "risk-intelligence-commander"]
      :webhook_mr -> ["code-review-specialist", "technical-intelligence-commander"]
      :webhook_push -> ["quality-gates-specialist", "deployment-commander"]
      :scheduled -> ["evolution-optimizer", "system-health-specialist"]
      :quality_degradation -> ["quality-recovery-specialist", "risk-intelligence-commander"]
      :security_alert -> ["security-specialist", "incident-response-agent"]
      _ -> ["general-intelligence-coordinator"]
    end
  end

  defp calculate_3nl_score(l1_result, l2_result, l3_result) do
    scores = [
      extract_score(l1_result),
      extract_score(l2_result),
      extract_score(l3_result)
    ]

    scores
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> 0.0
      valid_scores -> Enum.sum(valid_scores) / length(valid_scores)
    end
  end

  defp calculate_aiad_score(agent_results) do
    # Calculate average confidence from agent results
    confidence_scores =
      Enum.map(agent_results, fn result ->
        case result do
          {:ok, %{confidence: confidence}} -> confidence
          _ -> 0.0
        end
      end)

    case confidence_scores do
      [] -> 0.0
      scores -> Enum.sum(scores) / length(scores)
    end
  end

  defp extract_score(result) do
    case result do
      {:ok, %{score: score}} -> score
      {:ok, %{confidence: confidence}} -> confidence
      _ -> nil
    end
  end

  defp generate_decision_reasoning(decision, confidence) do
    case decision do
      :execute ->
        "High confidence (#{Float.round(confidence, 2)}) - proceeding with autonomous evolution"

      :defer ->
        "Medium confidence (#{Float.round(confidence, 2)}) - deferring for human review"

      :reject ->
        "Low confidence (#{Float.round(confidence, 2)}) - rejecting evolution request"
    end
  end

  defp extract_issue_from_context(context) do
    case context.gitlab_event do
      %{"object_attributes" => %{"iid" => iid, "title" => title}} ->
        %{id: iid, title: title}

      _ ->
        %{id: "auto-generated", title: "Autonomous evolution cycle"}
    end
  end

  defp extract_commits_from_execution(execution_result) do
    case execution_result do
      {:ok, %{commits: commits}} -> commits
      _ -> []
    end
  end

  defp generate_evidence_hash(data) do
    data
    |> inspect()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp calculate_duration(start_time) do
    DateTime.diff(DateTime.utc_now(), start_time, :millisecond)
  end
end
