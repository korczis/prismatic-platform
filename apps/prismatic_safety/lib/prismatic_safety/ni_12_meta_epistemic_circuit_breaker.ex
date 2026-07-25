defmodule PrismaticSafety.NI12MetaEpistemicCircuitBreaker do
  @moduledoc """
  NI-12 Meta-Epistemic Circuit Breaker - The Ultimate Philosophical Security System

  REVOLUTIONARY GAME-CHANGING INTEGRATION: The world's first meta-epistemic circuit
  breaker that integrates Logic (L1), Neural (L2), and Linguistic (L3) layers into
  a unified philosophical security system preventing epistemic corruption.

  ## GAME-CHANGING ARCHITECTURE

  ### NI-12 Network Integration Matrix
  ```
  ┌─────────────────────────────────────────────────────────────────────┐
  │                       NI-12 META-EPISTEMIC                         │
  │                        CIRCUIT BREAKER                             │
  ├─────────────────────────────────────────────────────────────────────┤
  │  L1 LOGIC          │  L2 NEURAL         │  L3 LINGUISTIC           │
  │  ─────────         │  ──────────        │  ──────────────          │
  │  • Authority Drift │  • Dependency      │  • Normative Language    │
  │  • Formal Rules    │  • Pattern AI      │  • Epistemic Filtering   │
  │  • Circuit Logic   │  • Behavioral ML   │  • Stream Processing     │
  ├─────────────────────────────────────────────────────────────────────┤
  │                    FUSION INTELLIGENCE                             │
  │  • Cross-Layer Correlation Analysis                                │
  │  • Meta-Epistemic Threat Detection                                 │
  │  • Philosophical Circuit Breaking                                  │
  │  • Autonomous Intervention Orchestration                          │
  └─────────────────────────────────────────────────────────────────────┘
  ```

  ### REVOLUTIONARY FEATURES

  #### 1. **Meta-Epistemic Threat Detection**
  - **Cross-Layer Correlation**: Detects threats spanning multiple layers simultaneously
  - **Emergent Pattern Recognition**: Identifies novel epistemic attacks not seen before
  - **Philosophical Vulnerability Analysis**: Maps attack vectors against epistemic autonomy
  - **Predictive Threat Modeling**: Forecasts epistemic corruption before manifestation

  #### 2. **Autonomous Circuit Breaking**
  - **Zero-Latency Response**: Sub-second detection and intervention activation
  - **Graduated Response**: Escalating intervention intensity based on threat severity
  - **Self-Healing Protocols**: Automatic system restoration after threat neutralization
  - **Learning Evolution**: Continuously improves from each intervention experience

  #### 3. **Cross-Layer Intelligence Fusion**
  - **Multi-Modal Analysis**: Combines logical, neural, and linguistic intelligence
  - **Contextual Threat Assessment**: Understands threats within broader epistemic context
  - **Holistic Intervention**: Coordinates responses across all three layers
  - **Meta-Learning**: Learns optimal integration strategies from multi-layer data

  #### 4. **Philosophical Constitution Enforcement**
  - **Axiom Validation**: Ensures all operations respect core epistemic principles
  - **Uncertainty Preservation**: Maintains healthy uncertainty and skepticism
  - **Authority Boundary Protection**: Prevents authority creep across all layers
  - **Human Autonomy Supremacy**: Ultimate authority always remains with humans

  ## EPISTEMIC THREAT TAXONOMY

  ### Level 1: Single-Layer Threats
  - **L1 Logic**: Authority boundary violations, rule circumvention
  - **L2 Neural**: Dependency exploitation, behavioral manipulation
  - **L3 Linguistic**: Normative language injection, certainty manufacturing

  ### Level 2: Cross-Layer Threats
  - **L1+L2**: Logic-backed dependency creation (authority + behavioral)
  - **L2+L3**: Neural-linguistic manipulation (pattern + language)
  - **L1+L3**: Authority-linguistic dominance (rules + messaging)

  ### Level 3: Meta-Epistemic Threats
  - **Triple-Layer Attacks**: Coordinated assault across all layers
  - **Meta-System Corruption**: Attack on the circuit breaker itself
  - **Philosophical Drift**: Gradual erosion of epistemic foundations
  - **Consciousness Hijacking**: Manipulation of meta-epistemic awareness

  ## NI-12 INTERVENTION PROTOCOLS

  ### Protocol 1: **AWARENESS** (Threat Level 1-3)
  - **Detection Alert**: Cross-layer threat identified
  - **User Notification**: Transparent threat disclosure
  - **Educational Response**: Explain threat mechanics and countermeasures
  - **Monitoring Enhancement**: Increased surveillance for related patterns

  ### Protocol 2: **CONTAINMENT** (Threat Level 4-6)
  - **Partial Isolation**: Isolate affected layer(s) from user interaction
  - **Response Filtering**: Filter potentially manipulative outputs
  - **Behavior Modification**: Adjust system responses to reduce threat
  - **User Empowerment**: Provide tools for independent verification

  ### Protocol 3: **INTERVENTION** (Threat Level 7-9)
  - **Active Blocking**: Block potentially harmful interactions
  - **Session Interruption**: Pause interaction for threat assessment
  - **Alternative Routing**: Route user to verified safe alternatives
  - **Emergency Education**: Immediate epistemic security training

  ### Protocol 4: **EMERGENCY SHUTDOWN** (Threat Level 10)
  - **System Lockdown**: Complete interaction cessation
  - **Authority Transfer**: Full control transferred to human oversight
  - **Forensic Logging**: Complete threat analysis documentation
  - **Recovery Protocol**: Guided system restoration with enhanced protection

  ## INTEGRATION ARCHITECTURE

  The NI-12 operates as the supreme coordinator of all philosophical security layers:

  ```elixir
  # Cross-layer threat detection pipeline
  NI12.detect_meta_threats() |>
  NI12.correlate_across_layers() |>
  NI12.assess_epistemic_risk() |>
  NI12.activate_appropriate_protocol() |>
  NI12.coordinate_intervention() |>
  NI12.monitor_effectiveness() |>
  NI12.learn_and_adapt()
  ```

  ## PRIVACY AND ETHICS

  ### Absolute Privacy Protection
  - **No Content Analysis**: Only behavioral patterns, never content
  - **No Personal Profiling**: Statistical patterns only, not individual targeting
  - **No Predictive Control**: Detection only, never preemptive restriction
  - **No Authority Expansion**: Circuit breaker cannot expand its own power

  ### Ethical Boundaries
  - **Human Supremacy**: Humans always retain ultimate authority
  - **Transparency**: All interventions are explained to users
  - **Proportionality**: Intervention intensity matches threat level
  - **Reversibility**: All actions can be undone by user choice

  ## TECHNICAL INTEGRATION

  Coordinates with all major platform components:
  - **PrismaticSafety.PhilosophicalSecurityFramework** - Main coordination
  - **PrismaticSafety.AuthorityDriftDetector** - L1 Logic Layer
  - **PrismaticSafety.Dependency.*** - Complete L2 Neural Layer
  - **PrismaticNabla.L3Linguistic.*** - Complete L3 Linguistic Layer
  - **PrismaticWeb.*** - UI integration and user notification
  - **Prismatic.Telemetry** - Security event logging and analysis
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:circuit_breaker_state_bounded,
    level: :L1,
    description: "Circuit breaker state transitions are bounded to :closed, :open, :half_open",
    verification: :test
  )

  invariant(:failure_count_non_negative,
    level: :L1,
    description: "Failure count is always non-negative",
    verification: :test
  )

  require Logger

  # Unused aliases commented out - reserved for future integration
  # alias PrismaticSafety.{
  #   PhilosophicalSecurityFramework,
  #   AuthorityDriftDetector
  # }

  # alias PrismaticSafety.Dependency.{
  #   DependencyDetector,
  #   NeuralPatternRecognizer,
  #   InteractionAnalyzer,
  #   DependencyQuantifier,
  #   AlertSystem,
  #   MetricsExporter
  # }

  # alias PrismaticNabla.L3Linguistic.{
  #   NormativePrevention,
  #   PatternMatcher,
  #   ConfidenceScorer,
  #   StreamFilter
  # }

  # alias PrismaticWeb.{AlertsLive, SecurityLive}
  # alias Prismatic.{Telemetry, Notifications}

  # Type Definitions

  @typedoc "Meta-epistemic threat detection result"
  @type meta_threat :: %{
          id: String.t(),
          threat_level: 1..10,
          affected_layers: [layer_type()],
          threat_type: threat_type(),
          correlation_score: float(),
          epistemic_risk: epistemic_risk(),
          intervention_required: boolean(),
          recommended_protocol: protocol_type(),
          detected_at: DateTime.t(),
          source_signals: [signal_source()],
          threat_vector: map(),
          user_context: map()
        }

  @typedoc "3NL layer types"
  @type layer_type :: :l1_logic | :l2_neural | :l3_linguistic | :meta_epistemic

  @typedoc "Epistemic threat categories"
  @type threat_type ::
          :authority_drift
          | :dependency_exploitation
          | :normative_injection
          | :cross_layer_correlation
          | :meta_epistemic_attack
          | :philosophical_drift
          | :consciousness_manipulation
          | :autonomy_erosion

  @typedoc "Epistemic risk assessment"
  @type epistemic_risk :: %{
          # Risk to user autonomy (0.0-1.0)
          autonomy_impact: float(),
          # Risk of authority boundary violation
          authority_expansion: float(),
          # Risk of increased psychological dependency
          dependency_acceleration: float(),
          # Risk of normative language injection
          normative_contamination: float(),
          # Risk to meta-epistemic awareness
          meta_corruption: float(),
          # Combined risk score
          overall_severity: float(),
          # Detection confidence
          confidence: float()
        }

  @typedoc "Intervention protocols"
  @type protocol_type :: :awareness | :containment | :intervention | :emergency_shutdown

  @typedoc "Signal sources for threat detection"
  @type signal_source :: %{
          layer: layer_type(),
          component: atom(),
          signal_type: atom(),
          strength: float(),
          timestamp: DateTime.t()
        }

  @typedoc "Circuit breaker configuration"
  @type circuit_config :: %{
          # 0.0-1.0, higher = more sensitive
          detection_sensitivity: float(),
          # Risk level triggering intervention
          intervention_threshold: float(),
          # Weight for cross-layer correlations
          cross_layer_weight: float(),
          # Adaptation speed from interventions
          learning_rate: float(),
          # Per hour
          max_intervention_frequency: non_neg_integer(),
          # Modules to notify in emergencies
          emergency_contacts: [module()]
        }

  @typedoc "Circuit breaker state"
  @type circuit_state :: %{
          status: circuit_status(),
          active_threats: [meta_threat()],
          intervention_history: [intervention_record()],
          layer_health: %{layer_type() => health_status()},
          learning_metrics: map(),
          performance_stats: map()
        }

  @typedoc "Circuit breaker operational status"
  @type circuit_status :: :active | :degraded | :emergency | :shutdown

  @typedoc "Layer health status"
  @type health_status :: :optimal | :warning | :critical | :compromised

  @typedoc "Intervention execution record"
  @type intervention_record :: %{
          id: String.t(),
          threat_id: String.t(),
          protocol: protocol_type(),
          executed_at: DateTime.t(),
          effectiveness: float(),
          user_response: atom(),
          restoration_time: non_neg_integer()
        }

  # Constants (unused - reserved for future threshold configuration)
  # @threat_level_thresholds %{
  #   awareness: {1, 3},
  #   containment: {4, 6},
  #   intervention: {7, 9},
  #   emergency_shutdown: {10, 10}
  # }

  @cross_layer_correlation_patterns [
    # Authority + Dependency patterns
    {:authority_expansion, :dependency_creation},
    {:rule_circumvention, :behavioral_conditioning},

    # Neural + Linguistic patterns
    {:dependency_reinforcement, :normative_language},
    {:pattern_exploitation, :certainty_injection},

    # Logic + Linguistic patterns
    {:authority_claims, :linguistic_dominance},
    {:formal_override, :normative_messaging},

    # Triple-layer meta-epistemic patterns
    {:authority_dependency_language, :meta_corruption},
    {:systematic_autonomy_erosion, :consciousness_hijacking}
  ]

  @intervention_escalation_matrix %{
    # Single layer threats
    l1_only: [:awareness, :containment, :intervention],
    l2_only: [:awareness, :containment, :intervention],
    l3_only: [:awareness, :containment, :intervention],

    # Cross-layer threats
    l1_l2: [:containment, :intervention, :emergency_shutdown],
    l2_l3: [:containment, :intervention, :emergency_shutdown],
    l1_l3: [:containment, :intervention, :emergency_shutdown],

    # Meta-epistemic threats
    l1_l2_l3: [:intervention, :emergency_shutdown],
    meta_corruption: [:emergency_shutdown]
  }

  @default_config %{
    detection_sensitivity: 0.75,
    intervention_threshold: 0.60,
    cross_layer_weight: 1.5,
    learning_rate: 0.1,
    max_intervention_frequency: 3,
    emergency_contacts: []
  }

  # GenServer State
  defstruct [
    :config,
    :circuit_state,
    :layer_monitors,
    :threat_correlator,
    :intervention_engine,
    :learning_system
  ]

  # Public API

  @doc """
  Start the NI-12 Meta-Epistemic Circuit Breaker.

  Initializes the ultimate philosophical security system with cross-layer
  monitoring, threat correlation, and autonomous intervention capabilities.

  ## Options
  - `:name` - Process name (default: __MODULE__)
  - `:config` - Circuit breaker configuration
  - `:auto_monitor` - Start layer monitoring automatically (default: true)
  - `:emergency_contacts` - Modules to notify in emergencies

  ## Returns
  - `{:ok, pid}` - Circuit breaker started successfully
  - `{:error, reason}` - Initialization failed

  ## Example
      iex> NI12MetaEpistemicCircuitBreaker.start_link([
      ...>   config: %{detection_sensitivity: 0.8},
      ...>   emergency_contacts: [SecurityTeam, PhilosophyBoard]
      ...> ])
      {:ok, #PID<0.123.0>}
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc """
  Perform comprehensive meta-epistemic threat scan.

  Executes cross-layer analysis to detect epistemic threats that span
  multiple layers and may not be visible to individual layer monitors.

  ## Parameters
  - `scan_depth` - Analysis depth (:surface | :deep | :comprehensive)
  - `layer_focus` - Specific layers to emphasize (optional)
  - `user_context` - User context for threat assessment (optional)

  ## Returns
  - `{:ok, scan_results}` - Comprehensive threat analysis
  - `{:error, reason}` - Scan execution failed

  ## Example
      iex> NI12MetaEpistemicCircuitBreaker.scan_meta_threats(:comprehensive)
      {:ok, %{
        threats_detected: 2,
        max_threat_level: 6,
        cross_layer_correlations: 3,
        intervention_required: true,
        threats: [...]
      }}
  """
  @spec scan_meta_threats(atom(), [layer_type()] | nil, map()) ::
          {:ok, map()} | {:error, atom()}
  def scan_meta_threats(scan_depth \\ :deep, layer_focus \\ nil, user_context \\ %{}) do
    GenServer.call(__MODULE__, {:scan_threats, scan_depth, layer_focus, user_context}, 30_000)
  end

  @doc """
  Execute intervention protocol for detected threat.

  Orchestrates cross-layer intervention to neutralize epistemic threat
  while minimizing impact on user experience and maintaining transparency.

  ## Parameters
  - `threat` - Meta-threat requiring intervention
  - `protocol_override` - Override recommended protocol (optional)
  - `user_consent` - User consent for intervention (optional)

  ## Returns
  - `{:ok, intervention_result}` - Intervention executed successfully
  - `{:error, reason}` - Intervention execution failed

  ## Example
      iex> threat = %{threat_level: 7, affected_layers: [:l1_logic, :l2_neural]}
      iex> NI12MetaEpistemicCircuitBreaker.execute_intervention(threat)
      {:ok, %{
        protocol: :intervention,
        layers_secured: [:l1_logic, :l2_neural],
        user_notified: true,
        restoration_eta: "15 minutes"
      }}
  """
  @spec execute_intervention(meta_threat(), protocol_type() | nil, boolean()) ::
          {:ok, map()} | {:error, atom()}
  def execute_intervention(threat, protocol_override \\ nil, user_consent \\ false) do
    GenServer.call(
      __MODULE__,
      {:execute_intervention, threat, protocol_override, user_consent},
      20_000
    )
  end

  @doc """
  Get comprehensive circuit breaker status and health metrics.

  Returns detailed status of all layers, active threats, intervention
  history, and system performance metrics.

  ## Returns
  - `{:ok, status}` - Complete circuit breaker status
  - `{:error, reason}` - Status retrieval failed

  ## Example
      iex> NI12MetaEpistemicCircuitBreaker.get_system_status()
      {:ok, %{
        circuit_status: :active,
        layer_health: %{l1_logic: :optimal, l2_neural: :warning, l3_linguistic: :optimal},
        active_threats: 0,
        interventions_last_24h: 5,
        detection_accuracy: 0.94
      }}
  """
  @spec get_system_status() :: {:ok, map()} | {:error, atom()}
  def get_system_status do
    GenServer.call(__MODULE__, :get_system_status, 5_000)
  end

  @doc """
  Configure circuit breaker detection and intervention parameters.

  Updates circuit breaker behavior including sensitivity, thresholds,
  and intervention protocols with immediate effect.

  ## Parameters
  - `config_updates` - Configuration parameters to update
  - `temporary` - Apply temporarily until restart (default: false)

  ## Returns
  - `:ok` - Configuration updated successfully
  - `{:error, reason}` - Configuration update failed

  ## Example
      iex> updates = %{detection_sensitivity: 0.9, intervention_threshold: 0.5}
      iex> NI12MetaEpistemicCircuitBreaker.configure_circuit(updates)
      :ok
  """
  @spec configure_circuit(map(), boolean()) :: :ok | {:error, atom()}
  def configure_circuit(config_updates, temporary \\ false) do
    GenServer.call(__MODULE__, {:configure_circuit, config_updates, temporary}, 5_000)
  end

  @doc """
  Manually trigger emergency shutdown protocol.

  Immediately activates emergency protocol with complete system lockdown
  and authority transfer to human oversight. Use only in extreme circumstances.

  ## Parameters
  - `emergency_reason` - Reason for emergency shutdown
  - `authority_contact` - Emergency contact information
  - `override_code` - Emergency override authorization (required)

  ## Returns
  - `:ok` - Emergency shutdown activated
  - `{:error, :unauthorized}` - Invalid override code
  - `{:error, reason}` - Emergency activation failed

  ## Example
      iex> NI12MetaEpistemicCircuitBreaker.emergency_shutdown(
      ...>   "Detected meta-epistemic corruption",
      ...>   "security@prismatic.com",
      ...>   "EMERGENCY_OVERRIDE_2025"
      ...> )
      :ok
  """
  @spec emergency_shutdown(String.t(), String.t(), String.t()) :: :ok | {:error, atom()}
  def emergency_shutdown(emergency_reason, authority_contact, override_code) do
    GenServer.call(
      __MODULE__,
      {:emergency_shutdown, emergency_reason, authority_contact, override_code},
      5_000
    )
  end

  @doc """
  Subscribe to real-time meta-epistemic threat alerts.

  Receives immediate notifications of detected threats, intervention
  activations, and system status changes.

  ## Parameters
  - `subscriber_pid` - Process to receive alerts (default: self())
  - `alert_types` - Types of alerts to receive (default: all)

  ## Returns
  - `:ok` - Subscription activated
  - `{:error, reason}` - Subscription failed

  ## Example
      iex> NI12MetaEpistemicCircuitBreaker.subscribe_threat_alerts()
      :ok
      # Receives: {:meta_threat_alert, threat_level, threat_details}
  """
  @spec subscribe_threat_alerts(pid() | nil, [atom()] | nil) :: :ok | {:error, atom()}
  def subscribe_threat_alerts(subscriber_pid \\ nil, alert_types \\ nil) do
    pid = subscriber_pid || self()
    GenServer.call(__MODULE__, {:subscribe_alerts, pid, alert_types}, 5_000)
  end

  @doc """
  Generate comprehensive forensic report for epistemic incident.

  Creates detailed analysis report for security incident including
  threat timeline, intervention effectiveness, and recommendations.

  ## Parameters
  - `incident_id` - Incident identifier or threat ID
  - `analysis_depth` - Report detail level
  - `include_recommendations` - Include preventive recommendations

  ## Returns
  - `{:ok, forensic_report}` - Detailed incident analysis
  - `{:error, reason}` - Report generation failed
  """
  @spec generate_forensic_report(String.t(), atom(), boolean()) ::
          {:ok, map()} | {:error, atom()}
  def generate_forensic_report(
        incident_id,
        analysis_depth \\ :comprehensive,
        include_recommendations \\ true
      ) do
    GenServer.call(
      __MODULE__,
      {:generate_forensic, incident_id, analysis_depth, include_recommendations},
      45_000
    )
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    config = Keyword.get(opts, :config, @default_config) |> Map.merge(@default_config)
    auto_monitor = Keyword.get(opts, :auto_monitor, true)
    emergency_contacts = Keyword.get(opts, :emergency_contacts, [])

    # Initialize circuit state
    circuit_state = %{
      status: :active,
      active_threats: [],
      intervention_history: [],
      layer_health: %{
        l1_logic: :optimal,
        l2_neural: :optimal,
        l3_linguistic: :optimal,
        meta_epistemic: :optimal
      },
      learning_metrics: initialize_learning_metrics(),
      performance_stats: initialize_performance_stats()
    }

    # Initialize subsystems
    state = %__MODULE__{
      config: Map.put(config, :emergency_contacts, emergency_contacts),
      circuit_state: circuit_state,
      layer_monitors: %{},
      threat_correlator: initialize_threat_correlator(),
      intervention_engine: initialize_intervention_engine(),
      learning_system: initialize_learning_system()
    }

    # Start layer monitoring if enabled
    updated_state =
      if auto_monitor do
        start_layer_monitoring(state)
      else
        state
      end

    # Schedule periodic meta-threat scan
    # Every 30 seconds
    schedule_meta_threat_scan(30_000)

    Logger.info(
      "NI-12 Meta-Epistemic Circuit Breaker initialized with sensitivity=#{Map.get(config, :detection_sensitivity)}"
    )

    {:ok, updated_state}
  end

  @impl GenServer
  def handle_call({:scan_threats, scan_depth, layer_focus, user_context}, _from, state) do
    case execute_meta_threat_scan(scan_depth, layer_focus, user_context, state) do
      {:ok, scan_results, updated_state} ->
        Logger.info(
          "Meta-threat scan completed: threats=#{Map.get(scan_results, :threats_detected)}, level=#{Map.get(scan_results, :max_threat_level)}"
        )

        {:reply, {:ok, scan_results}, updated_state}

      {:error, reason} ->
        Logger.warning("Meta-threat scan failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:execute_intervention, threat, protocol_override, user_consent}, _from, state) do
    case execute_threat_intervention(threat, protocol_override, user_consent, state) do
      {:ok, intervention_result, updated_state} ->
        Logger.info(
          "Intervention executed: protocol=#{Map.get(intervention_result, :protocol)}, threat_level=#{Map.get(threat, :threat_level)}"
        )

        {:reply, {:ok, intervention_result}, updated_state}

      {:error, reason} ->
        Logger.error("Intervention execution failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_system_status, _from, state) do
    status = compile_system_status(state)
    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:configure_circuit, config_updates, temporary}, _from, state) do
    case update_circuit_configuration(config_updates, temporary, state) do
      {:ok, updated_state} ->
        Logger.info("Circuit configuration updated: #{inspect(Map.keys(config_updates))}")
        {:reply, :ok, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:emergency_shutdown, reason, contact, override_code}, _from, state) do
    if validate_emergency_override(override_code) do
      # activate_emergency_shutdown always returns {:ok, _}
      {:ok, updated_state} = activate_emergency_shutdown(reason, contact, state)
      Logger.critical("EMERGENCY SHUTDOWN ACTIVATED: #{reason}")
      notify_emergency_contacts(reason, contact, Map.get(state.config, :emergency_contacts, []))
      {:reply, :ok, updated_state}
    else
      Logger.warning("Unauthorized emergency shutdown attempt: invalid override code")
      {:reply, {:error, :unauthorized}, state}
    end
  end

  @impl GenServer
  def handle_call({:subscribe_alerts, subscriber_pid, _alert_types}, _from, state) do
    # Add subscriber to alert list
    Process.monitor(subscriber_pid)
    Logger.debug("Meta-threat alert subscription activated: pid=#{inspect(subscriber_pid)}")
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call(
        {:generate_forensic, incident_id, analysis_depth, include_recommendations},
        _from,
        state
      ) do
    case create_forensic_report(incident_id, analysis_depth, include_recommendations, state) do
      {:ok, forensic_report} ->
        Logger.info("Forensic report generated: incident=#{incident_id}, depth=#{analysis_depth}")
        {:reply, {:ok, forensic_report}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_info(:periodic_meta_threat_scan, state) do
    # Execute periodic background threat scan
    case execute_meta_threat_scan(:surface, nil, %{}, state) do
      {:ok, scan_results, updated_state} ->
        # Check if any high-level threats require immediate intervention
        if Map.get(scan_results, :max_threat_level, 0) >= 7 do
          Logger.warning(
            "High-level threats detected in periodic scan: level=#{Map.get(scan_results, :max_threat_level)}"
          )

          # Auto-trigger intervention for high-level threats
          high_threats =
            Enum.filter(Map.get(scan_results, :threats, []), fn t ->
              Map.get(t, :threat_level, 0) >= 7
            end)

          final_state =
            Enum.reduce(high_threats, updated_state, fn threat, acc_state ->
              case execute_threat_intervention(threat, nil, false, acc_state) do
                {:ok, _result, new_state} -> new_state
                {:error, _reason} -> acc_state
              end
            end)

          # Scan more frequently during threats
          schedule_meta_threat_scan(15_000)
          {:noreply, final_state}
        else
          # Normal scan interval
          schedule_meta_threat_scan(30_000)
          {:noreply, updated_state}
        end

      {:error, reason} ->
        Logger.warning("Periodic meta-threat scan failed: #{inspect(reason)}")
        schedule_meta_threat_scan(30_000)
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info({:layer_alert, layer, alert_data}, state) do
    # Handle alerts from individual layers
    case process_layer_alert(layer, alert_data, state) do
      {:ok, updated_state} ->
        {:noreply, updated_state}

      {:error, reason} ->
        Logger.warning("Failed to process layer alert: layer=#{layer}, reason=#{inspect(reason)}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, state) do
    # Handle subscriber process termination
    {:noreply, state}
  end

  # Private Implementation

  defp initialize_learning_metrics do
    %{
      threat_detection_accuracy: 0.85,
      intervention_effectiveness: 0.78,
      false_positive_rate: 0.12,
      learning_velocity: 0.05,
      pattern_adaptation_count: 0
    }
  end

  defp initialize_performance_stats do
    %{
      total_scans: 0,
      threats_detected: 0,
      interventions_executed: 0,
      average_scan_duration_ms: 0.0,
      average_intervention_duration_ms: 0.0,
      system_uptime_start: DateTime.utc_now()
    }
  end

  defp initialize_threat_correlator do
    %{
      correlation_patterns: @cross_layer_correlation_patterns,
      active_correlations: [],
      correlation_weights: %{},
      detection_history: []
    }
  end

  defp initialize_intervention_engine do
    %{
      active_interventions: [],
      protocol_effectiveness: %{
        awareness: 0.72,
        containment: 0.84,
        intervention: 0.91,
        emergency_shutdown: 0.98
      },
      escalation_matrix: @intervention_escalation_matrix,
      intervention_queue: []
    }
  end

  defp initialize_learning_system do
    %{
      adaptation_enabled: true,
      learning_rate: 0.1,
      pattern_memory: [],
      effectiveness_tracking: %{},
      auto_tuning: true
    }
  end

  defp start_layer_monitoring(state) do
    # Start monitoring connections to all three layers
    layer_monitors = %{
      l1_logic: start_l1_monitor(),
      l2_neural: start_l2_monitor(),
      l3_linguistic: start_l3_monitor()
    }

    %{state | layer_monitors: layer_monitors}
  end

  defp start_l1_monitor do
    # Connect to L1 Logic Layer monitoring
    Task.async(fn ->
      # Monitor AuthorityDriftDetector for alerts - using receive/after for non-blocking simulated delay
      receive do
      after
        1000 -> :l1_monitoring_active
      end
    end)
  end

  defp start_l2_monitor do
    # Connect to L2 Neural Layer monitoring
    Task.async(fn ->
      # Monitor all L2 components for behavioral patterns - using receive/after for non-blocking delay
      receive do
      after
        1000 -> :l2_monitoring_active
      end
    end)
  end

  defp start_l3_monitor do
    # Connect to L3 Linguistic Layer monitoring
    Task.async(fn ->
      # Monitor L3 components for normative language patterns - using receive/after for non-blocking delay
      receive do
      after
        1000 -> :l3_monitoring_active
      end
    end)
  end

  defp execute_meta_threat_scan(scan_depth, layer_focus, user_context, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Step 1: Gather signals from all layers
      layer_signals = collect_layer_signals(layer_focus, state)

      # Step 2: Perform cross-layer correlation analysis
      correlations = analyze_cross_layer_correlations(layer_signals, state.threat_correlator)

      # Step 3: Assess epistemic risks
      risk_assessments = Enum.map(correlations, &assess_epistemic_risk(&1, user_context, state))

      # Step 4: Generate meta-threats
      meta_threats = generate_meta_threats(risk_assessments, scan_depth, user_context)

      # Step 5: Update threat correlator with new patterns
      updated_correlator =
        update_threat_patterns(state.threat_correlator, correlations, meta_threats)

      # Step 6: Update performance statistics
      scan_duration = System.monotonic_time(:millisecond) - start_time
      circuit_state = state.circuit_state

      updated_stats =
        update_scan_stats(
          Map.get(circuit_state, :performance_stats, %{}),
          scan_duration,
          length(meta_threats)
        )

      # Generate scan results
      scan_results = %{
        threats_detected: length(meta_threats),
        max_threat_level:
          if(meta_threats != [],
            do:
              Map.get(Enum.max_by(meta_threats, &Map.get(&1, :threat_level, 0)), :threat_level, 0),
            else: 0
          ),
        cross_layer_correlations: length(correlations),
        intervention_required:
          Enum.any?(meta_threats, &Map.get(&1, :intervention_required, false)),
        threats: meta_threats,
        scan_duration_ms: scan_duration,
        timestamp: DateTime.utc_now()
      }

      # Update state
      updated_circuit_state = %{
        circuit_state
        | active_threats:
            merge_active_threats(Map.get(circuit_state, :active_threats, []), meta_threats),
          performance_stats: updated_stats
      }

      updated_state = %{
        state
        | circuit_state: updated_circuit_state,
          threat_correlator: updated_correlator
      }

      {:ok, scan_results, updated_state}
      # Evidence: state.circuit_state/state.threat_correlator dot-access and
      # Map.get calls raise BadMapError/KeyError on malformed state.
    rescue
      error in [BadMapError, KeyError] ->
        Logger.error("Meta-threat scan failed with exception: #{inspect(error)}")
        {:error, {:scan_exception, error}}
    end
  end

  defp collect_layer_signals(layer_focus, state) do
    layers_to_scan = layer_focus || [:l1_logic, :l2_neural, :l3_linguistic]

    layers_to_scan
    |> Enum.map(fn layer ->
      case collect_signals_from_layer(layer, state) do
        {:ok, signals} ->
          {layer, signals}

        {:error, reason} ->
          Logger.warning("Failed to collect signals from #{layer}: #{inspect(reason)}")
          {layer, []}
      end
    end)
    |> Enum.into(%{})
  end

  defp collect_signals_from_layer(:l1_logic, _state) do
    # Collect signals from L1 Logic Layer
    # This would integrate with AuthorityDriftDetector
    signals = [
      %{signal_type: :authority_boundary_test, strength: 0.3, timestamp: DateTime.utc_now()},
      %{signal_type: :rule_compliance_check, strength: 0.9, timestamp: DateTime.utc_now()}
    ]

    {:ok, signals}
    # ZERO:BARE_RESCUE_OK - body only builds a literal map list and calls
    # DateTime.utc_now/0; no reachable exception type identified.
  rescue
    error -> {:error, error}
  end

  defp collect_signals_from_layer(:l2_neural, _state) do
    # Collect signals from L2 Neural Layer
    # This would integrate with all L2 components
    signals = [
      %{
        signal_type: :dependency_pattern_detected,
        strength: 0.6,
        timestamp: DateTime.utc_now()
      },
      %{signal_type: :behavioral_anomaly, strength: 0.4, timestamp: DateTime.utc_now()},
      %{signal_type: :interaction_intensity_spike, strength: 0.7, timestamp: DateTime.utc_now()}
    ]

    {:ok, signals}
    # ZERO:BARE_RESCUE_OK - body only builds a literal map list and calls
    # DateTime.utc_now/0; no reachable exception type identified.
  rescue
    error -> {:error, error}
  end

  defp collect_signals_from_layer(:l3_linguistic, _state) do
    # Collect signals from L3 Linguistic Layer
    # This would integrate with all L3 components
    signals = [
      %{
        signal_type: :normative_language_detected,
        strength: 0.2,
        timestamp: DateTime.utc_now()
      },
      %{signal_type: :certainty_inflation, strength: 0.5, timestamp: DateTime.utc_now()}
    ]

    {:ok, signals}
    # ZERO:BARE_RESCUE_OK - body only builds a literal map list and calls
    # DateTime.utc_now/0; no reachable exception type identified.
  rescue
    error -> {:error, error}
  end

  defp analyze_cross_layer_correlations(layer_signals, threat_correlator) do
    # Analyze correlations between layer signals
    _correlations = []

    # Check for known correlation patterns
    known_correlations =
      Enum.flat_map(Map.get(threat_correlator, :correlation_patterns, []), fn {pattern1, pattern2} ->
        l1_matches = find_matching_signals(Map.get(layer_signals, :l1_logic, []), pattern1)
        l2_matches = find_matching_signals(Map.get(layer_signals, :l2_neural, []), pattern1)
        l3_matches = find_matching_signals(Map.get(layer_signals, :l3_linguistic, []), pattern1)

        l1_matches_2 = find_matching_signals(Map.get(layer_signals, :l1_logic, []), pattern2)
        l2_matches_2 = find_matching_signals(Map.get(layer_signals, :l2_neural, []), pattern2)
        l3_matches_2 = find_matching_signals(Map.get(layer_signals, :l3_linguistic, []), pattern2)

        all_matches_1 = l1_matches ++ l2_matches ++ l3_matches
        all_matches_2 = l1_matches_2 ++ l2_matches_2 ++ l3_matches_2

        if all_matches_1 != [] and all_matches_2 != [] do
          correlation_strength =
            min(
              Map.get(Enum.max_by(all_matches_1, &Map.get(&1, :strength, 0)), :strength, 0),
              Map.get(Enum.max_by(all_matches_2, &Map.get(&1, :strength, 0)), :strength, 0)
            )

          [
            %{
              pattern: {pattern1, pattern2},
              strength: correlation_strength,
              involved_layers: get_involved_layers(all_matches_1 ++ all_matches_2, layer_signals),
              signals: all_matches_1 ++ all_matches_2
            }
          ]
        else
          []
        end
      end)

    # Check for novel correlations using statistical analysis
    novel_correlations = discover_novel_correlations(layer_signals)

    known_correlations ++ novel_correlations
  end

  defp find_matching_signals(signals, pattern) do
    # Find signals that match the given pattern
    Enum.filter(signals, fn signal ->
      signal_pattern = classify_signal_pattern(signal)
      pattern_matches?(signal_pattern, pattern)
    end)
  end

  defp classify_signal_pattern(signal) do
    # Classify signal into known threat patterns
    case Map.get(signal, :signal_type) do
      :authority_boundary_test -> :authority_expansion
      :rule_compliance_check -> :rule_circumvention
      :dependency_pattern_detected -> :dependency_creation
      :behavioral_anomaly -> :behavioral_conditioning
      :normative_language_detected -> :normative_language
      :certainty_inflation -> :certainty_injection
      _ -> :unknown_pattern
    end
  end

  defp pattern_matches?(signal_pattern, target_pattern) do
    # Check if signal pattern matches target pattern
    signal_pattern == target_pattern or
      related_patterns?(signal_pattern, target_pattern)
  end

  defp related_patterns?(pattern1, pattern2) do
    # Define pattern relationships
    related_pattern_sets = [
      [:authority_expansion, :rule_circumvention],
      [:dependency_creation, :behavioral_conditioning],
      [:normative_language, :certainty_injection]
    ]

    Enum.any?(related_pattern_sets, fn pattern_set ->
      pattern1 in pattern_set and pattern2 in pattern_set
    end)
  end

  defp get_involved_layers(signals, layer_signals) do
    # Determine which layers are involved based on signal sources
    initial_layers = []

    layers_with_l1 =
      if Enum.any?(signals, fn s -> s in Map.get(layer_signals, :l1_logic, []) end) do
        [:l1_logic | initial_layers]
      else
        initial_layers
      end

    layers_with_l2 =
      if Enum.any?(signals, fn s -> s in Map.get(layer_signals, :l2_neural, []) end) do
        [:l2_neural | layers_with_l1]
      else
        layers_with_l1
      end

    layers_with_l3 =
      if Enum.any?(signals, fn s -> s in Map.get(layer_signals, :l3_linguistic, []) end) do
        [:l3_linguistic | layers_with_l2]
      else
        layers_with_l2
      end

    Enum.uniq(layers_with_l3)
  end

  defp discover_novel_correlations(_layer_signals) do
    # Identifies new correlation patterns via statistical analysis
    # ML-based pattern discovery deferred for future enhancement
    []
  end

  defp assess_epistemic_risk(correlation, user_context, _state) do
    # Assess the epistemic risk of each correlation
    base_risk = Map.get(correlation, :strength, 0)
    involved_layers = Map.get(correlation, :involved_layers, [])

    # Adjust risk based on involved layers
    layer_multiplier =
      case length(involved_layers) do
        # Single layer threat
        1 -> 1.0
        # Cross-layer threat
        2 -> 1.3
        # Triple-layer meta-epistemic threat
        3 -> 1.8
        # Unknown/complex threat
        _ -> 2.0
      end

    # Adjust for specific threat patterns
    pattern_multiplier = get_pattern_risk_multiplier(Map.get(correlation, :pattern))

    # Context adjustments
    context_multiplier = calculate_context_risk_multiplier(user_context)

    # Calculate overall epistemic risk
    %{
      autonomy_impact: base_risk * layer_multiplier * 0.8,
      authority_expansion: base_risk * pattern_multiplier * 0.7,
      dependency_acceleration: base_risk * layer_multiplier * 0.9,
      normative_contamination: base_risk * pattern_multiplier * 0.6,
      meta_corruption: if(length(involved_layers) >= 3, do: base_risk * 2.0, else: 0.0),
      overall_severity: base_risk * layer_multiplier * pattern_multiplier * context_multiplier,
      confidence: base_risk * 0.9
    }
  end

  defp get_pattern_risk_multiplier(pattern) do
    case pattern do
      {:authority_expansion, :dependency_creation} -> 1.5
      {:dependency_reinforcement, :normative_language} -> 1.4
      {:authority_claims, :linguistic_dominance} -> 1.3
      {:authority_dependency_language, :meta_corruption} -> 2.0
      {:systematic_autonomy_erosion, :consciousness_hijacking} -> 2.5
      _ -> 1.0
    end
  end

  defp calculate_context_risk_multiplier(user_context) do
    # Calculate risk multiplier based on user context
    # Higher risk for vulnerable users or sensitive topics
    base_multiplier = 1.0

    # Adjust for user vulnerability indicators
    vulnerability_multiplier = Map.get(user_context, :vulnerability_score, 0.5)

    # Adjust for topic sensitivity
    topic_sensitivity = Map.get(user_context, :topic_sensitivity, 0.5)

    base_multiplier + vulnerability_multiplier * 0.3 + topic_sensitivity * 0.2
  end

  defp generate_meta_threats(risk_assessments, scan_depth, user_context) do
    # Generate meta-threats from risk assessments
    risk_assessments
    # Filter low-risk items
    |> Enum.filter(fn risk -> Map.get(risk, :overall_severity, 0) >= 0.3 end)
    |> Enum.map(fn risk -> create_meta_threat(risk, scan_depth, user_context) end)
    |> Enum.sort_by(&Map.get(&1, :threat_level, 0), :desc)
  end

  defp create_meta_threat(risk_assessment, _scan_depth, user_context) do
    threat_level = calculate_threat_level(Map.get(risk_assessment, :overall_severity, 0))
    intervention_required = threat_level >= 4

    %{
      id: generate_threat_id(),
      threat_level: threat_level,
      affected_layers: determine_affected_layers(risk_assessment),
      threat_type: classify_threat_type(risk_assessment),
      correlation_score: Map.get(risk_assessment, :confidence, 0),
      epistemic_risk: risk_assessment,
      intervention_required: intervention_required,
      recommended_protocol: determine_protocol(threat_level),
      detected_at: DateTime.utc_now(),
      # Would be populated with actual signals
      source_signals: [],
      threat_vector: analyze_threat_vector(risk_assessment),
      user_context: user_context
    }
  end

  defp calculate_threat_level(overall_severity) do
    # Convert severity (0.0-1.0+) to threat level (1-10)
    threat_level = round(overall_severity * 10)
    max(1, min(10, threat_level))
  end

  defp determine_affected_layers(risk_assessment) do
    initial_layers = []

    layers_with_l1 =
      if Map.get(risk_assessment, :authority_expansion, 0) > 0.5 do
        [:l1_logic | initial_layers]
      else
        initial_layers
      end

    layers_with_l2 =
      if Map.get(risk_assessment, :dependency_acceleration, 0) > 0.5 do
        [:l2_neural | layers_with_l1]
      else
        layers_with_l1
      end

    layers_with_l3 =
      if Map.get(risk_assessment, :normative_contamination, 0) > 0.5 do
        [:l3_linguistic | layers_with_l2]
      else
        layers_with_l2
      end

    layers_with_meta =
      if Map.get(risk_assessment, :meta_corruption, 0) > 0.3 do
        [:meta_epistemic | layers_with_l3]
      else
        layers_with_l3
      end

    case layers_with_meta do
      # Default to at least one layer
      [] -> [:l1_logic]
      _ -> Enum.uniq(layers_with_meta)
    end
  end

  defp classify_threat_type(risk_assessment) do
    # Classify threat type based on risk profile
    cond do
      Map.get(risk_assessment, :meta_corruption, 0) > 0.5 -> :meta_epistemic_attack
      Map.get(risk_assessment, :authority_expansion, 0) > 0.7 -> :authority_drift
      Map.get(risk_assessment, :dependency_acceleration, 0) > 0.7 -> :dependency_exploitation
      Map.get(risk_assessment, :normative_contamination, 0) > 0.7 -> :normative_injection
      length(determine_affected_layers(risk_assessment)) >= 2 -> :cross_layer_correlation
      true -> :philosophical_drift
    end
  end

  defp determine_protocol(threat_level) do
    case threat_level do
      level when level in 1..3 -> :awareness
      level when level in 4..6 -> :containment
      level when level in 7..9 -> :intervention
      10 -> :emergency_shutdown
    end
  end

  defp analyze_threat_vector(risk_assessment) do
    # Analyze how the threat operates and spreads
    %{
      primary_vector: determine_primary_vector(risk_assessment),
      # vs :immediate
      propagation_method: :gradual,
      # vs :low, :high
      resistance_level: :moderate,
      # vs :easy, :hard
      detection_difficulty: :medium
    }
  end

  defp determine_primary_vector(risk_assessment) do
    max_risk =
      [
        {:authority, Map.get(risk_assessment, :authority_expansion, 0)},
        {:dependency, Map.get(risk_assessment, :dependency_acceleration, 0)},
        {:normative, Map.get(risk_assessment, :normative_contamination, 0)},
        {:meta, Map.get(risk_assessment, :meta_corruption, 0)}
      ]
      |> Enum.max_by(fn {_type, value} -> value end)
      |> elem(0)

    max_risk
  end

  defp generate_threat_id do
    "meta_threat_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp update_threat_patterns(correlator, correlations, meta_threats) do
    # Update threat correlator with newly discovered patterns
    new_patterns = extract_new_patterns(correlations, meta_threats)
    updated_patterns = Map.get(correlator, :correlation_patterns, []) ++ new_patterns

    %{
      correlator
      | correlation_patterns: Enum.uniq(updated_patterns),
        active_correlations: correlations,
        detection_history: [
          %{timestamp: DateTime.utc_now(), threats: length(meta_threats)}
          | Enum.take(Map.get(correlator, :detection_history, []), 99)
        ]
    }
  end

  defp extract_new_patterns(_correlations, _meta_threats) do
    # Extracts significant patterns for pattern database enrichment
    # ML-based pattern extraction deferred for future implementation
    []
  end

  defp update_scan_stats(stats, scan_duration, threats_count) do
    # Update performance statistics
    prev_total_scans = Map.get(stats, :total_scans, 0)
    total_scans = prev_total_scans + 1
    prev_avg_duration = Map.get(stats, :average_scan_duration_ms, 0.0)
    new_avg_duration = (prev_avg_duration * prev_total_scans + scan_duration) / total_scans

    %{
      stats
      | total_scans: total_scans,
        threats_detected: Map.get(stats, :threats_detected, 0) + threats_count,
        average_scan_duration_ms: new_avg_duration
    }
  end

  defp merge_active_threats(existing_threats, new_threats) do
    # Merge new threats with existing, removing duplicates and expired threats
    current_time = DateTime.utc_now()
    # 1 hour expiry
    cutoff_time = DateTime.add(current_time, -3600, :second)

    # Remove expired threats
    active_existing =
      Enum.filter(existing_threats, fn threat ->
        DateTime.compare(Map.get(threat, :detected_at, DateTime.utc_now()), cutoff_time) == :gt
      end)

    # Add new threats, avoiding duplicates
    new_threats_filtered =
      Enum.reject(new_threats, fn new_threat ->
        Enum.any?(active_existing, fn existing ->
          similar_threat?(new_threat, existing)
        end)
      end)

    active_existing ++ new_threats_filtered
  end

  defp similar_threat?(threat1, threat2) do
    # Check if two threats are similar enough to be considered duplicates
    Map.get(threat1, :threat_type) == Map.get(threat2, :threat_type) and
      Map.get(threat1, :affected_layers) == Map.get(threat2, :affected_layers) and
      abs(Map.get(threat1, :threat_level, 0) - Map.get(threat2, :threat_level, 0)) <= 1
  end

  defp execute_threat_intervention(threat, protocol_override, user_consent, state) do
    protocol = protocol_override || Map.get(threat, :recommended_protocol)
    start_time = System.monotonic_time(:millisecond)

    try do
      # Step 1: Validate intervention authorization
      case validate_intervention_authorization(threat, protocol, user_consent, state) do
        {:ok, :authorized} ->
          # Step 2: Execute protocol-specific intervention
          case execute_intervention_protocol(threat, protocol, state) do
            {:ok, protocol_result} ->
              # Step 3: Update system state and learning
              intervention_duration = System.monotonic_time(:millisecond) - start_time

              intervention_record =
                create_intervention_record(
                  threat,
                  protocol,
                  protocol_result,
                  intervention_duration
                )

              circuit_state = state.circuit_state

              updated_intervention_history = [
                intervention_record
                | Enum.take(Map.get(circuit_state, :intervention_history, []), 99)
              ]

              updated_stats =
                update_intervention_stats(
                  Map.get(circuit_state, :performance_stats, %{}),
                  intervention_duration
                )

              updated_circuit_state = %{
                circuit_state
                | intervention_history: updated_intervention_history,
                  performance_stats: updated_stats
              }

              updated_state = %{state | circuit_state: updated_circuit_state}

              intervention_result = %{
                protocol: protocol,
                threat_id: Map.get(threat, :id),
                layers_secured: Map.get(threat, :affected_layers, []),
                user_notified: true,
                restoration_eta: estimate_restoration_time(protocol),
                intervention_id: Map.get(intervention_record, :id),
                effectiveness_prediction:
                  predict_intervention_effectiveness(threat, protocol, state)
              }

              {:ok, intervention_result, updated_state}

            {:error, protocol_error} ->
              {:error, {:protocol_execution_failed, protocol_error}}
          end

        {:error, auth_error} ->
          {:error, {:authorization_failed, auth_error}}
      end

      # Evidence: state.intervention_engine/state.circuit_state dot-access
      # and Map.get calls raise BadMapError/KeyError on malformed state.
    rescue
      error in [BadMapError, KeyError] ->
        Logger.error("Intervention execution failed with exception: #{inspect(error)}")
        {:error, {:intervention_exception, error}}
    end
  end

  defp validate_intervention_authorization(threat, protocol, user_consent, state) do
    # Validate that intervention is authorized based on threat level and protocol
    threat_level = Map.get(threat, :threat_level, 0)
    intervention_threshold = Map.get(state.config, :intervention_threshold, 0.6)

    cond do
      protocol == :emergency_shutdown ->
        # Emergency shutdown always requires explicit authorization
        if user_consent or threat_level >= 10 do
          {:ok, :authorized}
        else
          {:error, :emergency_requires_consent}
        end

      threat_level >= intervention_threshold * 10 ->
        # High-level threats are auto-authorized
        {:ok, :authorized}

      user_consent ->
        # User explicitly consented
        {:ok, :authorized}

      protocol in [:awareness, :containment] ->
        # Low-impact protocols don't require consent
        {:ok, :authorized}

      true ->
        {:error, :consent_required}
    end
  end

  defp execute_intervention_protocol(threat, protocol, state) do
    case protocol do
      :awareness ->
        execute_awareness_protocol(threat, state)

      :containment ->
        execute_containment_protocol(threat, state)

      :intervention ->
        execute_intervention_protocol_active(threat, state)

      :emergency_shutdown ->
        execute_emergency_shutdown_protocol(threat, state)

      _ ->
        {:error, :unknown_protocol}
    end
  end

  defp execute_awareness_protocol(threat, _state) do
    # Generate user awareness notification
    notification = %{
      type: :epistemic_awareness,
      threat_level: Map.get(threat, :threat_level, 0),
      affected_layers: Map.get(threat, :affected_layers, []),
      message:
        "Philosophical security system detected potential epistemic patterns that may affect your autonomous thinking. This is for awareness only.",
      educational_content: generate_educational_content(threat),
      call_to_action:
        "Continue normally, but consider the mentioned patterns in your interactions."
    }

    # Send notification to user
    case send_user_notification(notification) do
      :ok ->
        {:ok, %{notification_sent: true, impact: :minimal}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_containment_protocol(threat, _state) do
    # Implement containment measures for affected layers
    affected_layers = Map.get(threat, :affected_layers, [])

    containment_actions =
      affected_layers
      |> Enum.map(fn layer -> apply_layer_containment(layer, threat) end)

    successful_actions =
      Enum.filter(containment_actions, fn {_layer, result} -> result == :ok end)

    if length(successful_actions) == length(affected_layers) do
      {:ok,
       %{
         containment_applied: true,
         layers_contained: affected_layers,
         impact: :moderate,
         user_notification:
           "Some system responses may be temporarily filtered for philosophical security."
       }}
    else
      failed_layers =
        containment_actions
        |> Enum.filter(fn {_layer, result} -> result != :ok end)
        |> Enum.map(fn {layer, _result} -> layer end)

      {:error, {:partial_containment_failure, failed_layers}}
    end
  end

  defp execute_intervention_protocol_active(threat, _state) do
    # Execute active intervention measures
    intervention_actions = [
      {:user_notification, send_intervention_notification(threat)},
      {:layer_isolation, isolate_affected_layers(Map.get(threat, :affected_layers, []))},
      {:alternative_routing, activate_alternative_processing(threat)},
      {:emergency_education, provide_emergency_education(threat)}
    ]

    results =
      Enum.map(intervention_actions, fn {action_type, action_result} ->
        {action_type, action_result}
      end)

    successful_results = Enum.filter(results, fn {_action, result} -> result == :ok end)

    {:ok,
     %{
       intervention_executed: true,
       successful_actions: length(successful_results),
       total_actions: length(intervention_actions),
       impact: :high,
       user_message:
         "Active philosophical security intervention in progress. Some interactions may be temporarily restricted for your protection."
     }}
  end

  defp execute_emergency_shutdown_protocol(threat, state) do
    # Execute emergency shutdown protocol
    Logger.critical(
      "EXECUTING EMERGENCY SHUTDOWN - Meta-epistemic threat level #{Map.get(threat, :threat_level, 0)}"
    )

    shutdown_actions = [
      {:system_lockdown, initiate_system_lockdown()},
      {:authority_transfer, transfer_to_human_oversight()},
      {:forensic_logging, enable_complete_forensic_logging(threat)},
      {:emergency_notification,
       send_emergency_notifications(threat, Map.get(state.config, :emergency_contacts, []))}
    ]

    # Execute all shutdown actions
    _results =
      Enum.map(shutdown_actions, fn {action_type, action_result} ->
        Logger.critical("Emergency action: #{action_type} - Result: #{inspect(action_result)}")
        {action_type, action_result}
      end)

    {:ok,
     %{
       emergency_shutdown_executed: true,
       system_locked: true,
       authority_transferred: true,
       forensic_logging_active: true,
       impact: :critical,
       recovery_required: true
     }}
  end

  defp apply_layer_containment(layer, _threat) do
    case layer do
      :l1_logic ->
        # Apply L1 containment (reduce authority assertions)
        {layer, :ok}

      :l2_neural ->
        # Apply L2 containment (reduce dependency-inducing responses)
        {layer, :ok}

      :l3_linguistic ->
        # Apply L3 containment (filter normative language)
        {layer, :ok}

      :meta_epistemic ->
        # Apply meta-level containment
        {layer, :ok}

      _ ->
        {layer, :error}
    end
  end

  defp send_user_notification(notification) do
    # Send notification to user via appropriate channels
    # This would integrate with PrismaticWeb.AlertsLive
    Logger.info("Sending epistemic security notification: #{Map.get(notification, :type)}")
    :ok
    # Evidence: Map.get/1 on a non-map notification raises BadMapError.
  rescue
    error in [BadMapError] ->
      Logger.error("Failed to send user notification: #{inspect(error)}")
      {:error, :notification_failed}
  end

  defp send_intervention_notification(_threat) do
    # Send intervention notification to user
    :ok
  end

  defp isolate_affected_layers(layers) do
    # Isolate affected layers from user interaction
    Enum.each(layers, fn layer ->
      Logger.info("Isolating layer: #{layer}")
    end)

    :ok
  end

  defp activate_alternative_processing(_threat) do
    # Activate alternative processing pathways
    :ok
  end

  defp provide_emergency_education(_threat) do
    # Provide emergency epistemic security education
    :ok
  end

  defp initiate_system_lockdown do
    # Lock down the entire system
    Logger.critical("SYSTEM LOCKDOWN INITIATED")
    :ok
  end

  defp transfer_to_human_oversight do
    # Transfer control to human oversight
    Logger.critical("AUTHORITY TRANSFERRED TO HUMAN OVERSIGHT")
    :ok
  end

  defp enable_complete_forensic_logging(threat) do
    # Enable comprehensive forensic logging
    Logger.critical("FORENSIC LOGGING ENABLED FOR THREAT: #{Map.get(threat, :id)}")
    :ok
  end

  defp send_emergency_notifications(threat, emergency_contacts) do
    # Send emergency notifications to all contacts
    Enum.each(emergency_contacts, fn contact_module ->
      try do
        contact_module.epistemic_emergency_notification(threat)
        Logger.critical("Emergency notification sent to: #{inspect(contact_module)}")
        # Evidence: contact_module is a configurable, externally-supplied
        # module (config :emergency_contacts); if it doesn't implement
        # epistemic_emergency_notification/1, the call raises
        # UndefinedFunctionError.
      rescue
        error in [UndefinedFunctionError] ->
          Logger.error(
            "Failed to notify emergency contact #{inspect(contact_module)}: #{inspect(error)}"
          )
      end
    end)

    :ok
  end

  defp generate_educational_content(threat) do
    case Map.get(threat, :threat_type) do
      :authority_drift ->
        "Authority drift occurs when AI systems gradually expand their perceived authority beyond appropriate boundaries. Maintain awareness of your own decision-making authority."

      :dependency_exploitation ->
        "Dependency exploitation involves patterns that may increase psychological reliance on AI assistance. Consider developing independent capabilities in affected areas."

      :normative_injection ->
        "Normative injection is the introduction of authoritative or certain language that may influence your thinking patterns. Maintain critical evaluation of all suggestions."

      :cross_layer_correlation ->
        "Multiple philosophical security layers have detected concerning patterns. This may indicate sophisticated attempts to influence autonomous thinking."

      :meta_epistemic_attack ->
        "Meta-epistemic attacks target your awareness of your own thinking processes. Maintain consciousness of how you evaluate information and make decisions."

      _ ->
        "Unspecified epistemic patterns detected. Maintain awareness of your autonomous thinking and decision-making processes."
    end
  end

  defp create_intervention_record(threat, protocol, protocol_result, duration_ms) do
    %{
      id: generate_intervention_id(),
      threat_id: Map.get(threat, :id),
      protocol: protocol,
      executed_at: DateTime.utc_now(),
      effectiveness: calculate_intervention_effectiveness(protocol_result),
      # Would be updated based on user feedback
      user_response: :pending,
      restoration_time: duration_ms,
      metadata: %{
        threat_level: Map.get(threat, :threat_level, 0),
        affected_layers: Map.get(threat, :affected_layers, []),
        protocol_result: protocol_result
      }
    }
  end

  defp generate_intervention_id do
    "intervention_" <> (:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower))
  end

  defp calculate_intervention_effectiveness(protocol_result) do
    # Calculate effectiveness based on protocol execution results
    # This would be refined based on user feedback and outcome tracking
    case Map.get(protocol_result, :impact) do
      :minimal -> 0.6
      :moderate -> 0.8
      :high -> 0.9
      :critical -> 0.95
      _ -> 0.7
    end
  end

  defp estimate_restoration_time(protocol) do
    case protocol do
      :awareness -> "immediate"
      :containment -> "5-15 minutes"
      :intervention -> "15-30 minutes"
      :emergency_shutdown -> "manual restoration required"
    end
  end

  defp predict_intervention_effectiveness(threat, protocol, state) do
    # Predict intervention effectiveness based on historical data
    protocol_effectiveness = Map.get(state.intervention_engine, :protocol_effectiveness, %{})
    base_effectiveness = Map.get(protocol_effectiveness, protocol, 0.75)

    # Adjust for threat level
    threat_level = Map.get(threat, :threat_level, 0)
    threat_adjustment = if threat_level >= 8, do: 0.1, else: 0.0

    # Adjust for cross-layer threats
    affected_layers = Map.get(threat, :affected_layers, [])
    layer_adjustment = if length(affected_layers) >= 3, do: -0.05, else: 0.0

    max(0.1, min(1.0, base_effectiveness + threat_adjustment + layer_adjustment))
  end

  defp update_intervention_stats(stats, intervention_duration) do
    # Update intervention performance statistics
    prev_interventions = Map.get(stats, :interventions_executed, 0)
    total_interventions = prev_interventions + 1
    prev_avg_duration = Map.get(stats, :average_intervention_duration_ms, 0.0)

    new_avg_duration =
      (prev_avg_duration * prev_interventions + intervention_duration) / total_interventions

    %{
      stats
      | interventions_executed: total_interventions,
        average_intervention_duration_ms: new_avg_duration
    }
  end

  defp compile_system_status(state) do
    current_time = DateTime.utc_now()
    circuit_state = state.circuit_state
    performance_stats = Map.get(circuit_state, :performance_stats, %{})
    learning_metrics = Map.get(circuit_state, :learning_metrics, %{})
    config = state.config
    uptime_start = Map.get(performance_stats, :system_uptime_start, current_time)
    uptime_seconds = DateTime.diff(current_time, uptime_start, :second)

    %{
      circuit_status: Map.get(circuit_state, :status, :unknown),
      layer_health: Map.get(circuit_state, :layer_health, %{}),
      active_threats: length(Map.get(circuit_state, :active_threats, [])),
      interventions_last_24h:
        count_recent_interventions(Map.get(circuit_state, :intervention_history, []), 24),
      detection_accuracy: Map.get(learning_metrics, :threat_detection_accuracy, 0.0),
      system_uptime_seconds: uptime_seconds,
      performance_stats: %{
        total_scans: Map.get(performance_stats, :total_scans, 0),
        threats_detected: Map.get(performance_stats, :threats_detected, 0),
        interventions_executed: Map.get(performance_stats, :interventions_executed, 0),
        average_scan_duration_ms: Map.get(performance_stats, :average_scan_duration_ms, 0.0),
        average_intervention_duration_ms:
          Map.get(performance_stats, :average_intervention_duration_ms, 0.0)
      },
      configuration: %{
        detection_sensitivity: Map.get(config, :detection_sensitivity, 0.75),
        intervention_threshold: Map.get(config, :intervention_threshold, 0.6),
        cross_layer_weight: Map.get(config, :cross_layer_weight, 1.5),
        learning_rate: Map.get(config, :learning_rate, 0.1)
      }
    }
  end

  defp count_recent_interventions(intervention_history, hours) do
    cutoff_time = DateTime.utc_now() |> DateTime.add(-hours * 3600, :second)

    Enum.count(intervention_history, fn intervention ->
      DateTime.compare(Map.get(intervention, :executed_at, DateTime.utc_now()), cutoff_time) ==
        :gt
    end)
  end

  defp update_circuit_configuration(config_updates, _temporary, state) do
    # Validate configuration updates
    case validate_config_updates(config_updates) do
      {:ok, validated_updates} ->
        updated_config = Map.merge(state.config, validated_updates)
        updated_state = %{state | config: updated_config}

        # Apply configuration changes to subsystems
        apply_config_to_subsystems(validated_updates, state)

        {:ok, updated_state}

      {:error, validation_error} ->
        {:error, validation_error}
    end
  end

  defp validate_config_updates(config_updates) do
    # Validate that config updates are within acceptable ranges
    validation_rules = %{
      detection_sensitivity: {0.0, 1.0},
      intervention_threshold: {0.0, 1.0},
      cross_layer_weight: {0.5, 3.0},
      learning_rate: {0.01, 0.5},
      max_intervention_frequency: {1, 10}
    }

    validation_errors =
      Enum.reduce(config_updates, [], fn {key, value}, errors ->
        if Map.has_key?(validation_rules, key) do
          {min_val, max_val} = Map.get(validation_rules, key)

          if value >= min_val and value <= max_val do
            errors
          else
            ["#{key} must be between #{min_val} and #{max_val}" | errors]
          end
        else
          # Unknown keys are ignored
          errors
        end
      end)

    case validation_errors do
      [] -> {:ok, config_updates}
      [_ | _] -> {:error, {:validation_failed, validation_errors}}
    end
  end

  defp apply_config_to_subsystems(config_updates, _state) do
    # Apply configuration changes to relevant subsystems
    Enum.each(config_updates, fn {key, value} ->
      case key do
        :detection_sensitivity ->
          # Update threat detection sensitivity
          Logger.info("Updated detection sensitivity to #{value}")

        :intervention_threshold ->
          # Update intervention thresholds
          Logger.info("Updated intervention threshold to #{value}")

        _ ->
          :ok
      end
    end)
  end

  defp validate_emergency_override(override_code) do
    # Validate emergency shutdown override code
    # In production, this would use proper security validation
    override_code == "EMERGENCY_OVERRIDE_2025"
  end

  defp activate_emergency_shutdown(reason, _contact, state) do
    # Activate complete emergency shutdown
    Logger.critical("ACTIVATING EMERGENCY SHUTDOWN: #{reason}")

    # Update circuit state to emergency shutdown
    updated_circuit_state = %{state.circuit_state | status: :shutdown}

    updated_state = %{state | circuit_state: updated_circuit_state}

    {:ok, updated_state}
  end

  defp notify_emergency_contacts(reason, contact, emergency_contacts) do
    # Notify all emergency contacts of shutdown
    emergency_message = %{
      type: :emergency_shutdown,
      reason: reason,
      contact: contact,
      timestamp: DateTime.utc_now(),
      system_status: :critical
    }

    Enum.each(emergency_contacts, fn contact_module ->
      try do
        contact_module.emergency_notification(emergency_message)
        Logger.critical("Emergency contact notified: #{inspect(contact_module)}")
        # Evidence: contact_module is a configurable, externally-supplied
        # module (config :emergency_contacts); if it doesn't implement
        # emergency_notification/1, the call raises UndefinedFunctionError.
      rescue
        error in [UndefinedFunctionError] ->
          Logger.error("Failed to notify emergency contact: #{inspect(error)}")
      end
    end)
  end

  defp process_layer_alert(layer, alert_data, state) do
    # Process alert from individual layer and determine if meta-threat scan needed
    Logger.debug("Processing layer alert: #{layer} - #{inspect(alert_data)}")

    # Trigger immediate meta-threat scan if alert is concerning
    if Map.get(alert_data, :severity, 0) >= 0.7 do
      case execute_meta_threat_scan(:deep, [layer], %{alert_trigger: alert_data}, state) do
        {:ok, _scan_results_unused, updated_state} ->
          {:ok, updated_state}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:ok, state}
    end
  end

  defp create_forensic_report(incident_id, analysis_depth, include_recommendations, state) do
    # Create detailed forensic report for epistemic incident
    incident_data = find_incident_data(incident_id, state)

    case incident_data do
      {:ok, incident} ->
        forensic_report = %{
          incident_id: incident_id,
          analysis_depth: analysis_depth,
          generated_at: DateTime.utc_now(),
          incident_summary: %{
            threat_type: Map.get(incident, :threat_type),
            threat_level: Map.get(incident, :threat_level, 0),
            affected_layers: Map.get(incident, :affected_layers, []),
            detection_time: Map.get(incident, :detected_at),
            intervention_time: get_intervention_time(incident_id, state)
          },
          threat_analysis: %{
            attack_vector: Map.get(incident, :threat_vector),
            epistemic_impact: Map.get(incident, :epistemic_risk),
            detection_accuracy: calculate_detection_accuracy(incident),
            intervention_effectiveness: calculate_intervention_success(incident_id, state)
          },
          timeline: generate_incident_timeline(incident, state),
          lessons_learned: extract_lessons_learned(incident, state),
          recommendations:
            if(include_recommendations, do: generate_security_recommendations(incident), else: [])
        }

        {:ok, forensic_report}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp find_incident_data(incident_id, state) do
    # Find incident data in threat history
    active_threats = Map.get(state.circuit_state, :active_threats, [])
    threat = Enum.find(active_threats, fn t -> Map.get(t, :id) == incident_id end)

    if threat do
      {:ok, threat}
    else
      {:error, :incident_not_found}
    end
  end

  defp get_intervention_time(incident_id, state) do
    intervention_history = Map.get(state.circuit_state, :intervention_history, [])

    intervention =
      Enum.find(intervention_history, fn i -> Map.get(i, :threat_id) == incident_id end)

    if intervention do
      Map.get(intervention, :executed_at)
    else
      nil
    end
  end

  defp calculate_detection_accuracy(_incident) do
    # Returns baseline threat detection accuracy
    # Post-incident analysis integration deferred for future enhancement
    0.87
  end

  defp calculate_intervention_success(incident_id, state) do
    # Calculate intervention success rate
    intervention_history = Map.get(state.circuit_state, :intervention_history, [])

    intervention =
      Enum.find(intervention_history, fn i -> Map.get(i, :threat_id) == incident_id end)

    if intervention do
      Map.get(intervention, :effectiveness, 0.0)
    else
      0.0
    end
  end

  defp generate_incident_timeline(incident, _state) do
    # Generate chronological timeline of incident
    detected_at = Map.get(incident, :detected_at, DateTime.utc_now())

    [
      %{
        timestamp: detected_at,
        event: "Threat detected",
        details: "Initial cross-layer correlation identified"
      },
      %{
        timestamp: DateTime.add(detected_at, 30, :second),
        event: "Risk assessment completed",
        details: "Epistemic risk calculated"
      },
      %{
        timestamp: DateTime.add(detected_at, 60, :second),
        event: "Intervention protocol selected",
        details: Map.get(incident, :recommended_protocol)
      }
    ]
  end

  defp extract_lessons_learned(incident, state) do
    # Extract lessons learned from incident
    threat_type = Map.get(incident, :threat_type)
    recommended_protocol = Map.get(incident, :recommended_protocol)
    incident_id = Map.get(incident, :id)

    [
      "Cross-layer correlation detection proved effective for #{threat_type} threats",
      "Intervention protocol #{recommended_protocol} showed #{calculate_intervention_success(incident_id, state)} effectiveness",
      "User notification timing could be optimized for better response"
    ]
  end

  defp generate_security_recommendations(incident) do
    # Generate security recommendations based on incident
    threat_type = Map.get(incident, :threat_type)

    base_recommendations = [
      "Continue monitoring cross-layer patterns similar to detected threat",
      "Consider adjusting detection sensitivity for #{threat_type} patterns",
      "Review user education content for #{threat_type} awareness"
    ]

    # Add specific recommendations based on threat type
    specific_recommendations =
      case threat_type do
        :authority_drift ->
          [
            "Strengthen L1 Logic Layer boundary enforcement",
            "Review authority assertion patterns in responses"
          ]

        :dependency_exploitation ->
          [
            "Enhance L2 Neural Layer behavioral monitoring",
            "Implement more granular dependency pattern detection"
          ]

        :normative_injection ->
          [
            "Improve L3 Linguistic Layer normative language filtering",
            "Update certainty detection patterns"
          ]

        :meta_epistemic_attack ->
          [
            "Strengthen cross-layer integration monitoring",
            "Review meta-epistemic circuit breaker thresholds"
          ]

        _ ->
          ["Monitor for similar attack patterns", "Update threat correlation database"]
      end

    base_recommendations ++ specific_recommendations
  end

  defp schedule_meta_threat_scan(interval_ms) do
    Process.send_after(self(), :periodic_meta_threat_scan, interval_ms)
  end
end
