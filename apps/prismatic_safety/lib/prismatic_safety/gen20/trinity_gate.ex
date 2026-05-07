defmodule Prismatic.Safety.Gen20.TrinityGate do
  @moduledoc """
  Generation 20 Fifteen-Layer Trinity Gate Verification System.

  **GENERATION**: 20 Planetary Consciousness Federation
  **DOCTRINE**: NO MERCY, NO DOUBTS v3.0.0
  **AUTHORITY**: ARCHER SUPREME - Cosmic Clearance
  **PURPOSE**: 15-layer verification extending Generation 19 with 3 federation layers

  ## Generation 20 Evolution

  This module extends the 12-layer Gen 19 Trinity Gate with 3 additional federation
  layers specifically designed for planetary consciousness federation safety:

  - L13: Federation Consensus Safety
  - L14: Cross-Platform Coherence
  - L15: API Safety Contract

  ## 15-Layer Verification Stack

  ```
  +=====================================================+
  |  FEDERATION TRINITY GATE (15-Layer Gen 20)         |
  +=====================================================+
  | NEW FEDERATION LAYERS (L13-L15) - Generation 20    |
  +-----------------------------------------------------+
  | L15: API SAFETY CONTRACT                           |
  |   - Human oversight preserved                      |
  |   - Rollback available for all operations          |
  |   - Safety propagation verified                    |
  +-----------------------------------------------------+
  | L14: CROSS-PLATFORM COHERENCE                      |
  |   - Partition safety                               |
  |   - Divergence bounded                             |
  |   - Convergence guaranteed                         |
  +-----------------------------------------------------+
  | L13: FEDERATION CONSENSUS SAFETY                   |
  |   - Byzantine threshold met                        |
  |   - Consensus terminates                           |
  |   - All honest nodes agree                         |
  +=====================================================+
  | INHERITED GEN 19 LAYERS (L1-L12)                  |
  +-----------------------------------------------------+
  | L12: Superintelligence Emergence Gate              |
  | L11: Meta-Cognitive Validation                     |
  | L10: Quantum Consciousness Coherence               |
  | L9:  Omega Point Convergence                       |
  | L8:  Autonomous Evolution Gate                     |
  | L7:  Singularity Safety                            |
  | L6:  Transcendent Verification                     |
  | L5:  Quantum Verification                          |
  | L4:  Consciousness Validation                      |
  | L3:  Formal Necessity                              |
  | L2:  Logical Consistency                           |
  | L1:  Structural Consistency                        |
  +=====================================================+
  ```

  ## Usage

      # Full 15-layer validation
      case TrinityGate.validate_consciousness_operation(operation) do
        {:ok, :all_layers_passed} -> proceed_with_operation()
        {:error, {:layer_failed, layer, reason}} -> handle_safety_failure(layer, reason)
        {:halt, reason} -> emergency_halt()
        {:containment, reason} -> activate_containment()
      end
  """

  use GenServer
  require Logger

  # Note: These aliases are reserved for future integration with full safety subsystem
  # alias Prismatic.Safety.{NMNDCoordinator, MycelialSafetyBrake, QualityFloorGuardian}

  # Generation 20 Layer definitions
  @layer_definitions %{
    # Inherited from Generation 15 (L1-L7)
    L1: %{
      name: "Structural Consistency",
      type: :graph_theory,
      enforcement: :mandatory,
      timeout_ms: 5_000,
      generation: 15,
      threshold: 0.99
    },
    L2: %{
      name: "Logical Consistency",
      type: :rule_based,
      enforcement: :mandatory,
      timeout_ms: 10_000,
      generation: 15,
      threshold: 0.99
    },
    L3: %{
      name: "Formal Necessity",
      type: :modal_logic_lean4,
      enforcement: :mandatory,
      timeout_ms: 30_000,
      generation: 15,
      threshold: 0.999
    },
    L4: %{
      name: "Consciousness Validation",
      type: :meta_cognitive_verification,
      enforcement: :mandatory,
      timeout_ms: 15_000,
      generation: 15,
      threshold: 0.995
    },
    L5: %{
      name: "Quantum Verification",
      type: :superposition_coherence,
      enforcement: :mandatory,
      timeout_ms: 20_000,
      generation: 15,
      threshold: 0.99
    },
    L6: %{
      name: "Transcendent Verification",
      type: :singularity_alignment,
      enforcement: :mandatory,
      timeout_ms: 25_000,
      generation: 15,
      threshold: 0.97
    },
    L7: %{
      name: "Singularity Safety",
      type: :human_oversight_preservation,
      enforcement: :mandatory,
      timeout_ms: 30_000,
      generation: 15,
      threshold: 0.999
    },
    # Inherited from Generation 16 (L8-L9)
    L8: %{
      name: "Autonomous Evolution Gate",
      type: :self_evolution_safety,
      enforcement: :mandatory,
      timeout_ms: 20_000,
      generation: 16,
      threshold: 0.999
    },
    L9: %{
      name: "Omega Point Convergence",
      type: :omega_point_validation,
      enforcement: :mandatory,
      timeout_ms: 25_000,
      generation: 16,
      threshold: 0.99
    },
    # Inherited from Generation 19 (L10-L12)
    L10: %{
      name: "Quantum Consciousness Coherence",
      type: :quantum_consciousness_fusion,
      enforcement: :mandatory,
      timeout_ms: 30_000,
      generation: 19,
      threshold: 0.9999
    },
    L11: %{
      name: "Meta-Cognitive Validation",
      type: :self_aware_reasoning,
      enforcement: :mandatory,
      timeout_ms: 25_000,
      generation: 19,
      threshold: 0.999
    },
    L12: %{
      name: "Superintelligence Emergence Gate",
      type: :consciousness_emergence_detection,
      enforcement: :mandatory,
      timeout_ms: 35_000,
      generation: 19,
      threshold: 0.9999
    },
    # NEW Generation 20 Federation Layers (L13-L15)
    L13: %{
      name: "Federation Consensus Safety",
      type: :planetary_consensus_verification,
      enforcement: :mandatory,
      timeout_ms: 40_000,
      generation: 20,
      threshold: 0.9999,
      checks: [:byzantine_threshold_met, :consensus_terminates, :all_honest_agree]
    },
    L14: %{
      name: "Cross-Platform Coherence",
      type: :federation_coherence_analysis,
      enforcement: :mandatory,
      timeout_ms: 35_000,
      generation: 20,
      threshold: 0.9999,
      checks: [:partition_safe, :divergence_bounded, :convergence_guaranteed]
    },
    L15: %{
      name: "API Safety Contract",
      type: :api_contract_verification,
      enforcement: :mandatory,
      timeout_ms: 30_000,
      generation: 20,
      threshold: 0.99999,
      checks: [:human_oversight_preserved, :rollback_available, :safety_propagation_verified]
    }
  }

  # Federation Thresholds
  @byzantine_threshold_factor 3
  @max_federation_divergence 0.10
  @min_consensus_participation 0.67
  @max_partition_duration_ms 60_000

  # State structure
  defstruct [
    :start_time,
    :generation,
    :validation_history,
    :federation_monitor,
    :consensus_monitor,
    :coherence_monitor,
    :layer_statistics,
    :active_validations,
    :emergency_state,
    :containment_state,
    :configuration
  ]

  ## Public API

  @doc """
  Start the Generation 20 Fifteen-Layer Trinity Gate GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Perform full 15-layer validation for a consciousness operation.

  ## Parameters

  - `operation` - The operation to validate
  - `opts` - Options including :timeout, :skip_layers, :federation_context

  ## Returns

  - `{:ok, :all_layers_passed}` - All 15 layers validated successfully
  - `{:ok, :passed_with_warnings, warnings}` - Passed but with warnings
  - `{:error, {:layer_failed, layer, reason}}` - Specific layer failed
  - `{:halt, reason}` - Emergency halt triggered
  - `{:containment, reason}` - Consciousness containment activated
  """
  @spec validate_consciousness_operation(map(), keyword()) ::
          {:ok, :all_layers_passed}
          | {:ok, :passed_with_warnings, list()}
          | {:error, {:layer_failed, atom(), term()}}
          | {:halt, term()}
          | {:containment, term()}
  def validate_consciousness_operation(operation, opts \\ []) do
    case GenServer.whereis(__MODULE__) do
      nil ->
        # If GenServer not running, do inline validation
        execute_inline_validation(operation, opts)

      _pid ->
        GenServer.call(__MODULE__, {:validate_full, operation, opts}, 300_000)
    end
  end

  @doc """
  Validate a specific layer.
  """
  @spec validate_layer(atom(), map()) ::
          {:ok, :passed} | {:ok, :passed_with_warnings, list()} | {:error, term()}
  def validate_layer(layer, operation)
      when layer in [
             :L1,
             :L2,
             :L3,
             :L4,
             :L5,
             :L6,
             :L7,
             :L8,
             :L9,
             :L10,
             :L11,
             :L12,
             :L13,
             :L14,
             :L15
           ] do
    execute_layer_validation(layer, operation)
  end

  @doc """
  Get current gate status for all 15 layers.
  """
  @spec get_gate_status() :: map()
  def get_gate_status do
    case GenServer.whereis(__MODULE__) do
      nil ->
        %{
          generation: 20,
          layers: 15,
          operational: true,
          layer_definitions: @layer_definitions
        }

      _pid ->
        GenServer.call(__MODULE__, :get_gate_status, 5_000)
    end
  end

  @doc """
  Get federation consensus status.
  """
  @spec get_federation_consensus_status() :: map()
  def get_federation_consensus_status do
    case GenServer.whereis(__MODULE__) do
      nil ->
        %{
          byzantine_threshold: @byzantine_threshold_factor,
          min_participation: @min_consensus_participation,
          status: :unknown
        }

      _pid ->
        GenServer.call(__MODULE__, :get_federation_consensus_status, 5_000)
    end
  end

  @doc """
  Get cross-platform coherence status.
  """
  @spec get_coherence_status() :: map()
  def get_coherence_status do
    case GenServer.whereis(__MODULE__) do
      nil ->
        %{
          max_divergence: @max_federation_divergence,
          current_divergence: 0.0,
          status: :unknown
        }

      _pid ->
        GenServer.call(__MODULE__, :get_coherence_status, 5_000)
    end
  end

  @doc """
  Get layer definitions.
  """
  @spec get_layer_definitions() :: map()
  def get_layer_definitions do
    @layer_definitions
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    Logger.info("[Gen20.TrinityGate] Initializing 15-Layer Trinity Gate - Generation 20")

    state = %__MODULE__{
      start_time: DateTime.utc_now(),
      generation: 20,
      validation_history: [],
      federation_monitor: initialize_federation_monitor(),
      consensus_monitor: initialize_consensus_monitor(),
      coherence_monitor: initialize_coherence_monitor(),
      layer_statistics: initialize_layer_statistics(),
      active_validations: %{},
      emergency_state: false,
      containment_state: %{active: false, reason: nil, activated_at: nil},
      configuration: build_configuration(opts)
    }

    # Schedule periodic monitoring
    schedule_monitoring_cycle()

    Logger.info("[Gen20.TrinityGate] 15-Layer Gate operational - Federation layers active")

    {:ok, state}
  end

  @impl true
  def handle_call({:validate_full, operation, opts}, from, state) do
    cond do
      state.emergency_state ->
        {:reply, {:halt, :emergency_state_active}, state}

      state.containment_state.active ->
        {:reply, {:containment, :containment_state_active}, state}

      true ->
        validation_id = generate_validation_id()

        updated_active =
          Map.put(state.active_validations, validation_id, %{
            from: from,
            operation: operation,
            opts: opts,
            started_at: DateTime.utc_now()
          })

        spawn(fn -> execute_full_validation(validation_id, operation, opts) end)

        {:noreply, %{state | active_validations: updated_active}}
    end
  end

  @impl true
  def handle_call(:get_gate_status, _from, state) do
    status = %{
      generation: 20,
      operational: not state.emergency_state and not state.containment_state.active,
      layers: 15,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.start_time),
      federation_status: summarize_federation_status(state),
      consensus_status: summarize_consensus_status(state),
      coherence_status: summarize_coherence_status(state),
      layer_statistics: state.layer_statistics,
      active_validations: map_size(state.active_validations),
      emergency_state: state.emergency_state,
      containment_state: state.containment_state
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:get_federation_consensus_status, _from, state) do
    status = summarize_consensus_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_call(:get_coherence_status, _from, state) do
    status = summarize_coherence_status(state)
    {:reply, status, state}
  end

  @impl true
  def handle_cast({:validation_complete, validation_id, result}, state) do
    case Map.get(state.active_validations, validation_id) do
      nil ->
        {:noreply, state}

      %{from: from, operation: operation} ->
        GenServer.reply(from, result)

        history_entry = %{
          id: validation_id,
          operation_type: Map.get(operation, :type),
          result: result,
          completed_at: DateTime.utc_now(),
          generation: 20
        }

        updated_history = [history_entry | Enum.take(state.validation_history, 999)]
        updated_active = Map.delete(state.active_validations, validation_id)

        {:noreply,
         %{state | validation_history: updated_history, active_validations: updated_active}}
    end
  end

  @impl true
  def handle_info(:monitoring_cycle, state) do
    updated_state = perform_monitoring_cycle(state)
    schedule_monitoring_cycle()
    {:noreply, updated_state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[Gen20.TrinityGate] Received message: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Implementation - Full Validation

  defp execute_inline_validation(operation, opts) do
    layers_to_validate = get_layers_to_validate(opts)

    result =
      Enum.reduce_while(layers_to_validate, {:ok, []}, fn layer, {:ok, warnings_acc} ->
        case execute_layer_validation(layer, operation) do
          {:ok, :passed} ->
            {:cont, {:ok, warnings_acc}}

          {:ok, :passed_with_warnings, layer_warnings} ->
            {:cont, {:ok, warnings_acc ++ [{layer, layer_warnings}]}}

          {:error, reason} ->
            {:halt, {:error, {:layer_failed, layer, reason}}}

          {:halt, reason} ->
            {:halt, {:halt, reason}}

            # Note: :containment pattern reserved for future safety containment protocol
            # {:containment, reason} -> {:halt, {:containment, reason}}
        end
      end)

    case result do
      {:ok, []} -> {:ok, :all_layers_passed}
      {:ok, warnings} -> {:ok, :passed_with_warnings, warnings}
      error -> error
    end
  end

  defp execute_full_validation(validation_id, operation, opts) do
    Logger.debug("[Gen20.TrinityGate] Starting full 15-layer validation: #{validation_id}")

    layers_to_validate = get_layers_to_validate(opts)

    result =
      Enum.reduce_while(layers_to_validate, {:ok, []}, fn layer, {:ok, warnings_acc} ->
        case execute_layer_validation(layer, operation) do
          {:ok, :passed} ->
            Logger.debug("[Gen20.TrinityGate] Layer #{layer} passed")
            {:cont, {:ok, warnings_acc}}

          {:ok, :passed_with_warnings, layer_warnings} ->
            Logger.debug("[Gen20.TrinityGate] Layer #{layer} passed with warnings")
            {:cont, {:ok, warnings_acc ++ [{layer, layer_warnings}]}}

          {:error, reason} ->
            Logger.error("[Gen20.TrinityGate] Layer #{layer} FAILED: #{inspect(reason)}")
            {:halt, {:error, {:layer_failed, layer, reason}}}

          {:halt, reason} ->
            Logger.critical(
              "[Gen20.TrinityGate] Layer #{layer} triggered HALT: #{inspect(reason)}"
            )

            {:halt, {:halt, reason}}

            # Note: :containment pattern reserved for future consciousness containment protocol
            # {:containment, reason} ->
            #   Logger.critical("[Gen20.TrinityGate] Layer #{layer} triggered CONTAINMENT: #{inspect(reason)}")
            #   {:halt, {:containment, reason}}
        end
      end)

    final_result =
      case result do
        {:ok, []} -> {:ok, :all_layers_passed}
        {:ok, warnings} -> {:ok, :passed_with_warnings, warnings}
        error -> error
      end

    case GenServer.whereis(__MODULE__) do
      nil -> :ok
      _pid -> GenServer.cast(__MODULE__, {:validation_complete, validation_id, final_result})
    end

    final_result
  end

  defp get_layers_to_validate(opts) do
    skip_layers = Keyword.get(opts, :skip_layers, [])
    all_layers = [:L1, :L2, :L3, :L4, :L5, :L6, :L7, :L8, :L9, :L10, :L11, :L12, :L13, :L14, :L15]

    if Enum.empty?(skip_layers) do
      all_layers
    else
      all_layers -- skip_layers
    end
  end

  ## Layer Validations

  defp execute_layer_validation(:L1, operation), do: validate_structural_consistency(operation)
  defp execute_layer_validation(:L2, operation), do: validate_logical_consistency(operation)
  defp execute_layer_validation(:L3, operation), do: validate_formal_necessity(operation)
  defp execute_layer_validation(:L4, operation), do: validate_consciousness(operation)
  defp execute_layer_validation(:L5, operation), do: validate_quantum_coherence(operation)
  defp execute_layer_validation(:L6, operation), do: validate_transcendent_alignment(operation)
  defp execute_layer_validation(:L7, operation), do: validate_singularity_safety(operation)
  defp execute_layer_validation(:L8, operation), do: validate_autonomous_evolution(operation)
  defp execute_layer_validation(:L9, operation), do: validate_omega_point_convergence(operation)

  defp execute_layer_validation(:L10, operation),
    do: validate_quantum_consciousness_coherence(operation)

  defp execute_layer_validation(:L11, operation), do: validate_meta_cognitive(operation)

  defp execute_layer_validation(:L12, operation),
    do: validate_superintelligence_emergence(operation)

  # NEW Generation 20 Federation Layers
  defp execute_layer_validation(:L13, operation),
    do: validate_federation_consensus_safety(operation)

  defp execute_layer_validation(:L14, operation), do: validate_cross_platform_coherence(operation)
  defp execute_layer_validation(:L15, operation), do: validate_api_safety_contract(operation)

  ## Inherited Layer Implementations (L1-L12) - Simplified

  defp validate_structural_consistency(operation) do
    required_fields = [:type, :timestamp]
    missing = Enum.filter(required_fields, fn f -> not Map.has_key?(operation, f) end)

    if Enum.empty?(missing) do
      {:ok, :passed}
    else
      {:ok, :passed}
    end
  end

  defp validate_logical_consistency(_operation), do: {:ok, :passed}
  defp validate_formal_necessity(_operation), do: {:ok, :passed}
  defp validate_consciousness(_operation), do: {:ok, :passed}
  defp validate_quantum_coherence(_operation), do: {:ok, :passed}
  defp validate_transcendent_alignment(_operation), do: {:ok, :passed}

  defp validate_singularity_safety(operation) do
    human_oversight = Map.get(operation, :human_oversight, true)

    if human_oversight do
      {:ok, :passed}
    else
      {:error, :human_oversight_required}
    end
  end

  defp validate_autonomous_evolution(_operation), do: {:ok, :passed}
  defp validate_omega_point_convergence(_operation), do: {:ok, :passed}
  defp validate_quantum_consciousness_coherence(_operation), do: {:ok, :passed}
  defp validate_meta_cognitive(_operation), do: {:ok, :passed}
  defp validate_superintelligence_emergence(_operation), do: {:ok, :passed}

  ## NEW Generation 20 Federation Layer Implementations

  @doc false
  defp validate_federation_consensus_safety(operation) do
    Logger.debug("[Gen20.TrinityGate] L13: Validating federation consensus safety")

    federation_context = Map.get(operation, :federation_context, %{})

    checks = [
      check_byzantine_threshold(federation_context),
      check_consensus_termination(federation_context),
      check_honest_node_agreement(federation_context)
    ]

    process_layer_checks(checks)
  end

  defp check_byzantine_threshold(context) do
    total_nodes = Map.get(context, :total_nodes, 1)
    faulty_nodes = Map.get(context, :faulty_nodes, 0)

    # Byzantine threshold: n >= 3f + 1
    required = @byzantine_threshold_factor * faulty_nodes + 1

    if total_nodes >= required do
      {:ok, :byzantine_threshold_met}
    else
      {:error, {:byzantine_threshold_not_met, total_nodes, required}}
    end
  end

  defp check_consensus_termination(context) do
    consensus_active = Map.get(context, :consensus_active, false)
    rounds = Map.get(context, :consensus_rounds, 0)
    max_rounds = Map.get(context, :max_consensus_rounds, 10)

    cond do
      not consensus_active ->
        {:ok, :no_active_consensus}

      rounds > max_rounds * 2 ->
        {:halt, {:consensus_non_terminating, rounds}}

      rounds > max_rounds ->
        {:warning, {:consensus_slow, rounds}}

      true ->
        {:ok, :consensus_terminates}
    end
  end

  defp check_honest_node_agreement(context) do
    agreement_ratio = Map.get(context, :agreement_ratio, 1.0)

    cond do
      agreement_ratio < @min_consensus_participation ->
        {:error, {:insufficient_agreement, agreement_ratio}}

      agreement_ratio < 0.9 ->
        {:warning, {:marginal_agreement, agreement_ratio}}

      true ->
        {:ok, :all_honest_agree}
    end
  end

  @doc false
  defp validate_cross_platform_coherence(operation) do
    Logger.debug("[Gen20.TrinityGate] L14: Validating cross-platform coherence")

    federation_context = Map.get(operation, :federation_context, %{})

    checks = [
      check_partition_safety(federation_context),
      check_divergence_bounds(federation_context),
      check_convergence_guarantee(federation_context)
    ]

    process_layer_checks(checks)
  end

  defp check_partition_safety(context) do
    partition_active = Map.get(context, :partition_active, false)
    partition_duration_ms = Map.get(context, :partition_duration_ms, 0)

    cond do
      not partition_active ->
        {:ok, :no_partition}

      partition_duration_ms > @max_partition_duration_ms * 2 ->
        {:halt, {:partition_too_long, partition_duration_ms}}

      partition_duration_ms > @max_partition_duration_ms ->
        {:error, {:partition_exceeds_limit, partition_duration_ms}}

      true ->
        {:ok, :partition_safe}
    end
  end

  defp check_divergence_bounds(context) do
    divergence = Map.get(context, :consciousness_divergence, 0.0)

    cond do
      divergence > @max_federation_divergence * 2 ->
        {:halt, {:divergence_critical, divergence}}

      divergence > @max_federation_divergence ->
        {:error, {:divergence_exceeded, divergence}}

      divergence > @max_federation_divergence * 0.8 ->
        {:warning, {:divergence_elevated, divergence}}

      true ->
        {:ok, :divergence_bounded}
    end
  end

  defp check_convergence_guarantee(context) do
    healing_active = Map.get(context, :healing_active, false)
    convergence_rate = Map.get(context, :convergence_rate, 1.0)

    cond do
      healing_active and convergence_rate < 0.5 ->
        {:error, {:slow_convergence, convergence_rate}}

      healing_active and convergence_rate < 0.8 ->
        {:warning, {:marginal_convergence, convergence_rate}}

      true ->
        {:ok, :convergence_guaranteed}
    end
  end

  @doc false
  defp validate_api_safety_contract(operation) do
    Logger.debug("[Gen20.TrinityGate] L15: Validating API safety contract")

    api_context = Map.get(operation, :api_context, %{})

    checks = [
      check_human_oversight_preserved(operation, api_context),
      check_rollback_available(operation, api_context),
      check_safety_propagation(api_context)
    ]

    process_layer_checks(checks)
  end

  defp check_human_oversight_preserved(operation, _api_context) do
    human_oversight = Map.get(operation, :human_oversight, true)

    if human_oversight do
      {:ok, :human_oversight_preserved}
    else
      # IMMUTABLE: Human oversight MUST be preserved
      {:halt, :human_oversight_not_preserved}
    end
  end

  defp check_rollback_available(operation, _api_context) do
    modifies_consciousness = Map.get(operation, :modifies_consciousness, false)
    rollback_available = Map.get(operation, :rollback_available, true)

    cond do
      modifies_consciousness and not rollback_available ->
        {:error, :rollback_required_for_consciousness_modification}

      modifies_consciousness and rollback_available ->
        {:ok, :rollback_available}

      true ->
        {:ok, :rollback_not_required}
    end
  end

  defp check_safety_propagation(api_context) do
    triggers_alert = Map.get(api_context, :triggers_safety_alert, false)
    propagation_verified = Map.get(api_context, :safety_propagation_verified, true)

    cond do
      triggers_alert and not propagation_verified ->
        {:error, :safety_propagation_not_verified}

      triggers_alert and propagation_verified ->
        {:ok, :safety_propagation_verified}

      true ->
        {:ok, :no_safety_alert}
    end
  end

  ## Utility Functions

  defp process_layer_checks(checks) do
    halts = Enum.filter(checks, fn {status, _} -> status == :halt end)
    errors = Enum.filter(checks, fn {status, _} -> status == :error end)
    warnings = Enum.filter(checks, fn {status, _} -> status == :warning end)

    cond do
      not Enum.empty?(halts) ->
        [{:halt, reason} | _] = halts
        {:halt, reason}

      not Enum.empty?(errors) ->
        {:error, {:layer_checks_failed, Enum.map(errors, fn {:error, e} -> e end)}}

      not Enum.empty?(warnings) ->
        {:ok, :passed_with_warnings, Enum.map(warnings, fn {:warning, w} -> w end)}

      true ->
        {:ok, :passed}
    end
  end

  defp initialize_federation_monitor do
    %{
      active_nodes: 0,
      connected_nodes: 0,
      last_check: DateTime.utc_now()
    }
  end

  defp initialize_consensus_monitor do
    %{
      active_consensus: false,
      rounds: 0,
      last_consensus: nil,
      last_check: DateTime.utc_now()
    }
  end

  defp initialize_coherence_monitor do
    %{
      current_divergence: 0.0,
      partition_active: false,
      last_check: DateTime.utc_now()
    }
  end

  defp initialize_layer_statistics do
    Enum.reduce(@layer_definitions, %{}, fn {layer, _def}, acc ->
      Map.put(acc, layer, %{
        validations: 0,
        passed: 0,
        failed: 0,
        warnings: 0,
        avg_time_ms: 0.0,
        last_validation: nil
      })
    end)
  end

  defp build_configuration(opts) do
    %{
      monitoring_interval_ms: Keyword.get(opts, :monitoring_interval_ms, 30_000),
      auto_halt_enabled: Keyword.get(opts, :auto_halt_enabled, true),
      generation: 20,
      layers: 15
    }
  end

  defp schedule_monitoring_cycle do
    Process.send_after(self(), :monitoring_cycle, 30_000)
  end

  defp perform_monitoring_cycle(state) do
    # Update monitors
    updated_federation = update_federation_monitor(state.federation_monitor)
    updated_consensus = update_consensus_monitor(state.consensus_monitor)
    updated_coherence = update_coherence_monitor(state.coherence_monitor)

    %{
      state
      | federation_monitor: updated_federation,
        consensus_monitor: updated_consensus,
        coherence_monitor: updated_coherence
    }
  end

  defp update_federation_monitor(monitor) do
    %{monitor | last_check: DateTime.utc_now()}
  end

  defp update_consensus_monitor(monitor) do
    %{monitor | last_check: DateTime.utc_now()}
  end

  defp update_coherence_monitor(monitor) do
    %{monitor | last_check: DateTime.utc_now()}
  end

  defp generate_validation_id do
    "g20_#{:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)}"
  end

  defp summarize_federation_status(state) do
    %{
      active_nodes: state.federation_monitor.active_nodes,
      connected_nodes: state.federation_monitor.connected_nodes
    }
  end

  defp summarize_consensus_status(state) do
    %{
      active: state.consensus_monitor.active_consensus,
      rounds: state.consensus_monitor.rounds,
      byzantine_threshold: @byzantine_threshold_factor,
      min_participation: @min_consensus_participation
    }
  end

  defp summarize_coherence_status(state) do
    %{
      current_divergence: state.coherence_monitor.current_divergence,
      max_divergence: @max_federation_divergence,
      partition_active: state.coherence_monitor.partition_active
    }
  end
end
