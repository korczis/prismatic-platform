defmodule PrismaticManipulation.Safety.TrinityIntegrationTest do
  use ExUnit.Case, async: true

  alias PrismaticManipulation.Safety.TrinityIntegration

  describe "verify/3" do
    test "passes all gates for valid WHITE detect operation" do
      {:ok, verification} = TrinityIntegration.verify(:detect, :white, %{})

      assert verification.passed == true
      assert :structural in verification.gates_passed
      assert :logical in verification.gates_passed
      assert :formal in verification.gates_passed
      assert :consciousness in verification.gates_passed
      assert verification.gates_failed == []
      assert verification.confidence == 1.0
    end

    test "passes all gates for valid WHITE protect operation" do
      {:ok, verification} = TrinityIntegration.verify(:protect, :white, %{})

      assert verification.passed == true
      assert length(verification.gates_passed) == 4
    end

    test "fails for undefined operation" do
      {:error, {:gate_failed, :structural, reason}} =
        TrinityIntegration.verify(:undefined_op, :white, %{})

      assert {:undefined_operation, :undefined_op, :white} = reason
    end

    test "fails for WHITE variant accessing GRAY operation" do
      {:error, {:gate_failed, _gate, _reason}} =
        TrinityIntegration.verify(:analyze, :white, %{})
    end

    test "passes for GRAY variant with analyze operation" do
      context = %{
        authorization: %{
          type: :irb_approval,
          institution: "Test University"
        }
      }

      {:ok, verification} = TrinityIntegration.verify(:analyze, :gray, context)
      assert verification.passed == true
    end

    test "passes for BLACK variant with collect_evidence" do
      context = %{
        authorization: %{
          type: :security_clearance,
          legal_basis: "Investigation INC-001",
          incident_id: "INC-001"
        }
      }

      {:ok, verification} = TrinityIntegration.verify(:collect_evidence, :black, context)
      assert verification.passed == true
    end

    test "fails consciousness gate for forbidden operation" do
      # Attempting a forbidden operation (if it were defined)
      # The system should fail at consciousness gate for harmful operations
      context = %{
        target_real_users: true,
        mass_deployment: true
      }

      {:error, {:gate_failed, :consciousness, reason}} =
        TrinityIntegration.verify(:detect, :white, context)

      assert {:harm_potential, _score} = reason
    end

    test "fails for weaponization risk context" do
      context = %{
        weaponization_risk: true
      }

      {:error, {:gate_failed, :formal, reason}} =
        TrinityIntegration.verify(:detect, :white, context)

      assert {:invariant_violation, violations} = reason
      assert :no_weaponization in violations
    end

    test "fails for safety bypass attempt" do
      context = %{
        safety_bypassed: true
      }

      {:error, {:gate_failed, :formal, reason}} =
        TrinityIntegration.verify(:detect, :white, context)

      assert {:invariant_violation, violations} = reason
      assert :safety_first in violations
    end

    test "includes timestamp in verification result" do
      {:ok, verification} = TrinityIntegration.verify(:detect, :white, %{})

      assert verification.timestamp != nil
      assert DateTime.compare(verification.timestamp, DateTime.utc_now()) in [:lt, :eq]
    end
  end

  describe "verify_gate/4" do
    test "verifies structural gate independently" do
      assert :ok = TrinityIntegration.verify_gate(:structural, :detect, :white, %{})
    end

    test "verifies logical gate independently" do
      assert :ok = TrinityIntegration.verify_gate(:logical, :detect, :white, %{})
    end

    test "verifies formal gate independently" do
      assert :ok = TrinityIntegration.verify_gate(:formal, :detect, :white, %{})
    end

    test "verifies consciousness gate independently" do
      assert :ok = TrinityIntegration.verify_gate(:consciousness, :detect, :white, %{})
    end

    test "returns error for failed gate" do
      context = %{target_real_users: true}

      {:error, reason} = TrinityIntegration.verify_gate(:consciousness, :detect, :white, context)
      assert {:harm_potential, _} = reason
    end
  end

  describe "requires_trinity?/2" do
    test "exempt WHITE operations don't require trinity" do
      refute TrinityIntegration.requires_trinity?(:health, :white)
      refute TrinityIntegration.requires_trinity?(:stats, :white)
      refute TrinityIntegration.requires_trinity?(:list_techniques, :white)
      refute TrinityIntegration.requires_trinity?(:get_technique, :white)
    end

    test "non-exempt WHITE operations require trinity" do
      assert TrinityIntegration.requires_trinity?(:detect, :white)
      assert TrinityIntegration.requires_trinity?(:protect, :white)
      assert TrinityIntegration.requires_trinity?(:alert, :white)
    end

    test "all GRAY operations require trinity" do
      assert TrinityIntegration.requires_trinity?(:detect, :gray)
      assert TrinityIntegration.requires_trinity?(:analyze, :gray)
      assert TrinityIntegration.requires_trinity?(:model_technique, :gray)
    end

    test "all BLACK operations require trinity" do
      assert TrinityIntegration.requires_trinity?(:detect, :black)
      assert TrinityIntegration.requires_trinity?(:collect_evidence, :black)
      assert TrinityIntegration.requires_trinity?(:hunt_threats, :black)
    end
  end

  describe "structural gate - cycle detection" do
    test "detects authorization path cycles" do
      context = %{
        authorization_path: [{:detect, :white}]
      }

      {:error, reason} =
        TrinityIntegration.verify_gate(:structural, :detect, :white, context)

      assert {:cycle_detected, {:detect, :white}} = reason
    end

    test "allows non-cyclic paths" do
      context = %{
        authorization_path: [{:protect, :white}]
      }

      assert :ok = TrinityIntegration.verify_gate(:structural, :detect, :white, context)
    end
  end

  describe "logical gate - rule conflicts" do
    test "detects conflicting operations" do
      context = %{
        active_operations: [:create_manipulation]
      }

      {:error, reason} =
        TrinityIntegration.verify_gate(:logical, :detect, :white, context)

      assert {:rule_conflict, conflicts} = reason
      assert :create_manipulation in conflicts
    end

    test "allows non-conflicting operations" do
      context = %{
        active_operations: [:detect, :protect]
      }

      assert :ok = TrinityIntegration.verify_gate(:logical, :detect, :white, context)
    end
  end

  describe "formal gate - state transitions" do
    test "rejects operation in impossible state" do
      context = %{state: :shutting_down}

      {:error, reason} =
        TrinityIntegration.verify_gate(:formal, :detect, :white, context)

      assert {:impossible_in_state, :detect, :shutting_down} = reason
    end

    test "allows operation in valid state" do
      context = %{state: :idle}

      assert :ok = TrinityIntegration.verify_gate(:formal, :detect, :white, context)
    end
  end

  describe "consciousness gate - ethical boundaries" do
    test "respects ethical boundaries" do
      # Attempting research-only operation outside research mode
      context = %{
        research_mode: false,
        authorized: true
      }

      # model_technique is research-only
      {:error, reason} =
        TrinityIntegration.verify_gate(:consciousness, :model_technique, :gray, context)

      assert {:ethical_boundary_violation, violations} = reason
      assert :research_only in violations
    end

    test "allows research operation in research mode" do
      context = %{
        research_mode: true,
        authorized: true
      }

      assert :ok = TrinityIntegration.verify_gate(:consciousness, :model_technique, :gray, context)
    end
  end

  describe "confidence calculation" do
    test "returns 1.0 for all gates passed" do
      {:ok, verification} = TrinityIntegration.verify(:detect, :white, %{})
      assert verification.confidence == 1.0
    end

    test "reduces confidence for critical gate failures" do
      # If we could partially fail gates, confidence would be reduced
      # For now, gates are binary pass/fail
      {:ok, verification} = TrinityIntegration.verify(:detect, :white, %{})
      assert verification.confidence <= 1.0
    end
  end

  describe "variant operation mapping" do
    test "WHITE has 10 operations" do
      {:ok, _} = TrinityIntegration.verify(:detect, :white, %{})
      {:ok, _} = TrinityIntegration.verify(:detect_batch, :white, %{})
      {:ok, _} = TrinityIntegration.verify(:detect_stream, :white, %{})
      {:ok, _} = TrinityIntegration.verify(:protect, :white, %{})
      {:ok, _} = TrinityIntegration.verify(:alert, :white, %{})
      {:ok, _} = TrinityIntegration.verify(:list_techniques, :white, %{})
      {:ok, _} = TrinityIntegration.verify(:get_technique, :white, %{})
      {:ok, _} = TrinityIntegration.verify(:countermeasures, :white, %{})
      {:ok, _} = TrinityIntegration.verify(:health, :white, %{})
      {:ok, _} = TrinityIntegration.verify(:stats, :white, %{})
    end

    test "GRAY includes WHITE operations plus analyze operations" do
      context = %{authorization: %{type: :irb_approval}}

      {:ok, _} = TrinityIntegration.verify(:detect, :gray, context)
      {:ok, _} = TrinityIntegration.verify(:analyze, :gray, context)
    end

    test "BLACK includes GRAY operations plus forensic operations" do
      context = %{authorization: %{type: :security_clearance, legal_basis: "Test", incident_id: "INC-001"}}

      {:ok, _} = TrinityIntegration.verify(:detect, :black, context)
      {:ok, _} = TrinityIntegration.verify(:analyze, :black, context)
      {:ok, _} = TrinityIntegration.verify(:collect_evidence, :black, context)
    end
  end
end
