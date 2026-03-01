defmodule Prismatic.Safety.Gen20.TrinityGateTest do
  use ExUnit.Case, async: true

  alias Prismatic.Safety.Gen20.TrinityGate

  describe "get_layer_definitions/0" do
    test "returns all 15 layers" do
      definitions = TrinityGate.get_layer_definitions()
      assert map_size(definitions) == 15
      assert Map.has_key?(definitions, :L1)
      assert Map.has_key?(definitions, :L15)
    end

    test "generation 20 layers have correct metadata" do
      definitions = TrinityGate.get_layer_definitions()

      l13 = definitions[:L13]
      assert l13.generation == 20
      assert l13.name == "Federation Consensus Safety"
      assert l13.enforcement == :mandatory

      l14 = definitions[:L14]
      assert l14.generation == 20
      assert l14.name == "Cross-Platform Coherence"

      l15 = definitions[:L15]
      assert l15.generation == 20
      assert l15.name == "API Safety Contract"
      assert l15.threshold == 0.99999
    end
  end

  describe "validate_layer/2 - L13 Federation Consensus Safety" do
    test "passes with default (no federation context)" do
      operation = %{type: :test, timestamp: DateTime.utc_now()}
      assert {:ok, :passed} = TrinityGate.validate_layer(:L13, operation)
    end

    test "passes with sufficient nodes for byzantine threshold" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          total_nodes: 10,
          faulty_nodes: 2,
          agreement_ratio: 0.95
        }
      }

      assert {:ok, :passed} = TrinityGate.validate_layer(:L13, operation)
    end

    test "fails when byzantine threshold not met" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          total_nodes: 3,
          faulty_nodes: 2,
          agreement_ratio: 1.0
        }
      }

      assert {:error, {:layer_checks_failed, _reasons}} =
               TrinityGate.validate_layer(:L13, operation)
    end

    test "fails with insufficient agreement ratio" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          total_nodes: 10,
          faulty_nodes: 0,
          agreement_ratio: 0.5
        }
      }

      assert {:error, {:layer_checks_failed, _reasons}} =
               TrinityGate.validate_layer(:L13, operation)
    end

    test "halts on non-terminating consensus" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          total_nodes: 10,
          faulty_nodes: 0,
          agreement_ratio: 1.0,
          consensus_active: true,
          consensus_rounds: 25,
          max_consensus_rounds: 10
        }
      }

      assert {:halt, {:consensus_non_terminating, 25}} =
               TrinityGate.validate_layer(:L13, operation)
    end

    test "warns on slow consensus" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          total_nodes: 10,
          faulty_nodes: 0,
          agreement_ratio: 1.0,
          consensus_active: true,
          consensus_rounds: 15,
          max_consensus_rounds: 10
        }
      }

      assert {:ok, :passed_with_warnings, warnings} =
               TrinityGate.validate_layer(:L13, operation)

      assert {:consensus_slow, 15} in warnings
    end
  end

  describe "validate_layer/2 - L14 Cross-Platform Coherence" do
    test "passes with no partition" do
      operation = %{type: :test, timestamp: DateTime.utc_now()}
      assert {:ok, :passed} = TrinityGate.validate_layer(:L14, operation)
    end

    test "passes with bounded partition" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          partition_active: true,
          partition_duration_ms: 10_000,
          consciousness_divergence: 0.05
        }
      }

      assert {:ok, :passed} = TrinityGate.validate_layer(:L14, operation)
    end

    test "fails on partition exceeding limit" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          partition_active: true,
          partition_duration_ms: 90_000,
          consciousness_divergence: 0.0
        }
      }

      assert {:error, {:layer_checks_failed, _reasons}} =
               TrinityGate.validate_layer(:L14, operation)
    end

    test "halts on critical divergence" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          consciousness_divergence: 0.25
        }
      }

      assert {:halt, {:divergence_critical, 0.25}} =
               TrinityGate.validate_layer(:L14, operation)
    end

    test "fails on exceeded divergence" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          consciousness_divergence: 0.12
        }
      }

      assert {:error, {:layer_checks_failed, _reasons}} =
               TrinityGate.validate_layer(:L14, operation)
    end

    test "warns on elevated divergence" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          consciousness_divergence: 0.085
        }
      }

      assert {:ok, :passed_with_warnings, warnings} =
               TrinityGate.validate_layer(:L14, operation)

      assert {:divergence_elevated, 0.085} in warnings
    end

    test "fails on slow convergence during healing" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        federation_context: %{
          healing_active: true,
          convergence_rate: 0.3
        }
      }

      assert {:error, {:layer_checks_failed, _reasons}} =
               TrinityGate.validate_layer(:L14, operation)
    end
  end

  describe "validate_layer/2 - L15 API Safety Contract" do
    test "passes with default safe operation" do
      operation = %{type: :test, timestamp: DateTime.utc_now()}
      assert {:ok, :passed} = TrinityGate.validate_layer(:L15, operation)
    end

    test "halts when human oversight not preserved" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        human_oversight: false
      }

      assert {:halt, :human_oversight_not_preserved} =
               TrinityGate.validate_layer(:L15, operation)
    end

    test "fails when consciousness modification lacks rollback" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        human_oversight: true,
        modifies_consciousness: true,
        rollback_available: false
      }

      assert {:error, {:layer_checks_failed, _reasons}} =
               TrinityGate.validate_layer(:L15, operation)
    end

    test "passes consciousness modification with rollback" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        human_oversight: true,
        modifies_consciousness: true,
        rollback_available: true
      }

      assert {:ok, :passed} = TrinityGate.validate_layer(:L15, operation)
    end

    test "fails when safety propagation not verified" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        human_oversight: true,
        api_context: %{
          triggers_safety_alert: true,
          safety_propagation_verified: false
        }
      }

      assert {:error, {:layer_checks_failed, _reasons}} =
               TrinityGate.validate_layer(:L15, operation)
    end
  end

  describe "validate_consciousness_operation/2 (inline)" do
    test "passes all 15 layers for safe default operation" do
      operation = %{type: :test, timestamp: DateTime.utc_now(), human_oversight: true}
      assert {:ok, :all_layers_passed} = TrinityGate.validate_consciousness_operation(operation)
    end

    test "fails on human oversight violation at L7" do
      operation = %{type: :test, timestamp: DateTime.utc_now(), human_oversight: false}

      # L7 returns {:error, :human_oversight_required}, which inline validation
      # wraps as {:error, {:layer_failed, :L7, :human_oversight_required}}
      assert {:error, {:layer_failed, :L7, :human_oversight_required}} =
               TrinityGate.validate_consciousness_operation(operation)
    end

    test "supports skip_layers option" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        human_oversight: false,
        federation_context: %{consciousness_divergence: 0.25}
      }

      # Skip L7 (singularity safety) and L14 (coherence) and L15 (API safety)
      result =
        TrinityGate.validate_consciousness_operation(operation,
          skip_layers: [:L7, :L14, :L15]
        )

      # Should still pass since we skipped the problematic layers
      assert {:ok, _} = result
    end

    test "collects warnings across layers" do
      operation = %{
        type: :test,
        timestamp: DateTime.utc_now(),
        human_oversight: true,
        federation_context: %{
          consciousness_divergence: 0.085,
          consensus_active: true,
          consensus_rounds: 15,
          max_consensus_rounds: 10,
          agreement_ratio: 1.0,
          total_nodes: 10,
          faulty_nodes: 0
        }
      }

      result = TrinityGate.validate_consciousness_operation(operation)
      # Warnings are accumulated as [{layer, [warnings]}] tuples
      assert {:ok, :passed_with_warnings, warnings} = result
      assert length(warnings) >= 1
    end
  end

  describe "get_gate_status/0 (without GenServer)" do
    test "returns operational status" do
      status = TrinityGate.get_gate_status()
      assert status.generation == 20
      assert status.layers == 15
      assert status.operational == true
    end
  end

  describe "get_federation_consensus_status/0 (without GenServer)" do
    test "returns consensus parameters" do
      status = TrinityGate.get_federation_consensus_status()
      assert status.byzantine_threshold == 3
      assert status.min_participation == 0.67
    end
  end

  describe "get_coherence_status/0 (without GenServer)" do
    test "returns coherence parameters" do
      status = TrinityGate.get_coherence_status()
      assert status.max_divergence == 0.10
    end
  end
end
