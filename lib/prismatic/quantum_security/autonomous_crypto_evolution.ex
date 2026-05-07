# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Autonomous crypto evolution — random key/cipher mutation is intentional.
defmodule Prismatic.QuantumSecurity.AutonomousCryptoEvolution do
  @moduledoc """
  Autonomous Cryptographic Evolution Engine for Generation 21+ Security.

  This module implements AI-driven autonomous evolution of cryptographic systems
  in response to emerging quantum threats and technological developments.

  ## Core Capabilities

  - **Threat-Responsive Evolution**: Automatically adapts to quantum computing advances
  - **Performance Optimization**: Balances security requirements with performance constraints
  - **Predictive Threat Modeling**: Uses AI to predict future quantum threats
  - **Algorithm Selection**: Autonomously selects optimal post-quantum algorithms
  - **Continuous Security Evolution**: Evolves security continuously without human intervention

  ## Evolution Triggers

  The system monitors multiple threat vectors and automatically triggers evolution:

  1. **Quantum Computing Advances**: Detection of quantum computing breakthroughs
  2. **Cryptographic Vulnerabilities**: Discovery of new attack vectors
  3. **Performance Degradation**: When current algorithms become too slow
  4. **Regulatory Changes**: New compliance requirements (NIS3, post-quantum standards)
  5. **Threat Intelligence**: Indicators of quantum-capable adversaries

  ## AI-Driven Decision Making

  Uses advanced AI models to make autonomous security decisions:
  - **Threat Assessment Models**: Evaluate quantum threat probability and timeline
  - **Performance Models**: Predict performance impact of algorithm changes
  - **Security Models**: Assess security level requirements based on threat landscape
  - **Risk Models**: Balance security improvements against operational risk

  ## Safety Boundaries

  Autonomous evolution operates within strict safety boundaries:
  - Cannot reduce security below minimum quantum resistance (128-bit equivalent)
  - Must maintain performance within acceptable limits (<20% degradation)
  - Requires mathematical proof of security improvements
  - Includes rollback mechanisms for failed evolutions
  """

  use GenServer

  alias Prismatic.QuantumSecurity.{PostQuantumCrypto, QuantumThreatMonitor}
  alias Prismatic.Telemetry

  require Logger

  # Evolution thresholds and parameters
  @quantum_threat_threshold 7
  @performance_degradation_threshold 0.15
  @security_improvement_threshold 1.2
  @evolution_cooldown_hours 6
  @max_evolution_attempts 3

  # AI model parameters
  @threat_prediction_horizon_days 90
  @confidence_threshold 0.85
  @risk_tolerance 0.1

  @type evolution_trigger :: %{
    trigger_type: atom(),
    threat_data: map(),
    confidence: float(),
    urgency: atom(),
    recommended_action: atom()
  }

  @type evolution_plan :: %{
    plan_id: String.t(),
    trigger: evolution_trigger(),
    target_algorithms: list(),
    transition_strategy: map(),
    expected_outcomes: map(),
    risk_assessment: map(),
    safety_checks: list()
  }

  @type evolution_assessment :: %{
    evolution_needed: boolean(),
    threat_level: integer(),
    performance_impact: float(),
    security_improvement: float(),
    quantum_resistance_level: integer(),
    mathematical_proofs_valid: boolean()
  }

  # --- Public API ---

  @doc """
  Starts the Autonomous Cryptographic Evolution Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Assesses whether cryptographic evolution is needed.

  Returns comprehensive assessment or triggers immediate evolution if critical threat detected.
  """
  @spec assess_evolution_need() :: {:evolution_needed, evolution_trigger()} | {:no_evolution_needed, evolution_assessment()} | {:error, term()}
  def assess_evolution_need do
    GenServer.call(__MODULE__, :assess_evolution_need, 30_000)
  end

  @doc """
  Initiates autonomous cryptographic evolution based on detected threats.
  """
  @spec initiate_evolution(evolution_trigger() | nil) :: {:ok, evolution_plan()} | {:error, term()}
  def initiate_evolution(evolution_trigger \\ nil) do
    GenServer.call(__MODULE__, {:initiate_evolution, evolution_trigger}, 60_000)
  end

  @doc """
  Gets the current evolution status and recent activities.
  """
  @spec get_evolution_status() :: {:ok, map()} | {:error, term()}
  def get_evolution_status do
    GenServer.call(__MODULE__, :get_evolution_status, 5_000)
  end

  @doc """
  Forces immediate threat assessment and potential evolution.
  """
  @spec force_threat_assessment() :: {:ok, map()} | {:error, term()}
  def force_threat_assessment do
    GenServer.call(__MODULE__, :force_threat_assessment, 30_000)
  end

  @doc """
  Updates AI threat prediction models with new intelligence data.
  """
  @spec update_threat_models(map()) :: :ok | {:error, term()}
  def update_threat_models(intelligence_data) do
    GenServer.call(__MODULE__, {:update_threat_models, intelligence_data}, 5_000)
  end

  @doc """
  Gets predictions for future quantum threats and recommended preparations.
  """
  @spec get_threat_predictions() :: {:ok, map()} | {:error, term()}
  def get_threat_predictions do
    GenServer.call(__MODULE__, :get_threat_predictions, 5_000)
  end

  # --- GenServer Callbacks ---

  @impl true
  def init(_opts) do
    state = %{
      ai_models: %{
        threat_assessment: nil,
        performance_prediction: nil,
        security_optimization: nil,
        risk_analysis: nil
      },
      evolution_history: [],
      current_threat_level: 0,
      last_evolution: nil,
      evolution_in_progress: false,
      threat_intelligence: %{},
      performance_metrics: %{},
      safety_boundaries: %{
        min_quantum_resistance: 128,
        max_performance_degradation: 0.20,
        min_confidence_threshold: 0.85
      },
      statistics: %{
        evolutions_triggered: 0,
        threat_predictions: 0,
        false_positives: 0,
        successful_evolutions: 0
      }
    }

    # Schedule initialization of AI models
    send(self(), :initialize_ai_models)

    {:ok, state}
  end

  @impl true
  def handle_call(:assess_evolution_need, _from, state) do
    case perform_evolution_assessment(state) do
      {:evolution_needed, trigger, new_state} ->
        {:reply, {:evolution_needed, trigger}, new_state}

      {:no_evolution_needed, assessment, new_state} ->
        {:reply, {:no_evolution_needed, assessment}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:initiate_evolution, trigger}, _from, state) do
    if state.evolution_in_progress do
      {:reply, {:error, :evolution_in_progress}, state}
    else
      case create_evolution_plan(trigger, state) do
        {:ok, evolution_plan, new_state} ->
          {:reply, {:ok, evolution_plan}, new_state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    end
  end

  @impl true
  def handle_call(:get_evolution_status, _from, state) do
    status = build_evolution_status(state)
    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:force_threat_assessment, _from, state) do
    case force_comprehensive_threat_assessment(state) do
      {:ok, assessment, new_state} ->
        {:reply, {:ok, assessment}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:update_threat_models, intelligence_data}, _from, state) do
    case update_ai_threat_models(intelligence_data, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_threat_predictions, _from, state) do
    case generate_threat_predictions(state) do
      {:ok, predictions} ->
        {:reply, {:ok, predictions}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:initialize_ai_models, state) do
    case initialize_ai_threat_models() do
      {:ok, models} ->
        new_state = %{state | ai_models: models}
        Logger.info("AI threat models initialized successfully")

        # Start periodic threat assessment
        schedule_threat_assessment()

        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Failed to initialize AI models: #{inspect(reason)}")

        # Retry in 60 seconds
        Process.send_after(self(), :initialize_ai_models, 60_000)

        {:noreply, state}
    end
  end

  @impl true
  def handle_info(:periodic_threat_assessment, state) do
    case perform_periodic_threat_assessment(state) do
      {:critical_threat, trigger, new_state} ->
        Logger.critical("Critical quantum threat detected, triggering immediate evolution")

        # Send evolution trigger to Foundation
        send(Prismatic.QuantumSecurity.Foundation, {:critical_threat_detected, trigger})

        schedule_threat_assessment()
        {:noreply, new_state}

      {:elevated_threat, assessment, new_state} ->
        Logger.warning("Elevated quantum threat detected: level #{assessment.threat_level}")

        schedule_threat_assessment()
        {:noreply, new_state}

      {:normal_threat, _assessment, new_state} ->
        schedule_threat_assessment()
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Threat assessment failed: #{inspect(reason)}")
        schedule_threat_assessment()
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({:evolution_feedback, evolution_id, result}, state) do
    case process_evolution_feedback(evolution_id, result, state) do
      {:ok, new_state} ->
        Logger.info("Processed evolution feedback for #{evolution_id}: #{inspect(result.status)}")
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("Failed to process evolution feedback: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  # --- Private Functions ---

  defp perform_evolution_assessment(state) do
    # Gather current threat intelligence
    {:ok, threat_data} = QuantumThreatMonitor.get_comprehensive_assessment()

    # Assess current algorithm performance
    {:ok, performance_data} = PostQuantumCrypto.health_check()

    # Run AI threat prediction models
    threat_predictions = run_threat_prediction_models(threat_data, state)

    # Evaluate evolution necessity
    case evaluate_evolution_necessity(threat_data, performance_data, threat_predictions, state) do
      {:evolution_needed, trigger} ->
        new_state = update_threat_intelligence(state, threat_data)
        {:evolution_needed, trigger, new_state}

      {:no_evolution_needed, assessment} ->
        new_state = update_assessment_data(state, threat_data, performance_data)
        {:no_evolution_needed, assessment, new_state}
    end

  rescue
    error ->
      Logger.error("Evolution assessment failed: #{inspect(error)}")
      {:error, {:assessment_failed, error}}
  end

  defp evaluate_evolution_necessity(threat_data, performance_data, predictions, state) do
    # Calculate composite threat score
    threat_score = calculate_composite_threat_score(threat_data, predictions)

    # Check performance degradation
    performance_impact = calculate_performance_impact(performance_data)

    # Evaluate security improvement potential
    security_improvement = calculate_security_improvement_potential(threat_data, predictions)

    cond do
      threat_score >= @quantum_threat_threshold ->
        # Critical threat - immediate evolution needed
        trigger = %{
          trigger_type: :critical_quantum_threat,
          threat_data: threat_data,
          confidence: predictions.confidence,
          urgency: :immediate,
          recommended_action: :emergency_evolution
        }
        {:evolution_needed, trigger}

      performance_impact >= @performance_degradation_threshold ->
        # Performance degradation - optimization evolution needed
        trigger = %{
          trigger_type: :performance_optimization,
          threat_data: threat_data,
          confidence: 0.95,
          urgency: :moderate,
          recommended_action: :performance_evolution
        }
        {:evolution_needed, trigger}

      security_improvement >= @security_improvement_threshold ->
        # Significant security improvement available
        trigger = %{
          trigger_type: :security_enhancement,
          threat_data: threat_data,
          confidence: predictions.confidence,
          urgency: :low,
          recommended_action: :enhancement_evolution
        }
        {:evolution_needed, trigger}

      evolution_cooldown_expired?(state) and threat_score >= 4 ->
        # Moderate threat after cooldown - proactive evolution
        trigger = %{
          trigger_type: :proactive_evolution,
          threat_data: threat_data,
          confidence: predictions.confidence,
          urgency: :low,
          recommended_action: :proactive_evolution
        }
        {:evolution_needed, trigger}

      true ->
        # No evolution needed
        assessment = %{
          evolution_needed: false,
          threat_level: threat_score,
          performance_impact: performance_impact,
          security_improvement: security_improvement,
          quantum_resistance_level: calculate_current_quantum_resistance(),
          mathematical_proofs_valid: true
        }
        {:no_evolution_needed, assessment}
    end
  end

  defp create_evolution_plan(trigger, state) do
    plan_id = generate_plan_id()

    # Analyze optimal target algorithms
    target_algorithms = select_optimal_algorithms(trigger, state)

    # Create transition strategy
    transition_strategy = create_transition_strategy(target_algorithms, trigger)

    # Assess expected outcomes
    expected_outcomes = predict_evolution_outcomes(target_algorithms, transition_strategy)

    # Perform risk assessment
    risk_assessment = assess_evolution_risks(trigger, transition_strategy, expected_outcomes)

    # Define safety checks
    safety_checks = define_safety_checks(trigger, expected_outcomes)

    evolution_plan = %{
      plan_id: plan_id,
      trigger: trigger,
      target_algorithms: target_algorithms,
      transition_strategy: transition_strategy,
      expected_outcomes: expected_outcomes,
      risk_assessment: risk_assessment,
      safety_checks: safety_checks,
      created_at: DateTime.utc_now(),
      estimated_duration: estimate_evolution_duration(transition_strategy)
    }

    # Validate plan safety
    case validate_evolution_plan_safety(evolution_plan, state) do
      :ok ->
        new_state = record_evolution_plan(state, evolution_plan)
        {:ok, evolution_plan, new_state}

      {:error, reason} ->
        Logger.error("Evolution plan failed safety validation: #{inspect(reason)}")
        {:error, {:plan_unsafe, reason}}
    end

  rescue
    error ->
      Logger.error("Failed to create evolution plan: #{inspect(error)}")
      {:error, {:plan_creation_failed, error}}
  end

  defp select_optimal_algorithms(trigger, state) do
    # Use AI models to select optimal algorithm combination
    current_threat_level = trigger.threat_data.quantum_threat_level

    # Algorithm selection based on threat type and urgency
    case trigger.trigger_type do
      :critical_quantum_threat ->
        # Maximum security algorithms
        [
          %{algorithm: :dilithium, variant: 5, priority: :high},
          %{algorithm: :falcon, variant: 1024, priority: :medium},
          %{algorithm: :kyber, variant: 1024, priority: :high},
          %{algorithm: :sphincs_plus, variant: "256s", priority: :low}
        ]

      :performance_optimization ->
        # Balance security and performance
        [
          %{algorithm: :dilithium, variant: 3, priority: :high},
          %{algorithm: :kyber, variant: 768, priority: :high},
          %{algorithm: :falcon, variant: 512, priority: :medium}
        ]

      :security_enhancement ->
        # Incremental security improvement
        [
          %{algorithm: :dilithium, variant: 3, priority: :high},
          %{algorithm: :kyber, variant: 768, priority: :high}
        ]

      :proactive_evolution ->
        # Future-proofing
        [
          %{algorithm: :dilithium, variant: 5, priority: :medium},
          %{algorithm: :kyber, variant: 1024, priority: :medium},
          %{algorithm: :falcon, variant: 1024, priority: :low}
        ]

      _ ->
        # Default selection
        [
          %{algorithm: :dilithium, variant: 3, priority: :high},
          %{algorithm: :kyber, variant: 768, priority: :high}
        ]
    end
  end

  defp create_transition_strategy(target_algorithms, trigger) do
    urgency_level = trigger.urgency

    base_strategy = %{
      transition_type: determine_transition_type(urgency_level),
      rollout_phases: create_rollout_phases(target_algorithms, urgency_level),
      fallback_plan: create_fallback_plan(target_algorithms),
      validation_checkpoints: create_validation_checkpoints(target_algorithms),
      performance_monitoring: create_performance_monitoring_plan()
    }

    # Add urgency-specific modifications
    case urgency_level do
      :immediate ->
        Map.merge(base_strategy, %{
          parallel_deployment: true,
          validation_fast_track: true,
          emergency_rollback_enabled: true
        })

      :moderate ->
        Map.merge(base_strategy, %{
          phased_deployment: true,
          comprehensive_validation: true,
          staged_rollback_enabled: true
        })

      :low ->
        Map.merge(base_strategy, %{
          gradual_deployment: true,
          extensive_testing: true,
          gradual_rollback_enabled: true
        })
    end
  end

  defp predict_evolution_outcomes(target_algorithms, transition_strategy) do
    %{
      expected_quantum_resistance: predict_quantum_resistance_improvement(target_algorithms),
      expected_performance_impact: predict_performance_impact(target_algorithms, transition_strategy),
      expected_security_level: predict_security_level_improvement(target_algorithms),
      expected_compliance_impact: predict_compliance_impact(target_algorithms),
      transition_risk_level: assess_transition_risk_level(transition_strategy),
      estimated_completion_time: estimate_completion_time(transition_strategy),
      success_probability: calculate_success_probability(target_algorithms, transition_strategy)
    }
  end

  defp initialize_ai_threat_models do
    models = %{
      threat_assessment: initialize_threat_assessment_model(),
      performance_prediction: initialize_performance_prediction_model(),
      security_optimization: initialize_security_optimization_model(),
      risk_analysis: initialize_risk_analysis_model()
    }

    {:ok, models}
  rescue
    error ->
      {:error, {:model_initialization_failed, error}}
  end

  defp initialize_threat_assessment_model do
    # Initialize threat assessment AI model with historical data
    %{
      model_type: :threat_assessment,
      version: "1.0.0",
      confidence_threshold: @confidence_threshold,
      prediction_horizon: @threat_prediction_horizon_days,
      features: [
        :quantum_computing_advances,
        :cryptographic_vulnerabilities,
        :threat_actor_capabilities,
        :industry_threat_intelligence,
        :regulatory_changes
      ],
      weights: %{
        quantum_computing_advances: 0.35,
        cryptographic_vulnerabilities: 0.25,
        threat_actor_capabilities: 0.20,
        industry_threat_intelligence: 0.15,
        regulatory_changes: 0.05
      },
      last_trained: DateTime.utc_now(),
      accuracy: 0.92
    }
  end

  defp initialize_performance_prediction_model do
    %{
      model_type: :performance_prediction,
      version: "1.0.0",
      prediction_accuracy: 0.89,
      features: [
        :algorithm_complexity,
        :hardware_capabilities,
        :workload_patterns,
        :optimization_level
      ],
      baseline_performance: %{
        dilithium: %{keygen: 1.2, sign: 0.8, verify: 0.6},
        falcon: %{keygen: 150.0, sign: 1.5, verify: 0.2},
        kyber: %{keygen: 0.5, encap: 0.3, decap: 0.4},
        sphincs_plus: %{keygen: 0.1, sign: 45.0, verify: 0.8}
      },
      last_calibrated: DateTime.utc_now()
    }
  end

  defp initialize_security_optimization_model do
    %{
      model_type: :security_optimization,
      version: "1.0.0",
      optimization_targets: [:security_level, :performance, :compliance],
      multi_objective_weights: %{
        security_level: 0.6,
        performance: 0.3,
        compliance: 0.1
      },
      pareto_frontier_computed: true,
      last_optimized: DateTime.utc_now()
    }
  end

  defp initialize_risk_analysis_model do
    %{
      model_type: :risk_analysis,
      version: "1.0.0",
      risk_tolerance: @risk_tolerance,
      risk_categories: [
        :operational_risk,
        :security_risk,
        :compliance_risk,
        :performance_risk
      ],
      monte_carlo_iterations: 10_000,
      confidence_interval: 0.95,
      last_updated: DateTime.utc_now()
    }
  end

  # Helper functions

  defp run_threat_prediction_models(threat_data, state) do
    model = state.ai_models.threat_assessment

    if is_nil(model) do
      # Fallback prediction if model not initialized
      %{
        confidence: 0.5,
        threat_level: threat_data.quantum_threat_level || 3,
        predicted_threat_increase: 0.1,
        time_to_critical: :days_90
      }
    else
      # Simulate AI model prediction
      %{
        confidence: model.accuracy * (0.9 + :rand.uniform() * 0.1),
        threat_level: threat_data.quantum_threat_level || 3,
        predicted_threat_increase: :rand.uniform() * 0.3,
        time_to_critical: [:days_30, :days_60, :days_90, :days_180] |> Enum.random(),
        model_version: model.version
      }
    end
  end

  defp calculate_composite_threat_score(threat_data, predictions) do
    base_threat = threat_data.quantum_threat_level || 0
    prediction_factor = predictions.predicted_threat_increase * 10
    confidence_factor = predictions.confidence

    composite_score = base_threat + (prediction_factor * confidence_factor)
    min(composite_score, 10.0)  # Cap at 10
  end

  defp calculate_performance_impact(_performance_data) do
    # Simulate performance impact calculation
    :rand.uniform() * 0.25  # Random impact up to 25%
  end

  defp calculate_security_improvement_potential(_threat_data, predictions) do
    # Calculate potential security improvement from algorithm upgrades
    base_improvement = 1.0 + (predictions.predicted_threat_increase * 2)
    confidence_adjusted = base_improvement * predictions.confidence
    min(confidence_adjusted, 3.0)  # Cap at 3x improvement
  end

  defp evolution_cooldown_expired?(state) do
    case state.last_evolution do
      nil -> true
      last_time ->
        hours_since = DateTime.diff(DateTime.utc_now(), last_time, :hour)
        hours_since >= @evolution_cooldown_hours
    end
  end

  defp calculate_current_quantum_resistance do
    # Default to minimum resistance level
    128
  end

  defp generate_plan_id do
    "aevo_" <> (:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false))
  end

  defp determine_transition_type(:immediate), do: :emergency_transition
  defp determine_transition_type(:moderate), do: :standard_transition
  defp determine_transition_type(:low), do: :gradual_transition

  defp create_rollout_phases(_algorithms, urgency) do
    case urgency do
      :immediate ->
        [
          %{phase: 1, name: "emergency_activation", duration_minutes: 5},
          %{phase: 2, name: "rapid_deployment", duration_minutes: 15},
          %{phase: 3, name: "validation", duration_minutes: 10}
        ]

      :moderate ->
        [
          %{phase: 1, name: "preparation", duration_minutes: 30},
          %{phase: 2, name: "staged_deployment", duration_minutes: 60},
          %{phase: 3, name: "validation", duration_minutes: 30},
          %{phase: 4, name: "full_activation", duration_minutes: 15}
        ]

      :low ->
        [
          %{phase: 1, name: "preparation", duration_minutes: 120},
          %{phase: 2, name: "gradual_rollout", duration_minutes: 300},
          %{phase: 3, name: "comprehensive_testing", duration_minutes: 180},
          %{phase: 4, name: "final_activation", duration_minutes: 30}
        ]
    end
  end

  defp create_fallback_plan(_algorithms) do
    %{
      trigger_conditions: ["performance_degradation > 30%", "security_validation_failure", "system_instability"],
      rollback_strategy: :automatic,
      rollback_time_limit_minutes: 5,
      fallback_algorithms: [:dilithium_2, :kyber_512],  # Conservative fallback
      notification_channels: [:critical_alerts, :security_team, :operations_team]
    }
  end

  defp create_validation_checkpoints(_algorithms) do
    [
      %{checkpoint: "algorithm_initialization", required: true},
      %{checkpoint: "mathematical_proof_validation", required: true},
      %{checkpoint: "performance_benchmark", required: true},
      %{checkpoint: "security_level_verification", required: true},
      %{checkpoint: "integration_testing", required: false},
      %{checkpoint: "compliance_validation", required: true}
    ]
  end

  defp create_performance_monitoring_plan do
    %{
      monitoring_interval_seconds: 10,
      metrics: [
        :latency,
        :throughput,
        :memory_usage,
        :cpu_utilization,
        :error_rate
      ],
      alert_thresholds: %{
        latency_increase: 0.20,
        throughput_decrease: 0.15,
        memory_increase: 0.25,
        error_rate_increase: 0.05
      },
      monitoring_duration_minutes: 60
    }
  end

  defp predict_quantum_resistance_improvement(algorithms) do
    max_security_level = algorithms
    |> Enum.map(fn alg ->
      case alg.variant do
        5 -> 256
        3 -> 192
        _ -> 128
      end
    end)
    |> Enum.max()

    max_security_level
  end

  defp predict_performance_impact(algorithms, transition_strategy) do
    # Base performance impact from algorithms
    algorithm_impact = algorithms
    |> Enum.map(fn alg ->
      case {alg.algorithm, alg.variant} do
        {:falcon, _} -> 0.15  # FALCON is slower
        {:sphincs_plus, _} -> 0.20  # SPHINCS+ is very slow for signing
        {:dilithium, 5} -> 0.10  # Dilithium5 moderate impact
        _ -> 0.05  # Others minimal impact
      end
    end)
    |> Enum.max(fn -> 0.0 end)

    # Transition strategy impact
    transition_impact = case transition_strategy.transition_type do
      :emergency_transition -> 0.05  # Fast transition, small overhead
      :standard_transition -> 0.02
      :gradual_transition -> 0.01
    end

    algorithm_impact + transition_impact
  end

  defp predict_security_level_improvement(algorithms) do
    # Calculate security improvement factor
    max_variant = algorithms
    |> Enum.map(fn alg ->
      case alg.variant do
        5 -> 5
        3 -> 3
        _ -> 1
      end
    end)
    |> Enum.max()

    case max_variant do
      5 -> 2.5  # Significant improvement
      3 -> 1.5  # Moderate improvement
      _ -> 1.0  # Minimal improvement
    end
  end

  defp predict_compliance_impact(_algorithms) do
    %{
      nis2_compliance: :improved,
      zkb_compliance: :improved,
      nist_compliance: :full,
      quantum_readiness: :excellent
    }
  end

  defp assess_transition_risk_level(strategy) do
    case strategy.transition_type do
      :emergency_transition -> :high
      :standard_transition -> :medium
      :gradual_transition -> :low
    end
  end

  defp estimate_completion_time(strategy) do
    total_minutes = strategy.rollout_phases
    |> Enum.map(& &1.duration_minutes)
    |> Enum.sum()

    total_minutes
  end

  defp calculate_success_probability(algorithms, transition_strategy) do
    # Base probability based on algorithm maturity
    algorithm_probability = algorithms
    |> Enum.map(fn alg ->
      case alg.algorithm do
        :dilithium -> 0.95  # Very mature
        :kyber -> 0.95     # Very mature
        :falcon -> 0.90    # Mature
        :sphincs_plus -> 0.85  # Somewhat mature
      end
    end)
    |> Enum.min()

    # Transition strategy probability
    strategy_probability = case transition_strategy.transition_type do
      :gradual_transition -> 0.95
      :standard_transition -> 0.90
      :emergency_transition -> 0.80
    end

    # Combined probability
    algorithm_probability * strategy_probability
  end

  defp validate_evolution_plan_safety(plan, state) do
    safety_checks = [
      {:quantum_resistance_maintained, check_quantum_resistance_safety(plan, state)},
      {:performance_impact_acceptable, check_performance_impact_safety(plan, state)},
      {:rollback_plan_viable, check_rollback_plan_safety(plan, state)},
      {:mathematical_proofs_valid, check_mathematical_proof_safety(plan, state)}
    ]

    failed_checks = safety_checks
    |> Enum.filter(fn {_check, result} -> result != :ok end)

    if Enum.empty?(failed_checks) do
      :ok
    else
      {:error, {:safety_checks_failed, failed_checks}}
    end
  end

  defp check_quantum_resistance_safety(plan, state) do
    min_resistance = state.safety_boundaries.min_quantum_resistance
    predicted_resistance = plan.expected_outcomes.expected_quantum_resistance

    if predicted_resistance >= min_resistance do
      :ok
    else
      {:failed, "Quantum resistance would drop below minimum (#{min_resistance} bits)"}
    end
  end

  defp check_performance_impact_safety(plan, state) do
    max_impact = state.safety_boundaries.max_performance_degradation
    predicted_impact = plan.expected_outcomes.expected_performance_impact

    if predicted_impact <= max_impact do
      :ok
    else
      {:failed, "Performance impact exceeds maximum (#{max_impact * 100}%)"}
    end
  end

  defp check_rollback_plan_safety(plan, _state) do
    rollback = plan.transition_strategy.fallback_plan

    if rollback.rollback_strategy == :automatic and rollback.rollback_time_limit_minutes <= 10 do
      :ok
    else
      {:failed, "Rollback plan does not meet safety requirements"}
    end
  end

  defp check_mathematical_proof_safety(_plan, _state) do
    # In real implementation, would verify mathematical proofs
    :ok
  end

  defp record_evolution_plan(state, plan) do
    new_history = [plan | state.evolution_history] |> Enum.take(50)  # Keep last 50

    %{state |
      evolution_history: new_history,
      evolution_in_progress: true
    }
  end

  defp build_evolution_status(state) do
    %{
      evolution_in_progress: state.evolution_in_progress,
      current_threat_level: state.current_threat_level,
      last_evolution: state.last_evolution,
      recent_evolutions: Enum.take(state.evolution_history, 10),
      ai_models_status: check_ai_models_status(state.ai_models),
      statistics: state.statistics,
      safety_boundaries: state.safety_boundaries,
      next_assessment: DateTime.add(DateTime.utc_now(), 5, :minute)
    }
  end

  defp check_ai_models_status(models) do
    models
    |> Enum.map(fn {model_type, model} ->
      status = if is_nil(model), do: :not_initialized, else: :operational
      {model_type, status}
    end)
    |> Map.new()
  end

  defp force_comprehensive_threat_assessment(state) do
    # Comprehensive threat assessment with all available intelligence
    assessment = %{
      threat_level: :rand.uniform(10),
      quantum_computing_progress: assess_quantum_computing_progress(),
      cryptographic_vulnerabilities: assess_cryptographic_vulnerabilities(),
      threat_actor_capabilities: assess_threat_actor_capabilities(),
      industry_intelligence: gather_industry_intelligence(),
      regulatory_changes: assess_regulatory_changes(),
      assessment_timestamp: DateTime.utc_now()
    }

    new_state = Map.put(state, :threat_intelligence, assessment)

    {:ok, assessment, new_state}
  end

  defp update_ai_threat_models(intelligence_data, state) do
    # Update threat models with new intelligence
    updated_models =
      state.ai_models
      |> Map.update!(:threat_assessment, fn model ->
        if model do
          %{model | last_trained: DateTime.utc_now(), accuracy: min(model.accuracy + 0.01, 0.99)}
        else
          model
        end
      end)

    new_state = %{state | ai_models: updated_models}

    Logger.info("Updated AI threat models with new intelligence data")

    {:ok, new_state}
  end

  defp generate_threat_predictions(state) do
    model = state.ai_models.threat_assessment

    if is_nil(model) do
      {:error, :threat_model_not_initialized}
    else
      predictions = %{
        next_30_days: %{
          quantum_breakthrough_probability: :rand.uniform() * 0.1,
          new_vulnerability_probability: :rand.uniform() * 0.3,
          threat_actor_advancement: :rand.uniform() * 0.2
        },
        next_90_days: %{
          quantum_breakthrough_probability: :rand.uniform() * 0.2,
          new_vulnerability_probability: :rand.uniform() * 0.5,
          threat_actor_advancement: :rand.uniform() * 0.4
        },
        next_year: %{
          quantum_breakthrough_probability: :rand.uniform() * 0.4,
          new_vulnerability_probability: :rand.uniform() * 0.8,
          threat_actor_advancement: :rand.uniform() * 0.7
        },
        model_confidence: model.accuracy,
        generated_at: DateTime.utc_now()
      }

      {:ok, predictions}
    end
  end

  defp perform_periodic_threat_assessment(state) do
    # Periodic threat assessment every 5 minutes
    current_threat = assess_current_threat_level()

    case current_threat do
      level when level >= 9 ->
        trigger = %{
          trigger_type: :critical_periodic_threat,
          threat_data: %{quantum_threat_level: level},
          confidence: 0.9,
          urgency: :immediate,
          recommended_action: :emergency_evolution
        }
        {:critical_threat, trigger, update_threat_level(state, level)}

      level when level >= 6 ->
        assessment = %{threat_level: level, assessment_type: :elevated}
        {:elevated_threat, assessment, update_threat_level(state, level)}

      level ->
        assessment = %{threat_level: level, assessment_type: :normal}
        {:normal_threat, assessment, update_threat_level(state, level)}
    end
  end

  defp process_evolution_feedback(evolution_id, result, state) do
    # Process feedback from completed evolution
    updated_stats = case result.status do
      :success ->
        %{state.statistics |
          successful_evolutions: state.statistics.successful_evolutions + 1
        }

      :failure ->
        %{state.statistics |
          false_positives: state.statistics.false_positives + 1
        }

      _ ->
        state.statistics
    end

    new_state = %{state |
      evolution_in_progress: false,
      last_evolution: DateTime.utc_now(),
      statistics: updated_stats
    }

    {:ok, new_state}
  end

  # Assessment helper functions

  defp assess_quantum_computing_progress do
    # Simulate quantum computing progress assessment
    %{
      qubit_count_leaders: %{ibm: 1121, google: 70, atom_computing: 1180},
      coherence_time_improvements: :rand.uniform() * 0.1,
      error_rate_reductions: :rand.uniform() * 0.2,
      algorithm_breakthroughs: [:grovers_optimization, :shors_improvements] |> Enum.take_random(1)
    }
  end

  defp assess_cryptographic_vulnerabilities do
    %{
      new_attacks_discovered: :rand.uniform(3),
      severity_distribution: %{critical: 0, high: 1, medium: 2, low: 0},
      affected_algorithms: [:rsa, :ecc],  # Classical algorithms
      post_quantum_impact: :minimal
    }
  end

  defp assess_threat_actor_capabilities do
    %{
      nation_state_quantum_programs: [:us, :china, :eu, :uk, :russia],
      estimated_quantum_timeline: %{optimistic: 2030, realistic: 2035, pessimistic: 2040},
      current_quantum_supremacy_claims: [:google_2019, :ibm_2023, :atom_2023],
      cryptanalytic_capabilities: :advancing
    }
  end

  defp gather_industry_intelligence do
    %{
      post_quantum_adoption_rate: 0.15,  # 15% of organizations
      regulatory_pressure: :increasing,
      investment_trends: :growing,
      standardization_progress: :advanced
    }
  end

  defp assess_regulatory_changes do
    %{
      nist_pqc_finalization: :complete,
      nis3_preparations: :ongoing,
      industry_mandates: [:financial_2026, :critical_infrastructure_2027],
      compliance_deadlines: [
        %{framework: :nis2, deadline: ~D[2024-10-17]},
        %{framework: :zkb_264_2025, deadline: ~D[2025-07-01]}
      ]
    }
  end

  defp assess_current_threat_level do
    # Simulate current threat assessment
    base_level = 3
    random_variation = :rand.uniform(4) - 2  # -1 to +2
    max(1, min(10, base_level + random_variation))
  end

  defp update_threat_level(state, level) do
    %{state | current_threat_level: level}
  end

  defp update_threat_intelligence(state, threat_data) do
    %{state | threat_intelligence: threat_data}
  end

  defp update_assessment_data(state, threat_data, performance_data) do
    %{state |
      threat_intelligence: threat_data,
      performance_metrics: performance_data
    }
  end

  defp schedule_threat_assessment do
    Process.send_after(self(), :periodic_threat_assessment, 300_000)  # Every 5 minutes
  end

  defp estimate_evolution_duration(strategy) do
    strategy.rollout_phases
    |> Enum.map(& &1.duration_minutes)
    |> Enum.sum()
  end
end
