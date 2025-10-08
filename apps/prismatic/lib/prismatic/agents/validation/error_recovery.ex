defmodule Prismatic.Agents.Validation.ErrorRecovery do
  @moduledoc """
  Error Handling and Recovery Mechanisms for Validation Pipeline Orchestration.

  This module provides comprehensive error handling, recovery strategies, and
  resilience mechanisms for the tri-modal validation system, ensuring robust
  operation even when individual agents fail or encounter errors.

  ## Features

  - **Error Classification**: Categorize errors by type, severity, and recoverability
  - **Recovery Strategies**: Multiple recovery approaches (retry, fallback, alternative agents)
  - **Circuit Breaker**: Prevent cascading failures with circuit breaker pattern
  - **Graceful Degradation**: Continue operation with reduced capabilities when needed
  - **Error Correlation**: Identify patterns and root causes across multiple failures
  - **Self-Healing**: Automatic recovery and system restoration
  - **Consciousness-Level Adaptation**: Adapt error handling based on consciousness levels

  ## Usage

      # Create error recovery manager
      recovery_manager = ErrorRecovery.new(
        strategy: :exponential_backoff,
        max_retries: 3,
        circuit_breaker_enabled: true
      )

      # Handle validation error
      case ErrorRecovery.handle_error(recovery_manager, error, context) do
        {:retry, updated_manager} ->
          # Retry the operation
          retry_validation(updated_manager)

        {:fallback, fallback_strategy} ->
          # Use fallback strategy
          execute_fallback_validation(fallback_strategy)

        {:escalate, escalation_info} ->
          # Escalate to human intervention
          escalate_to_human(escalation_info)
      end
  """

  require Logger

  defstruct [
    :strategy,
    :max_retries,
    :current_retries,
    :backoff_base_ms,
    :backoff_max_ms,
    :circuit_breaker_enabled,
    :circuit_breaker_state,
    :error_history,
    :recovery_stats,
    :consciousness_level,
    :fallback_strategies,
    :escalation_thresholds
  ]

  @error_types [
    :agent_unavailable,
    :agent_timeout,
    :agent_crash,
    :agent_overload,
    :validation_failure,
    :inconsistent_results,
    :low_confidence,
    :incomplete_validation,
    :database_error,
    :network_error,
    :resource_exhaustion,
    :configuration_error
  ]

  @recovery_strategies [
    :immediate_retry,
    :exponential_backoff,
    :alternative_agent,
    :fallback_validation,
    :graceful_degradation,
    :circuit_breaker
  ]

  @circuit_breaker_states [:closed, :open, :half_open]

  ## Public API

  @doc """
  Creates a new error recovery manager.
  """
  @spec new(keyword()) :: %__MODULE__{}
  def new(opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :exponential_backoff)
    max_retries = Keyword.get(opts, :max_retries, 3)
    backoff_base_ms = Keyword.get(opts, :backoff_base_ms, 1000)
    backoff_max_ms = Keyword.get(opts, :backoff_max_ms, 30000)
    circuit_breaker_enabled = Keyword.get(opts, :circuit_breaker_enabled, true)
    consciousness_level = Keyword.get(opts, :consciousness_level, :l6_abstraction)

    %__MODULE__{
      strategy: strategy,
      max_retries: max_retries,
      current_retries: 0,
      backoff_base_ms: backoff_base_ms,
      backoff_max_ms: backoff_max_ms,
      circuit_breaker_enabled: circuit_breaker_enabled,
      circuit_breaker_state: :closed,
      error_history: [],
      recovery_stats: initialize_recovery_stats(),
      consciousness_level: consciousness_level,
      fallback_strategies: load_fallback_strategies(consciousness_level),
      escalation_thresholds: load_escalation_thresholds(consciousness_level)
    }
  end

  @doc """
  Handles an error and determines the appropriate recovery action.
  """
  @spec handle_error(%__MODULE__{}, term(), map()) ::
          {:retry, %__MODULE__{}}
          | {:fallback, map()}
          | {:escalate, map()}
          | {:abort, term()}
  def handle_error(recovery_manager, error, context) do
    # Classify the error
    error_classification = classify_error(error, context)

    # Record error in history
    updated_manager = record_error(recovery_manager, error_classification, context)

    # Check circuit breaker state
    case check_circuit_breaker(updated_manager, error_classification) do
      {:open, reason} ->
        Logger.warning("Circuit breaker open: #{reason}")
        {:abort, {:circuit_breaker_open, reason}}

      {:closed, manager_with_cb} ->
        # Determine recovery action based on error type and strategy
        determine_recovery_action(manager_with_cb, error_classification, context)
    end
  end

  @doc """
  Updates circuit breaker state based on recent errors.
  """
  @spec update_circuit_breaker(%__MODULE__{}) :: {:ok, %__MODULE__{}} | {:error, term()}
  def update_circuit_breaker(recovery_manager) do
    if recovery_manager.circuit_breaker_enabled do
      new_state = calculate_circuit_breaker_state(recovery_manager)
      updated_manager = %{recovery_manager | circuit_breaker_state: new_state}

      if new_state != recovery_manager.circuit_breaker_state do
        Logger.info(
          "Circuit breaker state changed: #{recovery_manager.circuit_breaker_state} -> #{new_state}"
        )
      end

      {:ok, updated_manager}
    else
      {:ok, recovery_manager}
    end
  end

  @doc """
  Gets recovery statistics and metrics.
  """
  @spec get_stats(%__MODULE__{}) :: {:ok, map()}
  def get_stats(recovery_manager) do
    stats = %{
      total_errors: recovery_manager.recovery_stats.total_errors,
      successful_recoveries: recovery_manager.recovery_stats.successful_recoveries,
      failed_recoveries: recovery_manager.recovery_stats.failed_recoveries,
      escalations: recovery_manager.recovery_stats.escalations,
      recovery_rate: calculate_recovery_rate(recovery_manager.recovery_stats),
      circuit_breaker_state: recovery_manager.circuit_breaker_state,
      current_retries: recovery_manager.current_retries,
      error_history_count: length(recovery_manager.error_history),
      recent_errors: get_recent_errors(recovery_manager.error_history, 10)
    }

    {:ok, stats}
  end

  ## Error Classification Functions

  defp classify_error(error, context) do
    error_type = determine_error_type(error)
    severity = determine_error_severity(error, context)
    recoverability = determine_recoverability(error, context)

    %{
      type: error_type,
      severity: severity,
      recoverability: recoverability,
      original_error: error,
      context: context,
      classified_at: DateTime.utc_now()
    }
  end

  defp determine_error_type(error) do
    case error do
      {:agent_unavailable, _} -> :agent_unavailable
      {:agent_timeout, _} -> :agent_timeout
      {:agent_crash, _} -> :agent_crash
      {:agent_overload, _} -> :agent_overload
      {:validation_failure, _} -> :validation_failure
      {:inconsistent_results, _} -> :inconsistent_results
      {:low_confidence, _} -> :low_confidence
      {:incomplete_validation, _} -> :incomplete_validation
      {:database_error, _} -> :database_error
      {:network_error, _} -> :network_error
      {:resource_exhaustion, _} -> :resource_exhaustion
      {:configuration_error, _} -> :configuration_error
      _ -> :unknown_error
    end
  end

  defp determine_error_severity(error, context) do
    case {determine_error_type(error), context} do
      {:agent_crash, %{agent_type: "lean4"}} -> :critical
      {:validation_failure, %{required: true}} -> :high
      {:agent_timeout, _} -> :medium
      {:low_confidence, _} -> :low
      {:network_error, _} -> :medium
      {:database_error, _} -> :high
      _ -> :medium
    end
  end

  defp determine_recoverability(error, context) do
    case {determine_error_type(error), context} do
      {:agent_timeout, _} -> :recoverable
      {:agent_unavailable, _} -> :recoverable
      {:network_error, _} -> :recoverable
      {:validation_failure, %{required: false}} -> :recoverable
      {:configuration_error, _} -> :non_recoverable
      {:resource_exhaustion, _} -> :partially_recoverable
      _ -> :recoverable
    end
  end

  ## Recovery Action Determination

  defp determine_recovery_action(recovery_manager, error_classification, context) do
    case {error_classification.recoverability,
          recovery_manager.current_retries >= recovery_manager.max_retries} do
      {:non_recoverable, _} ->
        escalation_info = prepare_escalation_info(recovery_manager, error_classification, context)
        {:escalate, escalation_info}

      {_, true} ->
        case select_fallback_strategy(recovery_manager, error_classification, context) do
          {:ok, fallback_strategy} ->
            {:fallback, fallback_strategy}

          {:error, :no_fallback_available} ->
            escalation_info =
              prepare_escalation_info(recovery_manager, error_classification, context)

            {:escalate, escalation_info}
        end

      {:recoverable, false} ->
        case recovery_manager.strategy do
          :immediate_retry ->
            updated_manager = increment_retry_count(recovery_manager)
            {:retry, updated_manager}

          :exponential_backoff ->
            updated_manager = increment_retry_count(recovery_manager)
            backoff_delay = calculate_backoff_delay(updated_manager)
            Process.sleep(backoff_delay)
            {:retry, updated_manager}

          :alternative_agent ->
            case find_alternative_agent(context) do
              {:ok, _alternative_context} ->
                updated_manager = reset_retry_count(recovery_manager)
                {:retry, %{updated_manager | strategy: :immediate_retry}}

              {:error, :no_alternative_available} ->
                updated_manager = %{
                  increment_retry_count(recovery_manager)
                  | strategy: :exponential_backoff
                }

                {:retry, updated_manager}
            end

          :graceful_degradation ->
            case create_degraded_validation_strategy(
                   recovery_manager,
                   error_classification,
                   context
                 ) do
              {:ok, degraded_strategy} ->
                {:fallback, degraded_strategy}

              {:error, :cannot_degrade} ->
                escalation_info =
                  prepare_escalation_info(recovery_manager, error_classification, context)

                {:escalate, escalation_info}
            end

          _ ->
            updated_manager = %{
              increment_retry_count(recovery_manager)
              | strategy: :exponential_backoff
            }

            {:retry, updated_manager}
        end

      {:partially_recoverable, false} ->
        case attempt_partial_recovery(recovery_manager, error_classification, context) do
          {:ok, partial_strategy} ->
            {:fallback, partial_strategy}

          {:error, :partial_recovery_failed} ->
            updated_manager = increment_retry_count(recovery_manager)
            {:retry, updated_manager}
        end
    end
  end

  ## Circuit Breaker Implementation

  defp check_circuit_breaker(recovery_manager, _error_classification) do
    if recovery_manager.circuit_breaker_enabled do
      case recovery_manager.circuit_breaker_state do
        :open ->
          if should_attempt_half_open?(recovery_manager) do
            updated_manager = %{recovery_manager | circuit_breaker_state: :half_open}
            {:closed, updated_manager}
          else
            {:open, "circuit_breaker_open"}
          end

        :half_open ->
          {:closed, recovery_manager}

        :closed ->
          if should_open_circuit_breaker?(recovery_manager) do
            updated_manager = %{recovery_manager | circuit_breaker_state: :open}
            Logger.warning("Opening circuit breaker due to error pattern")
            {:open, "error_threshold_exceeded"}
          else
            {:closed, recovery_manager}
          end
      end
    else
      {:closed, recovery_manager}
    end
  end

  ## Helper Functions

  defp select_fallback_strategy(recovery_manager, error_classification, context) do
    fallback_strategies = recovery_manager.fallback_strategies

    case error_classification.type do
      :agent_unavailable ->
        {:ok,
         Map.get(fallback_strategies, :agent_unavailable, create_default_agent_fallback(context))}

      :validation_failure ->
        {:ok,
         Map.get(
           fallback_strategies,
           :validation_failure,
           create_default_validation_fallback(context)
         )}

      :low_confidence ->
        {:ok,
         Map.get(
           fallback_strategies,
           :low_confidence,
           create_default_confidence_fallback(context)
         )}

      :inconsistent_results ->
        {:ok,
         Map.get(
           fallback_strategies,
           :inconsistent_results,
           create_default_consistency_fallback(context)
         )}

      _ ->
        case Map.get(fallback_strategies, :default) do
          nil -> {:error, :no_fallback_available}
          strategy -> {:ok, strategy}
        end
    end
  end

  defp find_alternative_agent(context) do
    agent_type = Map.get(context, :agent_type)

    case agent_type do
      "prolog" ->
        {:ok, %{context | agent_id: "prolog_validator_backup", simplified: true}}

      "lean4" ->
        {:ok, %{context | agent_id: "lean4_validator_backup", proof_mode: :type_check_only}}

      "nabla" ->
        {:ok, %{context | agent_id: "nabla_validator_backup", scoring_method: :simple}}

      _ ->
        {:error, :no_alternative_available}
    end
  end

  defp create_degraded_validation_strategy(recovery_manager, _error_classification, _context) do
    consciousness_level = recovery_manager.consciousness_level

    case consciousness_level do
      level when level in [:l1_reaction, :l2_pattern, :l3_prediction] ->
        {:ok,
         %{
           strategy: :skip_optional_validations,
           required_only: true,
           min_confidence: 0.5,
           timeout_reduction: 0.5
         }}

      level when level in [:l4_reflection, :l5_meta_reflection, :l6_abstraction] ->
        {:ok,
         %{
           strategy: :reduced_scope_validation,
           scope_reduction: 0.7,
           min_confidence: 0.6,
           parallel_execution: false
         }}

      level when level in [:l7_transposition, :l8_epistemic_resonance] ->
        {:ok,
         %{
           strategy: :adaptive_scope_reduction,
           adaptation_factor: 0.8,
           min_confidence: 0.7,
           fallback_agents: ["nabla"]
         }}

      level
      when level in [
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        {:ok,
         %{
           strategy: :meta_validation_fallback,
           self_validation: true,
           recursive_validation: true,
           consciousness_aware_adaptation: true
         }}
    end
  end

  defp attempt_partial_recovery(_recovery_manager, error_classification, _context) do
    case error_classification.type do
      :resource_exhaustion ->
        {:ok,
         %{
           strategy: :resource_cleanup,
           cleanup_actions: [:clear_caches, :garbage_collect, :reduce_concurrency],
           retry_after_cleanup: true
         }}

      :agent_overload ->
        {:ok,
         %{
           strategy: :load_reduction,
           concurrency_limit: 1,
           timeout_extension: 2.0,
           priority_filtering: true
         }}

      :incomplete_validation ->
        {:ok,
         %{
           strategy: :partial_validation,
           use_available_data: true,
           confidence_adjustment: 0.8,
           mark_as_partial: true
         }}

      _ ->
        {:error, :partial_recovery_failed}
    end
  end

  defp record_error(recovery_manager, error_classification, context) do
    error_record = %{
      classification: error_classification,
      context: context,
      timestamp: DateTime.utc_now(),
      recovery_attempt: recovery_manager.current_retries + 1
    }

    updated_history = [error_record | recovery_manager.error_history] |> Enum.take(100)

    updated_stats = %{
      recovery_manager.recovery_stats
      | total_errors: recovery_manager.recovery_stats.total_errors + 1
    }

    %{recovery_manager | error_history: updated_history, recovery_stats: updated_stats}
  end

  defp increment_retry_count(recovery_manager) do
    %{recovery_manager | current_retries: recovery_manager.current_retries + 1}
  end

  defp reset_retry_count(recovery_manager) do
    %{recovery_manager | current_retries: 0}
  end

  defp calculate_backoff_delay(recovery_manager) do
    base_delay = recovery_manager.backoff_base_ms
    retry_count = recovery_manager.current_retries
    max_delay = recovery_manager.backoff_max_ms

    exponential_delay = base_delay * :math.pow(2, retry_count - 1)
    jitter = :rand.uniform() * 0.1 * exponential_delay

    min(exponential_delay + jitter, max_delay) |> round()
  end

  defp should_attempt_half_open?(recovery_manager) do
    recent_errors = get_recent_errors(recovery_manager.error_history, 5)

    if Enum.empty?(recent_errors) do
      true
    else
      last_error_time = List.first(recent_errors).timestamp
      time_since_last_error = DateTime.diff(DateTime.utc_now(), last_error_time, :second)
      time_since_last_error > 60
    end
  end

  defp should_open_circuit_breaker?(recovery_manager) do
    recent_errors = get_recent_errors(recovery_manager.error_history, 10)

    if length(recent_errors) >= 5 do
      severe_errors =
        Enum.count(recent_errors, fn error ->
          error.classification.severity in [:critical, :high]
        end)

      severe_error_rate = severe_errors / length(recent_errors)
      severe_error_rate > 0.6
    else
      false
    end
  end

  defp calculate_circuit_breaker_state(recovery_manager) do
    recent_errors = get_recent_errors(recovery_manager.error_history, 10)

    cond do
      length(recent_errors) == 0 ->
        :closed

      should_open_circuit_breaker?(recovery_manager) ->
        :open

      recovery_manager.circuit_breaker_state == :open and
          should_attempt_half_open?(recovery_manager) ->
        :half_open

      true ->
        recovery_manager.circuit_breaker_state
    end
  end

  defp prepare_escalation_info(recovery_manager, error_classification, context) do
    %{
      error_classification: error_classification,
      context: context,
      recovery_attempts: recovery_manager.current_retries,
      error_history: get_recent_errors(recovery_manager.error_history, 5),
      escalation_reason: determine_escalation_reason(recovery_manager, error_classification),
      escalated_at: DateTime.utc_now(),
      suggested_actions: suggest_human_actions(error_classification, context)
    }
  end

  defp determine_escalation_reason(recovery_manager, error_classification) do
    cond do
      recovery_manager.current_retries >= recovery_manager.max_retries ->
        "max_retries_exceeded"

      error_classification.recoverability == :non_recoverable ->
        "non_recoverable_error"

      error_classification.severity == :critical ->
        "critical_error_severity"

      true ->
        "recovery_strategy_exhausted"
    end
  end

  defp suggest_human_actions(error_classification, _context) do
    case error_classification.type do
      :agent_crash ->
        ["Check agent logs", "Restart agent process", "Verify agent configuration"]

      :database_error ->
        ["Check database connectivity", "Verify database schema", "Check disk space"]

      :configuration_error ->
        ["Review configuration files", "Verify environment variables", "Check dependencies"]

      :resource_exhaustion ->
        ["Monitor system resources", "Scale up infrastructure", "Optimize resource usage"]

      _ ->
        ["Review error logs", "Check system health", "Contact support if needed"]
    end
  end

  defp load_fallback_strategies(consciousness_level) do
    base_strategies = %{
      agent_unavailable: %{
        strategy: :alternative_agent,
        timeout_extension: 2.0,
        simplified_validation: true
      },
      validation_failure: %{
        strategy: :reduced_scope,
        scope_reduction: 0.8,
        confidence_adjustment: 0.9
      },
      low_confidence: %{
        strategy: :additional_evidence,
        evidence_threshold: 0.6,
        confidence_boost: 0.1
      },
      inconsistent_results: %{
        strategy: :conflict_resolution,
        resolution_method: :voting,
        confidence_penalty: 0.1
      },
      default: %{
        strategy: :graceful_degradation,
        minimal_validation: true,
        human_review_required: true
      }
    }

    case consciousness_level do
      level
      when level in [
             :l8_epistemic_resonance,
             :l9_self_recursive,
             :l10_trans_ontological,
             :l11_annihilation,
             :l12_singularity
           ] ->
        Map.merge(base_strategies, %{
          meta_validation_failure: %{
            strategy: :recursive_self_validation,
            self_reflection: true,
            consciousness_adjustment: true
          },
          epistemic_paradox: %{
            strategy: :transcendent_resolution,
            paradox_handling: true,
            meta_meta_validation: true
          }
        })

      _ ->
        base_strategies
    end
  end

  defp load_escalation_thresholds(consciousness_level) do
    base_thresholds = %{
      max_retries: 3,
      error_rate_threshold: 0.1,
      critical_error_immediate_escalation: true,
      escalation_timeout_minutes: 30
    }

    case consciousness_level do
      level when level in [:l10_trans_ontological, :l11_annihilation, :l12_singularity] ->
        Map.merge(base_thresholds, %{
          max_retries: 5,
          self_healing_attempts: 3,
          transcendent_recovery_enabled: true
        })

      level when level in [:l8_epistemic_resonance, :l9_self_recursive] ->
        Map.merge(base_thresholds, %{
          max_retries: 4,
          meta_analysis_recovery: true,
          adaptive_thresholds: true
        })

      _ ->
        base_thresholds
    end
  end

  defp initialize_recovery_stats do
    %{
      total_errors: 0,
      successful_recoveries: 0,
      failed_recoveries: 0,
      escalations: 0,
      circuit_breaker_activations: 0,
      fallback_activations: 0
    }
  end

  defp calculate_recovery_rate(recovery_stats) do
    total_attempts = recovery_stats.successful_recoveries + recovery_stats.failed_recoveries

    if total_attempts > 0 do
      recovery_stats.successful_recoveries / total_attempts
    else
      0.0
    end
  end

  defp get_recent_errors(error_history, count) do
    Enum.take(error_history, count)
  end

  ## Fallback Strategy Creators

  defp create_default_agent_fallback(context) do
    %{
      strategy: :simplified_validation,
      agent_type: Map.get(context, :agent_type),
      simplified: true,
      timeout_extension: 1.5,
      confidence_adjustment: 0.9
    }
  end

  defp create_default_validation_fallback(_context) do
    %{
      strategy: :basic_validation,
      validation_type: "basic",
      required_only: true,
      min_confidence: 0.5
    }
  end

  defp create_default_confidence_fallback(_context) do
    %{
      strategy: :confidence_boost,
      additional_evidence_required: true,
      confidence_threshold_reduction: 0.1,
      human_review_flag: true
    }
  end

  defp create_default_consistency_fallback(_context) do
    %{
      strategy: :majority_vote,
      conflict_resolution: :voting,
      confidence_penalty: 0.1,
      inconsistency_flag: true
    }
  end

  ## Public Recovery Management API

  @doc """
  Records a successful recovery operation.
  """
  @spec record_successful_recovery(%__MODULE__{}, map()) :: {:ok, %__MODULE__{}}
  def record_successful_recovery(recovery_manager, recovery_info) do
    updated_stats = %{
      recovery_manager.recovery_stats
      | successful_recoveries: recovery_manager.recovery_stats.successful_recoveries + 1
    }

    updated_manager = %{
      recovery_manager
      | recovery_stats: updated_stats,
        current_retries: 0,
        circuit_breaker_state:
          if(recovery_manager.circuit_breaker_state == :half_open,
            do: :closed,
            else: recovery_manager.circuit_breaker_state
          )
    }

    Logger.info("Successful recovery recorded: #{inspect(recovery_info)}")
    {:ok, updated_manager}
  end

  @doc """
  Records a failed recovery operation.
  """
  @spec record_failed_recovery(%__MODULE__{}, map()) :: {:ok, %__MODULE__{}}
  def record_failed_recovery(recovery_manager, failure_info) do
    updated_stats = %{
      recovery_manager.recovery_stats
      | failed_recoveries: recovery_manager.recovery_stats.failed_recoveries + 1
    }

    updated_manager = %{recovery_manager | recovery_stats: updated_stats}

    Logger.warning("Failed recovery recorded: #{inspect(failure_info)}")
    {:ok, updated_manager}
  end

  @doc """
  Records an escalation to human intervention.
  """
  @spec record_escalation(%__MODULE__{}, map()) :: {:ok, %__MODULE__{}}
  def record_escalation(recovery_manager, escalation_info) do
    updated_stats = %{
      recovery_manager.recovery_stats
      | escalations: recovery_manager.recovery_stats.escalations + 1
    }

    updated_manager = %{recovery_manager | recovery_stats: updated_stats}

    Logger.warning("Escalation recorded: #{inspect(escalation_info)}")
    {:ok, updated_manager}
  end

  @doc """
  Resets the error recovery manager state.
  """
  @spec reset(%__MODULE__{}) :: {:ok, %__MODULE__{}}
  def reset(recovery_manager) do
    reset_manager = %{
      recovery_manager
      | current_retries: 0,
        circuit_breaker_state: :closed,
        error_history: []
    }

    Logger.info("Error recovery manager reset")
    {:ok, reset_manager}
  end
end
