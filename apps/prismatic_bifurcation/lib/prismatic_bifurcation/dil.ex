defmodule PrismaticBifurcation.DIL do
  @moduledoc """
  Decision Integrity Layer (DIL) - Bidirectional Implementation.

  The DIL provides a comprehensive framework for decision validation,
  execution monitoring, and outcome learning integrated with the
  Prismatic Platform's orchestration system.

  ## Architecture

  ```
                           ┌───────────────────────┐
                           │     DIL Facade        │
                           │   (This Module)       │
                           └───────────┬───────────┘
                                       │
           ┌───────────────────────────┼───────────────────────────┐
           │                           │                           │
           v                           v                           v
  ┌─────────────────┐      ┌─────────────────┐      ┌─────────────────┐
  │  Bidirectional  │      │    Orchestrate  │      │     NABLA       │
  │   Validator     │      │   Integration   │      │   Epistemic     │
  └────────┬────────┘      └────────┬────────┘      └────────┬────────┘
           │                        │                        │
           v                        v                        v
  ┌─────────────────┐      ┌─────────────────┐      ┌─────────────────┐
  │ DecisionEnvelope│      │   Orchestrator  │      │  Axiom Enforce  │
  │  + Invariants   │      │    Dispatch     │      │  + Trinity Gate │
  └─────────────────┘      └─────────────────┘      └─────────────────┘
           │                        │                        │
           └────────────────────────┼────────────────────────┘
                                    │
                                    v
                        ┌───────────────────────┐
                        │ Mycelial Propagation  │
                        │  (Cross-Domain Sync)  │
                        └───────────────────────┘
  ```

  ## Components

  1. **BidirectionalValidator** - Full lifecycle validation
  2. **OrchestrateIntegration** - Orchestrator command integration
  3. **NablaEpistemic** - Epistemic uncertainty handling
  4. **MycelialPropagation** - Cross-domain decision sync

  ## Bidirectional Flow

  ```
  User Request ─────> Inbound Validation ─────> Pre-Execution
       ^                                              |
       |                                              v
  Feedback ◄───── Post-Execution ◄───── Execute with Checkpoints
  ```

  ## NABLA Integration

  All decisions validated against the 7 NABLA axioms:
  - Signal Plurality (min 2 independent signals)
  - Contradiction Evidence (preserve contradictions)
  - Absence Informative (track missing signals)
  - Time Decay (confidence decays)
  - Unknown Valid ("unknown" is valid state)
  - Source Independence (weight independent sources)
  - Provenance Mandatory (full traceability)

  ## Confidence Gating

  Decisions gated by confidence thresholds:
  | Context | Threshold (tau) |
  |---------|-----------------|
  | Critical Decisions | 0.95 |
  | Standard Operations | 0.80 |
  | Exploratory Analysis | 0.60 |
  | Research Queries | 0.50 |

  ## Usage

      # Full DIL lifecycle for orchestration
      {:ok, result} = DIL.execute_orchestration(command, opts)

      # Validate decision with NABLA
      {:ok, assessment} = DIL.assess_decision(context)

      # Propagate decision across domains
      {:ok, propagation} = DIL.propagate(envelope, domains)

  ## Documentation

  See component modules for detailed documentation:
  - `PrismaticBifurcation.DIL.BidirectionalValidator`
  - `PrismaticBifurcation.DIL.OrchestrateIntegration`
  - `PrismaticBifurcation.DIL.NablaEpistemic`
  - `PrismaticBifurcation.DIL.MycelialPropagation`

  """

  alias PrismaticBifurcation.DIL.{
    BidirectionalValidator,
    MycelialPropagation,
    NablaEpistemic,
    OrchestrateIntegration
  }

  alias PrismaticBifurcation.DecisionEnvelope

  # ---------------------------------------------------------------------------
  # Orchestration Integration
  # ---------------------------------------------------------------------------

  @doc """
  Execute orchestration command with full DIL lifecycle.

  This is the primary entry point for DIL-compliant orchestration.

  ## Parameters

  - `command` - Orchestration command map with :type, :payload, :context
  - `opts` - Execution options:
    - `:confidence_threshold` - Minimum confidence (default: 0.80)
    - `:enable_propagation` - Enable mycelial propagation (default: true)
    - `:enable_rollback` - Enable rollback points (default: true)

  ## Returns

  - `{:ok, result}` - Execution completed with DIL envelope
  - `{:error, reason}` - Execution failed

  ## Examples

      iex> command = %{type: "ir_analysis", payload: %{target: "example.com"}, context: %{}}
      iex> {:ok, result} = DIL.execute_orchestration(command)
      iex> result.success
      true

  """
  @spec execute_orchestration(map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def execute_orchestration(command, opts \\ []) do
    # Execute with DIL
    case OrchestrateIntegration.dispatch_with_dil(command, opts) do
      {:ok, result} ->
        # Propagate decision if enabled
        if Keyword.get(opts, :enable_propagation, true) do
          propagate_result(result.envelope)
        end

        {:ok, result}

      error ->
        error
    end
  end

  @doc """
  Pre-validate orchestration command without execution.

  ## Parameters

  - `command` - Command to validate

  ## Returns

  - `{:ok, validation_result}` - Validation complete
  - `{:error, reason}` - Validation failed

  """
  @spec pre_validate_command(map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def pre_validate_command(command, opts \\ []) do
    OrchestrateIntegration.pre_validate_command(command, opts)
  end

  # ---------------------------------------------------------------------------
  # Epistemic Assessment
  # ---------------------------------------------------------------------------

  @doc """
  Perform comprehensive epistemic assessment of a decision.

  ## Parameters

  - `context` - Decision context with signals, alternatives, constraints

  ## Returns

  - `{:ok, assessment}` - Assessment complete
  - `{:error, reason}` - Assessment failed

  """
  @spec assess_decision(map()) :: {:ok, map()} | {:error, term()}
  def assess_decision(context) do
    NablaEpistemic.assess_decision(context)
  end

  @doc """
  Analyze counterfactual scenarios for a decision.

  ## Parameters

  - `decision` - Primary decision
  - `alternatives` - List of alternatives

  ## Returns

  - `{:ok, analysis}` - Analysis complete

  """
  @spec analyze_counterfactuals(map(), [map()]) :: {:ok, map()}
  def analyze_counterfactuals(decision, alternatives) do
    NablaEpistemic.analyze_counterfactuals(decision, alternatives)
  end

  @doc """
  Execute decision with confidence gating.

  ## Parameters

  - `decision` - Decision to execute
  - `execution_fn` - Function to execute
  - `opts` - Options including :tau threshold

  ## Returns

  - `{:ok, result}` - Gate passed, execution succeeded
  - `{:gate_failed, gating_result}` - Confidence below threshold
  - `{:error, reason}` - Execution failed

  """
  @spec execute_gated(map(), (-> term()), keyword()) ::
          {:ok, term()} | {:gate_failed, map()} | {:error, term()}
  def execute_gated(decision, execution_fn, opts \\ []) do
    NablaEpistemic.execute_gated(decision, execution_fn, opts)
  end

  # ---------------------------------------------------------------------------
  # Bidirectional Validation
  # ---------------------------------------------------------------------------

  @doc """
  Create a validation context for bidirectional validation.

  ## Parameters

  - `opts` - Context options

  ## Returns

  Validation context ready for inbound validation.

  """
  @spec create_validation_context(map()) :: map()
  def create_validation_context(opts) do
    BidirectionalValidator.create_context(opts)
  end

  @doc """
  Validate inbound request.

  ## Parameters

  - `context` - Validation context
  - `request` - Inbound request

  ## Returns

  - `{:ok, updated_context}` - Validation passed
  - `{:error, reason}` - Validation failed

  """
  @spec validate_inbound(map(), map()) :: {:ok, map()} | {:error, term()}
  def validate_inbound(context, request) do
    BidirectionalValidator.validate_inbound(context, request)
  end

  @doc """
  Perform rollback to previous state.

  ## Parameters

  - `context` - Validation context
  - `reason` - Reason for rollback

  ## Returns

  - `{:ok, rolled_back_context}` - Rollback successful
  - `{:error, reason}` - Rollback failed

  """
  @spec rollback(map(), String.t()) :: {:ok, map()} | {:error, term()}
  def rollback(context, reason) do
    BidirectionalValidator.perform_rollback(context, reason)
  end

  # ---------------------------------------------------------------------------
  # Mycelial Propagation
  # ---------------------------------------------------------------------------

  @doc """
  Propagate decision envelope to target domains.

  ## Parameters

  - `envelope` - DecisionEnvelope to propagate
  - `target_domains` - List of target domains

  ## Returns

  - `{:ok, propagation_result}` - Propagation complete
  - `{:error, reason}` - Propagation failed

  """
  @spec propagate(DecisionEnvelope.t(), [atom()]) ::
          {:ok, map()} | {:error, term()}
  def propagate(envelope, target_domains) do
    ensure_propagation_server()
    MycelialPropagation.propagate(envelope, target_domains)
  end

  @doc """
  Broadcast decision envelope to all domains.

  ## Parameters

  - `envelope` - DecisionEnvelope to broadcast
  - `mode` - Broadcast mode (:all, :active, :relevant)

  ## Returns

  - `{:ok, propagation_result}` - Broadcast complete

  """
  @spec broadcast(DecisionEnvelope.t(), atom()) ::
          {:ok, map()} | {:error, term()}
  def broadcast(envelope, mode \\ :all) do
    ensure_propagation_server()
    MycelialPropagation.broadcast_decision(envelope, mode)
  end

  @doc """
  Subscribe to mycelial propagation.

  ## Parameters

  - `domain` - Domain identifier
  - `callback` - Callback function

  """
  @spec subscribe(atom(), function()) :: :ok
  def subscribe(domain, callback) do
    ensure_propagation_server()
    MycelialPropagation.subscribe(domain, callback)
  end

  @doc """
  Get mycelial network status.

  ## Returns

  Network health and statistics.

  """
  @spec network_status() :: map()
  def network_status do
    ensure_propagation_server()
    MycelialPropagation.network_status()
  end

  # ---------------------------------------------------------------------------
  # NABLA Helpers
  # ---------------------------------------------------------------------------

  @doc """
  Check signal plurality for NABLA compliance.

  ## Parameters

  - `signals` - List of signals

  ## Returns

  - `{:ok, :plural}` - Plurality satisfied
  - `{:error, :insufficient_signals}` - Not enough signals

  """
  @spec check_signal_plurality([map()]) ::
          {:ok, :plural} | {:error, :insufficient_signals}
  def check_signal_plurality(signals) do
    NablaEpistemic.check_signal_plurality(signals)
  end

  @doc """
  Apply time decay to decision confidence.

  ## Parameters

  - `decision` - Decision with confidence and timestamp

  ## Returns

  Decision with decayed confidence.

  """
  @spec apply_time_decay(map()) :: map()
  def apply_time_decay(decision) do
    NablaEpistemic.apply_time_decay(decision)
  end

  @doc """
  Preserve contradiction evidence.

  ## Parameters

  - `decision` - Primary decision
  - `contradicting_signals` - Signals that contradict

  ## Returns

  Decision with contradictions preserved.

  """
  @spec preserve_contradictions(map(), [map()]) :: map()
  def preserve_contradictions(decision, contradicting_signals) do
    NablaEpistemic.preserve_contradictions(decision, contradicting_signals)
  end

  @doc """
  Build full provenance chain for decision.

  ## Parameters

  - `context` - Decision context

  ## Returns

  List of provenance entries.

  """
  @spec build_provenance(map()) :: [map()]
  def build_provenance(context) do
    NablaEpistemic.build_full_provenance(context)
  end

  # ---------------------------------------------------------------------------
  # DecisionEnvelope Creation
  # ---------------------------------------------------------------------------

  @doc """
  Create DIL-compliant DecisionEnvelope from validation context.

  ## Parameters

  - `context` - Completed validation context

  ## Returns

  - `{:ok, envelope}` - DIL-compliant envelope
  - `{:error, reason}` - Creation failed

  """
  @spec to_envelope(map()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def to_envelope(context) do
    BidirectionalValidator.to_decision_envelope(context)
  end

  @doc """
  Create DIL envelope from epistemic assessment.

  ## Parameters

  - `assessment` - Epistemic assessment
  - `payload` - Decision payload

  ## Returns

  - `{:ok, envelope}` - DIL-compliant envelope
  - `{:error, reason}` - Creation failed

  """
  @spec assessment_to_envelope(map(), map()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  def assessment_to_envelope(assessment, payload) do
    NablaEpistemic.to_decision_envelope(assessment, payload)
  end

  # ---------------------------------------------------------------------------
  # Bifurcation Analysis
  # ---------------------------------------------------------------------------

  @doc """
  Analyze bifurcation risk for orchestration command.

  ## Parameters

  - `command` - Orchestration command

  ## Returns

  - `{:ok, analysis}` - Analysis complete
  - `{:error, reason}` - Analysis failed

  """
  @spec analyze_bifurcation_risk(map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def analyze_bifurcation_risk(command, opts \\ []) do
    OrchestrateIntegration.analyze_bifurcation_risk(command, opts)
  end

  @doc """
  Evaluate VETO authority for command.

  ## Parameters

  - `command` - Orchestration command
  - `context` - DIL validation context

  ## Returns

  - `{:proceed, analysis}` - Command may proceed
  - `{:veto, veto_type, details}` - Command vetoed

  """
  @spec evaluate_veto(map(), map()) ::
          {:proceed, map()} | {:veto, atom(), map()}
  def evaluate_veto(command, context) do
    OrchestrateIntegration.evaluate_veto(command, context)
  end

  # ---------------------------------------------------------------------------
  # Private Helpers
  # ---------------------------------------------------------------------------

  defp propagate_result(envelope) do
    # Get relevant domains based on decision type
    domains = case envelope.decision_type do
      :bifurcation_detected -> [:agents, :safety, :orchestration]
      :veto -> [:safety, :orchestration]
      :halt -> [:safety, :orchestration]
      :state_change -> [:storage, :agents]
      _ -> [:agents]
    end

    # Async propagation
    Task.start(fn ->
      propagate(envelope, domains)
    end)
  end

  defp ensure_propagation_server do
    case Process.whereis(MycelialPropagation) do
      nil ->
        {:ok, _pid} = MycelialPropagation.start_link()
        :ok
      _pid ->
        :ok
    end
  end
end
