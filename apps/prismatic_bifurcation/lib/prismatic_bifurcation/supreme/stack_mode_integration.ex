defmodule PrismaticBifurcation.Supreme.StackModeIntegration do
  @moduledoc """
  Stack-Based Conversation Mode Integration for Bifurcation Detection.

  This module bridges the bifurcation detection system with the Stack-Based
  Conversation Mode, enabling hard bifurcation stops that prevent potentially
  catastrophic decisions from propagating through conversation frames.

  ## Philosophy

  > "At a bifurcation point, the conversation must STOP.
  >  No frame should advance when the future is fundamentally uncertain."

  ## Hard Stop Types

  1. **CRITICAL_BIFURCATION** - Immediate stack freeze
  2. **EPISTEMIC_COLLAPSE** - Confidence dropped below threshold
  3. **VETO_TRIGGERED** - NM/ND authority invoked veto
  4. **AXIOM_VIOLATION** - NABLA axiom breach detected
  5. **TRINITY_FAILURE** - Trinity Gate validation failed

  ## Integration Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────┐
  │                    STACK MODE INTEGRATION                           │
  ├─────────────────────────────────────────────────────────────────────┤
  │ Frame N   →  Bifurcation Check  →  Continue/Stop/Fork Decision     │
  │                    ↓                                                │
  │            Detection Engine                                         │
  │                    ↓                                                │
  │ HARD STOP ←  Critical Event   │  CHECKPOINT ← High Severity        │
  │ FORK      ←  Exploration Needed                                    │
  └─────────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Check before advancing frame
      case StackModeIntegration.check_frame_advance(frame_id, context) do
        {:continue, _} -> advance_frame()
        {:hard_stop, reason, data} -> handle_hard_stop(reason, data)
        {:checkpoint_required, _} -> create_checkpoint()
        {:fork_required, branches} -> handle_fork(branches)
      end

  """

  require Logger

  alias PrismaticBifurcation.Supreme.UnifiedEngine
  alias PrismaticBifurcation.Nabla.AxiomEnforcement

  # ============================================================================
  # Types
  # ============================================================================

  @type frame_id :: non_neg_integer()
  @type session_id :: String.t()

  @type frame_context :: %{
          frame_id: frame_id(),
          session_id: session_id(),
          parent_frame: frame_id() | nil,
          user_input: String.t(),
          assistant_output: String.t() | nil,
          assumptions: list(),
          decisions: list(),
          timestamp: DateTime.t()
        }

  @type hard_stop_reason ::
          :critical_bifurcation
          | :epistemic_collapse
          | :veto_triggered
          | :axiom_violation
          | :trinity_failure

  @type advance_result ::
          {:continue, map()}
          | {:hard_stop, hard_stop_reason(), map()}
          | {:checkpoint_required, map()}
          | {:fork_required, list()}

  @type bifurcation_frame :: %{
          frame_id: frame_id(),
          detection: map(),
          severity: atom(),
          action_taken: atom(),
          timestamp: DateTime.t()
        }

  # ============================================================================
  # Frame Advancement Control
  # ============================================================================

  @doc """
  Check if a stack frame can safely advance.

  This is the primary gate that should be called before EVERY frame transition
  in Stack-Based Conversation Mode. It performs comprehensive bifurcation
  analysis and returns the appropriate action.

  ## Parameters

  - `frame_id` - Current frame identifier
  - `context` - Frame context including user input, assumptions, and decisions

  ## Returns

  - `{:continue, metadata}` - Safe to advance
  - `{:hard_stop, reason, data}` - MUST NOT advance, critical bifurcation
  - `{:checkpoint_required, metadata}` - Create checkpoint before advancing
  - `{:fork_required, branches}` - Multiple paths need exploration

  """
  @spec check_frame_advance(frame_id(), frame_context()) :: advance_result()
  def check_frame_advance(frame_id, context) do
    Logger.debug("[StackModeIntegration] Checking frame #{frame_id} for bifurcation")

    # Build analysis data from frame context
    analysis_data = extract_analysis_data(context)

    # Get unified engine (start if not running)
    engine = ensure_engine_running()

    # Perform bifurcation analysis
    analysis_context = build_analysis_context(frame_id, context)

    case UnifiedEngine.analyze(engine, analysis_data, analysis_context) do
      {:ok, result} ->
        evaluate_frame_decision(frame_id, result, context)

      {:error, reason} ->
        Logger.error("[StackModeIntegration] Analysis failed: #{inspect(reason)}")
        # Fail safe - require checkpoint on analysis failure
        {:checkpoint_required, %{reason: :analysis_failed, error: reason}}
    end
  end

  @doc """
  Force a hard stop on the current stack.

  Called when external conditions require immediate conversation halt,
  such as emergency protocol activation or critical system events.

  ## Parameters

  - `frame_id` - Frame where stop is triggered
  - `reason` - Reason for the hard stop
  - `metadata` - Additional context for the stop

  """
  @spec force_hard_stop(frame_id(), hard_stop_reason(), map()) :: :ok
  def force_hard_stop(frame_id, reason, metadata \\ %{}) do
    Logger.warning(
      "[StackModeIntegration] HARD STOP forced on frame #{frame_id}: #{reason}"
    )

    # Broadcast hard stop event
    broadcast_hard_stop_event(frame_id, reason, metadata)

    # Record in frame history
    record_bifurcation_frame(frame_id, %{
      detection: %{bifurcation_type: :forced_stop},
      severity: :critical,
      action_taken: :hard_stop,
      reason: reason,
      metadata: metadata
    })

    :ok
  end

  @doc """
  Create a bifurcation checkpoint at the current frame.

  This saves the current state so the conversation can be restored
  if the bifurcation path proves suboptimal.

  """
  @spec create_bifurcation_checkpoint(frame_id(), String.t(), map()) ::
          {:ok, checkpoint_id :: String.t()} | {:error, term()}
  def create_bifurcation_checkpoint(frame_id, name, metadata \\ %{}) do
    checkpoint_id = generate_checkpoint_id(frame_id, name)

    checkpoint_data = %{
      id: checkpoint_id,
      frame_id: frame_id,
      name: name,
      metadata: metadata,
      timestamp: DateTime.utc_now(),
      type: :bifurcation_checkpoint
    }

    # Store checkpoint (using ETS for now, could be persisted)
    :ets.insert(bifurcation_checkpoints_table(), {checkpoint_id, checkpoint_data})

    Logger.info(
      "[StackModeIntegration] Checkpoint created: #{checkpoint_id} at frame #{frame_id}"
    )

    {:ok, checkpoint_id}
  end

  @doc """
  Restore conversation to a bifurcation checkpoint.
  """
  @spec restore_checkpoint(String.t()) ::
          {:ok, frame_context()} | {:error, :not_found}
  def restore_checkpoint(checkpoint_id) do
    case :ets.lookup(bifurcation_checkpoints_table(), checkpoint_id) do
      [{^checkpoint_id, checkpoint_data}] ->
        Logger.info("[StackModeIntegration] Restoring checkpoint: #{checkpoint_id}")
        {:ok, checkpoint_data}

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Create a fork for exploring multiple bifurcation paths.

  Returns branch identifiers that can be used to track parallel
  exploration of different decision paths.

  """
  @spec create_bifurcation_fork(frame_id(), list()) ::
          {:ok, list()} | {:error, term()}
  def create_bifurcation_fork(frame_id, branch_descriptions) do
    branches =
      branch_descriptions
      |> Enum.with_index()
      |> Enum.map(fn {description, idx} ->
        branch_id = "fork_#{frame_id}_#{idx}_#{:erlang.unique_integer([:positive])}"

        %{
          branch_id: branch_id,
          parent_frame: frame_id,
          description: description,
          status: :exploring,
          created_at: DateTime.utc_now()
        }
      end)

    # Store branches
    Enum.each(branches, fn branch ->
      :ets.insert(bifurcation_branches_table(), {branch.branch_id, branch})
    end)

    Logger.info(
      "[StackModeIntegration] Fork created at frame #{frame_id} with #{length(branches)} branches"
    )

    {:ok, branches}
  end

  # ============================================================================
  # Frame Decision Evaluation
  # ============================================================================

  defp evaluate_frame_decision(frame_id, result, context) do
    # Check for immediate hard stop conditions
    case check_hard_stop_conditions(result) do
      {:hard_stop, reason} ->
        handle_hard_stop_decision(frame_id, reason, result, context)

      :ok ->
        evaluate_non_critical_decision(frame_id, result, context)
    end
  end

  defp check_hard_stop_conditions(result) do
    cond do
      # Critical bifurcation detected
      result.platform_impact.severity == :critical ->
        {:hard_stop, :critical_bifurcation}

      # VETO triggered
      result.veto_decision.should_veto ->
        {:hard_stop, :veto_triggered}

      # Trinity Gate failed
      match?({:error, _, _}, result[:trinity_validation]) ->
        {:hard_stop, :trinity_failure}

      # Epistemic collapse (confidence below emergency threshold)
      result.epistemic_analysis.confidence_level < 0.30 ->
        {:hard_stop, :epistemic_collapse}

      # NABLA axiom violations present
      length(result.epistemic_analysis.axioms_violated) > 2 ->
        {:hard_stop, :axiom_violation}

      true ->
        :ok
    end
  end

  defp handle_hard_stop_decision(frame_id, reason, result, _context) do
    Logger.warning(
      "[StackModeIntegration] HARD STOP at frame #{frame_id}: #{reason}"
    )

    # Record the hard stop
    record_bifurcation_frame(frame_id, %{
      detection: result.detection,
      severity: :critical,
      action_taken: :hard_stop,
      reason: reason
    })

    # Broadcast the hard stop
    broadcast_hard_stop_event(frame_id, reason, result)

    {:hard_stop, reason,
     %{
       frame_id: frame_id,
       detection: result.detection,
       veto_decision: result.veto_decision,
       halt_recommendation: result.halt_recommendation,
       platform_impact: result.platform_impact,
       recovery_options: generate_recovery_options(reason, result)
     }}
  end

  defp evaluate_non_critical_decision(frame_id, result, context) do
    cond do
      # Stack mode action requires checkpoint
      result.stack_mode_action == :checkpoint ->
        {:checkpoint_required,
         %{
           frame_id: frame_id,
           reason: :bifurcation_detected,
           detection: result.detection,
           recommended_name: "bifurcation_#{frame_id}_#{result.detection.bifurcation_type}"
         }}

      # Fork required for exploration
      result.stack_mode_action == :fork_required ->
        branches = generate_fork_branches(result)
        {:fork_required, branches}

      # HALT recommended but not critical
      result.halt_recommendation.halt_recommended ->
        {:checkpoint_required,
         %{
           frame_id: frame_id,
           reason: :halt_recommended,
           halt_type: result.halt_recommendation.halt_type,
           expected_value_analysis: result.halt_recommendation.expected_value_analysis
         }}

      # Safe to continue
      true ->
        {:continue,
         %{
           frame_id: frame_id,
           bifurcation_status: result.detection.bifurcation_type,
           confidence: result.epistemic_analysis.confidence_level,
           verified: result.formal_verification.verified
         }}
    end
  end

  # ============================================================================
  # Recovery and Branch Management
  # ============================================================================

  defp generate_recovery_options(reason, result) do
    base_options = [
      %{
        action: :restore_checkpoint,
        description: "Restore to the most recent checkpoint before the bifurcation"
      },
      %{
        action: :investigate,
        description: "Analyze the bifurcation in detail before proceeding"
      }
    ]

    reason_specific =
      case reason do
        :critical_bifurcation ->
          [
            %{
              action: :wait_stabilization,
              description: "Wait for system to stabilize (#{result.detection.bifurcation_type})"
            }
          ]

        :veto_triggered ->
          [
            %{
              action: :override_veto,
              description:
                "Request VETO override with justification (requires SUPREME authority)"
            }
          ]

        :epistemic_collapse ->
          [
            %{
              action: :gather_signals,
              description: "Gather additional signals to restore confidence"
            }
          ]

        :axiom_violation ->
          [
            %{
              action: :resolve_violations,
              description:
                "Address NABLA axiom violations: #{inspect(result.epistemic_analysis.axioms_violated)}"
            }
          ]

        _ ->
          []
      end

    base_options ++ reason_specific
  end

  defp generate_fork_branches(result) do
    case result.detection.bifurcation_type do
      :pitchfork ->
        [
          %{
            description: "Explore supercritical path",
            hypothesis: "System evolves toward larger amplitude"
          },
          %{
            description: "Explore subcritical path",
            hypothesis: "System maintains smaller amplitude"
          }
        ]

      :hopf ->
        [
          %{
            description: "Explore limit cycle emergence",
            hypothesis: "Periodic behavior develops"
          },
          %{
            description: "Explore stable point",
            hypothesis: "System returns to equilibrium"
          }
        ]

      :saddle_node ->
        [
          %{
            description: "Explore post-bifurcation state",
            hypothesis: "New stable state emerges"
          },
          %{
            description: "Explore pre-bifurcation dynamics",
            hypothesis: "System remains in current basin"
          }
        ]

      _ ->
        [
          %{
            description: "Primary path",
            hypothesis: "Most likely evolution"
          },
          %{
            description: "Alternative path",
            hypothesis: "Secondary possibility"
          }
        ]
    end
  end

  # ============================================================================
  # Data Extraction and Context Building
  # ============================================================================

  defp extract_analysis_data(context) do
    # Extract signals from context for bifurcation analysis
    # Convert textual/decision data into analyzable time series or state

    decisions = Map.get(context, :decisions, [])
    assumptions = Map.get(context, :assumptions, [])

    # Create synthetic time series from decision confidence
    decision_confidences =
      decisions
      |> Enum.map(fn d -> Map.get(d, :confidence, 0.5) end)

    # Add noise if too few points
    if length(decision_confidences) < 10 do
      # Pad with neutral values
      decision_confidences ++ List.duplicate(0.5, 10 - length(decision_confidences))
    else
      decision_confidences
    end
  end

  defp build_analysis_context(frame_id, context) do
    %{
      source: :stack_mode,
      session_id: Map.get(context, :session_id),
      frame_id: frame_id,
      agent_id: Map.get(context, :agent_id),
      conversation_stack: Map.get(context, :conversation_stack),
      epistemic_level: Map.get(context, :epistemic_level, 0),
      confidence_threshold: 0.80,
      require_formal_verification: true,
      require_prolog_reasoning: true
    }
  end

  # ============================================================================
  # Infrastructure
  # ============================================================================

  defp ensure_engine_running do
    case Process.whereis(PrismaticBifurcation.Supreme.UnifiedEngine) do
      nil ->
        {:ok, pid} = UnifiedEngine.start_link(name: UnifiedEngine)
        pid

      pid ->
        pid
    end
  end

  defp bifurcation_checkpoints_table do
    table_name = :bifurcation_checkpoints

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _ ->
        table_name
    end
  end

  defp bifurcation_branches_table do
    table_name = :bifurcation_branches

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _ ->
        table_name
    end
  end

  defp bifurcation_frames_table do
    table_name = :bifurcation_frames

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:bag, :public, :named_table])

      _ ->
        table_name
    end
  end

  defp record_bifurcation_frame(frame_id, data) do
    frame_record = %{
      frame_id: frame_id,
      detection: data.detection,
      severity: data.severity,
      action_taken: data.action_taken,
      timestamp: DateTime.utc_now()
    }

    :ets.insert(bifurcation_frames_table(), {frame_id, frame_record})
  end

  defp broadcast_hard_stop_event(frame_id, reason, metadata) do
    event = %{
      type: :hard_stop,
      frame_id: frame_id,
      reason: reason,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }

    if Code.ensure_loaded?(Phoenix.PubSub) do
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "bifurcation:hard_stops",
        {:bifurcation_hard_stop, event}
      )
    end
  end

  defp generate_checkpoint_id(frame_id, name) do
    sanitized_name = name |> String.downcase() |> String.replace(~r/[^a-z0-9_]/, "_")
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    "chk_#{frame_id}_#{sanitized_name}_#{timestamp}"
  end
end
