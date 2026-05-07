defmodule PrismaticBifurcation.Supreme do
  @moduledoc """
  Supreme Integration Module for Platform-Wide Bifurcation Consciousness.

  This module provides the unified entry point for all supreme bifurcation
  integration capabilities across the Prismatic Platform.

  ## Philosophy

  > "At the bifurcation point, the entire platform must become aware.
  >  Supreme integration ensures collective consciousness of critical transitions."

  ## Integration Matrix

  | Component | Integration | Status |
  |-----------|-------------|--------|
  | Lean4 + Trinity Bridge | Formal verification | ACTIVE |
  | Prolog + Logic System | Declarative reasoning | ACTIVE |
  | Stack Mode + Conversations | Hard bifurcation stops | ACTIVE |
  | NABLA + Epistemic Engine | 16-level pipeline | ACTIVE |
  | AIAD + Agents | Bifurcation-aware coordination | ACTIVE |
  | Quality Gates | Quality enforcement | ACTIVE |
  | MCP Integration | External services | ACTIVE |
  | LiveView Dashboard | Real-time monitoring | ACTIVE |

  ## Quick Start

      # Full platform analysis
      {:ok, result} = PrismaticBifurcation.Supreme.analyze(data)

      # Check Stack Mode frame advance
      action = PrismaticBifurcation.Supreme.check_stack_advance(frame_id, context)

      # Get platform status
      status = PrismaticBifurcation.Supreme.status()

      # Validate through Trinity Gate
      {:ok, _} = PrismaticBifurcation.Supreme.trinity_validate(entity)

  """

  alias PrismaticBifurcation.Supreme.{
    AIADIntegration,
    MCPServices,
    NABLAPipelineIntegration,
    QualityGateIntegration,
    StackModeIntegration,
    UnifiedEngine
  }

  # ============================================================================
  # Main API
  # ============================================================================

  @doc """
  Perform comprehensive bifurcation analysis with full platform integration.

  This is the primary entry point that leverages ALL integration capabilities:
  - Lean4 formal verification
  - Prolog reasoning
  - NABLA epistemic pipeline
  - Stack Mode awareness
  - VETO/HALT evaluation

  ## Parameters

  - `data` - Time series or state data to analyze
  - `opts` - Analysis options

  ## Options

  - `:require_verification` - Require Lean4 verification (default: true)
  - `:require_prolog` - Require Prolog reasoning (default: true)
  - `:frame_id` - Current Stack Mode frame (if in conversation)
  - `:agent_id` - Requesting agent ID
  - `:confidence_threshold` - Confidence threshold (default: 0.80)

  ## Returns

  Comprehensive result including detection, verification, and platform impact.

  ## Examples

      # Basic analysis
      {:ok, result} = Supreme.analyze([0.5, 0.6, 0.7, 0.8, 0.9])

      # With Stack Mode integration
      {:ok, result} = Supreme.analyze(data, frame_id: 5, agent_id: "claude")

  """
  @spec analyze(list() | map(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(data, opts \\ []) do
    context = build_context(opts)
    UnifiedEngine.analyze(ensure_engine(), data, context)
  end

  @doc """
  Quick analysis without full verification (optimized for real-time monitoring).
  """
  @spec quick_analyze(list(), keyword()) :: {:ok, map()} | {:error, term()}
  def quick_analyze(data, opts \\ []) do
    UnifiedEngine.quick_analyze(ensure_engine(), data, opts)
  end

  @doc """
  Get current platform-wide bifurcation status.

  Returns health indicators, active bifurcations, alerts, and integration status.
  """
  @spec status() :: map()
  def status do
    UnifiedEngine.platform_status(ensure_engine())
  end

  # ============================================================================
  # Stack Mode Integration
  # ============================================================================

  @doc """
  Check if a Stack Mode frame can safely advance.

  This should be called before EVERY frame transition in conversations
  to ensure bifurcation awareness.

  ## Returns

  - `{:continue, metadata}` - Safe to advance
  - `{:hard_stop, reason, data}` - MUST NOT advance
  - `{:checkpoint_required, metadata}` - Create checkpoint first
  - `{:fork_required, branches}` - Exploration needed

  """
  @spec check_stack_advance(non_neg_integer(), map()) ::
          {:continue, map()}
          | {:hard_stop, atom(), map()}
          | {:checkpoint_required, map()}
          | {:fork_required, list()}
  def check_stack_advance(frame_id, context) do
    StackModeIntegration.check_frame_advance(frame_id, context)
  end

  @doc """
  Force a hard stop on the conversation stack.
  """
  @spec force_hard_stop(non_neg_integer(), atom(), map()) :: :ok
  def force_hard_stop(frame_id, reason, metadata \\ %{}) do
    StackModeIntegration.force_hard_stop(frame_id, reason, metadata)
  end

  @doc """
  Create a bifurcation checkpoint in the conversation stack.
  """
  @spec create_checkpoint(non_neg_integer(), String.t(), map()) ::
          {:ok, String.t()} | {:error, term()}
  def create_checkpoint(frame_id, name, metadata \\ %{}) do
    StackModeIntegration.create_bifurcation_checkpoint(frame_id, name, metadata)
  end

  @doc """
  Create a fork for exploring multiple bifurcation paths.
  """
  @spec create_fork(non_neg_integer(), list()) :: {:ok, list()} | {:error, term()}
  def create_fork(frame_id, branch_descriptions) do
    StackModeIntegration.create_bifurcation_fork(frame_id, branch_descriptions)
  end

  # ============================================================================
  # VETO and HALT Authority
  # ============================================================================

  @doc """
  Evaluate VETO authority for a proposed action.

  Returns whether the action should be vetoed based on NM/ND doctrine.
  """
  @spec evaluate_veto(map()) :: map()
  def evaluate_veto(decision_context) do
    UnifiedEngine.evaluate_veto(ensure_engine(), decision_context)
  end

  @doc """
  Get HALT recommendation for current context.

  Returns whether halting is recommended over acting.
  """
  @spec evaluate_halt(map()) :: map()
  def evaluate_halt(action_context) do
    UnifiedEngine.evaluate_halt(ensure_engine(), action_context)
  end

  # ============================================================================
  # Trinity Gate Validation
  # ============================================================================

  @doc """
  Validate an entity through the Trinity Gate (4-layer verification).

  Layers:
  1. Structural Consistency (Graph Theory)
  2. Logical Consistency (Rule-Based + Prolog)
  3. Formal Necessity (Modal Logic + Lean4)
  4. Consciousness Gate (Meta-Cognitive)

  All 4 layers must pass for validation success.
  """
  @spec trinity_validate(map()) :: {:ok, map()} | {:error, atom(), String.t()}
  def trinity_validate(entity) do
    UnifiedEngine.trinity_gate_validate(ensure_engine(), entity)
  end

  # ============================================================================
  # NABLA Epistemic Pipeline
  # ============================================================================

  @doc """
  Process detection through the full 16-level NABLA epistemic pipeline.

  This is the comprehensive epistemic processing path ensuring proper
  belief formation, validation, and verification through all levels.
  """
  @spec process_epistemic_pipeline(map(), map()) :: {:ok, map()}
  def process_epistemic_pipeline(detection, context \\ %{}) do
    NABLAPipelineIntegration.process_full_pipeline(detection, context)
  end

  @doc """
  Validate detection against NABLA 7 axioms.
  """
  @spec validate_axioms(map()) :: {:ok, map()} | {:violation, atom(), String.t()}
  def validate_axioms(detection) do
    NABLAPipelineIntegration.validate_axioms(detection)
  end

  # ============================================================================
  # AIAD Agent Integration
  # ============================================================================

  @doc """
  Validate an agent's decision against bifurcation risks.

  Should be called by agents before executing significant decisions.
  """
  @spec validate_agent_decision(String.t(), map()) ::
          {:ok, :proceed}
          | {:ok, :proceed_with_caution, list()}
          | {:blocked, atom(), String.t()}
  def validate_agent_decision(agent_id, decision) do
    AIADIntegration.validate_agent_decision(agent_id, decision)
  end

  @doc """
  Register an agent for bifurcation notifications.
  """
  @spec register_agent(String.t(), keyword()) :: :ok
  def register_agent(agent_id, opts \\ []) do
    AIADIntegration.register_agent(agent_id, opts)
  end

  @doc """
  Broadcast a bifurcation alert to all registered agents.
  """
  @spec broadcast_alert(map()) :: :ok
  def broadcast_alert(alert) do
    AIADIntegration.broadcast_bifurcation_alert(alert)
  end

  @doc """
  Trigger emergency protocol for critical bifurcation.
  """
  @spec trigger_emergency(map()) :: {:ok, map()}
  def trigger_emergency(event) do
    AIADIntegration.trigger_emergency_protocol(event)
  end

  # ============================================================================
  # Quality Gate Integration
  # ============================================================================

  @doc """
  Check quality gate with bifurcation awareness.
  """
  @spec check_quality_gate(atom(), map()) ::
          {:pass, map()}
          | {:pass_with_conditions, list(), map()}
          | {:block, String.t(), map()}
  def check_quality_gate(operation, context) do
    QualityGateIntegration.check_gate(operation, context)
  end

  @doc """
  Get current quality gate level based on bifurcation state.
  """
  @spec get_gate_level() :: atom()
  def get_gate_level do
    QualityGateIntegration.get_current_gate_level()
  end

  @doc """
  Pre-commit quality gate check.
  """
  @spec pre_commit_check(map()) ::
          {:pass, map()}
          | {:pass_with_conditions, list(), map()}
          | {:block, String.t(), map()}
  def pre_commit_check(commit_context) do
    QualityGateIntegration.pre_commit_check(commit_context)
  end

  # ============================================================================
  # MCP Services
  # ============================================================================

  @doc """
  Get MCP tool definitions for bifurcation services.
  """
  @spec mcp_tools() :: list(map())
  def mcp_tools do
    MCPServices.tool_definitions()
  end

  @doc """
  Handle an MCP tool call.
  """
  @spec handle_mcp_call(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def handle_mcp_call(tool_name, arguments) do
    MCPServices.handle_tool_call(tool_name, arguments)
  end

  # ============================================================================
  # Helpers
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

  defp build_context(opts) do
    %{
      source: Keyword.get(opts, :source, :api),
      session_id: Keyword.get(opts, :session_id),
      frame_id: Keyword.get(opts, :frame_id),
      agent_id: Keyword.get(opts, :agent_id),
      conversation_stack: Keyword.get(opts, :conversation_stack),
      epistemic_level: Keyword.get(opts, :epistemic_level, 0),
      confidence_threshold: Keyword.get(opts, :confidence_threshold, 0.80),
      require_formal_verification: Keyword.get(opts, :require_verification, true),
      require_prolog_reasoning: Keyword.get(opts, :require_prolog, true)
    }
  end
end
