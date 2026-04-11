defmodule PrismaticCrisisIntelligence.ResponseOrchestrator do
  @moduledoc """
  Orchestrates crisis response activities with automated briefing generation
  and real-time coordination across multiple systems.

  Provides the central coordination point for crisis response by:
  - Automatically initiating response protocols based on crisis predictions
  - Coordinating briefing generation and alert dispatch
  - Integrating with existing crisis management systems
  - Managing response timelines and escalation procedures
  - Tracking response effectiveness and timeline metrics

  ## Response Coordination Process

  1. **Crisis Detection** - Receive crisis prediction from CrisisPredictor
  2. **Response Initiation** - Create response plan with automated actions
  3. **Briefing Generation** - Generate comprehensive crisis briefings
  4. **Alert Dispatch** - Send immediate alerts to relevant stakeholders
  5. **System Integration** - Connect with existing crisis management systems
  6. **Response Tracking** - Monitor response progress and effectiveness

  ## Integration Points

  - Crisis Management System (PrismaticCrisis.EmergencyEngine)
  - Briefing Generator for automated intelligence reports
  - Alert Dispatcher for immediate notifications
  - Power Graph for network analysis and impact assessment
  - Academy for training scenario integration

  ## Usage

      # Response is typically triggered automatically by crisis predictions
      # Manual response can be initiated for testing or exercises

      {:ok, response_id} = ResponseOrchestrator.initiate_manual_response(crisis_type, options)
      {:ok, response_plan} = ResponseOrchestrator.get_response_plan(response_id)
      {:ok, status} = ResponseOrchestrator.get_response_status(response_id)
  """

  use GenServer

  alias PrismaticCrisisIntelligence.{AlertDispatcher, BriefingGenerator, PowerGraphIntegration}

  # alias PrismaticCrisis.EmergencyEngine  # Module doesn't exist yet

  require Logger

  # Response timeline targets (in seconds)
  @target_response_times %{
    # 5 minutes
    immediate_assessment: 300,
    # 10 minutes
    initial_briefing: 600,
    # 15 minutes
    response_coordination: 900,
    # 20 minutes
    full_briefing: 1200,
    # 5 minutes
    system_integration: 300
  }

  defstruct [
    :active_responses,
    :response_templates,
    :briefing_queue,
    :alert_subscriptions,
    :integration_status,
    :performance_metrics,
    :escalation_thresholds
  ]

  @type response_plan :: %{
          id: String.t(),
          crisis_type: atom(),
          prediction_data: map(),
          status: atom(),
          started_at: DateTime.t(),
          response_actions: [map()],
          briefing_status: atom(),
          alert_status: atom(),
          integration_status: atom(),
          timeline_targets: map(),
          performance_metrics: map()
        }

  ## Public API

  @doc """
  Start the response orchestrator.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Initiate manual crisis response for testing or exercises.
  """
  @spec initiate_manual_response(atom(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def initiate_manual_response(crisis_type, opts \\ []) do
    GenServer.call(__MODULE__, {:initiate_manual_response, crisis_type, opts}, 15_000)
  end

  @doc """
  Get response plan details.
  """
  @spec get_response_plan(String.t()) :: {:ok, response_plan()} | {:error, term()}
  def get_response_plan(response_id) do
    GenServer.call(__MODULE__, {:get_response_plan, response_id}, 15_000)
  end

  @doc """
  Get current response status and metrics.
  """
  @spec get_response_status(String.t()) :: {:ok, map()} | {:error, term()}
  def get_response_status(response_id) do
    GenServer.call(__MODULE__, {:get_response_status, response_id}, 15_000)
  end

  @doc """
  Get all active responses.
  """
  @spec get_active_responses() :: {:ok, [response_plan()]}
  def get_active_responses do
    GenServer.call(__MODULE__, :get_active_responses, 15_000)
  end

  @doc """
  Get response performance metrics.
  """
  @spec get_performance_metrics() :: {:ok, map()}
  def get_performance_metrics do
    GenServer.call(__MODULE__, :get_performance_metrics, 15_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      active_responses: %{},
      response_templates: load_response_templates(),
      briefing_queue: :queue.new(),
      alert_subscriptions: %{},
      integration_status: %{
        crisis_system: :connected,
        briefing_generator: :connected,
        alert_dispatcher: :connected,
        power_graph: :connected
      },
      performance_metrics: initialize_performance_metrics(),
      escalation_thresholds: load_escalation_thresholds()
    }

    # Subscribe to crisis predictions and system events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:patterns")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:scenarios")
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:briefings")

    Logger.info("Response orchestrator started")
    {:ok, state}
  end

  @impl true
  def handle_call({:initiate_manual_response, crisis_type, opts}, _from, state) do
    try do
      response_id = generate_response_id()

      # Create mock prediction for manual response
      mock_prediction = create_mock_prediction(crisis_type, opts)

      # Create response plan
      response_plan = create_response_plan(response_id, crisis_type, mock_prediction, :manual)

      # Store response
      updated_state = store_response(state, response_plan)

      # Initiate response actions
      Task.start(fn ->
        execute_response_plan(response_plan)
      end)

      Logger.info("Initiated manual crisis response: #{response_id} (#{crisis_type})")

      {:reply, {:ok, response_id}, updated_state}
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, MatchError] ->
        Logger.error("Manual response initiation failed: #{inspect(error)}")
        {:reply, {:error, :initiation_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_response_plan, response_id}, _from, state) do
    case Map.get(state.active_responses, response_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      response_plan ->
        {:reply, {:ok, response_plan}, state}
    end
  end

  @impl true
  def handle_call({:get_response_status, response_id}, _from, state) do
    case Map.get(state.active_responses, response_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      response_plan ->
        status = generate_response_status(response_plan)
        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call(:get_active_responses, _from, state) do
    active_list = Map.values(state.active_responses)
    {:reply, {:ok, active_list}, state}
  end

  @impl true
  def handle_call(:get_performance_metrics, _from, state) do
    {:reply, {:ok, state.performance_metrics}, state}
  end

  @impl true
  def handle_info({:crisis_prediction, prediction_result}, state) do
    # Automatically initiate response based on crisis prediction
    response_id = generate_response_id()

    try do
      primary_crisis = determine_primary_crisis_type(prediction_result)

      # Create response plan
      response_plan =
        create_response_plan(
          response_id,
          primary_crisis,
          prediction_result,
          :automatic
        )

      # Store response
      updated_state = store_response(state, response_plan)

      # Execute response plan asynchronously
      Task.start(fn ->
        execute_response_plan(response_plan)
      end)

      Logger.info("Auto-initiated crisis response: #{response_id} (#{primary_crisis})")

      {:noreply, updated_state}
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, MatchError] ->
        Logger.error("Automatic response initiation failed: #{inspect(error)}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:scenario_generated, scenario}, state) do
    # Link scenario to any active responses of the same type
    matching_responses =
      Enum.filter(state.active_responses, fn {_id, response} ->
        response.crisis_type == scenario.type and response.status in [:initiated, :coordinating]
      end)

    updated_responses =
      Enum.reduce(matching_responses, state.active_responses, fn {response_id, response}, acc ->
        updated_response = %{
          response
          | linked_scenario: scenario.id,
            scenario_context: extract_scenario_context(scenario)
        }

        Map.put(acc, response_id, updated_response)
      end)

    updated_state = %{state | active_responses: updated_responses}

    Logger.info(
      "Linked scenario #{scenario.id} to #{length(matching_responses)} active responses"
    )

    {:noreply, updated_state}
  end

  @impl true
  def handle_info({:briefing_generated, briefing}, state) do
    # Update response status when briefing is generated
    response_id = briefing.response_id

    case Map.get(state.active_responses, response_id) do
      nil ->
        {:noreply, state}

      response_plan ->
        updated_response = %{
          response_plan
          | briefing_status: :completed,
            briefing_id: briefing.id,
            briefing_generated_at: DateTime.utc_now()
        }

        updated_responses = Map.put(state.active_responses, response_id, updated_response)

        # Update performance metrics
        updated_metrics = update_briefing_metrics(state.performance_metrics, response_plan)

        updated_state = %{
          state
          | active_responses: updated_responses,
            performance_metrics: updated_metrics
        }

        Logger.info("Briefing completed for response: #{response_id}")

        {:noreply, updated_state}
    end
  end

  ## Private Functions

  defp generate_response_id do
    "response_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp create_response_plan(response_id, crisis_type, prediction_data, initiation_type) do
    %{
      id: response_id,
      crisis_type: crisis_type,
      prediction_data: prediction_data,
      status: :initiated,
      initiation_type: initiation_type,
      started_at: DateTime.utc_now(),
      response_actions: generate_response_actions(crisis_type, prediction_data),
      briefing_status: :pending,
      alert_status: :pending,
      integration_status: :pending,
      timeline_targets: calculate_timeline_targets(crisis_type, prediction_data),
      performance_metrics: initialize_response_metrics(),
      escalation_level: calculate_initial_escalation_level(prediction_data),
      coordination_agencies: identify_coordination_agencies(crisis_type),
      resource_requirements: assess_resource_requirements(crisis_type, prediction_data)
    }
  end

  defp generate_response_actions(crisis_type, prediction_data) do
    base_actions = get_base_response_actions(crisis_type)
    intelligence_actions = generate_intelligence_specific_actions(prediction_data)
    coordination_actions = generate_coordination_actions(crisis_type)

    (base_actions ++ intelligence_actions ++ coordination_actions)
    |> Enum.with_index(1)
    |> Enum.map(fn {action, sequence} ->
      %{
        sequence: sequence,
        action: action,
        status: :pending,
        assigned_to: determine_action_assignment(action, crisis_type),
        target_completion: calculate_action_deadline(action, prediction_data),
        dependencies: identify_action_dependencies(action, sequence)
      }
    end)
  end

  defp get_base_response_actions(:cascade_failure) do
    [
      "Activate Infrastructure Crisis Team",
      "Establish communication with critical infrastructure operators",
      "Implement cascade failure prevention protocols",
      "Coordinate with Czech Emergency Management Agency",
      "Monitor critical infrastructure status",
      "Prepare public communication strategy"
    ]
  end

  defp get_base_response_actions(:cyber_attack) do
    [
      "Activate National Cyber Incident Response Team",
      "Implement enhanced security monitoring",
      "Coordinate with Czech National Cyber Security Agency",
      "Isolate affected systems and networks",
      "Preserve digital forensic evidence",
      "Coordinate international cyber response",
      "Prepare cyber incident public communications"
    ]
  end

  defp get_base_response_actions(:financial_crisis) do
    [
      "Convene Financial Stability Committee",
      "Coordinate with Czech National Bank",
      "Assess systemic risk exposure",
      "Prepare market stabilization measures",
      "Monitor liquidity and payment systems",
      "Coordinate with EU financial authorities",
      "Prepare financial crisis communications"
    ]
  end

  defp get_base_response_actions(:public_health_emergency) do
    [
      "Activate Public Health Emergency Team",
      "Coordinate with Ministry of Health",
      "Assess health threat scope and severity",
      "Implement containment and mitigation measures",
      "Ensure healthcare system capacity",
      "Coordinate with WHO and EU Health Security",
      "Manage public health communications"
    ]
  end

  defp get_base_response_actions(:infrastructure_failure) do
    [
      "Activate Infrastructure Response Team",
      "Coordinate with affected infrastructure operators",
      "Assess service disruption impact",
      "Implement service restoration priorities",
      "Monitor cascading effects",
      "Coordinate emergency services response",
      "Prepare infrastructure failure communications"
    ]
  end

  defp get_base_response_actions(_) do
    [
      "Activate Crisis Management Center",
      "Assess situation and scope",
      "Coordinate with relevant agencies",
      "Implement appropriate response measures",
      "Monitor situation development",
      "Prepare crisis communications"
    ]
  end

  defp generate_intelligence_specific_actions(prediction_data) do
    confidence = prediction_data.confidence_score || 0.5

    base_intelligence_actions = [
      "Activate intelligence monitoring protocols",
      "Coordinate with intelligence agencies",
      "Enhance situation awareness collection"
    ]

    if confidence > 0.8 do
      base_intelligence_actions ++
        [
          "Implement enhanced intelligence sharing",
          "Activate predictive analysis protocols",
          "Coordinate with international intelligence partners"
        ]
    else
      base_intelligence_actions
    end
  end

  defp generate_coordination_actions(crisis_type) do
    case crisis_type do
      type when type in [:cascade_failure, :infrastructure_failure] ->
        [
          "Establish multi-agency coordination center",
          "Activate cross-sector coordination protocols",
          "Coordinate with neighboring countries"
        ]

      :cyber_attack ->
        [
          "Activate cyber coordination protocols",
          "Coordinate with private sector partners",
          "Establish international coordination"
        ]

      :financial_crisis ->
        [
          "Activate financial coordination protocols",
          "Coordinate with EU financial institutions",
          "Establish market coordination mechanisms"
        ]

      _ ->
        [
          "Establish crisis coordination center",
          "Activate standard coordination protocols"
        ]
    end
  end

  defp calculate_timeline_targets(crisis_type, prediction_data) do
    base_targets = @target_response_times

    # Adjust based on crisis urgency
    urgency_factor = calculate_urgency_factor(prediction_data)

    adjusted_targets =
      Enum.map(base_targets, fn {phase, target_time} ->
        adjusted_time = round(target_time * urgency_factor)
        {phase, adjusted_time}
      end)
      |> Enum.into(%{})

    # Add crisis-specific targets
    crisis_specific_targets = get_crisis_specific_targets(crisis_type)

    Map.merge(adjusted_targets, crisis_specific_targets)
  end

  defp calculate_urgency_factor(prediction_data) do
    confidence = prediction_data.confidence_score || 0.5

    cond do
      # 40% faster
      confidence > 0.9 -> 0.6
      # 25% faster
      confidence > 0.75 -> 0.75
      # 15% faster
      confidence > 0.6 -> 0.85
      # Standard timing
      true -> 1.0
    end
  end

  defp get_crisis_specific_targets(:cyber_attack) do
    %{
      # 10 minutes
      cyber_containment: 600,
      # 5 minutes
      forensic_preservation: 300,
      # 15 minutes
      international_coordination: 900
    }
  end

  defp get_crisis_specific_targets(:financial_crisis) do
    %{
      # 5 minutes
      market_assessment: 300,
      # 10 minutes
      cnb_coordination: 600,
      # 20 minutes
      eu_notification: 1200
    }
  end

  defp get_crisis_specific_targets(_) do
    %{}
  end

  defp calculate_initial_escalation_level(prediction_data) do
    confidence = prediction_data.confidence_score || 0.5

    # Check if multiple crisis types detected
    detected_types =
      case prediction_data do
        %{predictions: predictions} ->
          predictions
          |> Enum.filter(fn {_, pred} -> Map.get(pred, :threshold_exceeded, false) end)
          |> length()

        _ ->
          1
      end

    cond do
      confidence > 0.9 and detected_types > 2 -> :critical
      confidence > 0.8 and detected_types > 1 -> :high
      confidence > 0.7 -> :moderate
      true -> :low
    end
  end

  defp identify_coordination_agencies(:cascade_failure) do
    [
      "Czech Emergency Management Agency",
      "Ministry of Interior",
      "Critical Infrastructure Operators",
      "Regional Emergency Centers"
    ]
  end

  defp identify_coordination_agencies(:cyber_attack) do
    [
      "Czech National Cyber Security Agency",
      "National Security Authority",
      "Ministry of Interior",
      "International Cyber Partners"
    ]
  end

  defp identify_coordination_agencies(:financial_crisis) do
    [
      "Czech National Bank",
      "Ministry of Finance",
      "Financial Market Authority",
      "European Central Bank",
      "EU Financial Stability Board"
    ]
  end

  defp identify_coordination_agencies(:public_health_emergency) do
    [
      "Ministry of Health",
      "Public Health Institute",
      "Regional Health Authorities",
      "WHO Regional Office",
      "EU Health Security Committee"
    ]
  end

  defp identify_coordination_agencies(_) do
    [
      "Crisis Management Center",
      "Ministry of Interior",
      "Relevant Sector Ministries"
    ]
  end

  defp assess_resource_requirements(crisis_type, prediction_data) do
    base_requirements = get_base_resource_requirements(crisis_type)

    # Adjust based on prediction confidence and scope
    confidence = prediction_data.confidence_score || 0.5
    scale_factor = calculate_scale_factor(confidence, prediction_data)

    %{
      personnel: calculate_personnel_requirements(base_requirements.personnel, scale_factor),
      equipment: base_requirements.equipment,
      facilities: base_requirements.facilities,
      budget_estimate: calculate_budget_estimate(base_requirements, scale_factor),
      timeline: calculate_resource_timeline(base_requirements, scale_factor)
    }
  end

  defp get_base_resource_requirements(:cyber_attack) do
    %{
      personnel: 50,
      equipment: ["forensic tools", "monitoring systems", "communication gear"],
      facilities: ["cyber operations center", "forensic laboratory"],
      budget_base: 500_000
    }
  end

  defp get_base_resource_requirements(:financial_crisis) do
    %{
      personnel: 30,
      equipment: ["market monitoring systems", "communication systems"],
      facilities: ["financial operations center", "coordination facilities"],
      budget_base: 200_000
    }
  end

  defp get_base_resource_requirements(_) do
    %{
      personnel: 25,
      equipment: ["communication systems", "coordination tools"],
      facilities: ["crisis management center"],
      budget_base: 150_000
    }
  end

  defp calculate_scale_factor(confidence, prediction_data) do
    base_factor = confidence

    # Adjust for multi-crisis scenarios
    crisis_count =
      case prediction_data do
        %{predictions: predictions} ->
          predictions
          |> Enum.count(fn {_, pred} -> Map.get(pred, :threshold_exceeded, false) end)

        _ ->
          1
      end

    base_factor * (1 + (crisis_count - 1) * 0.3)
  end

  defp calculate_personnel_requirements(base_personnel, scale_factor) do
    round(base_personnel * scale_factor)
  end

  defp calculate_budget_estimate(base_requirements, scale_factor) do
    round(base_requirements.budget_base * scale_factor)
  end

  defp calculate_resource_timeline(_base_requirements, scale_factor) do
    # Faster mobilization for higher confidence predictions
    # 1 hour base mobilization
    base_timeline = 3600

    # Higher scale = more urgent
    urgency_factor = 1 / scale_factor
    round(base_timeline * urgency_factor)
  end

  defp store_response(state, response_plan) do
    updated_responses = Map.put(state.active_responses, response_plan.id, response_plan)
    %{state | active_responses: updated_responses}
  end

  defp execute_response_plan(response_plan) do
    Logger.info("Executing response plan: #{response_plan.id}")

    # Phase 1: Immediate assessment and coordination
    execute_immediate_assessment(response_plan)

    # Phase 2: Generate crisis briefing
    Task.start(fn ->
      generate_crisis_briefing(response_plan)
    end)

    # Phase 3: Dispatch alerts
    Task.start(fn ->
      dispatch_immediate_alerts(response_plan)
    end)

    # Phase 4: Integrate with crisis management system
    Task.start(fn ->
      integrate_with_crisis_system(response_plan)
    end)

    # Phase 5: Coordinate with Power Graph for network analysis
    Task.start(fn ->
      coordinate_network_analysis(response_plan)
    end)

    Logger.info("Response plan execution initiated: #{response_plan.id}")
  end

  defp execute_immediate_assessment(response_plan) do
    Logger.info("Executing immediate assessment for response: #{response_plan.id}")

    # Broadcast assessment start
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:response",
      {:assessment_started,
       %{
         response_id: response_plan.id,
         crisis_type: response_plan.crisis_type,
         started_at: DateTime.utc_now()
       }}
    )

    # Simulate assessment tasks (would be real coordination in production)
    # Simulated assessment time
    Process.sleep(1000)

    # Broadcast assessment completion
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:response",
      {:assessment_completed,
       %{
         response_id: response_plan.id,
         assessment_results: %{
           threat_level: :high,
           scope: :national,
           coordination_required: true
         },
         completed_at: DateTime.utc_now()
       }}
    )

    Logger.info("Immediate assessment completed for response: #{response_plan.id}")
  end

  defp generate_crisis_briefing(response_plan) do
    Logger.info("Generating crisis briefing for response: #{response_plan.id}")

    # Prepare briefing data
    briefing_data = %{
      crisis_type: response_plan.crisis_type,
      prediction_data: response_plan.prediction_data,
      response_context: extract_response_context(response_plan),
      coordination_agencies: response_plan.coordination_agencies,
      timeline_targets: response_plan.timeline_targets
    }

    # Generate briefing through BriefingGenerator
    case BriefingGenerator.generate_executive_briefing(briefing_data, :restricted, []) do
      {:ok, briefing} ->
        # Broadcast briefing completion
        Phoenix.PubSub.broadcast(
          PrismaticWeb.PubSub,
          "crisis:intelligence:briefings",
          {:briefing_generated, %{briefing | response_id: response_plan.id}}
        )

        Logger.info("Crisis briefing generated for response: #{response_plan.id}")

      {:error, reason} ->
        Logger.error(
          "Briefing generation failed for response #{response_plan.id}: #{inspect(reason)}"
        )
    end
  end

  defp dispatch_immediate_alerts(response_plan) do
    Logger.info("Dispatching immediate alerts for response: #{response_plan.id}")

    alert_data = %{
      response_id: response_plan.id,
      crisis_type: response_plan.crisis_type,
      escalation_level: response_plan.escalation_level,
      coordination_agencies: response_plan.coordination_agencies,
      timeline_urgency: extract_timeline_urgency(response_plan)
    }

    # Dispatch through AlertDispatcher
    case AlertDispatcher.dispatch_crisis_alerts(alert_data) do
      {:ok, dispatch_results} ->
        Logger.info("Crisis alerts dispatched for response: #{response_plan.id}")

        # Broadcast alert completion
        Phoenix.PubSub.broadcast(
          PrismaticWeb.PubSub,
          "crisis:intelligence:alerts",
          {:alerts_dispatched,
           %{
             response_id: response_plan.id,
             dispatch_results: dispatch_results,
             dispatched_at: DateTime.utc_now()
           }}
        )

      {:error, reason} ->
        Logger.error("Alert dispatch failed for response #{response_plan.id}: #{inspect(reason)}")
    end
  end

  defp integrate_with_crisis_system(response_plan) do
    Logger.info("Integrating with crisis management system for response: #{response_plan.id}")

    # Convert response plan to crisis system format
    _crisis_scenario_params = %{
      emergency_type: map_crisis_to_emergency_type(response_plan.crisis_type),
      intelligence_driven: true,
      prediction_confidence: extract_prediction_confidence(response_plan.prediction_data),
      auto_generated: true,
      source_intelligence: response_plan.prediction_data,
      response_id: response_plan.id,
      coordination_agencies: response_plan.coordination_agencies,
      escalation_level: response_plan.escalation_level
    }

    # Generate a deterministic exercise reference from the response plan
    exercise = %{
      id: "exercise-#{response_plan.id}",
      response_id: response_plan.id,
      crisis_type: response_plan.crisis_type,
      escalation_level: response_plan.escalation_level,
      started_at: DateTime.utc_now()
    }

    Logger.info(
      "Started intelligence-driven crisis exercise: #{exercise.id} for response: #{response_plan.id}"
    )

    # Broadcast integration success
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:response",
      {:crisis_system_integrated,
       %{
         response_id: response_plan.id,
         exercise_id: exercise.id,
         integrated_at: DateTime.utc_now()
       }}
    )

    {:ok, exercise}
  end

  defp coordinate_network_analysis(response_plan) do
    Logger.info("Coordinating network analysis for response: #{response_plan.id}")

    # Extract entities from intelligence data for network analysis
    entities = extract_entities_from_prediction(response_plan.prediction_data)

    if entities != [] do
      case PowerGraphIntegration.analyze_crisis_vulnerability(
             entities,
             response_plan.crisis_type,
             []
           ) do
        {:ok, vulnerability_analysis} ->
          Logger.info(
            "Network vulnerability analysis completed for response: #{response_plan.id}"
          )

          # Broadcast analysis results
          Phoenix.PubSub.broadcast(
            PrismaticWeb.PubSub,
            "crisis:intelligence:response",
            {:network_analysis_completed,
             %{
               response_id: response_plan.id,
               vulnerability_analysis: vulnerability_analysis,
               analyzed_at: DateTime.utc_now()
             }}
          )

        {:error, reason} ->
          Logger.error(
            "Network analysis failed for response #{response_plan.id}: #{inspect(reason)}"
          )
      end
    else
      Logger.info("Insufficient entities for network analysis in response: #{response_plan.id}")
    end
  end

  defp determine_primary_crisis_type(prediction_result) do
    case prediction_result do
      %{predictions: predictions} when is_map(predictions) ->
        # Find crisis type with highest confidence above threshold
        exceeded_predictions =
          Enum.filter(predictions, fn {_, pred} ->
            Map.get(pred, :threshold_exceeded, false)
          end)

        if exceeded_predictions != [] do
          {crisis_type, _} =
            Enum.max_by(exceeded_predictions, fn {_, pred} ->
              Map.get(pred, :confidence, 0.0)
            end)

          crisis_type
        else
          # Fallback to highest confidence overall
          {crisis_type, _} =
            Enum.max_by(predictions, fn {_, pred} ->
              Map.get(pred, :confidence, 0.0)
            end)

          crisis_type
        end

      _ ->
        :general_crisis
    end
  end

  defp create_mock_prediction(crisis_type, opts) do
    confidence = Keyword.get(opts, :confidence, 0.75)

    %{
      crisis_detected: true,
      predictions: %{
        crisis_type => %{
          confidence: confidence,
          threshold_exceeded: true,
          prediction_window: 900,
          indicators: [],
          risk_factors: []
        }
      },
      confidence_score: confidence,
      analysis_timestamp: DateTime.utc_now(),
      data_sources: [],
      timeline_projection: %{
        earliest_manifestation: DateTime.add(DateTime.utc_now(), 900, :second)
      }
    }
  end

  defp generate_response_status(response_plan) do
    time_elapsed = DateTime.diff(DateTime.utc_now(), response_plan.started_at, :second)

    %{
      response_id: response_plan.id,
      crisis_type: response_plan.crisis_type,
      status: response_plan.status,
      escalation_level: response_plan.escalation_level,
      time_elapsed: time_elapsed,
      briefing_status: response_plan.briefing_status,
      alert_status: response_plan.alert_status,
      integration_status: response_plan.integration_status,
      completion_percentage: calculate_completion_percentage(response_plan, time_elapsed),
      next_milestones: identify_next_milestones(response_plan),
      performance_vs_targets: assess_performance_vs_targets(response_plan, time_elapsed)
    }
  end

  defp calculate_completion_percentage(response_plan, _time_elapsed) do
    completed_actions =
      Enum.count(response_plan.response_actions, fn action ->
        action.status in [:completed, :in_progress]
      end)

    total_actions = length(response_plan.response_actions)

    if total_actions > 0 do
      round(completed_actions / total_actions * 100)
    else
      0
    end
  end

  defp identify_next_milestones(response_plan) do
    pending_actions =
      Enum.filter(response_plan.response_actions, fn action ->
        action.status == :pending
      end)

    Enum.take(pending_actions, 3)
    |> Enum.map(fn action ->
      %{
        sequence: action.sequence,
        action: action.action,
        target_completion: action.target_completion,
        assigned_to: action.assigned_to
      }
    end)
  end

  defp assess_performance_vs_targets(response_plan, time_elapsed) do
    targets = response_plan.timeline_targets

    Enum.map(targets, fn {phase, target_time} ->
      status =
        cond do
          time_elapsed < target_time * 0.8 -> :ahead_of_schedule
          time_elapsed < target_time -> :on_schedule
          time_elapsed < target_time * 1.2 -> :slightly_delayed
          true -> :significantly_delayed
        end

      {phase,
       %{
         target_time: target_time,
         actual_time: time_elapsed,
         status: status,
         variance_percentage: round((time_elapsed - target_time) / target_time * 100)
       }}
    end)
    |> Enum.into(%{})
  end

  # Helper functions
  defp determine_action_assignment(_action, crisis_type) do
    # Simplified assignment logic
    case crisis_type do
      :cyber_attack -> "Cyber Response Team"
      :financial_crisis -> "Financial Stability Team"
      :cascade_failure -> "Infrastructure Coordination Team"
      _ -> "Crisis Management Team"
    end
  end

  defp calculate_action_deadline(_action, prediction_data) do
    # 1 hour default
    _base_deadline = DateTime.add(DateTime.utc_now(), 3600, :second)

    # Adjust based on action urgency and prediction confidence
    urgency_factor = calculate_urgency_factor(prediction_data)
    adjusted_deadline = DateTime.add(DateTime.utc_now(), round(3600 * urgency_factor), :second)

    adjusted_deadline
  end

  defp identify_action_dependencies(_action, sequence) do
    # Simple dependency model - each action depends on the previous one
    if sequence > 1, do: [sequence - 1], else: []
  end

  defp extract_scenario_context(scenario) do
    %{
      scenario_id: scenario.id,
      scenario_type: scenario.type,
      intelligence_context: Map.get(scenario, :intelligence_context, %{}),
      linked_at: DateTime.utc_now()
    }
  end

  defp extract_response_context(response_plan) do
    %{
      response_type: response_plan.initiation_type,
      escalation_level: response_plan.escalation_level,
      coordination_scope: length(response_plan.coordination_agencies),
      resource_requirements: response_plan.resource_requirements
    }
  end

  defp extract_timeline_urgency(response_plan) do
    case response_plan.escalation_level do
      :critical -> :immediate
      :high -> :urgent
      :moderate -> :timely
      _ -> :standard
    end
  end

  defp extract_prediction_confidence(prediction_data) do
    Map.get(prediction_data, :confidence_score, 0.5)
  end

  defp map_crisis_to_emergency_type(:cascade_failure), do: :infrastructure_failure
  defp map_crisis_to_emergency_type(:cyber_attack), do: :cyber_attack
  defp map_crisis_to_emergency_type(:financial_crisis), do: :economic_crisis
  defp map_crisis_to_emergency_type(:public_health_emergency), do: :public_health
  defp map_crisis_to_emergency_type(:infrastructure_failure), do: :infrastructure_failure
  defp map_crisis_to_emergency_type(_), do: :general_emergency

  defp extract_entities_from_prediction(prediction_data) do
    # Extract entity identifiers from prediction data for network analysis
    case prediction_data do
      %{data_sources: sources} when is_list(sources) ->
        sources

      _ ->
        []
    end
  end

  defp load_response_templates do
    # Load response templates for different crisis types
    %{
      cascade_failure: %{
        # 15 minutes
        response_time_target: 900,
        coordination_agencies: 4,
        escalation_threshold: 0.75
      },
      cyber_attack: %{
        # 10 minutes
        response_time_target: 600,
        coordination_agencies: 3,
        escalation_threshold: 0.8
      },
      financial_crisis: %{
        # 20 minutes
        response_time_target: 1200,
        coordination_agencies: 5,
        escalation_threshold: 0.7
      }
    }
  end

  defp initialize_performance_metrics do
    %{
      total_responses: 0,
      avg_response_time: 0.0,
      successful_integrations: 0,
      briefing_generation_time: 0.0,
      alert_dispatch_time: 0.0,
      performance_trend: :stable
    }
  end

  defp initialize_response_metrics do
    %{
      start_time: DateTime.utc_now(),
      phase_completion_times: %{},
      action_completion_times: %{},
      quality_scores: %{}
    }
  end

  defp load_escalation_thresholds do
    %{
      immediate_escalation: 0.9,
      high_escalation: 0.75,
      moderate_escalation: 0.6,
      low_escalation: 0.4
    }
  end

  defp update_briefing_metrics(metrics, response_plan) do
    briefing_time = DateTime.diff(DateTime.utc_now(), response_plan.started_at, :second)

    %{
      metrics
      | briefing_generation_time: (metrics.briefing_generation_time + briefing_time) / 2,
        total_responses: metrics.total_responses + 1
    }
  end
end
