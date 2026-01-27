defmodule PrismaticBifurcation.Integration.Lean4PrologIntegrationTest do
  @moduledoc """
  Integration tests for Lean4 + Prolog formal verification workflow.

  Tests the complete formal verification pipeline:
  1. Bifurcation detection
  2. Prolog rule classification
  3. Lean4 theorem proving
  4. Trinity Gate validation

  ARCHER SUPREME: Deep integration validation with tactical precision.
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.Lean4.VerificationBridge
  alias PrismaticBifurcation.Prolog.BifurcationRules
  alias PrismaticBifurcation.Detectors.{SaddleNode, Hopf, Pitchfork}
  alias PrismaticBifurcation.Supreme.UnifiedEngine

  @moduletag :integration
  @moduletag :lean4_prolog

  describe "Lean4 verification workflow" do
    test "verifies saddle-node detection with Lean4 proof" do
      # Create test signal with saddle-node characteristics
      signal = generate_saddle_node_signal()

      # Detect bifurcation
      detector = SaddleNode.new()
      {:ok, detection} = SaddleNode.detect(detector, signal)

      # Verify with Lean4
      {:ok, proof} = VerificationBridge.verify_bifurcation_type(detection, :saddle_node)

      assert proof.valid == true
      assert proof.theorem_name =~ "saddle_node"
      assert proof.confidence >= 0.95
    end

    test "verifies hopf bifurcation with oscillation theorem" do
      signal = generate_hopf_signal()

      detector = Hopf.new()
      {:ok, detection} = Hopf.detect(detector, signal)

      {:ok, proof} = VerificationBridge.verify_bifurcation_type(detection, :hopf)

      assert proof.valid == true
      assert proof.theorem_name =~ "hopf"
      assert Map.has_key?(proof.evidence, :frequency_proof)
    end

    test "fails verification for mismatched bifurcation type" do
      signal = generate_saddle_node_signal()

      detector = SaddleNode.new()
      {:ok, detection} = SaddleNode.detect(detector, signal)

      # Attempt to verify as wrong type
      result = VerificationBridge.verify_bifurcation_type(detection, :hopf)

      case result do
        {:error, _} -> :ok
        {:ok, proof} -> assert proof.valid == false
      end
    end

    test "trinity gate validation passes for high-confidence detection" do
      {:ok, engine} = UnifiedEngine.start_link(enable_lean4: true)

      signal = generate_saddle_node_signal()
      context = %{
        require_formal_verification: true,
        confidence_threshold: 0.8
      }

      {:ok, envelope} = UnifiedEngine.analyze_dil(engine, signal, context)

      assert envelope.payload.trinity_gate_status == :passed
      assert envelope.confidence >= 0.8

      GenServer.stop(engine)
    end
  end

  describe "Prolog reasoning workflow" do
    test "classifies bifurcation using declarative rules" do
      evidence = %{
        eigenvalue_real: 0.0,
        eigenvalue_imag: 0.0,
        parameter_change: :smooth,
        stability_change: :lost
      }

      {:ok, classification} = BifurcationRules.classify_bifurcation(evidence, [])

      assert classification.bifurcation_type in [:saddle_node, :transcritical, :pitchfork]
      assert classification.reasoning_chain != []
    end

    test "applies constraint solving for parameter optimization" do
      constraints = %{
        bifurcation_type: :hopf,
        frequency_range: {0.1, 10.0},
        stability: :unstable
      }

      {:ok, params} = BifurcationRules.solve_constraints(constraints)

      assert params.frequency >= 0.1
      assert params.frequency <= 10.0
      assert params.eigenvalue_real <= 0.0
    end

    test "veto decision based on insufficient evidence" do
      evidence = %{
        data_points: 5,  # Too few
        confidence: 0.4  # Too low
      }

      {:ok, veto_result} = BifurcationRules.should_veto?(evidence, [])

      assert veto_result.veto == true
      assert veto_result.reason =~ "insufficient"
    end
  end

  describe "Lean4 + Prolog combined workflow" do
    test "complete formal verification pipeline" do
      {:ok, engine} = UnifiedEngine.start_link(
        enable_lean4: true,
        enable_prolog: true,
        enable_nabla: true
      )

      signal = generate_pitchfork_signal()
      context = %{
        require_formal_verification: true,
        require_prolog_reasoning: true,
        confidence_threshold: 0.85
      }

      {:ok, envelope} = UnifiedEngine.analyze_dil(engine, signal, context)

      # Verify Prolog classification present
      assert envelope.payload.prolog_classification != nil
      assert envelope.payload.prolog_classification.reasoning_chain != []

      # Verify Lean4 proof present
      assert envelope.payload.formal_verification != nil
      assert envelope.payload.formal_verification.valid == true

      # Verify Trinity Gate passed
      assert envelope.payload.trinity_gate_status == :passed

      GenServer.stop(engine)
    end

    test "handles disagreement between Prolog and detection" do
      {:ok, engine} = UnifiedEngine.start_link(
        enable_lean4: true,
        enable_prolog: true
      )

      signal = generate_ambiguous_signal()
      context = %{
        require_formal_verification: true,
        require_prolog_reasoning: true,
        handle_disagreement: :log
      }

      {:ok, envelope} = UnifiedEngine.analyze_dil(engine, signal, context)

      # Should track disagreement
      if envelope.payload.detection_type != envelope.payload.prolog_classification.bifurcation_type do
        assert envelope.metadata.disagreement_logged == true
      end

      GenServer.stop(engine)
    end

    test "formal proof generation for bifurcation theorems" do
      evidence = %{
        eigenvalue_crossing: true,
        crossing_type: :real_axis,
        direction: :positive_to_negative
      }

      {:ok, proof} = VerificationBridge.generate_proof(:saddle_node_theorem, evidence)

      assert proof.theorem != ""
      assert proof.proof_steps != []
      assert proof.valid == true
    end
  end

  describe "performance benchmarks" do
    @tag :benchmark
    test "Lean4 verification completes within time limit" do
      signal = generate_saddle_node_signal()
      detector = SaddleNode.new()
      {:ok, detection} = SaddleNode.detect(detector, signal)

      {time, {:ok, _proof}} = :timer.tc(fn ->
        VerificationBridge.verify_bifurcation_type(detection, :saddle_node)
      end)

      # Should complete within 500ms
      assert time < 500_000
    end

    @tag :benchmark
    test "Prolog classification completes within time limit" do
      evidence = %{
        eigenvalue_real: 0.0,
        eigenvalue_imag: 0.0
      }

      {time, {:ok, _classification}} = :timer.tc(fn ->
        BifurcationRules.classify_bifurcation(evidence, [])
      end)

      # Should complete within 100ms
      assert time < 100_000
    end
  end

  # Test signal generators

  defp generate_saddle_node_signal do
    # Pre-bifurcation: stable equilibrium
    # Post-bifurcation: equilibrium lost
    stable = List.duplicate(1.0, 100)
    transition = Enum.map(1..50, fn i -> 1.0 + :math.sin(i / 5.0) * 0.5 end)
    unstable = Enum.map(1..100, fn i -> :math.exp(i / 50.0) end)

    stable ++ transition ++ unstable
  end

  defp generate_hopf_signal do
    # Onset of oscillations with increasing amplitude
    Enum.map(1..500, fn i ->
      amplitude = if i < 250, do: 0.1, else: 1.0
      amplitude * :math.sin(2 * :math.pi * i / 20.0)
    end)
  end

  defp generate_pitchfork_signal do
    # Symmetry breaking: single equilibrium splits into three
    Enum.map(1..300, fn i ->
      if i < 150 do
        0.0 + (:rand.uniform() - 0.5) * 0.01
      else
        # Split into +1 or -1
        if rem(i, 2) == 0, do: 1.0, else: -1.0
      end
    end)
  end

  defp generate_ambiguous_signal do
    # Signal with characteristics of multiple bifurcation types
    Enum.map(1..200, fn i ->
      :math.sin(i / 10.0) * :math.exp(-i / 100.0) + (:rand.uniform() - 0.5) * 0.2
    end)
  end
end
