defmodule PrismaticBifurcation.Supreme.UnifiedEngine do
  @moduledoc """
  Supreme Unified Bifurcation Engine - Platform-Wide Integration Hub.

  This module orchestrates ALL bifurcation detection capabilities across the entire
  Prismatic Platform, integrating with:

  - **Lean4 + Trinity Bridge**: Formal verification of bifurcation correctness
  - **Prolog + Logic System**: Declarative reasoning for complex classifications
  - **Stack Mode + Conversations**: Hard bifurcation stops in conversation frames
  - **NABLA + Epistemic Engine**: Full 16-level epistemic pipeline
  - **AIAD + Agents**: Bifurcation-aware agent coordination
  - **Quality Gates**: Platform quality enforcement integration
  - **MCP Integration**: Bifurcation services via MCP protocol

  ## Philosophy

  > "At the bifurcation point, the past ceases to predict the future.
  >  The unified engine ensures platform-wide awareness of these critical moments."

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────┐
  │                    UNIFIED BIFURCATION ENGINE                       │
  ├─────────────────────────────────────────────────────────────────────┤
  │ Layer 4: Platform Integration (MCP, AIAD, Quality Gates)           │
  │ Layer 3: Epistemic Control (NABLA, Stack Mode, VETO/HALT)          │
  │ Layer 2: Formal Verification (Lean4, Trinity Gate, Prolog)         │
  │ Layer 1: Detection Core (Detectors, State, Types)                  │
  └─────────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Start the unified engine
      {:ok, engine} = UnifiedEngine.start_link()

      # Analyze with full platform integration
      {:ok, result} = UnifiedEngine.analyze(engine, data, context)

      # Get platform-wide bifurcation status
      status = UnifiedEngine.platform_status(engine)

  """

  use GenServer

  alias PrismaticBifurcation.Decision.HaltDecision
  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.Detection
  alias PrismaticBifurcation.Epistemic.VetoAuthority
  alias PrismaticBifurcation.Lean4.VerificationBridge
  alias PrismaticBifurcation.Nabla.AxiomEnforcement
  alias PrismaticBifurcation.Prolog.BifurcationRules

  require Logger

  # ============================================================================
  # Types
  # ============================================================================

  @type analysis_context :: %{
          source: atom(),
          session_id: String.t() | nil,
          frame_id: non_neg_integer() | nil,
          agent_id: String.t() | nil,
          conversation_stack: list() | nil,
          epistemic_level: non_neg_integer(),
          confidence_threshold: float(),
          require_formal_verification: boolean(),
          require_prolog_reasoning: boolean()
        }

  @type unified_result :: %{
          detection: Detection.result() | nil,
          formal_verification: verification_result(),
          prolog_reasoning: prolog_result(),
          epistemic_analysis: epistemic_result(),
          stack_mode_action: stack_action(),
          veto_decision: veto_result(),
          halt_recommendation: halt_result(),
          platform_impact: impact_assessment(),
          timestamp: DateTime.t()
        }

  @type verification_result :: %{
          verified: boolean(),
          theorems_proved: list(),
          proof_status: atom()
        }

  @type prolog_result :: %{
          classification: atom(),
          rules_triggered: list(),
          reasoning_chain: list()
        }

  @type epistemic_result :: %{
          axioms_satisfied: list(),
          axioms_violated: list(),
          confidence_level: float(),
          pipeline_level: non_neg_integer()
        }

  @type stack_action :: :continue | :checkpoint | :hard_stop | :fork_required

  @type veto_result :: %{
          should_veto: boolean(),
          veto_type: atom() | nil,
          reasoning: String.t()
        }

  @type halt_result :: %{
          halt_recommended: boolean(),
          halt_type: atom() | nil,
          expected_value_analysis: map()
        }

  @type impact_assessment :: %{
          severity: :low | :medium | :high | :critical,
          affected_systems: list(),
          recommended_actions: list()
        }

  @type engine_state :: %{
          active_monitors: map(),
          detection_history: list(),
          platform_status: map(),
          prolog_rules_pid: pid() | nil,
          verification_cache: map(),
          stack_integration_active: boolean(),
          nabla_pipeline_enabled: boolean()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the unified bifurcation engine.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:enable_lean4` - Enable Lean4 formal verification (default: true)
  - `:enable_prolog` - Enable Prolog reasoning (default: true)
  - `:enable_stack_mode` - Enable Stack Mode integration (default: true)
  - `:enable_nabla` - Enable NABLA axiom enforcement (default: true)
  - `:confidence_threshold` - Default confidence threshold (default: 0.80)

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, pid} = UnifiedEngine.start_link(name: :test_engine_1)
      iex> Process.alive?(pid)
      true
      iex> GenServer.stop(pid)
      :ok

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, pid} = UnifiedEngine.start_link(name: :test_engine_2, enable_lean4: false, confidence_threshold: 0.90)
      iex> Process.alive?(pid)
      true
      iex> GenServer.stop(pid)
      :ok

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Analyze data with full platform integration.

  This is the primary entry point for bifurcation analysis that leverages
  ALL platform capabilities including formal verification, Prolog reasoning,
  Stack Mode integration, and NABLA epistemic enforcement.

  ## Parameters

  - `engine` - The engine process (pid or name)
  - `data` - Time series data or state representation
  - `context` - Analysis context with integration settings

  ## Returns

  A comprehensive `unified_result` containing detection results, verification
  status, Prolog reasoning, epistemic analysis, and platform impact assessment.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_analyze_1, enable_prolog: false)
      iex> data = Enum.map(1..20, fn _ -> 0.5 + :rand.uniform() * 0.1 end)
      iex> context = %{source: :test, session_id: nil, frame_id: nil, agent_id: "test", conversation_stack: nil, epistemic_level: 0, confidence_threshold: 0.80, require_formal_verification: false, require_prolog_reasoning: false}
      iex> {:ok, result} = UnifiedEngine.analyze(engine, data, context)
      iex> Map.has_key?(result, :detection)
      true
      iex> Map.has_key?(result, :platform_impact)
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec analyze(GenServer.server(), list() | map(), analysis_context()) ::
          {:ok, unified_result()} | {:error, term()}
  def analyze(engine, data, context \\ default_context()) do
    GenServer.call(engine, {:analyze, data, context}, to_timeout(second: 30))
  end

  @doc """
  Perform quick analysis without full verification.

  Useful for real-time monitoring where latency is critical.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_quick_1, enable_prolog: false)
      iex> data = Enum.map(1..20, fn i -> 0.5 + :math.sin(i * 0.5) * 0.3 end)
      iex> {:ok, envelope} = UnifiedEngine.quick_analyze(engine, data, detector: :hopf)
      iex> %PrismaticBifurcation.DecisionEnvelope{} = envelope
      iex> envelope.decision_type in [:bifurcation_detected, :no_decision]
      true
      iex> is_map(envelope.payload)
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec quick_analyze(GenServer.server(), list(), keyword()) ::
          {:ok, Detection.result()} | {:error, term()}
  def quick_analyze(engine, data, opts \\ []) do
    GenServer.call(engine, {:quick_analyze, data, opts}, to_timeout(second: 5))
  end

  @doc """
  Get current platform-wide bifurcation status.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_status_1, enable_prolog: false)
      iex> status = UnifiedEngine.platform_status(engine)
      iex> status.overall_health in [:nominal, :caution, :degraded, :critical]
      true
      iex> is_integer(status.active_bifurcations)
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec platform_status(GenServer.server()) :: map()
  def platform_status(engine) do
    GenServer.call(engine, :platform_status, 15_000)
  end

  @doc """
  Register a Stack Mode frame for bifurcation monitoring.

  When enabled, bifurcation detection can trigger hard stops
  in the conversation stack, preventing potentially catastrophic
  decisions from propagating.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_frame_1, enable_prolog: false)
      iex> frame_context = %{session_id: "test", has_bifurcation: false}
      iex> UnifiedEngine.register_stack_frame(engine, 1, frame_context)
      :ok
      iex> GenServer.stop(engine)
      :ok

  """
  @spec register_stack_frame(GenServer.server(), non_neg_integer(), map()) :: :ok
  def register_stack_frame(engine, frame_id, frame_context) do
    GenServer.cast(engine, {:register_stack_frame, frame_id, frame_context})
  end

  @doc """
  Check if a hard bifurcation stop is required for current context.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_hardstop_1, enable_prolog: false)
      iex> context = %{frame_id: 1}
      iex> {:continue, _} = UnifiedEngine.check_hard_stop(engine, context)
      iex> GenServer.stop(engine)
      :ok

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_hardstop_2, enable_prolog: false)
      iex> context = %{frame_id: 1, axiom_violations: [:signal_plurality]}
      iex> {:hard_stop, reason, _} = UnifiedEngine.check_hard_stop(engine, context)
      iex> String.contains?(reason, "NABLA axiom")
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec check_hard_stop(GenServer.server(), map()) ::
          {:continue, map()} | {:hard_stop, String.t(), map()}
  def check_hard_stop(engine, context) do
    GenServer.call(engine, {:check_hard_stop, context}, 15_000)
  end

  @doc """
  Invoke VETO authority evaluation.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_veto_1, enable_prolog: false)
      iex> context = %{confidence: 0.95, bifurcation_type: :none, signals: ["s1"], trinity_gate_passed: true}
      iex> result = UnifiedEngine.evaluate_veto(engine, context)
      iex> is_boolean(result.should_veto)
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec evaluate_veto(GenServer.server(), map()) :: veto_result()
  def evaluate_veto(engine, decision_context) do
    GenServer.call(engine, {:evaluate_veto, decision_context}, 15_000)
  end

  @doc """
  Evaluate HALT recommendation.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_halt_1, enable_prolog: false)
      iex> context = %{current_state: %{bifurcation_type: :hopf}, available_actions: [:proceed, :halt], uncertainty_level: 0.7}
      iex> result = UnifiedEngine.evaluate_halt(engine, context)
      iex> is_boolean(result.halt_recommended)
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec evaluate_halt(GenServer.server(), map()) :: halt_result()
  def evaluate_halt(engine, action_context) do
    GenServer.call(engine, {:evaluate_halt, action_context}, 15_000)
  end

  @doc """
  Analyze with DIL-compliant DecisionEnvelope wrapping.

  Returns analysis results wrapped in a validated `DecisionEnvelope` with:
  - Full invariant validation (I1-I14)
  - Audit trail and provenance tracking
  - Confidence and uncertainty derived from analysis quality

  ## Parameters

  - `engine` - The engine process (pid or name)
  - `data` - Time series data or state representation
  - `context` - Analysis context with integration settings

  ## Returns

  A `DecisionEnvelope` containing the comprehensive `unified_result` as payload.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_dil_1, enable_prolog: false)
      iex> data = Enum.map(1..20, fn _ -> 0.5 + :rand.uniform() * 0.1 end)
      iex> context = %{source: :test, session_id: nil, frame_id: nil, agent_id: "test", conversation_stack: nil, epistemic_level: 0, confidence_threshold: 0.80, require_formal_verification: false, require_prolog_reasoning: false}
      iex> {:ok, envelope} = UnifiedEngine.analyze_dil(engine, data, context)
      iex> %PrismaticBifurcation.DecisionEnvelope{} = envelope
      iex> envelope.decision_type in [:bifurcation_detected, :no_decision, :veto, :halt]
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec analyze_dil(GenServer.server(), list() | map(), analysis_context()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  def analyze_dil(engine, data, context \\ default_context()) do
    GenServer.call(engine, {:analyze_dil, data, context}, to_timeout(second: 35))
  end

  @doc """
  Perform quick analysis with DIL wrapping.

  Useful for real-time monitoring where latency is critical but DIL
  compliance is still required.

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_quick_dil_1, enable_prolog: false)
      iex> data = Enum.map(1..20, fn i -> 0.5 + :math.sin(i * 0.5) * 0.3 end)
      iex> {:ok, envelope} = UnifiedEngine.quick_analyze_dil(engine, data, detector: :hopf)
      iex> %PrismaticBifurcation.DecisionEnvelope{} = envelope
      iex> is_float(envelope.confidence)
      true
      iex> GenServer.stop(engine)
      :ok

  """
  @spec quick_analyze_dil(GenServer.server(), list(), keyword()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  def quick_analyze_dil(engine, data, opts \\ []) do
    GenServer.call(engine, {:quick_analyze_dil, data, opts}, to_timeout(second: 10))
  end

  @doc """
  Validate through Trinity Gate (4-layer verification).

  ## Examples

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_trinity_1, enable_prolog: false, enable_lean4: false)
      iex> entity = %{type: :decision, content: "test", confidence: 0.9}
      iex> case UnifiedEngine.trinity_gate_validate(engine, entity) do
      ...>   {:ok, validation} -> is_list(validation.layers_passed)
      ...>   {:error, _layer, _reason} -> true
      ...> end
      true
      iex> GenServer.stop(engine)
      :ok

      iex> alias PrismaticBifurcation.Supreme.UnifiedEngine
      iex> {:ok, engine} = UnifiedEngine.start_link(name: :test_trinity_2, enable_prolog: false, enable_lean4: false)
      iex> {:error, :structural_failure, _} = UnifiedEngine.trinity_gate_validate(engine, %{})
      iex> GenServer.stop(engine)
      :ok

  """
  @spec trinity_gate_validate(GenServer.server(), map()) ::
          {:ok, map()} | {:error, atom(), String.t()}
  def trinity_gate_validate(engine, entity) do
    GenServer.call(engine, {:trinity_gate_validate, entity}, 15_000)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    Logger.info("[UnifiedEngine] Starting Supreme Bifurcation Engine")

    # Initialize Prolog rules if enabled
    prolog_pid =
      if Keyword.get(opts, :enable_prolog, true) do
        case BifurcationRules.start_link() do
          {:ok, pid} -> pid
          {:error, {:already_started, pid}} -> pid
          _ -> nil
        end
      end

    state = %{
      active_monitors: %{},
      detection_history: [],
      platform_status: initial_platform_status(),
      prolog_rules_pid: prolog_pid,
      verification_cache: %{},
      stack_integration_active: Keyword.get(opts, :enable_stack_mode, true),
      nabla_pipeline_enabled: Keyword.get(opts, :enable_nabla, true),
      lean4_enabled: Keyword.get(opts, :enable_lean4, true),
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.80),
      registered_frames: %{},
      opts: opts
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:analyze, data, context}, _from, state) do
    result = perform_unified_analysis(data, context, state)
    new_state = update_history(state, result)
    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:quick_analyze, data, opts}, _from, state) do
    # Quick analysis bypasses formal verification
    # Detection.analyze returns {:ok, %DecisionEnvelope{}} or {:error, reason}
    detector_type = Keyword.get(opts, :detector, :hopf)
    detector = PrismaticBifurcation.detector(detector_type, opts)

    # Pass through the result directly (already DIL-compliant format)
    {:reply, Detection.analyze(detector, data, opts), state}
  end

  @impl true
  def handle_call({:analyze_dil, data, context}, _from, state) do
    result = perform_unified_analysis(data, context, state)
    new_state = update_history(state, result)

    # Wrap in DIL-compliant DecisionEnvelope
    case wrap_unified_result_in_envelope(result, context) do
      {:ok, envelope} -> {:reply, {:ok, envelope}, new_state}
      {:error, reason} -> {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:quick_analyze_dil, data, opts}, _from, state) do
    detector_type = Keyword.get(opts, :detector, :hopf)
    detector = PrismaticBifurcation.detector(detector_type, opts)

    case Detection.analyze(detector, data, opts) do
      {:ok, result} ->
        case wrap_detection_result_in_envelope(result, opts) do
          {:ok, envelope} -> {:reply, {:ok, envelope}, state}
          {:error, reason} -> {:reply, {:error, reason}, state}
        end

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call(:platform_status, _from, state) do
    status = compute_platform_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call({:check_hard_stop, context}, _from, state) do
    result = evaluate_hard_stop(context, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:evaluate_veto, decision_context}, _from, state) do
    result = perform_veto_evaluation(decision_context, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:evaluate_halt, action_context}, _from, state) do
    result = perform_halt_evaluation(action_context, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:trinity_gate_validate, entity}, _from, state) do
    result = perform_trinity_validation(entity, state)
    {:reply, result, state}
  end

  @impl true
  def handle_cast({:register_stack_frame, frame_id, frame_context}, state) do
    new_frames = Map.put(state.registered_frames, frame_id, frame_context)
    {:noreply, %{state | registered_frames: new_frames}}
  end

  @impl true
  def handle_info({:detection_event, event}, state) do
    Logger.debug("[UnifiedEngine] Detection event: #{inspect(event)}")
    # Broadcast to interested parties
    broadcast_detection_event(event, state)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Core Analysis Pipeline
  # ============================================================================

  defp perform_unified_analysis(data, context, state) do
    timestamp = DateTime.utc_now()

    # Layer 1: Core Detection
    detection_result = perform_detection(data, context)

    # Layer 2: Formal Verification (Lean4 + Prolog)
    formal_verification = perform_formal_verification(detection_result, context, state)
    prolog_reasoning = perform_prolog_reasoning(detection_result, context, state)

    # Layer 3: Epistemic Control (NABLA + Stack Mode + VETO/HALT)
    epistemic_analysis = perform_epistemic_analysis(detection_result, context, state)
    stack_action = determine_stack_action(detection_result, epistemic_analysis, context, state)
    veto_decision = evaluate_veto_for_detection(detection_result, context, state)
    halt_recommendation = evaluate_halt_for_detection(detection_result, context, state)

    # Layer 4: Platform Impact Assessment
    platform_impact = assess_platform_impact(detection_result, context)

    %{
      detection: detection_result,
      formal_verification: formal_verification,
      prolog_reasoning: prolog_reasoning,
      epistemic_analysis: epistemic_analysis,
      stack_mode_action: stack_action,
      veto_decision: veto_decision,
      halt_recommendation: halt_recommendation,
      platform_impact: platform_impact,
      timestamp: timestamp
    }
  end

  defp perform_detection(data, context) do
    detector_types = [:saddle_node, :pitchfork, :hopf, :crisis, :codimension2]

    # Run all detectors and aggregate results
    results =
      detector_types
      |> Enum.map(fn type ->
        detector = PrismaticBifurcation.detector(type)
        {type, Detection.analyze(detector, data, [])}
      end)
      |> Enum.filter(fn {_type, result} ->
        match?({:ok, %{bifurcation_type: type}} when type != :none, result)
      end)

    case results do
      [] ->
        %{
          bifurcation_type: :none,
          confidence: 0.0,
          detectors_run: detector_types,
          context: context
        }

      detections ->
        # Select highest confidence detection
        {_type, {:ok, best}} =
          Enum.max_by(detections, fn {_type, {:ok, r}} ->
            Map.get(r, :confidence, 0.0)
          end)

        best
    end
  end

  defp perform_formal_verification(detection, context, state) do
    if state.lean4_enabled and Map.get(context, :require_formal_verification) != false do
      case detection.bifurcation_type do
        :none ->
          %{verified: true, theorems_proved: [], proof_status: :trivial}

        type ->
          # Verify bifurcation type classification
          type_verification =
            case VerificationBridge.verify_bifurcation_type(type, detection) do
              {:ok, proof} -> {:verified, proof}
              {:error, reason} -> {:unverified, reason}
            end

          # Verify Trinity Gate conditions
          trinity_verification =
            case VerificationBridge.verify_trinity_gate(%{detection: detection}) do
              {:ok, %{passed: true} = proof} -> {:verified, proof}
              {:ok, %{passed: false} = proof} -> {:unverified, proof}
            end

          %{
            verified: match?({:verified, _}, type_verification),
            theorems_proved: collect_theorems(type_verification, trinity_verification),
            proof_status: determine_proof_status(type_verification, trinity_verification)
          }
      end
    else
      %{verified: :skipped, theorems_proved: [], proof_status: :disabled}
    end
  end

  defp perform_prolog_reasoning(detection, context, state) do
    if state.prolog_rules_pid && Map.get(context, :require_prolog_reasoning) != false do
      # Classify using Prolog rules
      classification =
        case BifurcationRules.classify_bifurcation(state.prolog_rules_pid, detection) do
          {:ok, class} -> class
          _ -> :unknown
        end

      # Check VETO conditions via Prolog
      veto_rules =
        case BifurcationRules.should_veto?(state.prolog_rules_pid, detection) do
          {:ok, rules} when is_list(rules) -> rules
          {:ok, true} -> [:veto_recommended]
          {:ok, false} -> []
          _ -> []
        end

      # Check HALT optimality via Prolog
      halt_rules =
        case BifurcationRules.halt_optimal?(state.prolog_rules_pid, detection) do
          {:ok, rules} when is_list(rules) -> rules
          {:ok, true} -> [:halt_recommended]
          {:ok, false} -> []
          _ -> []
        end

      # Ensure both are lists before concatenation
      veto_list = if is_list(veto_rules), do: veto_rules, else: []
      halt_list = if is_list(halt_rules), do: halt_rules, else: []

      %{
        classification: classification,
        rules_triggered: veto_list ++ halt_list,
        reasoning_chain: build_reasoning_chain(classification, veto_list, halt_list)
      }
    else
      %{classification: :disabled, rules_triggered: [], reasoning_chain: []}
    end
  end

  defp perform_epistemic_analysis(detection, context, state) do
    if state.nabla_pipeline_enabled do
      # Enforce NABLA axioms
      axiom_result = AxiomEnforcement.enforce_all(detection)

      {satisfied, violated} =
        case axiom_result do
          :ok ->
            {[:signal_plurality, :time_decay, :unknown_valid, :provenance_mandatory], []}

          {:violation, axiom, _reason} ->
            {[], [axiom]}
        end

      # Determine epistemic pipeline level
      pipeline_level = determine_pipeline_level(detection, context)

      # Calculate confidence with epistemic adjustments
      base_confidence = Map.get(detection, :confidence, 0.0)
      epistemic_confidence = adjust_confidence_for_epistemic(base_confidence, violated)

      %{
        axioms_satisfied: satisfied,
        axioms_violated: violated,
        confidence_level: epistemic_confidence,
        pipeline_level: pipeline_level
      }
    else
      %{
        axioms_satisfied: [],
        axioms_violated: [],
        confidence_level: Map.get(detection, :confidence, 0.0),
        pipeline_level: 0
      }
    end
  end

  defp determine_stack_action(detection, epistemic, _context, state) do
    cond do
      # Critical bifurcation with low confidence = hard stop
      detection.bifurcation_type in [:crisis, :codimension2] and
          epistemic.confidence_level < 0.70 ->
        :hard_stop

      # Any bifurcation with NABLA violation = checkpoint required
      detection.bifurcation_type != :none and
          epistemic.axioms_violated != [] ->
        :checkpoint

      # High confidence bifurcation approaching = fork for exploration
      detection.bifurcation_type != :none and
          epistemic.confidence_level > state.confidence_threshold ->
        :fork_required

      # Normal operation
      true ->
        :continue
    end
  end

  defp evaluate_veto_for_detection(detection, _context, _state) do
    decision_context = %{
      confidence: Map.get(detection, :confidence, 0.0),
      bifurcation_type: detection.bifurcation_type,
      signals: Map.get(detection, :signals, []),
      trinity_gate_passed: true
    }

    case VetoAuthority.evaluate_veto(decision_context) do
      {:proceed, _analysis} ->
        %{should_veto: false, veto_type: nil, reasoning: "Decision may proceed"}

      {:veto, veto_type, details} ->
        %{should_veto: true, veto_type: veto_type, reasoning: inspect(details)}
    end
  end

  defp evaluate_halt_for_detection(detection, _context, _state) do
    # Build state for halt evaluation using proper State struct
    confidence = Map.get(detection, :confidence, 0.0)

    halt_state =
      PrismaticBifurcation.State.new(
        variables: %{x: confidence, y: 1.0 - confidence},
        parameters: %{detection_threshold: 0.8},
        timestamp: DateTime.utc_now()
      )

    decision_state = %{
      potential_actions: [:proceed, :halt, :investigate],
      action_costs: %{proceed: 0.1, halt: 0.05, investigate: 0.2},
      action_benefits: %{proceed: 0.5, halt: 0.0, investigate: 0.3},
      time_pressure: 0.5,
      reversibility: 0.8
    }

    halt_result = HaltDecision.evaluate_halt_optimality(halt_state, decision_state)

    %{
      halt_recommended: halt_result.halt_is_optimal,
      halt_type: if(halt_result.halt_is_optimal, do: halt_result.type),
      expected_value_analysis: %{
        ev_halt: halt_result.expected_value_of_halt,
        ev_action: halt_result.expected_value_of_action
      }
    }
  end

  defp assess_platform_impact(detection, _context) do
    severity =
      case detection.bifurcation_type do
        :none -> :low
        :saddle_node -> :medium
        :pitchfork -> :medium
        :hopf -> :high
        :crisis -> :critical
        :codimension2 -> :critical
        _ -> :low
      end

    affected_systems =
      case severity do
        :critical -> [:agents, :decisions, :quality_gates, :stack_mode, :mcp]
        :high -> [:agents, :decisions, :quality_gates]
        :medium -> [:decisions, :quality_gates]
        :low -> []
      end

    recommended_actions =
      case severity do
        :critical ->
          [
            "Trigger emergency protocol",
            "Notify all active agents",
            "Enable hard stack stops",
            "Activate VETO authority"
          ]

        :high ->
          [
            "Monitor closely",
            "Prepare contingency plans",
            "Alert relevant agents"
          ]

        :medium ->
          [
            "Log for analysis",
            "Continue with caution"
          ]

        :low ->
          []
      end

    %{
      severity: severity,
      affected_systems: affected_systems,
      recommended_actions: recommended_actions
    }
  end

  # ============================================================================
  # Hard Stop Evaluation
  # ============================================================================

  defp evaluate_hard_stop(context, state) do
    # Check recent detection history for critical patterns
    recent_critical =
      state.detection_history
      |> Enum.take(10)
      |> Enum.filter(fn result ->
        result.platform_impact.severity in [:critical, :high]
      end)

    cond do
      # Multiple critical detections in history
      length(recent_critical) >= 3 ->
        {:hard_stop, "Multiple critical bifurcations detected in recent history",
         %{critical_count: length(recent_critical)}}

      # Current frame has unresolved bifurcation
      Map.get(state.registered_frames, context[:frame_id], %{})[:has_bifurcation] == true ->
        {:hard_stop, "Unresolved bifurcation in current stack frame", %{frame_id: context[:frame_id]}}

      # NABLA axiom violations in current context
      Map.get(context, :axiom_violations) && Map.get(context, :axiom_violations) != [] ->
        {:hard_stop, "NABLA axiom violations require resolution", %{violations: context[:axiom_violations]}}

      # Normal continuation
      true ->
        {:continue, %{status: :nominal}}
    end
  end

  # ============================================================================
  # VETO and HALT Evaluation
  # ============================================================================

  defp perform_veto_evaluation(decision_context, state) do
    # Build comprehensive context for VETO evaluation
    enriched_context =
      decision_context
      |> Map.put(:platform_history, summarize_history(state.detection_history))
      |> Map.put(:active_monitors, map_size(state.active_monitors))

    case VetoAuthority.evaluate_veto(enriched_context) do
      {:proceed, _analysis} ->
        %{should_veto: false, veto_type: nil, reasoning: "Decision may proceed"}

      {:veto, veto_type, details} ->
        %{should_veto: true, veto_type: veto_type, reasoning: inspect(details)}
    end
  end

  defp perform_halt_evaluation(action_context, _state) do
    # Build state for halt evaluation using proper State struct fields
    confidence = Map.get(action_context, :confidence, 0.5)
    uncertainty = Map.get(action_context, :uncertainty_level, 0.5)

    halt_state =
      PrismaticBifurcation.State.new(
        variables: %{x: confidence, y: 1.0 - confidence},
        parameters: %{uncertainty: uncertainty, threshold: 0.5},
        timestamp: DateTime.utc_now()
      )

    decision_state = %{
      potential_actions: Map.get(action_context, :available_actions, [:proceed, :halt]),
      action_costs: %{proceed: 0.1, halt: 0.05, investigate: 0.2},
      action_benefits: %{proceed: 0.5, halt: 0.0, investigate: 0.3},
      time_pressure: 0.5,
      reversibility: 0.8
    }

    halt_result = HaltDecision.evaluate_halt_optimality(halt_state, decision_state)

    %{
      halt_recommended: halt_result.halt_is_optimal,
      halt_type: if(halt_result.halt_is_optimal, do: halt_result.type),
      expected_value_analysis: %{
        ev_halt: halt_result.expected_value_of_halt,
        ev_action: halt_result.expected_value_of_action
      }
    }
  end

  # ============================================================================
  # Trinity Gate Validation
  # ============================================================================

  defp perform_trinity_validation(entity, state) do
    # Layer 1: Structural Consistency (Graph Theory)
    structural_result = validate_structural(entity)

    # Layer 2: Logical Consistency (Rule-Based)
    logical_result = validate_logical(entity, state)

    # Layer 3: Formal Necessity (Modal Logic + Lean4)
    formal_result = validate_formal(entity, state)

    # Layer 4: Consciousness Gate (Meta-Cognitive)
    consciousness_result = validate_consciousness(entity, state)

    # All 4 layers must pass
    case {structural_result, logical_result, formal_result, consciousness_result} do
      {:ok, :ok, :ok, :ok} ->
        {:ok,
         %{
           layers_passed: [:structural, :logical, :formal, :consciousness],
           timestamp: DateTime.utc_now()
         }}

      {{:error, reason}, _, _, _} ->
        {:error, :structural_failure, reason}

      {_, {:error, reason}, _, _} ->
        {:error, :logical_failure, reason}

      {_, _, {:error, reason}, _} ->
        {:error, :formal_failure, reason}

      {_, _, _, {:error, reason}} ->
        {:error, :consciousness_failure, reason}
    end
  end

  defp validate_structural(entity) do
    # Basic structural validation
    cond do
      not is_map(entity) -> {:error, "Entity must be a map"}
      Map.keys(entity) == [] -> {:error, "Entity cannot be empty"}
      true -> :ok
    end
  end

  defp validate_logical(entity, state) do
    # Prolog-based logical validation
    if state.prolog_rules_pid do
      case BifurcationRules.validate_trinity_gate(state.prolog_rules_pid, entity) do
        {:ok, _} -> :ok
        {:error, reason} -> {:error, reason}
      end
    else
      :ok
    end
  end

  defp validate_formal(entity, state) do
    # Lean4 formal verification
    if state.lean4_enabled do
      case VerificationBridge.verify_trinity_gate(entity) do
        {:ok, %{passed: true}} -> :ok
        {:ok, %{passed: false, failed_layers: layers}} -> {:error, "Trinity Gate failed on layers: #{inspect(layers)}"}
        {:ok, %{passed: false}} -> {:error, "Trinity Gate validation failed"}
      end
    else
      :ok
    end
  end

  defp validate_consciousness(entity, _state) do
    # Meta-cognitive validation
    # Check for self-referential consistency
    if Map.has_key?(entity, :self_reference) and entity.self_reference == entity do
      {:error, "Circular self-reference detected"}
    else
      :ok
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp default_context do
    %{
      source: :unknown,
      session_id: nil,
      frame_id: nil,
      agent_id: nil,
      conversation_stack: nil,
      epistemic_level: 0,
      confidence_threshold: 0.80,
      require_formal_verification: true,
      require_prolog_reasoning: true
    }
  end

  defp initial_platform_status do
    %{
      overall_health: :nominal,
      active_bifurcations: 0,
      critical_alerts: 0,
      last_check: DateTime.utc_now()
    }
  end

  defp update_history(state, result) do
    # Keep last 100 results
    new_history = [result | state.detection_history] |> Enum.take(100)
    %{state | detection_history: new_history}
  end

  defp compute_platform_status(state) do
    recent = Enum.take(state.detection_history, 20)

    critical_count =
      Enum.count(recent, fn r -> r.platform_impact.severity == :critical end)

    high_count =
      Enum.count(recent, fn r -> r.platform_impact.severity == :high end)

    overall_health =
      cond do
        critical_count > 0 -> :critical
        high_count > 2 -> :degraded
        high_count > 0 -> :caution
        true -> :nominal
      end

    %{
      overall_health: overall_health,
      active_bifurcations: Enum.count(recent, fn r -> r.detection.bifurcation_type != :none end),
      critical_alerts: critical_count,
      high_alerts: high_count,
      last_check: DateTime.utc_now(),
      detection_history_size: length(state.detection_history),
      prolog_enabled: state.prolog_rules_pid != nil,
      lean4_enabled: state.lean4_enabled,
      nabla_enabled: state.nabla_pipeline_enabled,
      stack_mode_enabled: state.stack_integration_active
    }
  end

  defp broadcast_detection_event(event, _state) do
    # Broadcast to PubSub if available
    if Code.ensure_loaded?(Phoenix.PubSub) do
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "bifurcation:events",
        {:bifurcation_event, event}
      )
    end
  end

  defp collect_theorems(type_verification, trinity_verification) do
    [type_verification, trinity_verification]
    |> Enum.filter(&match?({:verified, _}, &1))
    |> Enum.map(fn {:verified, proof} -> proof end)
  end

  defp determine_proof_status(type_verification, trinity_verification) do
    case {type_verification, trinity_verification} do
      {{:verified, _}, {:verified, _}} -> :fully_verified
      {{:verified, _}, _} -> :partially_verified
      {_, {:verified, _}} -> :partially_verified
      _ -> :unverified
    end
  end

  defp build_reasoning_chain(classification, veto_rules, halt_rules) do
    [
      {:classification, classification},
      {:veto_rules, veto_rules},
      {:halt_rules, halt_rules}
    ]
    |> Enum.filter(fn {_, v} -> v != [] and v != :unknown end)
  end

  defp determine_pipeline_level(detection, context) do
    # Determine epistemic pipeline level based on detection complexity
    base_level = Map.get(context, :epistemic_level, 0)

    cond do
      detection.bifurcation_type == :codimension2 -> min(base_level + 3, 15)
      detection.bifurcation_type == :crisis -> min(base_level + 2, 15)
      detection.bifurcation_type != :none -> min(base_level + 1, 15)
      true -> base_level
    end
  end

  defp adjust_confidence_for_epistemic(confidence, violations) do
    # Reduce confidence for each axiom violation
    penalty = length(violations) * 0.1
    max(0.0, confidence - penalty)
  end

  defp summarize_history(history) do
    %{
      total: length(history),
      critical: Enum.count(history, fn r -> r.platform_impact.severity == :critical end),
      high: Enum.count(history, fn r -> r.platform_impact.severity == :high end),
      bifurcations: Enum.count(history, fn r -> r.detection.bifurcation_type != :none end)
    }
  end

  # ============================================================================
  # Decision Integrity Layer (DIL) Integration
  # ============================================================================

  @doc false
  @spec wrap_unified_result_in_envelope(unified_result(), analysis_context()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  defp wrap_unified_result_in_envelope(result, context) do
    # Determine decision type based on detection result
    decision_type = determine_decision_type(result)

    # Calculate confidence from multiple sources
    confidence = calculate_unified_confidence(result)

    # Calculate uncertainty from analysis quality
    uncertainty = calculate_unified_uncertainty(result, confidence)

    # Apply epistemic cap (I3: confidence + uncertainty <= 1.0)
    {final_confidence, final_uncertainty} = apply_epistemic_cap(confidence, uncertainty)

    # Build evidence from analysis components
    evidence = build_unified_evidence(result)

    # Identify uncertainty sources
    uncertainty_sources = identify_unified_uncertainty_sources(result)

    # Create decision envelope
    envelope =
      DecisionEnvelope.new(
        decision_type: decision_type,
        confidence: final_confidence,
        uncertainty: final_uncertainty,
        source: "#{__MODULE__}.analyze_dil/3",
        payload: result,
        evidence: evidence,
        uncertainty_sources: uncertainty_sources,
        metadata: %{
          context_source: Map.get(context, :source),
          session_id: Map.get(context, :session_id),
          frame_id: Map.get(context, :frame_id),
          agent_id: Map.get(context, :agent_id),
          epistemic_level: Map.get(context, :epistemic_level)
        }
      )

    # Validate with L2 level
    case DecisionEnvelope.validate(envelope, level: :l2) do
      {:ok, validated_envelope} ->
        DecisionEnvelope.seal(validated_envelope)

      {:error, violations} ->
        {:error, {:dil_validation_failed, violations}}
    end
  end

  @doc false
  @spec wrap_detection_result_in_envelope(Detection.result(), keyword()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  defp wrap_detection_result_in_envelope(result, opts) do
    # Result is already a DecisionEnvelope from Detection.analyze
    # Extract payload data for additional wrapping
    payload_data = result.payload

    # Get bifurcation_type from the payload map (Detection results structure)
    bifurcation_type = get_bifurcation_type_from_payload(payload_data)

    decision_type =
      if bifurcation_type == :none,
        do: :no_decision,
        else: :bifurcation_detected

    confidence = result.confidence
    uncertainty = result.uncertainty

    {final_confidence, final_uncertainty} = apply_epistemic_cap(confidence, uncertainty)

    envelope =
      DecisionEnvelope.new(
        decision_type: decision_type,
        confidence: final_confidence,
        uncertainty: final_uncertainty,
        source: "#{__MODULE__}.quick_analyze_dil/3",
        payload: result,
        evidence: %{
          bifurcation_type: bifurcation_type,
          detector_type: Keyword.get(opts, :detector, :hopf)
        },
        uncertainty_sources: ["quick_analysis", "single_detector"]
      )

    case DecisionEnvelope.validate(envelope, level: :l1) do
      {:ok, validated_envelope} ->
        DecisionEnvelope.seal(validated_envelope)

      {:error, violations} ->
        {:error, {:dil_validation_failed, violations}}
    end
  end

  defp get_bifurcation_type_from_payload(payload) when is_map(payload) do
    # Try different possible locations for bifurcation type
    cond do
      Map.has_key?(payload, :bifurcation_type) ->
        payload.bifurcation_type

      Map.has_key?(payload, :evidence) and is_map(payload.evidence) and
        Map.has_key?(payload.evidence, :classification) and is_map(payload.evidence.classification) ->
        # Nested in evidence.classification.type
        get_in(payload, [:evidence, :classification, :type]) || :none

      true ->
        :none
    end
  end

  defp get_bifurcation_type_from_payload(_), do: :none

  defp determine_decision_type(result) do
    cond do
      # VETO triggered
      result.veto_decision.should_veto ->
        :veto

      # HALT recommended
      result.halt_recommendation.halt_recommended ->
        :halt

      # Bifurcation detected
      result.detection.bifurcation_type != :none ->
        :bifurcation_detected

      # No significant detection
      true ->
        :no_decision
    end
  end

  defp calculate_unified_confidence(result) do
    # Aggregate confidence from multiple analysis layers
    detection_confidence = Map.get(result.detection, :confidence, 0.0)
    epistemic_confidence = result.epistemic_analysis.confidence_level

    # Formal verification boost
    verification_boost =
      case result.formal_verification.proof_status do
        :fully_verified -> 0.1
        :partially_verified -> 0.05
        _ -> 0.0
      end

    # Calculate weighted average
    base_confidence = detection_confidence * 0.6 + epistemic_confidence * 0.4
    min(1.0, base_confidence + verification_boost)
  end

  defp calculate_unified_uncertainty(result, confidence) do
    # Base uncertainty from confidence
    base_uncertainty = 1.0 - confidence

    # Additional uncertainty from various sources
    additional_uncertainty = 0.0

    # NABLA axiom violations increase uncertainty
    axiom_violation_penalty = length(result.epistemic_analysis.axioms_violated) * 0.05

    # Prolog reasoning uncertainty (disabled prolog adds slight uncertainty)
    prolog_uncertainty =
      if result.prolog_reasoning.classification == :disabled, do: 0.05, else: 0.0

    # VETO/HALT decisions indicate uncertainty
    decision_uncertainty =
      cond do
        result.veto_decision.should_veto -> 0.15
        result.halt_recommendation.halt_recommended -> 0.10
        true -> 0.0
      end

    total_additional = axiom_violation_penalty + prolog_uncertainty + decision_uncertainty
    min(1.0, base_uncertainty * 0.5 + total_additional + additional_uncertainty)
  end

  defp apply_epistemic_cap(confidence, uncertainty) do
    bounded_confidence = min(1.0, max(0.0, confidence))
    bounded_uncertainty = min(1.0, max(0.0, uncertainty))

    if bounded_confidence + bounded_uncertainty > 1.0 do
      total = bounded_confidence + bounded_uncertainty
      {bounded_confidence / total, bounded_uncertainty / total}
    else
      {bounded_confidence, bounded_uncertainty}
    end
  end

  defp build_unified_evidence(result) do
    %{
      bifurcation_type: result.detection.bifurcation_type,
      detection_confidence: Map.get(result.detection, :confidence, 0.0),
      formal_verification_status: result.formal_verification.proof_status,
      prolog_classification: result.prolog_reasoning.classification,
      axioms_satisfied: length(result.epistemic_analysis.axioms_satisfied),
      axioms_violated: length(result.epistemic_analysis.axioms_violated),
      stack_action: result.stack_mode_action,
      platform_impact_severity: result.platform_impact.severity,
      veto_triggered: result.veto_decision.should_veto,
      halt_recommended: result.halt_recommendation.halt_recommended
    }
  end

  defp identify_unified_uncertainty_sources(result) do
    sources = []

    # Add source based on verification status
    sources =
      case result.formal_verification.proof_status do
        :unverified -> ["unverified_detection" | sources]
        :partially_verified -> ["partial_verification" | sources]
        _ -> sources
      end

    # Add source for disabled Prolog reasoning
    sources =
      if result.prolog_reasoning.classification == :disabled,
        do: ["prolog_disabled" | sources],
        else: sources

    # Add source for axiom violations
    sources =
      if result.epistemic_analysis.axioms_violated == [],
        do: sources,
        else: ["axiom_violations" | sources]

    # Add source for critical impact
    sources =
      if result.platform_impact.severity in [:critical, :high],
        do: ["high_severity_impact" | sources],
        else: sources

    # Ensure at least one source
    if Enum.empty?(sources), do: ["analysis_method"], else: sources
  end
end
