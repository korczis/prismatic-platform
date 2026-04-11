defmodule PrismaticCrisisIntelligence.ScenarioGenerator do
  @moduledoc """
  Automated crisis scenario generation from real-time intelligence data
  with integration to existing crisis management training scenarios.

  Transforms intelligence predictions into actionable crisis scenarios with:
  - Dynamic briefing generation from live intelligence feeds
  - Czech Republic specific crisis scenarios
  - Integration with existing crisis management system
  - Real-time scenario evolution based on intelligence updates
  - Automated difficulty and timeline adjustments

  ## Scenario Generation Process

  1. **Intelligence Analysis** - Extract key indicators and patterns
  2. **Crisis Mapping** - Map intelligence to crisis scenario templates
  3. **Dynamic Enhancement** - Enhance scenarios with real intelligence data
  4. **Context Integration** - Integrate with Power Graph and Academy systems
  5. **Scenario Packaging** - Package for existing crisis management system

  ## Usage

      # Generate scenario from crisis prediction
      {:ok, scenario} = ScenarioGenerator.generate_scenario(prediction, intelligence_data)

      # Generate scenario from manual trigger
      {:ok, scenario} = ScenarioGenerator.generate_manual_scenario(:financial_crisis, options)

      # Update scenario with new intelligence
      {:ok, updated_scenario} = ScenarioGenerator.update_scenario(scenario_id, new_intelligence)
  """

  use GenServer

  require Logger

  # Scenario templates for different crisis types
  @scenario_templates %{
    cascade_failure: %{
      base_name: "Infrastructure Cascade Failure",
      category: "infrastructure",
      difficulty_base: :advanced,
      # 30 minutes
      time_limit_base: 1800,
      objective_count: 4,
      step_count: 5
    },
    cyber_attack: %{
      base_name: "Coordinated Cyber Attack",
      category: "cyber_security",
      difficulty_base: :expert,
      # 15 minutes
      time_limit_base: 900,
      objective_count: 5,
      step_count: 6
    },
    financial_crisis: %{
      base_name: "Systemic Financial Crisis",
      category: "financial",
      difficulty_base: :advanced,
      # 45 minutes
      time_limit_base: 2700,
      objective_count: 4,
      step_count: 4
    },
    public_health_emergency: %{
      base_name: "Public Health Emergency",
      category: "public_health",
      difficulty_base: :advanced,
      # 60 minutes
      time_limit_base: 3600,
      objective_count: 6,
      step_count: 7
    },
    infrastructure_failure: %{
      base_name: "Critical Infrastructure Failure",
      category: "infrastructure",
      difficulty_base: :intermediate,
      # 20 minutes
      time_limit_base: 1200,
      objective_count: 4,
      step_count: 4
    }
  }

  defstruct [
    :scenario_templates,
    :generation_history,
    :active_scenarios,
    :intelligence_subscriptions,
    :template_cache,
    :scenario_evolution_state
  ]

  @type scenario_config :: %{
          id: String.t(),
          type: atom(),
          briefing: String.t(),
          objectives: [String.t()],
          rules: [String.t()],
          steps: map(),
          intelligence_context: map(),
          time_limit: integer(),
          urgency_level: atom(),
          difficulty: atom(),
          metadata: map()
        }

  ## Public API

  @doc """
  Start the scenario generator with optional configuration.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Generate crisis scenario from intelligence prediction.
  """
  @spec generate_scenario(map(), map()) :: {:ok, scenario_config()} | {:error, term()}
  def generate_scenario(crisis_prediction, intelligence_data) do
    GenServer.call(__MODULE__, {:generate_scenario, crisis_prediction, intelligence_data}, 30_000)
  end

  @doc """
  Generate scenario manually for specific crisis type.
  """
  @spec generate_manual_scenario(atom(), keyword()) :: {:ok, scenario_config()} | {:error, term()}
  def generate_manual_scenario(crisis_type, opts \\ []) do
    GenServer.call(__MODULE__, {:generate_manual_scenario, crisis_type, opts}, 15_000)
  end

  @doc """
  Update existing scenario with new intelligence.
  """
  @spec update_scenario(String.t(), map()) :: {:ok, scenario_config()} | {:error, term()}
  def update_scenario(scenario_id, new_intelligence) do
    GenServer.call(__MODULE__, {:update_scenario, scenario_id, new_intelligence}, 15_000)
  end

  @doc """
  Get all active scenarios.
  """
  @spec get_active_scenarios() :: {:ok, [scenario_config()]}
  def get_active_scenarios do
    GenServer.call(__MODULE__, :get_active_scenarios, 15_000)
  end

  @doc """
  Get scenario generation statistics.
  """
  @spec get_generation_statistics() :: {:ok, map()}
  def get_generation_statistics do
    GenServer.call(__MODULE__, :get_generation_statistics, 15_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      scenario_templates: load_scenario_templates(),
      generation_history: [],
      active_scenarios: %{},
      intelligence_subscriptions: %{},
      template_cache: %{},
      scenario_evolution_state: %{}
    }

    # Subscribe to crisis predictions
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "crisis:intelligence:patterns")

    Logger.info("Scenario generator started with #{map_size(@scenario_templates)} templates")
    {:ok, state}
  end

  @impl true
  def handle_call({:generate_scenario, prediction, intelligence_data}, _from, state) do
    try do
      # Determine primary crisis type from prediction
      primary_crisis = determine_primary_crisis(prediction.predictions)

      # Generate scenario configuration
      scenario_config =
        build_scenario_config(primary_crisis, prediction, intelligence_data, state)

      # Store scenario
      updated_state = store_scenario(state, scenario_config)

      # Broadcast scenario generation
      broadcast_scenario_generated(scenario_config)

      Logger.info("Generated intelligence scenario: #{scenario_config.id} (#{primary_crisis})")

      {:reply, {:ok, scenario_config}, updated_state}
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, MatchError] ->
        Logger.error("Scenario generation failed: #{inspect(error)}")
        {:reply, {:error, :generation_failed}, state}
    end
  end

  @impl true
  def handle_call({:generate_manual_scenario, crisis_type, opts}, _from, state) do
    try do
      # Create mock prediction for manual generation
      mock_prediction = create_mock_prediction(crisis_type, opts)
      mock_intelligence = create_mock_intelligence(crisis_type, opts)

      # Generate scenario
      scenario_config =
        build_scenario_config(crisis_type, mock_prediction, mock_intelligence, state)

      # Mark as manually generated
      enhanced_config = %{
        scenario_config
        | metadata: Map.put(scenario_config.metadata, :generation_type, :manual)
      }

      # Store scenario
      updated_state = store_scenario(state, enhanced_config)

      Logger.info("Generated manual scenario: #{enhanced_config.id} (#{crisis_type})")

      {:reply, {:ok, enhanced_config}, updated_state}
    rescue
      error in [RuntimeError, ArgumentError, FunctionClauseError, MatchError] ->
        Logger.error("Manual scenario generation failed: #{inspect(error)}")
        {:reply, {:error, :generation_failed}, state}
    end
  end

  @impl true
  def handle_call({:update_scenario, scenario_id, new_intelligence}, _from, state) do
    case Map.get(state.active_scenarios, scenario_id) do
      nil ->
        {:reply, {:error, :scenario_not_found}, state}

      scenario ->
        try do
          # Update scenario with new intelligence
          updated_scenario = evolve_scenario_with_intelligence(scenario, new_intelligence)

          # Store updated scenario
          updated_scenarios = Map.put(state.active_scenarios, scenario_id, updated_scenario)
          updated_state = %{state | active_scenarios: updated_scenarios}

          # Broadcast scenario update
          broadcast_scenario_updated(updated_scenario)

          Logger.info("Updated scenario with new intelligence: #{scenario_id}")

          {:reply, {:ok, updated_scenario}, updated_state}
        rescue
          error in [RuntimeError, ArgumentError, FunctionClauseError, MatchError] ->
            Logger.error("Scenario update failed: #{inspect(error)}")
            {:reply, {:error, :update_failed}, state}
        end
    end
  end

  @impl true
  def handle_call(:get_active_scenarios, _from, state) do
    active_list = Map.values(state.active_scenarios)
    {:reply, {:ok, active_list}, state}
  end

  @impl true
  def handle_call(:get_generation_statistics, _from, state) do
    stats = %{
      total_generated: length(state.generation_history),
      active_scenarios: map_size(state.active_scenarios),
      generation_history: Enum.take(state.generation_history, 10),
      template_usage: calculate_template_usage(state.generation_history),
      avg_generation_time: calculate_avg_generation_time(state.generation_history)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info({:crisis_prediction, prediction_result}, state) do
    # Automatically generate scenario from crisis prediction
    Task.start(fn ->
      case generate_scenario(prediction_result, %{}) do
        {:ok, scenario} ->
          Logger.info("Auto-generated scenario from prediction: #{scenario.id}")

        {:error, reason} ->
          Logger.error("Auto-generation failed: #{inspect(reason)}")
      end
    end)

    {:noreply, state}
  end

  ## Private Functions

  defp load_scenario_templates do
    # Load and enhance scenario templates
    Enum.map(@scenario_templates, fn {crisis_type, template} ->
      enhanced_template =
        Map.merge(template, %{
          czech_adaptations: load_czech_adaptations(crisis_type),
          intelligence_mappings: load_intelligence_mappings(crisis_type),
          escalation_patterns: load_escalation_patterns(crisis_type)
        })

      {crisis_type, enhanced_template}
    end)
    |> Enum.into(%{})
  end

  defp determine_primary_crisis(predictions) when is_map(predictions) do
    # Find crisis type with highest confidence above threshold
    exceeded_predictions =
      Enum.filter(predictions, fn {_, pred} ->
        pred.threshold_exceeded
      end)

    if exceeded_predictions != [] do
      # Return crisis type with highest confidence
      {crisis_type, _} =
        Enum.max_by(exceeded_predictions, fn {_, pred} ->
          pred.confidence
        end)

      crisis_type
    else
      # Fallback to highest confidence overall
      {crisis_type, _} =
        Enum.max_by(predictions, fn {_, pred} ->
          pred.confidence
        end)

      crisis_type
    end
  end

  defp build_scenario_config(crisis_type, prediction, intelligence_data, state) do
    scenario_id = generate_scenario_id()
    template = Map.get(state.scenario_templates, crisis_type, default_template())

    # Generate dynamic content
    briefing = generate_briefing(crisis_type, intelligence_data, prediction)
    objectives = generate_objectives(crisis_type, intelligence_data, template)
    rules = generate_rules(crisis_type, template)
    steps = generate_scenario_steps(crisis_type, intelligence_data, template)

    # Calculate scenario parameters
    urgency_level = calculate_urgency_level(prediction)
    difficulty = calculate_difficulty(prediction, intelligence_data)
    time_limit = calculate_time_limit(template, urgency_level, difficulty)

    %{
      id: scenario_id,
      type: crisis_type,
      name: generate_scenario_name(crisis_type, intelligence_data),
      briefing: briefing,
      objectives: objectives,
      rules: rules,
      steps: steps,
      intelligence_context: %{
        source_data: summarize_intelligence(intelligence_data),
        prediction_details: extract_prediction_summary(prediction),
        confidence_score: prediction.confidence_score || 0.5,
        threat_indicators: extract_threat_indicators_summary(intelligence_data),
        generated_at: DateTime.utc_now(),
        geographic_scope: determine_geographic_scope(intelligence_data),
        timeline_urgency: extract_timeline_urgency(prediction)
      },
      time_limit: time_limit,
      urgency_level: urgency_level,
      difficulty: difficulty,
      category: template.category,
      metadata: %{
        generation_type: :intelligence_driven,
        template_version: "1.0",
        intelligence_sources: extract_intelligence_sources(intelligence_data),
        created_at: DateTime.utc_now()
      }
    }
  end

  defp generate_briefing(crisis_type, intelligence_data, prediction) do
    base_briefing = get_base_briefing(crisis_type)
    intelligence_summary = summarize_key_findings(intelligence_data)
    threat_assessment = assess_immediate_threats(intelligence_data, prediction)
    geographic_context = extract_geographic_context(intelligence_data)

    """
    #{base_briefing}

    REAL-TIME INTELLIGENCE ASSESSMENT:
    #{intelligence_summary}

    IMMEDIATE THREAT INDICATORS:
    #{threat_assessment}

    GEOGRAPHIC SCOPE:
    #{geographic_context}

    CONFIDENCE LEVEL: #{format_confidence_level(prediction.confidence_score || 0.5)}

    This scenario is dynamically generated from real-time intelligence data.
    Your decisions will be evaluated against current threat patterns and best
    practices for #{format_crisis_type(crisis_type)} response. Additional
    intelligence may become available during the exercise.
    """
  end

  defp generate_objectives(crisis_type, intelligence_data, template) do
    base_objectives = get_base_objectives(crisis_type)

    intelligence_specific =
      extract_intelligence_specific_objectives(intelligence_data, crisis_type)

    # Combine base and intelligence-specific objectives
    enhanced_objectives = base_objectives ++ intelligence_specific

    # Limit to template objective count
    Enum.take(enhanced_objectives, template.objective_count)
  end

  defp generate_rules(crisis_type, _template) do
    base_rules = get_base_rules(crisis_type)
    intelligence_rules = get_intelligence_specific_rules()
    czech_rules = get_czech_specific_rules(crisis_type)

    base_rules ++ intelligence_rules ++ czech_rules
  end

  defp generate_scenario_steps(crisis_type, intelligence_data, template) do
    base_steps = get_base_steps(crisis_type, template.step_count)

    # Enhance each step with intelligence-driven decisions
    enhanced_steps =
      Enum.map(base_steps, fn {step_num, step_config} ->
        enhanced_options =
          enhance_options_with_intelligence(
            step_config.options,
            intelligence_data,
            crisis_type,
            step_num
          )

        enhanced_config = %{
          step_config
          | options: enhanced_options,
            intelligence_context: extract_step_intelligence_context(intelligence_data, step_num),
            dynamic_prompt: generate_dynamic_prompt(step_config.prompt, intelligence_data)
        }

        {step_num, enhanced_config}
      end)
      |> Enum.into(%{})

    enhanced_steps
  end

  defp calculate_urgency_level(prediction) do
    confidence_score = prediction.confidence_score || 0.5

    cond do
      confidence_score > 0.9 -> :critical
      confidence_score > 0.75 -> :urgent
      confidence_score > 0.6 -> :high
      confidence_score > 0.4 -> :moderate
      true -> :low
    end
  end

  defp calculate_difficulty(prediction, intelligence_data) do
    _base_difficulty = :intermediate

    # Adjust based on complexity factors
    complexity_factors = %{
      source_count: count_intelligence_sources(intelligence_data),
      prediction_confidence: prediction.confidence_score || 0.5,
      threat_variety: count_threat_types(intelligence_data),
      geographic_scope: assess_geographic_complexity(intelligence_data)
    }

    case complexity_factors do
      %{source_count: sc, prediction_confidence: pc} when sc > 10 and pc > 0.8 ->
        :expert

      %{source_count: sc, threat_variety: tv} when sc > 5 and tv > 3 ->
        :advanced

      %{prediction_confidence: pc} when pc > 0.6 ->
        :intermediate

      _ ->
        :beginner
    end
  end

  defp calculate_time_limit(template, urgency_level, difficulty) do
    base_time = template.time_limit_base

    # Urgency adjustment
    urgency_multiplier =
      case urgency_level do
        :critical -> 0.6
        :urgent -> 0.7
        :high -> 0.8
        :moderate -> 0.9
        :low -> 1.0
      end

    # Difficulty adjustment
    difficulty_multiplier =
      case difficulty do
        :beginner -> 1.3
        :intermediate -> 1.1
        :advanced -> 1.0
        :expert -> 0.8
      end

    adjusted_time = base_time * urgency_multiplier * difficulty_multiplier

    # Round to nearest minute
    round(adjusted_time / 60) * 60
  end

  defp store_scenario(state, scenario_config) do
    updated_scenarios = Map.put(state.active_scenarios, scenario_config.id, scenario_config)
    updated_history = [scenario_config.id | state.generation_history]

    %{state | active_scenarios: updated_scenarios, generation_history: updated_history}
  end

  defp broadcast_scenario_generated(scenario_config) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:scenarios",
      {:scenario_generated, scenario_config}
    )

    # Broadcast to crisis-specific channel
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:#{scenario_config.type}",
      {:scenario_generated, scenario_config}
    )
  end

  defp broadcast_scenario_updated(scenario_config) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "crisis:intelligence:scenarios",
      {:scenario_updated, scenario_config}
    )
  end

  defp generate_scenario_id do
    "scenario_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp generate_scenario_name(crisis_type, intelligence_data) do
    timestamp = DateTime.utc_now() |> DateTime.to_date() |> Date.to_string()
    source_count = count_intelligence_sources(intelligence_data)

    base_name = format_crisis_type(crisis_type)
    "#{base_name} - #{timestamp} (#{source_count} sources)"
  end

  defp format_crisis_type(crisis_type) do
    case crisis_type do
      :cascade_failure -> "Infrastructure Cascade Failure"
      :cyber_attack -> "Coordinated Cyber Attack"
      :financial_crisis -> "Systemic Financial Crisis"
      :public_health_emergency -> "Public Health Emergency"
      :infrastructure_failure -> "Critical Infrastructure Failure"
      _ -> "Crisis Response Exercise"
    end
  end

  defp format_confidence_level(confidence) do
    case confidence do
      c when c > 0.9 -> "VERY HIGH (#{Float.round(c * 100, 1)}%)"
      c when c > 0.75 -> "HIGH (#{Float.round(c * 100, 1)}%)"
      c when c > 0.6 -> "MODERATE (#{Float.round(c * 100, 1)}%)"
      c when c > 0.4 -> "LOW (#{Float.round(c * 100, 1)}%)"
      c -> "VERY LOW (#{Float.round(c * 100, 1)}%)"
    end
  end

  # Crisis-specific base briefings
  defp get_base_briefing(:cascade_failure) do
    """
    CRITICAL INFRASTRUCTURE CASCADE FAILURE - CZECH REPUBLIC

    Multiple infrastructure systems are showing coordinated failure patterns
    across the Czech Republic. Intelligence indicates potential cascade effects
    affecting power grid, telecommunications, and transportation networks.

    Your role: Infrastructure Crisis Coordinator
    Mission: Prevent cascade propagation and coordinate emergency response
    Authority: Full emergency coordination powers under Czech Crisis Management Act

    Time-sensitive decision making required. Lives and national security at stake.
    """
  end

  defp get_base_briefing(:cyber_attack) do
    """
    COORDINATED CYBER ATTACK - NATIONAL INFRASTRUCTURE

    Intelligence sources confirm coordinated cyber attack targeting Czech
    national infrastructure. Multiple critical systems under attack with
    evidence of state-sponsored activity.

    Your role: National Cyber Crisis Coordinator
    Mission: Contain attack, restore services, coordinate response
    Authority: Emergency cyber defense powers, international cooperation

    Immediate action required to prevent systemic compromise.
    """
  end

  defp get_base_briefing(:financial_crisis) do
    """
    SYSTEMIC FINANCIAL CRISIS - CZECH REPUBLIC

    Intelligence indicates systemic risks to Czech financial institutions
    with potential contagion effects across Central Europe. Multiple
    corporate entities showing simultaneous distress signals.

    Your role: Financial Crisis Coordinator
    Mission: Stabilize financial system, prevent economic cascade
    Authority: Emergency financial stabilization powers

    Market confidence and economic stability hang in the balance.
    """
  end

  defp get_base_briefing(:public_health_emergency) do
    """
    PUBLIC HEALTH EMERGENCY - NATIONAL RESPONSE

    Intelligence sources indicate emerging public health threat requiring
    immediate national response. Potential for rapid spread and significant
    public impact identified through multiple intelligence channels.

    Your role: Public Health Crisis Coordinator
    Mission: Coordinate health response, protect public safety
    Authority: Public health emergency powers

    Public health and safety depend on immediate decisive action.
    """
  end

  defp get_base_briefing(:infrastructure_failure) do
    """
    CRITICAL INFRASTRUCTURE FAILURE - CZECH REPUBLIC

    Critical infrastructure systems experiencing coordinated failures.
    Intelligence suggests potential for widespread service disruption
    affecting essential services and public safety.

    Your role: Infrastructure Response Coordinator
    Mission: Restore services, ensure public safety
    Authority: Emergency infrastructure management powers

    Essential services and public welfare at risk.
    """
  end

  defp get_base_briefing(_) do
    """
    CRISIS RESPONSE EXERCISE - INTELLIGENCE DRIVEN

    This exercise is based on real-time intelligence data indicating
    potential crisis conditions. Your response will be evaluated against
    current best practices and threat patterns.

    Your role: Crisis Response Coordinator
    Mission: Assess, respond, and coordinate crisis management
    Authority: Full crisis management authority

    Exercise based on live intelligence - decisions have real-world implications.
    """
  end

  # Crisis-specific base objectives
  defp get_base_objectives(:cascade_failure) do
    [
      "Assess cascade failure propagation patterns",
      "Coordinate with infrastructure operators",
      "Implement cascade prevention protocols",
      "Establish emergency communication channels",
      "Minimize service disruption impact"
    ]
  end

  defp get_base_objectives(:cyber_attack) do
    [
      "Identify attack vectors and scope",
      "Coordinate with national cyber security agency",
      "Implement containment measures",
      "Preserve digital forensic evidence",
      "Coordinate international response",
      "Restore affected systems securely"
    ]
  end

  defp get_base_objectives(:financial_crisis) do
    [
      "Assess systemic risk exposure",
      "Coordinate with Czech National Bank",
      "Implement market stabilization measures",
      "Protect retail deposits and payments",
      "Coordinate with EU financial authorities"
    ]
  end

  defp get_base_objectives(:public_health_emergency) do
    [
      "Assess health threat scope and severity",
      "Coordinate with Ministry of Health",
      "Implement containment measures",
      "Ensure healthcare system capacity",
      "Manage public communications",
      "Coordinate with WHO and EU Health Security"
    ]
  end

  defp get_base_objectives(_) do
    [
      "Assess crisis scope and impact",
      "Coordinate response resources",
      "Implement containment measures",
      "Ensure public safety",
      "Maintain situation awareness"
    ]
  end

  defp get_base_rules(:cyber_attack) do
    [
      "All communications must use secure channels",
      "Preserve forensic evidence at all times",
      "Coordinate with international partners",
      "Assume ongoing adversary presence"
    ]
  end

  defp get_base_rules(:financial_crisis) do
    [
      "Market-sensitive information must be protected",
      "Coordinate with regulatory authorities",
      "Consider EU-wide implications",
      "Protect retail investor confidence"
    ]
  end

  defp get_base_rules(_crisis_type) do
    [
      "Public safety is the highest priority",
      "All decisions must be documented",
      "Coordinate with relevant authorities",
      "Time pressure affects decision quality"
    ]
  end

  defp get_intelligence_specific_rules do
    [
      "This scenario uses real-time intelligence data",
      "Additional intelligence may emerge during exercise",
      "Decisions evaluated against current threat patterns",
      "Response effectiveness measured against predictive models"
    ]
  end

  defp get_czech_specific_rules(:infrastructure_failure) do
    [
      "Coordinate with Czech Emergency Management Agency",
      "Consider impacts on neighboring EU countries",
      "Activate emergency management act provisions"
    ]
  end

  defp get_czech_specific_rules(:financial_crisis) do
    [
      "Coordinate with Czech National Bank",
      "Consider EU financial stability implications",
      "Activate financial stability framework"
    ]
  end

  defp get_czech_specific_rules(_) do
    [
      "Follow Czech emergency management protocols",
      "Consider EU-wide coordination requirements"
    ]
  end

  # Generate base scenario steps
  defp get_base_steps(:cascade_failure, step_count) do
    base_steps = %{
      1 => %{
        prompt:
          "Infrastructure monitoring systems show coordinated failures across multiple sectors. Initial assessment reveals potential cascade propagation. How do you proceed?",
        options: [
          %{
            id: "cf_1_assess",
            text: "Conduct immediate comprehensive infrastructure assessment",
            risk_level: :low
          },
          %{
            id: "cf_1_isolate",
            text: "Immediately isolate affected systems to prevent spread",
            risk_level: :medium
          },
          %{
            id: "cf_1_coordinate",
            text: "Establish emergency coordination center first",
            risk_level: :medium
          }
        ]
      },
      2 => %{
        prompt:
          "Multiple infrastructure operators report simultaneous issues. Cascade pattern emerging across power, telecom, and transport. Critical decision point:",
        options: [
          %{
            id: "cf_2_power",
            text: "Prioritize power grid stabilization above all else",
            risk_level: :high
          },
          %{
            id: "cf_2_parallel",
            text: "Coordinate parallel response across all sectors",
            risk_level: :medium
          },
          %{id: "cf_2_sequence", text: "Implement staged restoration sequence", risk_level: :low}
        ]
      }
    }

    # Return only requested number of steps
    base_steps |> Enum.take(step_count) |> Enum.into(%{})
  end

  defp get_base_steps(:cyber_attack, step_count) do
    base_steps = %{
      1 => %{
        prompt:
          "Cyber attack detected across multiple critical systems. Initial indicators suggest coordinated state-sponsored activity. Immediate response required:",
        options: [
          %{
            id: "ca_1_contain",
            text: "Immediately isolate affected systems",
            risk_level: :medium
          },
          %{id: "ca_1_assess", text: "Conduct full scope assessment first", risk_level: :high},
          %{id: "ca_1_alert", text: "Alert national and international partners", risk_level: :low}
        ]
      },
      2 => %{
        prompt:
          "Attack scope expanding. Evidence of advanced persistent threat with potential data exfiltration. Multiple agencies requesting coordination:",
        options: [
          %{
            id: "ca_2_domestic",
            text: "Focus on domestic response and containment",
            risk_level: :medium
          },
          %{
            id: "ca_2_international",
            text: "Coordinate immediate international response",
            risk_level: :low
          },
          %{
            id: "ca_2_forensic",
            text: "Prioritize forensic evidence preservation",
            risk_level: :high
          }
        ]
      }
    }

    base_steps |> Enum.take(step_count) |> Enum.into(%{})
  end

  defp get_base_steps(crisis_type, step_count) do
    # Default steps for unspecified crisis types
    default_steps = %{
      1 => %{
        prompt:
          "Crisis situation detected. Intelligence indicates #{format_crisis_type(crisis_type)} scenario developing. Initial response required:",
        options: [
          %{id: "gen_1_assess", text: "Conduct immediate situation assessment", risk_level: :low},
          %{
            id: "gen_1_respond",
            text: "Activate emergency response protocols",
            risk_level: :medium
          },
          %{
            id: "gen_1_coordinate",
            text: "Establish crisis coordination center",
            risk_level: :medium
          }
        ]
      },
      2 => %{
        prompt:
          "Situation developing rapidly. Multiple stakeholders requiring coordination. Critical decision point:",
        options: [
          %{id: "gen_2_control", text: "Take direct control of response", risk_level: :high},
          %{id: "gen_2_delegate", text: "Delegate to specialized agencies", risk_level: :medium},
          %{id: "gen_2_coordinate", text: "Maintain coordination role", risk_level: :low}
        ]
      }
    }

    default_steps |> Enum.take(step_count) |> Enum.into(%{})
  end

  defp enhance_options_with_intelligence(options, intelligence_data, crisis_type, _step_num) do
    # Enhance scenario options based on intelligence data
    Enum.map(options, fn option ->
      enhanced_option = %{
        option
        | intelligence_context: extract_option_intelligence_context(intelligence_data, option.id),
          consequences: generate_intelligent_consequences(option, intelligence_data, crisis_type),
          additional_info: generate_additional_intelligence_info(intelligence_data, option.id)
      }

      enhanced_option
    end)
  end

  defp generate_intelligent_consequences(option, intelligence_data, crisis_type) do
    # Generate consequences based on intelligence patterns
    base_consequence = Map.get(option, :consequence, default_consequence())

    intelligence_factors = extract_consequence_factors(intelligence_data, crisis_type)

    enhanced_consequence = %{
      base_consequence
      | text: enhance_consequence_text(base_consequence.text, intelligence_factors),
        intelligence_impact: calculate_intelligence_impact(intelligence_factors),
        realism_factor: assess_realism_factor(intelligence_data, option.risk_level)
    }

    enhanced_consequence
  end

  defp default_consequence do
    %{
      text: "Your decision has been noted and will influence the scenario progression.",
      type: :neutral,
      impact: :moderate,
      score_impact: 0,
      trust_delta: 0
    }
  end

  defp default_template do
    %{
      base_name: "Generic Crisis Response",
      category: "general",
      difficulty_base: :intermediate,
      time_limit_base: 1800,
      objective_count: 4,
      step_count: 4
    }
  end

  # Helper functions for intelligence processing
  defp summarize_intelligence(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} when map_size(indicators) > 0 ->
        source_count = map_size(indicators)
        threat_types = extract_threat_types(indicators)

        "#{source_count} intelligence sources active. Threat types: #{Enum.join(threat_types, ", ")}"

      _ ->
        "Intelligence data available from multiple sources"
    end
  end

  defp extract_prediction_summary(prediction) do
    exceeded_predictions =
      Enum.filter(prediction.predictions || %{}, fn {_, pred} ->
        Map.get(pred, :threshold_exceeded, false)
      end)

    %{
      crisis_detected: exceeded_predictions != [],
      crisis_types: Enum.map(exceeded_predictions, fn {type, _} -> type end),
      confidence: prediction.confidence_score || 0.5,
      timeline: prediction.timeline_projection || %{}
    }
  end

  defp extract_threat_indicators_summary(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} ->
        indicators
        |> Enum.map(fn {source, indicator} ->
          %{
            source: source,
            threat_level: Map.get(indicator, :threat_level, :unknown),
            confidence: Map.get(indicator, :confidence, 0.5)
          }
        end)

      _ ->
        []
    end
  end

  defp determine_geographic_scope(intelligence_data) do
    # Analyze intelligence for geographic scope indicators
    case intelligence_data do
      %{threat_indicators: indicators} ->
        sources = Map.keys(indicators)
        czech_sources = Enum.count(sources, &String.starts_with?(&1, "czech-"))
        total_sources = length(sources)

        czech_ratio = if total_sources > 0, do: czech_sources / total_sources, else: 0.0

        cond do
          czech_ratio > 0.7 -> :national
          czech_ratio > 0.3 -> :regional
          total_sources > 10 -> :international
          true -> :local
        end

      _ ->
        :local
    end
  end

  defp extract_timeline_urgency(prediction) do
    case prediction do
      %{timeline_projection: %{earliest_manifestation: earliest}} when not is_nil(earliest) ->
        time_to_crisis = DateTime.diff(earliest, DateTime.utc_now(), :minute)

        cond do
          time_to_crisis <= 15 -> :immediate
          time_to_crisis <= 60 -> :urgent
          time_to_crisis <= 240 -> :timely
          true -> :planned
        end

      _ ->
        :moderate
    end
  end

  defp extract_intelligence_sources(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} -> Map.keys(indicators)
      _ -> []
    end
  end

  defp summarize_key_findings(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} when map_size(indicators) > 0 ->
        findings =
          Enum.map(indicators, fn {source, indicator} ->
            threat_level = Map.get(indicator, :threat_level, :unknown)
            "- #{source}: #{format_threat_level(threat_level)} threat level"
          end)

        Enum.join(findings, "\n")

      _ ->
        "Multiple intelligence sources indicate developing crisis conditions."
    end
  end

  defp assess_immediate_threats(intelligence_data, prediction) do
    _threats = []

    # Extract threats from prediction
    prediction_threats =
      case prediction do
        %{predictions: preds} ->
          preds
          |> Enum.filter(fn {_, pred} -> Map.get(pred, :threshold_exceeded, false) end)
          |> Enum.map(fn {type, pred} ->
            confidence = Map.get(pred, :confidence, 0.5)
            "- #{format_crisis_type(type)}: #{format_confidence_level(confidence)} probability"
          end)

        _ ->
          []
      end

    # Extract threats from intelligence
    intelligence_threats =
      case intelligence_data do
        %{threat_indicators: indicators} ->
          indicators
          |> Enum.filter(fn {_, indicator} ->
            Map.get(indicator, :threat_level) in [:high, :critical]
          end)
          |> Enum.map(fn {source, _} ->
            "- High threat activity detected: #{source}"
          end)

        _ ->
          []
      end

    all_threats = prediction_threats ++ intelligence_threats

    if all_threats != [] do
      Enum.join(all_threats, "\n")
    else
      "Threat assessment ongoing. Multiple indicators require immediate attention."
    end
  end

  defp extract_geographic_context(intelligence_data) do
    scope = determine_geographic_scope(intelligence_data)

    case scope do
      :national -> "National scope - Czech Republic focus"
      :regional -> "Regional scope - Central Europe implications"
      :international -> "International scope - Multiple countries affected"
      :local -> "Local scope - Localized incident"
    end
  end

  defp format_threat_level(:critical), do: "CRITICAL"
  defp format_threat_level(:high), do: "HIGH"
  defp format_threat_level(:medium), do: "MEDIUM"
  defp format_threat_level(:low), do: "LOW"
  defp format_threat_level(_), do: "UNKNOWN"

  defp extract_threat_types(indicators) when is_map(indicators) do
    indicators
    |> Enum.map(fn {_source, indicator} ->
      case Map.get(indicator, :indicators) do
        %{} = ind_map -> Map.keys(ind_map)
        _ -> ["general"]
      end
    end)
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.map(&to_string/1)
  end

  defp extract_threat_types(_), do: ["unknown"]

  defp count_intelligence_sources(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} -> map_size(indicators)
      _ -> 0
    end
  end

  defp count_threat_types(intelligence_data) do
    length(extract_threat_types(intelligence_data))
  end

  defp assess_geographic_complexity(intelligence_data) do
    scope = determine_geographic_scope(intelligence_data)

    case scope do
      :international -> :high
      :regional -> :medium
      :national -> :medium
      :local -> :low
    end
  end

  defp extract_intelligence_specific_objectives(intelligence_data, crisis_type) do
    # Generate objectives based on specific intelligence indicators
    case {crisis_type, intelligence_data} do
      {:cyber_attack, %{threat_indicators: indicators}} ->
        if map_size(indicators) > 5 do
          ["Coordinate response across multiple attack vectors"]
        else
          ["Focus containment on primary attack vector"]
        end

      {:financial_crisis, data} ->
        czech_sources = count_czech_sources(data)

        if czech_sources > 3 do
          ["Coordinate with Czech financial authorities"]
        else
          ["Monitor for Czech market contagion"]
        end

      _ ->
        ["Adapt response based on emerging intelligence"]
    end
  end

  defp count_czech_sources(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} ->
        indicators
        |> Map.keys()
        |> Enum.count(&String.starts_with?(&1, "czech-"))

      _ ->
        0
    end
  end

  defp extract_step_intelligence_context(intelligence_data, step_num) do
    %{
      step_number: step_num,
      available_intelligence: summarize_step_intelligence(intelligence_data, step_num),
      recommended_considerations: generate_step_considerations(intelligence_data, step_num)
    }
  end

  defp summarize_step_intelligence(intelligence_data, _step_num) do
    # Provide step-relevant intelligence summary
    source_count = count_intelligence_sources(intelligence_data)
    "#{source_count} active intelligence sources providing real-time updates"
  end

  defp generate_step_considerations(_intelligence_data, step_num) do
    # Generate step-specific considerations
    case step_num do
      1 -> ["Consider intelligence source reliability", "Assess information completeness"]
      2 -> ["Factor in emerging intelligence", "Consider cascade effects"]
      _ -> ["Integrate all available intelligence", "Maintain situational awareness"]
    end
  end

  defp generate_dynamic_prompt(base_prompt, intelligence_data) do
    source_count = count_intelligence_sources(intelligence_data)

    enhanced_prompt = """
    #{base_prompt}

    [INTELLIGENCE UPDATE: #{source_count} sources providing real-time data]
    """

    enhanced_prompt
  end

  defp extract_option_intelligence_context(intelligence_data, option_id) do
    %{
      option_id: option_id,
      intelligence_support: assess_intelligence_support(intelligence_data, option_id),
      risk_factors: extract_intelligence_risk_factors(intelligence_data, option_id)
    }
  end

  defp assess_intelligence_support(_intelligence_data, _option_id) do
    # Assess how well intelligence supports this option
    # Simplified
    :moderate
  end

  defp extract_intelligence_risk_factors(_intelligence_data, _option_id) do
    # Extract risk factors relevant to this option
    ["Real-time data may reveal additional factors", "Intelligence picture may be incomplete"]
  end

  defp generate_additional_intelligence_info(intelligence_data, option_id) do
    source_count = count_intelligence_sources(intelligence_data)

    "Intelligence context: #{source_count} sources active. Option #{option_id} may trigger additional intelligence gathering."
  end

  defp extract_consequence_factors(intelligence_data, crisis_type) do
    %{
      source_reliability: calculate_average_source_reliability(intelligence_data),
      crisis_type: crisis_type,
      data_completeness: assess_data_completeness(intelligence_data),
      threat_level: assess_overall_threat_level(intelligence_data)
    }
  end

  defp enhance_consequence_text(base_text, intelligence_factors) do
    reliability = intelligence_factors.source_reliability

    enhancement =
      case reliability do
        r when r > 0.8 -> " Intelligence confirms high likelihood of this outcome."
        r when r > 0.6 -> " Intelligence suggests probable outcome."
        _ -> " Intelligence indicates possible outcome, uncertainty remains."
      end

    base_text <> enhancement
  end

  defp calculate_intelligence_impact(intelligence_factors) do
    # Calculate how intelligence affects consequence severity
    base_impact = 1.0
    reliability_factor = intelligence_factors.source_reliability

    threat_factor =
      case intelligence_factors.threat_level do
        :critical -> 1.3
        :high -> 1.2
        :medium -> 1.1
        _ -> 1.0
      end

    base_impact * reliability_factor * threat_factor
  end

  defp assess_realism_factor(intelligence_data, risk_level) do
    # Assess how realistic the option outcome is given intelligence
    data_quality = assess_data_completeness(intelligence_data)

    case {data_quality, risk_level} do
      {:high, :low} -> 0.9
      {:high, :medium} -> 0.8
      {:high, :high} -> 0.7
      {:medium, _} -> 0.6
      _ -> 0.5
    end
  end

  defp calculate_average_source_reliability(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} ->
        reliabilities =
          Enum.map(indicators, fn {_source, indicator} ->
            Map.get(indicator, :confidence, 0.5)
          end)

        if reliabilities != [] do
          Enum.sum(reliabilities) / length(reliabilities)
        else
          0.5
        end

      _ ->
        0.5
    end
  end

  defp assess_data_completeness(intelligence_data) do
    source_count = count_intelligence_sources(intelligence_data)

    case source_count do
      count when count > 10 -> :high
      count when count > 5 -> :medium
      count when count > 0 -> :low
      _ -> :none
    end
  end

  defp assess_overall_threat_level(intelligence_data) do
    case intelligence_data do
      %{threat_indicators: indicators} ->
        threat_levels =
          Enum.map(indicators, fn {_source, indicator} ->
            Map.get(indicator, :threat_level, :low)
          end)

        critical_count = Enum.count(threat_levels, &(&1 == :critical))
        high_count = Enum.count(threat_levels, &(&1 == :high))

        cond do
          critical_count > 0 -> :critical
          high_count > 2 -> :high
          high_count > 0 -> :medium
          true -> :low
        end

      _ ->
        :low
    end
  end

  defp evolve_scenario_with_intelligence(scenario, new_intelligence) do
    # Update scenario with new intelligence data
    updated_context =
      Map.merge(scenario.intelligence_context, %{
        latest_update: DateTime.utc_now(),
        update_count: Map.get(scenario.intelligence_context, :update_count, 0) + 1,
        new_intelligence_summary: summarize_intelligence(new_intelligence)
      })

    # Potentially adjust difficulty or time limit based on new intelligence
    updated_scenario = %{
      scenario
      | intelligence_context: updated_context,
        metadata: Map.put(scenario.metadata, :last_updated, DateTime.utc_now())
    }

    updated_scenario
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
      timeline_projection: %{
        earliest_manifestation: DateTime.add(DateTime.utc_now(), 900, :second)
      }
    }
  end

  defp create_mock_intelligence(crisis_type, _opts) do
    mock_sources =
      case crisis_type do
        :financial_crisis -> ["czech-ares", "czech-cnb", "czech-commercial-register"]
        :cyber_attack -> ["virustotal", "shodan", "abuse-ipdb"]
        :infrastructure_failure -> ["czech-energy-regulator", "shodan", "censys"]
        _ -> ["czech-ares", "virustotal", "shodan"]
      end

    threat_indicators =
      Enum.map(mock_sources, fn source ->
        {source,
         %{
           threat_level: :high,
           confidence: 0.8,
           timestamp: DateTime.utc_now()
         }}
      end)
      |> Enum.into(%{})

    %{threat_indicators: threat_indicators}
  end

  defp load_czech_adaptations(crisis_type) do
    # Load Czech Republic specific adaptations
    case crisis_type do
      :financial_crisis ->
        %{agencies: ["Czech National Bank", "Ministry of Finance"]}

      :infrastructure_failure ->
        %{agencies: ["Emergency Management Agency", "Ministry of Interior"]}

      _ ->
        %{agencies: ["Crisis Management Center"]}
    end
  end

  defp load_intelligence_mappings(crisis_type) do
    # Load intelligence source mappings for crisis type
    case crisis_type do
      :cyber_attack -> ["virustotal", "abuse-ipdb", "shodan", "greynoise"]
      :financial_crisis -> ["czech-ares", "czech-cnb", "sec-edgar"]
      _ -> ["czech-ares", "virustotal", "shodan"]
    end
  end

  defp load_escalation_patterns(crisis_type) do
    # Load escalation patterns for crisis type
    case crisis_type do
      :cascade_failure -> %{escalation_factors: ["network_effect", "time_pressure"]}
      :cyber_attack -> %{escalation_factors: ["attack_sophistication", "target_value"]}
      _ -> %{escalation_factors: ["severity", "scope"]}
    end
  end

  defp calculate_template_usage(generation_history) do
    # Calculate how often each template has been used
    generation_history
    # Last 50 generations
    |> Enum.take(50)
    |> Enum.frequencies()
    |> Enum.map(fn {template, count} -> {template, count} end)
    |> Enum.into(%{})
  end

  defp calculate_avg_generation_time(_generation_history) do
    # Placeholder for generation time tracking
    # Average 2.5 seconds
    2.5
  end
end
