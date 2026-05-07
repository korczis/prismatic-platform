# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.OSINT.ResponseCoordinator do
  @moduledoc """
  ARCHER SUPREME Response Coordination Engine

  Central coordination system for automatic tactical responses with real-time
  multi-agent orchestration and Czech Republic specialized response protocols.

  ## Core Functions

  1. **Response Orchestration** - Coordinate multiple response types simultaneously
  2. **Agent Task Distribution** - Distribute tasks across specialized agent teams
  3. **Real-time Monitoring** - Track response execution and agent performance
  4. **Escalation Management** - Automatic escalation based on response effectiveness
  5. **Czech Protocol Integration** - Czech-specific response coordination

  ## Response Types Supported

  - `:alert_only` - Notification and logging coordination
  - `:investigation` - OSINT investigation orchestration
  - `:containment` - Threat containment coordination
  - `:coordination` - Multi-agency tactical coordination
  - `:emergency` - Emergency response protocol activation

  ## Agent Teams

  - **ALPHA Squad** - Critical operations and emergency response
  - **BRAVO Squad** - Intelligence gathering and analysis
  - **CHARLIE Squad** - Czech specialized operations
  - **DELTA Squad** - Technical containment and mitigation

  Authority: COSMIC CLEARANCE
  Mission: Automatic OSINT Tactical Response
  """

  use GenServer
  require Logger

  @type response_id :: String.t()
  @type agent_id :: String.t()
  @type response_request :: %{
          response_id: response_id(),
          response_type: response_type(),
          intelligence_data: map(),
          threat_assessment: map(),
          czech_context: map(),
          priority: priority_level(),
          coordination_requirements: map()
        }

  @type response_type :: :alert_only | :investigation | :containment | :coordination | :emergency

  @type priority_level :: :low | :normal | :high | :critical | :emergency

  @type coordination_state :: %{
          coordinator_id: String.t(),
          active_responses: map(),
          agent_assignments: map(),
          response_metrics: map(),
          czech_protocols: map(),
          escalation_rules: map()
        }

  @type task_assignment :: %{
          task_id: String.t(),
          agent_id: agent_id(),
          task_type: String.t(),
          task_data: map(),
          status: task_status(),
          assigned_at: DateTime.t(),
          deadline: DateTime.t(),
          priority: priority_level()
        }

  @type task_status :: :pending | :in_progress | :completed | :failed | :timeout

  # Response timing constants
  # 30 seconds for alerts
  @response_timeout_alert 30_000
  # 5 minutes for investigations
  @response_timeout_investigation 300_000
  # 1 minute for containment
  @response_timeout_containment 60_000
  # 10 minutes for coordination
  @response_timeout_coordination 600_000
  # 30 seconds for emergency
  @response_timeout_emergency 30_000

  # Agent team definitions
  @agent_teams %{
    alpha_squad: [
      "alpha-squad-critical-ops",
      "emergency-response-specialist",
      "incident-response-agent",
      "tactical-command"
    ],
    bravo_squad: [
      "bravo-squad-intelligence",
      "osint-engines-specialist",
      "intelligence-fusion-coordinator",
      "risk-intelligence-commander"
    ],
    charlie_squad: [
      "czech-legal-supervisor",
      "czech-business-intelligence-specialist",
      "eu-institutions-intelligence-commander",
      "business-financial-intelligence-commander"
    ],
    delta_squad: [
      "cyber-threat-intelligence-commander",
      "penetration-testing-specialist",
      "network-security-specialist",
      "containment-specialist"
    ]
  }

  defstruct [
    :coordinator_id,
    :active_responses,
    :agent_assignments,
    :response_metrics,
    :czech_protocols,
    :escalation_rules
  ]

  @type t :: %__MODULE__{
          coordinator_id: String.t(),
          active_responses: map(),
          agent_assignments: map(),
          response_metrics: map(),
          czech_protocols: map(),
          escalation_rules: map()
        }

  # Client API

  @doc """
  Start the Response Coordinator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    coordinator_id = Keyword.get(opts, :coordinator_id, generate_coordinator_id())
    GenServer.start_link(__MODULE__, opts, name: via_registry(coordinator_id))
  end

  @doc """
  Coordinate automatic tactical response.

  Main entry point for response coordination. Takes response requirements
  and orchestrates the appropriate agent teams and response protocols.
  """
  @spec coordinate_response(response_request()) :: {:ok, map()} | {:error, term()}
  def coordinate_response(request) do
    coordinator_id = determine_coordinator_id(request)

    GenServer.call(
      via_registry(coordinator_id),
      {:coordinate_response, request},
      get_response_timeout(request.response_type)
    )
  end

  @doc """
  Get current status of response coordination.
  """
  @spec get_coordination_status(String.t()) :: {:ok, map()} | {:error, term()}
  def get_coordination_status(coordinator_id \\ default_coordinator_id()) do
    GenServer.call(via_registry(coordinator_id), :get_coordination_status, 5_000)
  end

  @doc """
  Get detailed response metrics and agent performance.
  """
  @spec get_response_metrics(String.t()) :: {:ok, map()} | {:error, term()}
  def get_response_metrics(coordinator_id \\ default_coordinator_id()) do
    GenServer.call(via_registry(coordinator_id), :get_response_metrics, 5_000)
  end

  @doc """
  Emergency stop all coordinated responses.
  """
  @spec emergency_stop_all(String.t()) :: :ok
  def emergency_stop_all(coordinator_id \\ default_coordinator_id()) do
    GenServer.call(via_registry(coordinator_id), :emergency_stop_all, 5_000)
  end

  # GenServer Implementation

  @impl GenServer
  def init(opts) do
    coordinator_id = Keyword.get(opts, :coordinator_id, generate_coordinator_id())

    state = %__MODULE__{
      coordinator_id: coordinator_id,
      active_responses: %{},
      agent_assignments: %{},
      response_metrics: initialize_metrics(),
      czech_protocols: initialize_czech_protocols(),
      escalation_rules: initialize_escalation_rules()
    }

    Logger.info("🎯 ARCHER SUPREME Response Coordinator initialized: #{coordinator_id}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:coordinate_response, request}, _from, state) do
    Logger.info("⚡ Coordinating response: #{request.response_id} (#{request.response_type})")

    start_time = System.monotonic_time(:millisecond)

    case execute_response_coordination(request, state) do
      {:ok, coordination_result, updated_state} ->
        execution_time = System.monotonic_time(:millisecond) - start_time

        final_result = Map.put(coordination_result, :coordination_time_ms, execution_time)

        # Update metrics
        metrics = update_coordination_metrics(state.response_metrics, final_result)
        final_state = %{updated_state | response_metrics: metrics}

        Logger.info(
          "✅ Response coordination completed: #{request.response_id} (#{execution_time}ms)"
        )

        {:reply, {:ok, final_result}, final_state}

      {:error, reason} ->
        Logger.error("❌ Response coordination failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_coordination_status, _from, state) do
    status = %{
      coordinator_id: state.coordinator_id,
      active_responses: map_size(state.active_responses),
      active_agents: count_active_agents(state.agent_assignments),
      response_queue: count_pending_responses(state.active_responses),
      system_health: assess_coordination_health(state)
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:get_response_metrics, _from, state) do
    {:reply, {:ok, state.response_metrics}, state}
  end

  @impl GenServer
  def handle_call(:emergency_stop_all, _from, state) do
    Logger.critical("🚨 EMERGENCY STOP ALL RESPONSES")

    # Cancel all active responses
    Enum.each(state.active_responses, fn {response_id, _response} ->
      Logger.info("Cancelling response: #{response_id}")
      cancel_response_execution(response_id, state)
    end)

    # Cancel all agent assignments
    Enum.each(state.agent_assignments, fn {task_id, assignment} ->
      Logger.info("Cancelling agent task: #{task_id} (#{assignment.agent_id})")
      cancel_agent_task(task_id, assignment)
    end)

    updated_state = %{state | active_responses: %{}, agent_assignments: %{}}

    {:reply, :ok, updated_state}
  end

  # Core Coordination Logic

  @spec execute_response_coordination(response_request(), t()) ::
          {:ok, map(), t()} | {:error, term()}
  defp execute_response_coordination(request, state) do
    with {:ok, response_plan} <- create_response_plan(request),
         {:ok, agent_assignments} <- assign_agent_teams(response_plan, request),
         {:ok, czech_coordination} <- coordinate_czech_protocols(request, state),
         {:ok, execution_result} <-
           execute_coordinated_response(response_plan, agent_assignments, czech_coordination) do
      coordination_result = %{
        response_id: request.response_id,
        response_plan: response_plan,
        agent_assignments: agent_assignments,
        czech_coordination: czech_coordination,
        execution_result: execution_result,
        coordination_status: :completed,
        agents_deployed: length(agent_assignments),
        success_rate: calculate_success_rate(agent_assignments),
        escalation_required: determine_escalation_requirement(execution_result)
      }

      # Update state with new assignments
      updated_responses =
        Map.put(state.active_responses, request.response_id, coordination_result)

      updated_assignments = merge_agent_assignments(state.agent_assignments, agent_assignments)

      updated_state = %{
        state
        | active_responses: updated_responses,
          agent_assignments: updated_assignments
      }

      {:ok, coordination_result, updated_state}
    end
  end

  @spec create_response_plan(response_request()) :: {:ok, map()} | {:error, term()}
  defp create_response_plan(request) do
    Logger.info("📋 Creating response plan for: #{request.response_type}")

    plan = %{
      response_type: request.response_type,
      agent_teams_required: determine_required_agent_teams(request),
      task_breakdown: create_task_breakdown(request),
      coordination_sequence: create_coordination_sequence(request),
      success_criteria: define_success_criteria(request),
      escalation_triggers: define_escalation_triggers(request),
      czech_protocols_required: request.czech_context != %{}
    }

    {:ok, plan}
  end

  @spec assign_agent_teams(map(), response_request()) ::
          {:ok, [task_assignment()]} | {:error, term()}
  defp assign_agent_teams(response_plan, request) do
    Logger.info("👥 Assigning agent teams for response: #{request.response_id}")

    assignments =
      Enum.flat_map(response_plan.agent_teams_required, fn team ->
        create_team_assignments(team, response_plan, request)
      end)

    {:ok, assignments}
  end

  @spec coordinate_czech_protocols(response_request(), t()) :: {:ok, map()} | {:error, term()}
  defp coordinate_czech_protocols(request, state) do
    if Map.get(request.czech_context, :enabled, false) do
      Logger.info("🇨🇿 Coordinating Czech protocols")

      czech_coordination = %{
        protocols_activated: state.czech_protocols,
        business_registry_coordination: coordinate_ares_integration(request),
        legal_system_coordination: coordinate_legal_checks(request),
        regulatory_compliance: ensure_czech_compliance(request),
        multi_agency_coordination: coordinate_czech_agencies(request)
      }

      {:ok, czech_coordination}
    else
      {:ok, %{czech_protocols_enabled: false}}
    end
  end

  @spec execute_coordinated_response(map(), [task_assignment()], map()) ::
          {:ok, map()} | {:error, term()}
  defp execute_coordinated_response(response_plan, agent_assignments, czech_coordination) do
    Logger.info("🚀 Executing coordinated response with #{length(agent_assignments)} agents")

    # Execute tasks based on coordination sequence
    execution_results =
      Enum.map(response_plan.coordination_sequence, fn phase ->
        execute_coordination_phase(phase, agent_assignments, czech_coordination)
      end)

    # Aggregate results
    execution_summary = %{
      phases_executed: length(execution_results),
      phase_results: execution_results,
      overall_success: Enum.all?(execution_results, &(&1.status == :completed)),
      total_tasks_executed: count_total_tasks(execution_results),
      agent_performance: analyze_agent_performance(agent_assignments),
      czech_integration_status: Map.get(czech_coordination, :coordination_status, :not_applicable)
    }

    {:ok, execution_summary}
  end

  # Agent Team Management

  @spec determine_required_agent_teams(response_request()) :: [atom()]
  defp determine_required_agent_teams(request) do
    base_teams =
      case request.response_type do
        :alert_only -> [:bravo_squad]
        :investigation -> [:bravo_squad, :charlie_squad]
        :containment -> [:alpha_squad, :delta_squad]
        :coordination -> [:alpha_squad, :bravo_squad, :charlie_squad]
        :emergency -> [:alpha_squad, :bravo_squad, :charlie_squad, :delta_squad]
      end

    # Add Czech team if Czech context is present
    if Map.get(request.czech_context, :enabled, false) do
      base_teams ++ [:charlie_squad]
    else
      base_teams
    end
    |> Enum.uniq()
  end

  @spec create_team_assignments(atom(), map(), response_request()) :: [task_assignment()]
  defp create_team_assignments(team, response_plan, request) do
    team_agents = Map.get(@agent_teams, team, [])
    team_tasks = get_team_tasks(team, response_plan, request)

    Enum.zip(team_agents, team_tasks)
    |> Enum.map(fn {agent_id, task} ->
      %{
        task_id: generate_task_id(),
        agent_id: agent_id,
        task_type: task.type,
        task_data: task.data,
        status: :pending,
        assigned_at: DateTime.utc_now() |> DateTime.truncate(:second),
        deadline: calculate_task_deadline(task, request.priority),
        priority: request.priority
      }
    end)
  end

  @spec get_team_tasks(atom(), map(), response_request()) :: [map()]
  defp get_team_tasks(team, response_plan, request) do
    base_tasks = Map.get(response_plan.task_breakdown, team, [])

    case team do
      :alpha_squad ->
        create_alpha_squad_tasks(request, base_tasks)

      :bravo_squad ->
        create_bravo_squad_tasks(request, base_tasks)

      :charlie_squad ->
        create_charlie_squad_tasks(request, base_tasks)

      :delta_squad ->
        create_delta_squad_tasks(request, base_tasks)

      _ ->
        base_tasks
    end
  end

  @spec create_alpha_squad_tasks(response_request(), [map()]) :: [map()]
  defp create_alpha_squad_tasks(request, _base_tasks) do
    [
      %{
        type: "critical_response_coordination",
        data: %{
          response_id: request.response_id,
          threat_level: extract_threat_level(request.threat_assessment),
          coordination_mode: :immediate
        }
      },
      %{
        type: "emergency_protocol_activation",
        data: %{
          emergency_type: request.response_type,
          escalation_level: determine_escalation_level(request.priority)
        }
      }
    ]
  end

  @spec create_bravo_squad_tasks(response_request(), [map()]) :: [map()]
  defp create_bravo_squad_tasks(request, _base_tasks) do
    [
      %{
        type: "intelligence_gathering",
        data: %{
          target_identifier: request.intelligence_data.identifier,
          intelligence_scope: :comprehensive,
          priority: request.priority
        }
      },
      %{
        type: "threat_analysis",
        data: %{
          threat_indicators: extract_threat_indicators(request.threat_assessment),
          analysis_depth: :detailed
        }
      }
    ]
  end

  @spec create_charlie_squad_tasks(response_request(), [map()]) :: [map()]
  defp create_charlie_squad_tasks(request, _base_tasks) do
    [
      %{
        type: "czech_business_intelligence",
        data: %{
          business_ico: Map.get(request.czech_context, :business_ico),
          regulatory_context: true
        }
      },
      %{
        type: "legal_background_check",
        data: %{
          target: request.intelligence_data.identifier,
          czech_legal_system: true
        }
      }
    ]
  end

  @spec create_delta_squad_tasks(response_request(), [map()]) :: [map()]
  defp create_delta_squad_tasks(request, _base_tasks) do
    [
      %{
        type: "threat_containment",
        data: %{
          threat_vector: extract_threat_vector(request.threat_assessment),
          containment_scope: determine_containment_scope(request)
        }
      },
      %{
        type: "technical_mitigation",
        data: %{
          mitigation_strategy: determine_mitigation_strategy(request.threat_assessment),
          urgency: request.priority
        }
      }
    ]
  end

  # Czech Protocol Coordination

  @spec coordinate_ares_integration(response_request()) :: map()
  defp coordinate_ares_integration(request) do
    case Map.get(request.czech_context, :business_ico) do
      nil ->
        %{ares_integration: false, reason: "no_business_ico"}

      ico ->
        %{
          ares_integration: true,
          business_ico: ico,
          ares_lookup_scheduled: true,
          integration_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
    end
  end

  @spec coordinate_legal_checks(response_request()) :: map()
  defp coordinate_legal_checks(request) do
    %{
      czech_legal_checks: true,
      commercial_register: true,
      court_cases_check: true,
      insolvency_check: true,
      target_identifier: request.intelligence_data.identifier,
      checks_scheduled: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec ensure_czech_compliance(response_request()) :: map()
  defp ensure_czech_compliance(_request) do
    %{
      gdpr_compliance: true,
      czech_cybersecurity_act: true,
      data_protection_assured: true,
      compliance_verified: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec coordinate_czech_agencies(response_request()) :: map()
  defp coordinate_czech_agencies(request) do
    relevant_agencies = determine_relevant_czech_agencies(request)

    %{
      agencies_coordinated: relevant_agencies,
      coordination_protocols: "official",
      notification_sent: relevant_agencies != [],
      coordination_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec determine_relevant_czech_agencies(response_request()) :: [String.t()]
  defp determine_relevant_czech_agencies(request) do
    agencies = []

    # Add NUKIB for cybersecurity threats
    agencies =
      case request.response_type do
        type when type in [:containment, :coordination, :emergency] ->
          ["NUKIB"] ++ agencies

        _ ->
          agencies
      end

    # Add Police for criminal activities
    if request.priority in [:critical, :emergency] do
      ["Czech_Police"] ++ agencies
    else
      agencies
    end
  end

  # Response Execution

  @spec execute_coordination_phase(map(), [task_assignment()], map()) :: map()
  defp execute_coordination_phase(phase, agent_assignments, czech_coordination) do
    Logger.info("⚡ Executing coordination phase: #{phase.name}")

    phase_assignments = filter_assignments_for_phase(agent_assignments, phase)

    # Execute assignments for this phase
    task_results =
      Enum.map(phase_assignments, fn assignment ->
        execute_agent_task(assignment, czech_coordination)
      end)

    %{
      phase_name: phase.name,
      status: determine_phase_status(task_results),
      tasks_executed: length(task_results),
      task_results: task_results,
      execution_time: calculate_phase_execution_time(task_results),
      success_rate: calculate_phase_success_rate(task_results)
    }
  end

  @spec execute_agent_task(task_assignment(), map()) :: map()
  defp execute_agent_task(assignment, czech_coordination) do
    Logger.info("🤖 Executing agent task: #{assignment.task_id} (#{assignment.agent_id})")

    start_time = System.monotonic_time(:millisecond)

    # Mock task execution - in production would coordinate with actual agents
    task_result = %{
      task_id: assignment.task_id,
      agent_id: assignment.agent_id,
      task_type: assignment.task_type,
      # Mock success
      status: :completed,
      # 500-2500ms
      execution_time_ms: :rand.uniform(2000) + 500,
      result_data: simulate_task_result(assignment.task_type, czech_coordination),
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    execution_time = System.monotonic_time(:millisecond) - start_time
    Logger.info("✅ Agent task completed: #{assignment.task_id} (#{execution_time}ms)")

    task_result
  end

  @spec simulate_task_result(String.t(), map()) :: map()
  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_task_result("intelligence_gathering", _czech_coordination) do
    %{
      intelligence_collected: true,
      data_points: :rand.uniform(10) + 5,
      # 60-100%
      confidence_score: :rand.uniform(40) + 60,
      sources_consulted: ["osint_engines", "social_media", "public_records"]
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_task_result("threat_analysis", _czech_coordination) do
    %{
      threat_assessed: true,
      threat_level: Enum.random([:low, :medium, :high]),
      threat_indicators: :rand.uniform(5) + 1,
      # 70-100%
      analysis_confidence: :rand.uniform(30) + 70
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_task_result("czech_business_intelligence", czech_coordination) do
    %{
      business_intelligence_gathered: true,
      ares_data_available: Map.get(czech_coordination, :ares_integration, false),
      legal_checks_completed: true,
      regulatory_compliance: :compliant
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_task_result("threat_containment", _czech_coordination) do
    %{
      containment_executed: true,
      # 70-100%
      containment_effectiveness: :rand.uniform(30) + 70,
      containment_measures: ["network_isolation", "account_suspension", "access_control"]
    }
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_task_result(_task_type, _czech_coordination) do
    %{
      task_completed: true,
      success: true,
      mock_result: true
    }
  end

  # Utility Functions

  @spec generate_coordinator_id() :: String.t()
  defp generate_coordinator_id do
    "coord_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  @spec generate_task_id() :: String.t()
  defp generate_task_id do
    "task_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  @spec via_registry(String.t()) :: {:via, Registry, {Registry.PrismaticRC, String.t()}}
  defp via_registry(coordinator_id) do
    {:via, Registry, {Registry.PrismaticRC, coordinator_id}}
  end

  @spec default_coordinator_id() :: String.t()
  defp default_coordinator_id, do: "default_coord"

  @spec determine_coordinator_id(response_request()) :: String.t()
  defp determine_coordinator_id(_request) do
    # For now, use default coordinator. Could be enhanced to select based on request type
    default_coordinator_id()
  end

  @spec get_response_timeout(response_type()) :: integer()
  defp get_response_timeout(:alert_only), do: @response_timeout_alert
  defp get_response_timeout(:investigation), do: @response_timeout_investigation
  defp get_response_timeout(:containment), do: @response_timeout_containment
  defp get_response_timeout(:coordination), do: @response_timeout_coordination
  defp get_response_timeout(:emergency), do: @response_timeout_emergency

  @spec initialize_metrics() :: map()
  defp initialize_metrics do
    %{
      total_responses_coordinated: 0,
      responses_by_type: %{},
      avg_coordination_time_ms: 0,
      agent_performance_metrics: %{},
      success_rates: %{},
      czech_protocol_usage: 0,
      last_reset: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec initialize_czech_protocols() :: map()
  defp initialize_czech_protocols do
    %{
      ares_integration: true,
      # Future feature
      justice_cz_integration: false,
      nukib_coordination: true,
      gdpr_compliance: true,
      cybersecurity_act_compliance: true,
      multi_agency_protocols: ["NUKIB", "Czech_Police", "Financial_Intelligence"]
    }
  end

  @spec initialize_escalation_rules() :: map()
  defp initialize_escalation_rules do
    %{
      auto_escalation_enabled: true,
      escalation_triggers: [
        %{condition: "agent_failure_rate > 50%", action: :escalate_priority},
        %{condition: "response_time > timeout", action: :add_resources},
        %{condition: "threat_level = critical", action: :activate_emergency_protocols}
      ],
      escalation_contacts: ["tactical-command", "supreme-coordinator"],
      czech_escalation_contacts: ["NUKIB", "Czech_CERT"]
    }
  end

  @spec update_coordination_metrics(map(), map()) :: map()
  defp update_coordination_metrics(metrics, result) do
    metrics
    |> Map.update!(:total_responses_coordinated, &(&1 + 1))
    |> Map.update!(:responses_by_type, fn types ->
      response_type = result.response_plan.response_type
      Map.update(types, response_type, 1, &(&1 + 1))
    end)
  end

  # Helper Functions

  @spec count_active_agents(map()) :: integer()
  defp count_active_agents(agent_assignments) do
    agent_assignments
    |> Map.values()
    |> Enum.count(fn assignment -> assignment.status in [:pending, :in_progress] end)
  end

  @spec count_pending_responses(map()) :: integer()
  defp count_pending_responses(active_responses) do
    active_responses
    |> Map.values()
    |> Enum.count(fn response -> response.coordination_status != :completed end)
  end

  @spec assess_coordination_health(t()) :: atom()
  defp assess_coordination_health(state) do
    active_count = map_size(state.active_responses)
    agent_count = count_active_agents(state.agent_assignments)

    cond do
      active_count == 0 and agent_count == 0 -> :healthy
      active_count < 5 and agent_count < 20 -> :healthy
      active_count < 10 and agent_count < 40 -> :degraded
      true -> :overloaded
    end
  end

  @spec cancel_response_execution(response_id(), t()) :: :ok
  defp cancel_response_execution(response_id, _state) do
    # Mock implementation - would cancel actual response execution
    Logger.info("Cancelling response execution: #{response_id}")
    :ok
  end

  @spec cancel_agent_task(String.t(), task_assignment()) :: :ok
  defp cancel_agent_task(task_id, assignment) do
    # Mock implementation - would cancel actual agent task
    Logger.info("Cancelling agent task: #{task_id} for agent #{assignment.agent_id}")
    :ok
  end

  @spec create_task_breakdown(response_request()) :: map()
  defp create_task_breakdown(request) do
    %{
      alpha_squad: create_alpha_tasks(request),
      bravo_squad: create_bravo_tasks(request),
      charlie_squad: create_charlie_tasks(request),
      delta_squad: create_delta_tasks(request)
    }
  end

  @spec create_coordination_sequence(response_request()) :: [map()]
  defp create_coordination_sequence(request) do
    case request.response_type do
      :alert_only ->
        [
          %{name: "immediate_notification", priority: :high, duration_ms: 5_000}
        ]

      :investigation ->
        [
          %{name: "intelligence_gathering", priority: :high, duration_ms: 30_000},
          %{name: "analysis_and_correlation", priority: :medium, duration_ms: 60_000}
        ]

      :containment ->
        [
          %{name: "threat_assessment", priority: :critical, duration_ms: 10_000},
          %{name: "containment_execution", priority: :critical, duration_ms: 30_000}
        ]

      :coordination ->
        [
          %{name: "multi_agency_notification", priority: :high, duration_ms: 15_000},
          %{name: "intelligence_sharing", priority: :high, duration_ms: 45_000},
          %{name: "coordinated_response", priority: :medium, duration_ms: 120_000}
        ]

      :emergency ->
        [
          %{name: "emergency_protocols", priority: :critical, duration_ms: 5_000},
          %{name: "immediate_containment", priority: :critical, duration_ms: 15_000},
          %{name: "full_coordination", priority: :high, duration_ms: 60_000}
        ]
    end
  end

  @spec define_success_criteria(response_request()) :: [String.t()]
  defp define_success_criteria(request) do
    base_criteria = ["response_executed", "no_agent_failures"]

    case request.response_type do
      :alert_only ->
        base_criteria ++ ["notifications_sent"]

      :investigation ->
        base_criteria ++ ["intelligence_gathered", "threat_assessed"]

      :containment ->
        base_criteria ++ ["threat_contained", "systems_secured"]

      :coordination ->
        base_criteria ++ ["agencies_notified", "coordination_established"]

      :emergency ->
        base_criteria ++ ["emergency_protocols_activated", "immediate_response_executed"]
    end
  end

  @spec define_escalation_triggers(response_request()) :: [map()]
  defp define_escalation_triggers(request) do
    [
      %{
        trigger: "agent_failure_rate_exceeds_threshold",
        # 30% failure rate
        threshold: 0.3,
        action: :add_backup_agents
      },
      %{
        trigger: "response_time_exceeds_deadline",
        deadline_ms: get_response_timeout(request.response_type),
        action: :escalate_priority
      },
      %{
        trigger: "threat_level_increases",
        condition: "threat_level > initial_assessment",
        action: :upgrade_response_type
      }
    ]
  end

  # Additional helper functions for creating tasks and analyzing results...

  @spec create_alpha_tasks(response_request()) :: [map()]
  defp create_alpha_tasks(_request), do: []

  @spec create_bravo_tasks(response_request()) :: [map()]
  defp create_bravo_tasks(_request), do: []

  @spec create_charlie_tasks(response_request()) :: [map()]
  defp create_charlie_tasks(_request), do: []

  @spec create_delta_tasks(response_request()) :: [map()]
  defp create_delta_tasks(_request), do: []

  @spec calculate_success_rate([task_assignment()]) :: float()
  defp calculate_success_rate([]), do: 0.0

  defp calculate_success_rate(assignments) do
    completed = Enum.count(assignments, &(&1.status == :completed))
    completed / length(assignments)
  end

  @spec determine_escalation_requirement(map()) :: boolean()
  defp determine_escalation_requirement(execution_result) do
    success_rate = Map.get(execution_result, :overall_success, false)
    not success_rate
  end

  @spec merge_agent_assignments(map(), [task_assignment()]) :: map()
  defp merge_agent_assignments(existing_assignments, new_assignments) do
    new_assignment_map =
      Enum.into(new_assignments, %{}, fn assignment ->
        {assignment.task_id, assignment}
      end)

    Map.merge(existing_assignments, new_assignment_map)
  end

  @spec calculate_task_deadline(map(), priority_level()) :: DateTime.t()
  defp calculate_task_deadline(task, priority) do
    # 1 minute default
    base_duration = Map.get(task, :duration_ms, 60_000)

    adjusted_duration =
      case priority do
        # 50% of normal time
        :emergency -> trunc(base_duration * 0.5)
        # 75% of normal time
        :critical -> trunc(base_duration * 0.75)
        :high -> base_duration
        # 150% of normal time
        :normal -> trunc(base_duration * 1.5)
        # 200% of normal time
        :low -> base_duration * 2
      end

    DateTime.utc_now()
    |> DateTime.add(adjusted_duration, :millisecond)
    |> DateTime.truncate(:second)
  end

  @spec extract_threat_level(map()) :: atom()
  defp extract_threat_level(threat_assessment) do
    Map.get(threat_assessment, :threat_level, :medium)
  end

  @spec extract_threat_indicators(map()) :: [map()]
  defp extract_threat_indicators(threat_assessment) do
    Map.get(threat_assessment, :threat_indicators, [])
  end

  @spec extract_threat_vector(map()) :: String.t()
  defp extract_threat_vector(threat_assessment) do
    Map.get(threat_assessment, :primary_threat_vector, "unknown")
  end

  @spec determine_escalation_level(priority_level()) :: atom()
  defp determine_escalation_level(:emergency), do: :maximum
  defp determine_escalation_level(:critical), do: :high
  defp determine_escalation_level(:high), do: :medium
  defp determine_escalation_level(_), do: :low

  @spec determine_containment_scope(response_request()) :: atom()
  defp determine_containment_scope(request) do
    case request.priority do
      :emergency -> :full_isolation
      :critical -> :targeted_containment
      _ -> :monitoring_only
    end
  end

  @spec determine_mitigation_strategy(map()) :: String.t()
  defp determine_mitigation_strategy(threat_assessment) do
    threat_level = extract_threat_level(threat_assessment)

    case threat_level do
      level when level in [:critical, :emergency] -> "immediate_isolation"
      :high -> "enhanced_monitoring"
      _ -> "standard_monitoring"
    end
  end

  @spec filter_assignments_for_phase([task_assignment()], map()) :: [task_assignment()]
  defp filter_assignments_for_phase(assignments, _phase) do
    # Filter assignments relevant to the current phase
    # For now, return all assignments (could be enhanced with phase-specific filtering)
    assignments
  end

  @spec determine_phase_status([map()]) :: atom()
  defp determine_phase_status(task_results) do
    if Enum.all?(task_results, &(&1.status == :completed)) do
      :completed
    else
      :failed
    end
  end

  @spec calculate_phase_execution_time([map()]) :: integer()
  defp calculate_phase_execution_time(task_results) do
    task_results
    |> Enum.map(&Map.get(&1, :execution_time_ms, 0))
    |> Enum.sum()
  end

  @spec calculate_phase_success_rate([map()]) :: float()
  defp calculate_phase_success_rate([]), do: 0.0

  defp calculate_phase_success_rate(task_results) do
    successful = Enum.count(task_results, &(&1.status == :completed))
    successful / length(task_results)
  end

  @spec count_total_tasks([map()]) :: integer()
  defp count_total_tasks(execution_results) do
    Enum.sum(Enum.map(execution_results, &Map.get(&1, :tasks_executed, 0)))
  end

  @spec analyze_agent_performance([task_assignment()]) :: map()
  defp analyze_agent_performance(assignments) do
    agent_performance = Enum.group_by(assignments, & &1.agent_id)

    Enum.into(agent_performance, %{}, fn {agent_id, agent_assignments} ->
      success_rate = calculate_success_rate(agent_assignments)
      avg_execution_time = calculate_avg_execution_time(agent_assignments)

      {agent_id,
       %{
         tasks_assigned: length(agent_assignments),
         success_rate: success_rate,
         avg_execution_time_ms: avg_execution_time,
         performance_rating: determine_performance_rating(success_rate, avg_execution_time)
       }}
    end)
  end

  @spec calculate_avg_execution_time([task_assignment()]) :: float()
  defp calculate_avg_execution_time([]), do: 0.0

  defp calculate_avg_execution_time(_assignments) do
    # Mock calculation - in production would track actual execution times
    1500.0
  end

  @spec determine_performance_rating(float(), float()) :: atom()
  defp determine_performance_rating(success_rate, avg_execution_time)
       when success_rate >= 0.9 and avg_execution_time < 2000 do
    :excellent
  end

  defp determine_performance_rating(success_rate, avg_execution_time)
       when success_rate >= 0.8 and avg_execution_time < 3000 do
    :good
  end

  defp determine_performance_rating(success_rate, _) when success_rate >= 0.6 do
    :adequate
  end

  defp determine_performance_rating(_, _) do
    :needs_improvement
  end
end
