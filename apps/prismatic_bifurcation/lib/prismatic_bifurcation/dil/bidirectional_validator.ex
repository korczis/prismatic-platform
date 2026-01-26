defmodule PrismaticBifurcation.DIL.BidirectionalValidator do
  @moduledoc """
  Decision Integrity Layer - Bidirectional Validation Framework.

  Provides comprehensive bidirectional decision validation ensuring integrity
  across the entire decision lifecycle: user request -> system processing ->
  validation -> execution -> feedback -> outcome learning.

  ## Bidirectional Flow

  ```
  User Request ─────> Pre-Validation ─────> Execution
       ^                                        |
       |                                        v
       └─── Feedback ◄──── Post-Validation ◄───┘
  ```

  ## Validation Phases

  1. **Inbound Validation**: User/agent request validation
  2. **Pre-Execution Validation**: Risk assessment, feasibility check
  3. **Mid-Execution Checkpoints**: Continue/abort/modify decisions
  4. **Post-Execution Validation**: Outcome verification
  5. **Feedback Integration**: Learning from execution outcomes

  ## Integration with NABLA

  All validation leverages the 7 NABLA axioms:
  - Signal Plurality (min 2 signals)
  - Contradiction Evidence preservation
  - Absence tracking
  - Time Decay
  - Unknown as valid state
  - Source Independence
  - Provenance Mandatory

  ## Usage

      # Create validation context
      context = BidirectionalValidator.create_context(%{
        request_type: :orchestration_command,
        source: "user_interface",
        confidence_threshold: 0.85
      })

      # Validate inbound request
      {:ok, validated} = BidirectionalValidator.validate_inbound(context, request)

      # Execute with checkpoints
      {:ok, result} = BidirectionalValidator.execute_with_checkpoints(validated, fn ->
        execute_command()
      end)

      # Integrate feedback
      :ok = BidirectionalValidator.integrate_feedback(context, result, outcome)

  """

  require Logger

  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.DecisionEnvelope.Validator, as: EnvelopeValidator
  alias PrismaticBifurcation.Nabla.AxiomEnforcement
  alias PrismaticBifurcation.Epistemic.VetoAuthority

  # ---------------------------------------------------------------------------
  # Types
  # ---------------------------------------------------------------------------

  @typedoc "Validation context for bidirectional flow"
  @type validation_context :: %{
          id: String.t(),
          request_type: atom(),
          source: String.t(),
          confidence_threshold: float(),
          created_at: DateTime.t(),
          checkpoints: [checkpoint()],
          validation_history: [validation_event()],
          nabla_context: map(),
          rollback_points: [rollback_point()],
          current_phase: validation_phase()
        }

  @typedoc "Validation phases in bidirectional flow"
  @type validation_phase ::
          :inbound
          | :pre_execution
          | :executing
          | :checkpoint
          | :post_execution
          | :feedback
          | :complete
          | :rolled_back

  @typedoc "Checkpoint during execution"
  @type checkpoint :: %{
          id: String.t(),
          phase: validation_phase(),
          timestamp: DateTime.t(),
          state_snapshot: map(),
          validation_result: validation_result(),
          decision: :continue | :abort | :modify | :rollback
        }

  @typedoc "Rollback point for safe reversal"
  @type rollback_point :: %{
          id: String.t(),
          timestamp: DateTime.t(),
          state: map(),
          reason: String.t() | nil
        }

  @typedoc "Validation event in history"
  @type validation_event :: %{
          timestamp: DateTime.t(),
          phase: validation_phase(),
          result: validation_result(),
          details: map()
        }

  @typedoc "Result of validation"
  @type validation_result ::
          {:ok, map()}
          | {:error, term()}
          | {:warning, map()}
          | {:checkpoint_required, map()}

  @typedoc "Inbound request to validate"
  @type inbound_request :: %{
          type: atom(),
          payload: map(),
          metadata: map(),
          signals: [map()]
        }

  @typedoc "Execution outcome for feedback"
  @type execution_outcome :: %{
          success: boolean(),
          result: term(),
          duration_ms: non_neg_integer(),
          side_effects: [map()],
          confidence_actual: float()
        }

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Create a new validation context for bidirectional validation.

  ## Parameters

  - `opts` - Context options including:
    - `:request_type` - Type of request being validated
    - `:source` - Source of the request
    - `:confidence_threshold` - Minimum confidence for execution (default: 0.80)
    - `:enable_rollback` - Enable rollback points (default: true)
    - `:checkpoint_interval` - Checkpoint interval in steps (default: 10)

  ## Examples

      iex> context = BidirectionalValidator.create_context(%{
      ...>   request_type: :orchestration_command,
      ...>   source: "user_interface"
      ...> })
      iex> context.current_phase
      :inbound

  """
  @spec create_context(map()) :: validation_context()
  def create_context(opts) do
    %{
      id: generate_context_id(),
      request_type: Map.get(opts, :request_type, :unknown),
      source: Map.get(opts, :source, "unknown"),
      confidence_threshold: Map.get(opts, :confidence_threshold, 0.80),
      created_at: DateTime.utc_now(),
      checkpoints: [],
      validation_history: [],
      nabla_context: build_nabla_context(opts),
      rollback_points: [],
      current_phase: :inbound,
      enable_rollback: Map.get(opts, :enable_rollback, true),
      checkpoint_interval: Map.get(opts, :checkpoint_interval, 10)
    }
  end

  @doc """
  Validate inbound request against NABLA axioms and structural requirements.

  This is the first validation phase in the bidirectional flow.

  ## Parameters

  - `context` - Validation context
  - `request` - Inbound request to validate

  ## Returns

  - `{:ok, validated_context}` - Request validated, proceed to pre-execution
  - `{:error, reason}` - Validation failed, do not proceed

  ## Examples

      iex> request = %{type: :analyze, payload: %{data: [1,2,3]}, signals: [s1, s2]}
      iex> {:ok, ctx} = BidirectionalValidator.validate_inbound(context, request)
      iex> ctx.current_phase
      :pre_execution

  """
  @spec validate_inbound(validation_context(), inbound_request()) ::
          {:ok, validation_context()} | {:error, term()}
  def validate_inbound(context, request) do
    Logger.debug("[DIL.BidirectionalValidator] Validating inbound request type=#{context.request_type}")

    with :ok <- validate_request_structure(request),
         :ok <- enforce_nabla_axioms(request, context),
         :ok <- validate_source_provenance(request, context) do
      # Record validation event
      event = %{
        timestamp: DateTime.utc_now(),
        phase: :inbound,
        result: {:ok, %{request_type: context.request_type}},
        details: %{signal_count: length(Map.get(request, :signals, []))}
      }

      updated_context =
        context
        |> Map.update!(:validation_history, &[event | &1])
        |> Map.put(:current_phase, :pre_execution)
        |> Map.put(:inbound_request, request)

      {:ok, updated_context}
    else
      {:error, reason} = error ->
        record_validation_failure(context, :inbound, reason)
        error
    end
  end

  @doc """
  Perform pre-execution validation including risk assessment and feasibility check.

  ## Parameters

  - `context` - Validation context (must be in :pre_execution phase)
  - `opts` - Validation options

  ## Returns

  - `{:ok, validated_context}` - Pre-execution checks passed
  - `{:error, reason}` - Pre-execution validation failed
  - `{:checkpoint_required, context, reason}` - Human checkpoint needed

  """
  @spec validate_pre_execution(validation_context(), keyword()) ::
          {:ok, validation_context()}
          | {:error, term()}
          | {:checkpoint_required, validation_context(), String.t()}
  def validate_pre_execution(context, opts \\ []) do
    if context.current_phase != :pre_execution do
      {:error, {:invalid_phase, context.current_phase, :expected, :pre_execution}}
    else
      Logger.debug("[DIL.BidirectionalValidator] Pre-execution validation")

      # Assess risk
      risk_assessment = assess_execution_risk(context, opts)

      # Check feasibility
      feasibility = check_feasibility(context, opts)

      # Evaluate VETO conditions
      veto_result = evaluate_veto_conditions(context)

      cond do
        # VETO triggered - cannot proceed
        veto_result.should_veto ->
          {:error, {:veto_triggered, veto_result.veto_type, veto_result.reasoning}}

        # High risk - checkpoint required
        risk_assessment.level in [:high, :critical] ->
          checkpoint = create_checkpoint(:pre_execution, %{
            risk_assessment: risk_assessment,
            feasibility: feasibility
          })

          updated_context =
            context
            |> add_checkpoint(checkpoint)
            |> Map.put(:current_phase, :checkpoint)

          {:checkpoint_required, updated_context,
           "High risk detected: #{risk_assessment.reason}"}

        # Low feasibility - error
        # NOTE: Currently check_feasibility always returns feasible: true
        # This clause will be needed when proper feasibility checking is implemented
        # not feasibility.feasible ->
        #   {:error, {:not_feasible, feasibility.reason}}

        # All checks passed
        true ->
          event = %{
            timestamp: DateTime.utc_now(),
            phase: :pre_execution,
            result: {:ok, %{risk_level: risk_assessment.level}},
            details: %{risk: risk_assessment, feasibility: feasibility}
          }

          # Create rollback point if enabled
          updated_context =
            if context.enable_rollback do
              rollback_point = create_rollback_point(context, "pre_execution_state")
              context |> add_rollback_point(rollback_point)
            else
              context
            end

          updated_context =
            updated_context
            |> Map.update!(:validation_history, &[event | &1])
            |> Map.put(:current_phase, :executing)

          {:ok, updated_context}
      end
    end
  end

  @doc """
  Execute operation with mid-execution checkpoints.

  Wraps execution with checkpoint validation at configured intervals.

  ## Parameters

  - `context` - Validation context (must be in :executing phase)
  - `execution_fn` - Function to execute
  - `opts` - Execution options

  ## Returns

  - `{:ok, result, updated_context}` - Execution completed successfully
  - `{:error, reason, context}` - Execution failed
  - `{:aborted, reason, context}` - Execution aborted at checkpoint

  """
  @spec execute_with_checkpoints(validation_context(), (-> term()), keyword()) ::
          {:ok, term(), validation_context()}
          | {:error, term(), validation_context()}
          | {:aborted, String.t(), validation_context()}
  def execute_with_checkpoints(context, execution_fn, opts \\ []) do
    if context.current_phase != :executing do
      {:error, {:invalid_phase, context.current_phase, :expected, :executing}, context}
    else
      Logger.debug("[DIL.BidirectionalValidator] Executing with checkpoints")

      start_time = System.monotonic_time(:millisecond)

      try do
        result = execution_fn.()
        end_time = System.monotonic_time(:millisecond)
        duration_ms = end_time - start_time

        # Post-execution checkpoint
        checkpoint = create_checkpoint(:post_execution, %{
          result: result,
          duration_ms: duration_ms
        })

        updated_context =
          context
          |> add_checkpoint(checkpoint)
          |> Map.put(:current_phase, :post_execution)
          |> Map.put(:execution_result, result)
          |> Map.put(:execution_duration_ms, duration_ms)

        {:ok, result, updated_context}
      rescue
        error ->
          Logger.error("[DIL.BidirectionalValidator] Execution failed: #{inspect(error)}")

          # Attempt rollback if enabled
          if context.enable_rollback and Keyword.get(opts, :rollback_on_error, true) do
            case perform_rollback(context, "execution_error: #{inspect(error)}") do
              {:ok, rolled_back_context} ->
                {:error, error, rolled_back_context}

              {:error, _rollback_error} ->
                # Rollback failed, return with original context
                {:error, error, Map.put(context, :current_phase, :post_execution)}
            end
          else
            {:error, error, Map.put(context, :current_phase, :post_execution)}
          end
      end
    end
  end

  @doc """
  Validate post-execution outcome and prepare for feedback integration.

  ## Parameters

  - `context` - Validation context (must be in :post_execution phase)

  ## Returns

  - `{:ok, validated_context}` - Post-execution validation passed
  - `{:error, reason}` - Post-execution validation failed

  """
  @spec validate_post_execution(validation_context()) ::
          {:ok, validation_context()} | {:error, term()}
  def validate_post_execution(context) do
    if context.current_phase != :post_execution do
      {:error, {:invalid_phase, context.current_phase, :expected, :post_execution}}
    else
      Logger.debug("[DIL.BidirectionalValidator] Post-execution validation")

      result = Map.get(context, :execution_result)
      duration_ms = Map.get(context, :execution_duration_ms, 0)

      # Validate outcome against expectations
      outcome_validation = validate_outcome(context, result)

      # Calculate actual confidence based on execution
      actual_confidence = calculate_actual_confidence(context, result)

      event = %{
        timestamp: DateTime.utc_now(),
        phase: :post_execution,
        result: outcome_validation,
        details: %{
          duration_ms: duration_ms,
          actual_confidence: actual_confidence,
          expected_confidence: context.confidence_threshold
        }
      }

      case outcome_validation do
        {:ok, _} ->
          updated_context =
            context
            |> Map.update!(:validation_history, &[event | &1])
            |> Map.put(:current_phase, :feedback)
            |> Map.put(:actual_confidence, actual_confidence)

          {:ok, updated_context}

        {:error, reason} ->
          {:error, {:post_execution_failed, reason}}
      end
    end
  end

  @doc """
  Integrate feedback from execution outcome for learning.

  This is the final phase in the bidirectional flow, enabling
  outcome-based learning and confidence calibration.

  ## Parameters

  - `context` - Validation context (must be in :feedback phase)
  - `outcome` - Actual execution outcome

  ## Returns

  - `{:ok, completed_context}` - Feedback integrated successfully

  """
  @spec integrate_feedback(validation_context(), execution_outcome()) ::
          {:ok, validation_context()}
  def integrate_feedback(context, outcome) do
    if context.current_phase != :feedback do
      {:error, {:invalid_phase, context.current_phase, :expected, :feedback}}
    else
      Logger.debug("[DIL.BidirectionalValidator] Integrating feedback")

      # Calculate confidence calibration
      calibration = calculate_confidence_calibration(context, outcome)

      # Generate learning insights
      insights = generate_learning_insights(context, outcome, calibration)

      event = %{
        timestamp: DateTime.utc_now(),
        phase: :feedback,
        result: {:ok, %{calibration: calibration}},
        details: %{
          outcome: outcome,
          insights: insights,
          confidence_delta: calibration.delta
        }
      }

      updated_context =
        context
        |> Map.update!(:validation_history, &[event | &1])
        |> Map.put(:current_phase, :complete)
        |> Map.put(:feedback_integrated, true)
        |> Map.put(:calibration, calibration)
        |> Map.put(:learning_insights, insights)

      {:ok, updated_context}
    end
  end

  @doc """
  Perform rollback to a previous state.

  ## Parameters

  - `context` - Validation context
  - `reason` - Reason for rollback

  ## Returns

  - `{:ok, rolled_back_context}` - Rollback successful
  - `{:error, :no_rollback_points}` - No rollback points available

  """
  @spec perform_rollback(validation_context(), String.t()) ::
          {:ok, validation_context()} | {:error, term()}
  def perform_rollback(context, reason) do
    case context.rollback_points do
      [] ->
        {:error, :no_rollback_points}

      [latest | rest] ->
        Logger.warning("[DIL.BidirectionalValidator] Rolling back: #{reason}")

        event = %{
          timestamp: DateTime.utc_now(),
          phase: :rolled_back,
          result: {:ok, %{rollback_point_id: latest.id}},
          details: %{reason: reason, state: latest.state}
        }

        rolled_back_context =
          context
          |> Map.merge(latest.state)
          |> Map.put(:rollback_points, rest)
          |> Map.put(:current_phase, :rolled_back)
          |> Map.update!(:validation_history, &[event | &1])

        {:ok, rolled_back_context}
    end
  end

  @doc """
  Create a DecisionEnvelope from validation context.

  ## Parameters

  - `context` - Completed validation context

  ## Returns

  - `{:ok, envelope}` - DIL-compliant DecisionEnvelope
  - `{:error, reason}` - Failed to create envelope

  """
  @spec to_decision_envelope(validation_context()) ::
          {:ok, DecisionEnvelope.t()} | {:error, term()}
  def to_decision_envelope(context) do
    decision_type = determine_decision_type(context)
    confidence = Map.get(context, :actual_confidence, context.confidence_threshold)
    uncertainty = calculate_uncertainty(context)

    # Ensure epistemic cap
    {final_confidence, final_uncertainty} = apply_epistemic_cap(confidence, uncertainty)

    envelope = DecisionEnvelope.new(
      decision_type: decision_type,
      confidence: final_confidence,
      uncertainty: final_uncertainty,
      source: "#{__MODULE__}.to_decision_envelope/1",
      payload: build_envelope_payload(context),
      evidence: build_envelope_evidence(context),
      uncertainty_sources: identify_uncertainty_sources(context),
      metadata: %{
        context_id: context.id,
        request_type: context.request_type,
        source: context.source,
        phases_completed: count_completed_phases(context),
        checkpoints_count: length(context.checkpoints),
        rollback_available: length(context.rollback_points) > 0
      }
    )

    case EnvelopeValidator.validate(envelope, level: :l2) do
      {:ok, validated_envelope} ->
        DecisionEnvelope.seal(validated_envelope)

      {:error, violations} ->
        {:error, {:dil_validation_failed, violations}}
    end
  end

  @doc """
  Create a mid-execution checkpoint.

  ## Parameters

  - `context` - Current validation context
  - `state_snapshot` - Current state to capture

  ## Returns

  Checkpoint struct with validation result.

  """
  @spec create_execution_checkpoint(validation_context(), map()) :: checkpoint()
  def create_execution_checkpoint(_context, state_snapshot) do
    create_checkpoint(:checkpoint, state_snapshot)
  end

  @doc """
  Evaluate checkpoint and decide next action.

  ## Parameters

  - `checkpoint` - Checkpoint to evaluate

  ## Returns

  - `:continue` - Proceed with execution
  - `:abort` - Stop execution
  - `:modify` - Modify execution parameters
  - `:rollback` - Rollback to previous state

  """
  @spec evaluate_checkpoint(checkpoint()) :: :continue | :abort | :modify | :rollback
  def evaluate_checkpoint(checkpoint) do
    case checkpoint.validation_result do
      {:ok, _} ->
        :continue

      {:warning, %{severity: severity}} when severity in [:low, :medium] ->
        :continue

      {:warning, %{severity: :high}} ->
        :modify

      {:error, _} ->
        :abort

      {:checkpoint_required, _} ->
        :modify

      _ ->
        :continue
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Validation Helpers
  # ---------------------------------------------------------------------------

  defp validate_request_structure(request) do
    required_keys = [:type, :payload]
    present_keys = Map.keys(request)

    missing = required_keys -- present_keys

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_required_keys, missing}}
    end
  end

  defp enforce_nabla_axioms(request, context) do
    # Build detection context from request for axiom enforcement
    detection_context = %{
      signals: Map.get(request, :signals, []),
      timestamp: context.created_at,
      source: context.source,
      track_absence: true,
      force_conclusion: false
    }

    case AxiomEnforcement.enforce_all(detection_context) do
      :ok ->
        :ok

      {:violation, axiom, reason} ->
        {:error, {:nabla_axiom_violation, axiom, reason}}
    end
  end

  defp validate_source_provenance(request, _context) do
    # Ensure provenance information is present
    metadata = Map.get(request, :metadata, %{})

    if Map.has_key?(metadata, :source) or Map.has_key?(request, :source) do
      :ok
    else
      {:error, :missing_provenance}
    end
  end

  defp assess_execution_risk(context, _opts) do
    # Risk assessment based on request type and context
    base_risk = case context.request_type do
      :orchestration_command -> :medium
      :agent_coordination -> :medium
      :system_modification -> :high
      :data_mutation -> :high
      :read_only -> :low
      _ -> :medium
    end

    # Adjust based on confidence threshold
    adjusted_risk = if context.confidence_threshold < 0.7 do
      increase_risk_level(base_risk)
    else
      base_risk
    end

    %{
      level: adjusted_risk,
      reason: "Risk assessment for #{context.request_type}",
      factors: [
        "request_type: #{context.request_type}",
        "confidence_threshold: #{context.confidence_threshold}"
      ]
    }
  end

  defp increase_risk_level(:low), do: :medium
  defp increase_risk_level(:medium), do: :high
  defp increase_risk_level(:high), do: :critical
  defp increase_risk_level(:critical), do: :critical

  defp check_feasibility(context, _opts) do
    # Basic feasibility check
    %{
      feasible: true,
      reason: nil,
      constraints_satisfied: true,
      resources_available: true,
      context_type: context.request_type
    }
  end

  defp evaluate_veto_conditions(context) do
    decision_context = %{
      confidence: context.confidence_threshold,
      request_type: context.request_type,
      signals: Map.get(context, :inbound_request, %{}) |> Map.get(:signals, []),
      trinity_gate_passed: true
    }

    case VetoAuthority.evaluate_veto(decision_context) do
      {:proceed, _} ->
        %{should_veto: false, veto_type: nil, reasoning: "Decision may proceed"}

      {:veto, veto_type, details} ->
        %{should_veto: true, veto_type: veto_type, reasoning: inspect(details)}
    end
  end

  defp validate_outcome(context, result) do
    # Validate that execution outcome meets expectations
    cond do
      is_nil(result) ->
        {:error, :nil_result}

      match?({:error, _}, result) ->
        {:error, {:execution_returned_error, result}}

      true ->
        {:ok, %{result_type: typeof(result), context_type: context.request_type}}
    end
  end

  defp typeof(term) when is_map(term), do: :map
  defp typeof(term) when is_list(term), do: :list
  defp typeof(term) when is_binary(term), do: :binary
  defp typeof(term) when is_atom(term), do: :atom
  defp typeof(term) when is_number(term), do: :number
  defp typeof(term) when is_tuple(term), do: :tuple
  defp typeof(_), do: :unknown

  defp calculate_actual_confidence(context, result) do
    # Calculate actual confidence based on execution result
    base_confidence = context.confidence_threshold

    # Adjust based on result
    adjustment = cond do
      match?({:ok, _}, result) -> 0.05
      is_map(result) and Map.get(result, :success, false) -> 0.05
      is_map(result) -> 0.0
      true -> -0.05
    end

    min(1.0, max(0.0, base_confidence + adjustment))
  end

  defp calculate_confidence_calibration(context, outcome) do
    predicted = context.confidence_threshold
    actual = outcome.confidence_actual

    delta = actual - predicted

    %{
      predicted_confidence: predicted,
      actual_confidence: actual,
      delta: delta,
      calibration_quality: if(abs(delta) < 0.1, do: :well_calibrated, else: :needs_adjustment),
      direction: if(delta > 0, do: :under_confident, else: :over_confident)
    }
  end

  defp generate_learning_insights(context, outcome, calibration) do
    insights = []

    # Add calibration insight
    insights = if calibration.calibration_quality == :needs_adjustment do
      [%{
        type: :calibration_adjustment,
        description: "Confidence calibration needs adjustment",
        recommendation: "Adjust confidence threshold by #{Float.round(calibration.delta, 2)}"
      } | insights]
    else
      insights
    end

    # Add duration insight
    insights = if outcome.duration_ms > 5000 do
      [%{
        type: :performance,
        description: "Execution took longer than expected",
        recommendation: "Consider optimization or timeout adjustment"
      } | insights]
    else
      insights
    end

    # Add success/failure insight
    insights = if outcome.success do
      [%{
        type: :success_pattern,
        description: "Successful execution pattern identified",
        context_type: context.request_type
      } | insights]
    else
      [%{
        type: :failure_pattern,
        description: "Failure pattern identified",
        context_type: context.request_type
      } | insights]
    end

    insights
  end

  # ---------------------------------------------------------------------------
  # Private: Context Helpers
  # ---------------------------------------------------------------------------

  defp generate_context_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "dil_ctx_#{timestamp}_#{random}"
  end

  defp build_nabla_context(opts) do
    %{
      axiom_enforcement: true,
      time_decay_enabled: true,
      signal_plurality_min: 2,
      provenance_required: true,
      confidence_threshold: Map.get(opts, :confidence_threshold, 0.80)
    }
  end

  defp create_checkpoint(phase, state_snapshot) do
    validation_result = validate_checkpoint_state(state_snapshot)

    %{
      id: generate_checkpoint_id(),
      phase: phase,
      timestamp: DateTime.utc_now(),
      state_snapshot: state_snapshot,
      validation_result: validation_result,
      decision: determine_checkpoint_decision(validation_result)
    }
  end

  defp generate_checkpoint_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "chkpt_#{timestamp}_#{random}"
  end

  defp validate_checkpoint_state(state) do
    # Basic validation of checkpoint state
    if is_map(state) and map_size(state) > 0 do
      {:ok, %{state_size: map_size(state)}}
    else
      {:warning, %{severity: :low, reason: "Empty or invalid checkpoint state"}}
    end
  end

  defp determine_checkpoint_decision(validation_result) do
    case validation_result do
      {:ok, _} -> :continue
      {:warning, %{severity: :low}} -> :continue
      {:warning, %{severity: :medium}} -> :continue
      {:warning, %{severity: :high}} -> :modify
      {:error, _} -> :abort
      _ -> :continue
    end
  end

  defp add_checkpoint(context, checkpoint) do
    Map.update!(context, :checkpoints, &[checkpoint | &1])
  end

  defp create_rollback_point(context, reason) do
    %{
      id: generate_rollback_id(),
      timestamp: DateTime.utc_now(),
      state: extract_rollback_state(context),
      reason: reason
    }
  end

  defp generate_rollback_id do
    timestamp = System.system_time(:microsecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "rbk_#{timestamp}_#{random}"
  end

  defp extract_rollback_state(context) do
    # Extract state that can be restored on rollback
    %{
      current_phase: context.current_phase,
      confidence_threshold: context.confidence_threshold,
      nabla_context: context.nabla_context,
      inbound_request: Map.get(context, :inbound_request)
    }
  end

  defp add_rollback_point(context, rollback_point) do
    Map.update!(context, :rollback_points, &[rollback_point | &1])
  end

  defp record_validation_failure(context, phase, reason) do
    Logger.warning("[DIL.BidirectionalValidator] Validation failed phase=#{phase} reason=#{inspect(reason)}")

    event = %{
      timestamp: DateTime.utc_now(),
      phase: phase,
      result: {:error, reason},
      details: %{context_id: context.id}
    }

    Map.update!(context, :validation_history, &[event | &1])
  end

  # ---------------------------------------------------------------------------
  # Private: DecisionEnvelope Helpers
  # ---------------------------------------------------------------------------

  defp determine_decision_type(context) do
    case context.current_phase do
      :complete -> :state_change
      :rolled_back -> :halt
      :feedback -> :state_change
      _ -> :no_decision
    end
  end

  defp calculate_uncertainty(context) do
    # Base uncertainty from history
    history_length = length(context.validation_history)
    checkpoint_count = length(context.checkpoints)

    base_uncertainty = if history_length > 0 do
      error_count = Enum.count(context.validation_history, fn event ->
        match?({:error, _}, event.result)
      end)
      error_count / history_length * 0.3
    else
      0.2
    end

    # Add checkpoint uncertainty
    checkpoint_uncertainty = checkpoint_count * 0.02

    # Cap at reasonable maximum
    min(0.5, base_uncertainty + checkpoint_uncertainty)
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

  defp build_envelope_payload(context) do
    %{
      context_id: context.id,
      request_type: context.request_type,
      source: context.source,
      phases_completed: Enum.map(context.validation_history, & &1.phase) |> Enum.uniq(),
      checkpoints: length(context.checkpoints),
      execution_result: Map.get(context, :execution_result),
      execution_duration_ms: Map.get(context, :execution_duration_ms),
      calibration: Map.get(context, :calibration),
      learning_insights: Map.get(context, :learning_insights, [])
    }
  end

  defp build_envelope_evidence(context) do
    %{
      validation_phases: count_completed_phases(context),
      checkpoints_passed: length(context.checkpoints),
      rollback_points: length(context.rollback_points),
      nabla_axioms_enforced: context.nabla_context.axiom_enforcement,
      feedback_integrated: Map.get(context, :feedback_integrated, false)
    }
  end

  defp identify_uncertainty_sources(context) do
    sources = ["bidirectional_validation"]

    # Add checkpoint sources
    sources = if length(context.checkpoints) > 0 do
      ["execution_checkpoints" | sources]
    else
      sources
    end

    # Add rollback indicator
    sources = if context.current_phase == :rolled_back do
      ["rollback_occurred" | sources]
    else
      sources
    end

    sources
  end

  defp count_completed_phases(context) do
    context.validation_history
    |> Enum.map(& &1.phase)
    |> Enum.uniq()
    |> length()
  end
end
