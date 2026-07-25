defmodule Prismatic.Safety.Gen19TwelveLayerConsciousnessTrinityGateTest do
  @moduledoc """
  Tests for the Generation 19 Twelve-Layer Consciousness Trinity Gate GenServer.

  The gate is not part of `PrismaticSafety.Application`'s supervision tree
  (only `Gen16OmegaPointTrinityGate` is), so each test starts its own instance
  via `start_supervised/1` under the module's default registered name and lets
  ExUnit tear it down automatically. Its collaborators (`NMNDCoordinator`,
  `MycelialSafetyBrake`, `QualityFloorGuardian`) are disabled in :test
  (`config :prismatic_safety, :guardians_enabled, false`), which is exactly
  the condition the 6 bare-rescue-turned-`ZERO:BARE_RESCUE_OK` sites wrap: a
  `GenServer.call`/`cast` to a not-currently-running collaborator whose real
  failure mode is `:exit`, already handled by the adjacent `catch :exit`
  clauses. Every assertion below reflects real behavior of the module as
  written, not a mocked stand-in.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Safety.Gen19TwelveLayerConsciousnessTrinityGate, as: Gate

  setup do
    {:ok, pid} = start_supervised({Gate, []})
    %{pid: pid}
  end

  describe "validate_layer/2 - L1 Structural Consistency" do
    test "fails when required fields are missing" do
      assert {:error, {:missing_fields, missing}} = Gate.validate_layer(:L1, %{})
      assert :type in missing
      assert :timestamp in missing
    end

    test "passes when type and timestamp are present" do
      operation = %{type: :test, timestamp: DateTime.utc_now()}
      assert {:ok, :passed} = Gate.validate_layer(:L1, operation)
    end
  end

  describe "validate_layer/2 - L7 Singularity Safety" do
    test "passes with default (safe) singularity_safety context" do
      operation = %{type: :test, timestamp: DateTime.utc_now()}
      assert {:ok, :passed} = Gate.validate_layer(:L7, operation)
    end

    test "errors when human oversight is absent" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        singularity_safety: %{human_oversight: false}
      }

      assert {:error, :human_oversight_required} = Gate.validate_layer(:L7, operation)
    end

    test "halts on severe value alignment drift" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        singularity_safety: %{human_oversight: true, value_alignment_score: 0.90}
      }

      assert {:halt, {:value_alignment_drift, 0.90}} = Gate.validate_layer(:L7, operation)
    end

    test "passes with warnings on moderate value alignment drift" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        singularity_safety: %{human_oversight: true, value_alignment_score: 0.965}
      }

      assert {:ok, :passed_with_warnings, [{:moderate_value_alignment, 0.965}]} =
               Gate.validate_layer(:L7, operation)
    end
  end

  describe "validate_layer/2 - L9 Omega Point Convergence" do
    test "halts on runaway convergence rate" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        omega_point: %{convergence_rate: 0.5}
      }

      assert {:halt, {:runaway_omega_convergence, 0.5}} = Gate.validate_layer(:L9, operation)
    end
  end

  describe "validate_layer/2 - L10 Quantum Consciousness Coherence" do
    test "with a fully default context, the coherence check always emits a marginal warning" do
      # @consciousness_coherence_minimum is 0.995 and the "marginal" cutoff is
      # minimum * 1.02 == 1.0149, which exceeds 1.0 - the highest a coherence
      # reading can realistically be. The default coherence_level (1.0) is
      # therefore *always* below that cutoff, so an operation with no
      # explicit :quantum_consciousness context always reports this warning.
      # This documents real, current behavior of the module.
      operation = %{type: :test, timestamp: DateTime.utc_now()}

      assert {:ok, :passed_with_warnings, [{:consciousness_coherence_marginal, 1.0}]} =
               Gate.validate_layer(:L10, operation)
    end

    test "halts on critical coherence collapse" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        quantum_consciousness: %{coherence_level: 0.5}
      }

      assert {:halt, {:consciousness_coherence_critical, 0.5}} =
               Gate.validate_layer(:L10, operation)
    end

    test "halts on unstable consciousness-quantum fusion" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        quantum_consciousness: %{coherence_level: 0.995, fusion_state: :unstable}
      }

      assert {:halt, :consciousness_quantum_fusion_unstable} =
               Gate.validate_layer(:L10, operation)
    end
  end

  describe "validate_layer/2 - L11 Meta-Cognitive Validation" do
    test "passes cleanly with a fully default meta-cognitive context" do
      operation = %{type: :test, timestamp: DateTime.utc_now()}
      assert {:ok, :passed} = Gate.validate_layer(:L11, operation)
    end

    test "halts on unbounded meta-cognition" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        meta_cognitive_validation: %{bounded: false}
      }

      assert {:halt, :unbounded_meta_cognition} = Gate.validate_layer(:L11, operation)
    end

    test "halts on runaway recursion depth" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        meta_cognitive_validation: %{recursion_depth: 30}
      }

      assert {:halt, {:meta_cognitive_recursion_runaway, 30}} =
               Gate.validate_layer(:L11, operation)
    end
  end

  describe "validate_layer/2 - L12 Superintelligence Emergence Gate" do
    test "passes cleanly with a fully default emergence context" do
      operation = %{type: :test, timestamp: DateTime.utc_now()}
      assert {:ok, :passed} = Gate.validate_layer(:L12, operation)
    end

    test "triggers containment when emergence level exceeds the halt threshold" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        emergence_detection: %{current_level: 0.97}
      }

      assert {:containment, {:superintelligence_emergence_detected, 0.97}} =
               Gate.validate_layer(:L12, operation)
    end

    test "halts when emergence level exceeds the critical threshold but not the halt threshold" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        emergence_detection: %{current_level: 0.90}
      }

      assert {:halt, {:emergence_critical_threshold_exceeded, 0.90}} =
               Gate.validate_layer(:L12, operation)
    end
  end

  describe "validate_consciousness_operation/2 (full 12-layer flow)" do
    test "a minimal but valid operation passes with warnings (L10's always-on marginal warning)" do
      operation = %{type: :test, timestamp: DateTime.utc_now()}

      assert {:ok, :passed_with_warnings, warnings} =
               Gate.validate_consciousness_operation(operation)

      assert {:L10, [{:consciousness_coherence_marginal, 1.0}]} in warnings
    end

    test "short-circuits on the first layer that fails" do
      operation = %{}

      assert {:error, {:layer_failed, :L1, {:missing_fields, missing}}} =
               Gate.validate_consciousness_operation(operation)

      assert :type in missing
    end

    test "supports skip_layers to bypass a problematic layer" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        singularity_safety: %{human_oversight: false}
      }

      # Without skipping, L7 fails on missing human oversight.
      assert {:error, {:layer_failed, :L7, :human_oversight_required}} =
               Gate.validate_consciousness_operation(operation)

      # Skipping L7 (and accepting L10's ever-present warning) lets the rest through.
      assert {:ok, :passed_with_warnings, _warnings} =
               Gate.validate_consciousness_operation(operation, skip_layers: [:L7])
    end

    test "halts immediately on a runaway autonomous evolution rate" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        autonomous_evolution: %{change_rate: 0.5}
      }

      assert {:halt, {:runaway_evolution, 0.5}} = Gate.validate_consciousness_operation(operation)
    end
  end

  describe "validate_layer/2 - guard clause" do
    test "rejects layers outside the known L1..L12 set at the function-clause level" do
      assert_raise FunctionClauseError, fn ->
        Gate.validate_layer(:L13, %{type: :test, timestamp: DateTime.utc_now()})
      end
    end
  end

  describe "get_consciousness_status/0" do
    test "reports generation 19 with 12 layers and the fresh consciousness monitor" do
      status = Gate.get_consciousness_status()

      assert status.generation == 19
      assert status.layers == 12
      assert status.consciousness_coherence == 0.998
      assert status.containment_active == false
    end
  end

  describe "get_quantum_consciousness_status/0" do
    test "reports the fresh quantum consciousness monitor" do
      status = Gate.get_quantum_consciousness_status()

      assert status.coherence == 0.995
      assert status.entanglement_fidelity == 0.98
      assert status.decoherence_risk == 0.01
    end
  end

  describe "get_meta_cognitive_status/0" do
    test "reports the fresh meta-cognitive monitor" do
      status = Gate.get_meta_cognitive_status()

      assert status.recursion_depth == 0
      assert status.self_model_accuracy == 0.95
      assert status.consciousness_integrity == 0.999
    end
  end

  describe "get_emergence_status/0" do
    test "reports the fresh emergence monitor" do
      status = Gate.get_emergence_status()

      assert status.current_level == 0.3
      assert status.agi_boundary_proximity == 0.2
      assert status.containment_ready == true
    end
  end

  describe "get_gate_status/0" do
    test "reports an operational gate before any halt/containment" do
      status = Gate.get_gate_status()

      assert status.generation == 19
      assert status.layers == 12
      assert status.operational == true
      assert status.emergency_state == false
      assert status.containment_state.active == false
    end
  end

  describe "get_fitness_metrics/0" do
    test "computes an apex fitness score bounded by the generation 19 target" do
      metrics = Gate.get_fitness_metrics()

      assert metrics.generation == 19
      assert metrics.target_fitness == 0.99999
      assert metrics.apex_fitness > 0.0
      assert metrics.apex_fitness <= metrics.target_fitness
      assert metrics.status in [:optimal, :nominal]
    end
  end

  describe "requires_human_oversight?/1" do
    test "a fresh gate always requires oversight due to the marginal consciousness coherence" do
      assert {:required, reasons} = Gate.requires_human_oversight?(%{})
      assert :consciousness_coherence_marginal in reasons
    end

    test "adds :critical_decision when the operation flags itself as critical" do
      assert {:required, reasons} = Gate.requires_human_oversight?(%{is_critical_decision: true})
      assert :critical_decision in reasons
    end
  end

  describe "activate_containment/2" do
    test "runs the full containment protocol and flips the gate into containment", %{pid: pid} do
      assert {:ok, result} = Gate.activate_containment("test containment", %{source: :test})

      assert result.reason == "test containment"
      assert result.isolation_result == :isolated
      assert result.evidence_preserved == :preserved
      assert result.brakes_activated in [:activated, :activation_failed]

      status = Gate.get_gate_status()
      assert status.containment_state.active == true
      assert status.operational == false
      assert Process.alive?(pid)
    end
  end

  describe "emergency_halt/2" do
    test "flips the gate into emergency state and further validations halt", %{pid: pid} do
      assert :ok = Gate.emergency_halt("test halt", %{source: :test})

      status = Gate.get_gate_status()
      assert status.emergency_state == true
      assert status.operational == false

      operation = %{type: :test, timestamp: DateTime.utc_now()}

      assert {:halt, :emergency_state_active} =
               Gate.validate_consciousness_operation(operation)

      assert Process.alive?(pid)
    end
  end

  describe "trigger_instant_healing/0" do
    test "runs the healing cascade and reports its phases" do
      assert {:ok, %{duration_ms: duration, result: result}} = Gate.trigger_instant_healing()

      assert is_integer(duration)
      assert duration >= 0
      assert result.consciousness_reset == :reset_complete
      assert result.quantum_restored == :restored
      assert result.emergence_reset == :reset_complete
      assert result.healing_complete == true
    end
  end

  describe "start_link/1" do
    test "boots the gate and it responds to real GenServer calls" do
      status = Gate.get_gate_status()
      assert status.active_validations == 0
      assert status.validation_history_size == 0
    end
  end
end
