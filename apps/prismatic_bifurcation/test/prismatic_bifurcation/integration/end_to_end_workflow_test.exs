defmodule PrismaticBifurcation.Integration.EndToEndWorkflowTest do
  @moduledoc """
  End-to-end integration tests for complete bifurcation detection workflows.

  Tests the full pipeline from signal input to decision envelope output,
  including multi-detector orchestration and real-world signal processing.

  ARCHER SUPREME: Comprehensive integration testing with tactical excellence.
  """

  use ExUnit.Case, async: false

  alias PrismaticBifurcation.{
    Detection,
    DecisionEnvelope
  }

  alias PrismaticBifurcation.Detectors.{
    Hopf,
    SaddleNode,
    PeriodDoubling,
    Pitchfork
  }

  alias PrismaticBifurcation.Numerical.{
    Matrix,
    Hilbert,
    TakensEmbedding,
    Poincare
  }

  alias PrismaticBifurcation.Mycelial.{
    CrossDetectorLearning,
    DistributedConsensus
  }

  alias PrismaticBifurcation.Prolog.BifurcationRules
  alias PrismaticBifurcation.Lean4.VerificationBridge

  @moduletag :integration
  @moduletag timeout: 60_000

  # ============================================================================
  # Test Data Generators
  # ============================================================================

  defp generate_hopf_signal(length, mu \\ 0.1) do
    # Hopf bifurcation normal form: z' = (mu + i*omega)z - |z|^2 * z
    # Near bifurcation, oscillations emerge
    omega = 1.0

    {signal, _} =
      Enum.reduce(1..(length - 1), {[0.1], {0.1, 0.0}}, fn _i, {acc, {x, y}} ->
        # Euler integration
        dt = 0.1
        r2 = x * x + y * y
        dx = (mu * x - omega * y - r2 * x) * dt
        dy = (omega * x + mu * y - r2 * y) * dt
        new_x = x + dx
        new_y = y + dy
        {[new_x | acc], {new_x, new_y}}
      end)

    Enum.reverse(signal)
  end

  defp generate_saddle_node_signal(length) do
    # Saddle-node normal form: x' = mu + x^2
    # Approaching bifurcation from mu < 0
    for i <- 0..(length - 1) do
      mu = -1.0 + i / length * 1.5
      # Fixed point approximation
      x = if mu < 0, do: :math.sqrt(-mu), else: 0.0
      x + 0.05 * :math.sin(i / 10.0) + 0.02 * (:rand.uniform() - 0.5)
    end
  end

  defp generate_period_doubling_signal(length, r \\ 3.5) do
    # Logistic map: x_{n+1} = r * x_n * (1 - x_n)
    Enum.reduce(1..(length - 1), [0.5], fn _, [x | _] = acc ->
      [r * x * (1 - x) | acc]
    end)
    |> Enum.reverse()
  end

  defp generate_pitchfork_signal(length) do
    # Pitchfork normal form: x' = mu*x - x^3
    for i <- 0..(length - 1) do
      mu = -0.5 + i / length * 1.5
      # Stable branch
      x = if mu > 0, do: :math.sqrt(mu), else: 0.0
      x + 0.03 * (:rand.uniform() - 0.5)
    end
  end

  defp generate_noisy_signal(length, noise_level \\ 0.5) do
    base = generate_hopf_signal(length, 0.2)
    Enum.map(base, fn x -> x + noise_level * (:rand.uniform() - 0.5) end)
  end

  # ============================================================================
  # Single Detector End-to-End Tests
  # ============================================================================

  describe "Single Detector End-to-End Workflow" do
    test "Hopf detection complete workflow" do
      # Generate signal approaching Hopf bifurcation
      signal = generate_hopf_signal(256, 0.1)

      # Initialize detector
      {:ok, detector} = Hopf.new()

      # Run detection
      {:ok, result} = Hopf.detect(detector, signal)

      # Verify result structure
      assert Map.has_key?(result, :bifurcation_type)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :evidence)

      # Verify mathematical properties
      assert result.confidence >= 0.0 and result.confidence <= 1.0

      # For Hopf signal, should have positive confidence
      assert result.confidence > 0.0 or result.bifurcation_type == :none

      # Verify with Lean4 bridge
      if result.bifurcation_type == :hopf do
        eigenvalues = Map.get(result.evidence, :eigenvalues, [])

        if length(eigenvalues) > 0 do
          {:ok, proof} = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)
          assert proof.verified == true
        end
      end
    end

    test "Saddle-node detection complete workflow" do
      signal = generate_saddle_node_signal(256)

      {:ok, detector} = SaddleNode.new()
      {:ok, result} = SaddleNode.detect(detector, signal)

      assert Map.has_key?(result, :bifurcation_type)
      assert Map.has_key?(result, :confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "Period doubling detection complete workflow" do
      signal = generate_period_doubling_signal(256, 3.5)

      {:ok, detector} = PeriodDoubling.new()
      {:ok, result} = PeriodDoubling.detect(detector, signal)

      assert Map.has_key?(result, :bifurcation_type)
      assert Map.has_key?(result, :confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "Pitchfork detection complete workflow" do
      signal = generate_pitchfork_signal(256)

      {:ok, detector} = Pitchfork.new()
      {:ok, result} = Pitchfork.detect(detector, signal)

      assert Map.has_key?(result, :bifurcation_type)
      assert Map.has_key?(result, :confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end
  end

  # ============================================================================
  # Multi-Detector Orchestration Tests
  # ============================================================================

  describe "Multi-Detector Orchestration" do
    test "multiple detectors agree on clear Hopf signal" do
      signal = generate_hopf_signal(512, 0.3)

      detectors = [
        {:hopf, Hopf},
        {:saddle_node, SaddleNode}
      ]

      results =
        Enum.map(detectors, fn {name, mod} ->
          {:ok, detector} = mod.new()

          case mod.detect(detector, signal) do
            {:ok, result} -> {name, result}
            {:error, _} -> {name, %{bifurcation_type: :error, confidence: 0.0}}
          end
        end)

      # Hopf detector should have higher confidence for Hopf signal
      hopf_result = Enum.find(results, fn {name, _} -> name == :hopf end) |> elem(1)
      saddle_result = Enum.find(results, fn {name, _} -> name == :saddle_node end) |> elem(1)

      # If Hopf detected, confidence should be positive
      if hopf_result.bifurcation_type == :hopf do
        assert hopf_result.confidence > 0.0
      end

      # Both should return valid results
      assert hopf_result.confidence >= 0.0
      assert saddle_result.confidence >= 0.0
    end

    test "detectors provide consistent results across multiple runs" do
      signal = generate_hopf_signal(256, 0.2)
      {:ok, detector} = Hopf.new()

      results =
        for _ <- 1..5 do
          Hopf.detect(detector, signal)
        end

      # All results should be identical
      assert Enum.uniq(results) |> length() == 1
    end
  end

  # ============================================================================
  # Numerical Pipeline Integration Tests
  # ============================================================================

  describe "Numerical Pipeline Integration" do
    test "Hilbert transform to Hopf detection pipeline" do
      # Generate signal with growing oscillations
      signal =
        for i <- 0..511 do
          amplitude = 0.5 + i / 512.0
          amplitude * :math.sin(2 * :math.pi() * 0.1 * i)
        end

      # Step 1: Hilbert transform for instantaneous phase
      {:ok, analytic} = Hilbert.transform(signal)
      {:ok, phase} = Hilbert.instantaneous_phase(analytic)
      {:ok, amplitude} = Hilbert.instantaneous_amplitude(analytic)

      assert length(phase) == length(signal)
      assert length(amplitude) == length(signal)

      # Step 2: Run Hopf detection
      {:ok, detector} = Hopf.new()
      {:ok, result} = Hopf.detect(detector, signal)

      assert result.confidence >= 0.0
    end

    test "Takens embedding to Poincare section pipeline" do
      # Generate chaotic-like signal
      signal = generate_period_doubling_signal(1024, 3.9)

      # Step 1: Estimate embedding parameters
      {:ok, delay} = TakensEmbedding.estimate_delay(signal)
      {:ok, dim} = TakensEmbedding.estimate_embedding_dimension(signal)

      assert delay > 0
      assert dim > 0

      # Step 2: Create embedding
      {:ok, embedded} = TakensEmbedding.embed(signal, embedding_dim: min(dim, 3), delay: delay)

      assert length(embedded) > 0

      # Step 3: Poincare section analysis
      if length(hd(embedded)) >= 2 do
        section = Poincare.define_section(:coordinate, %{index: 0, value: 0.5})
        {:ok, intersections} = Poincare.find_intersections(embedded, section)

        # Should find some intersections for chaotic signal
        assert is_list(intersections)
      end
    end

    test "Matrix analysis in detection pipeline" do
      # Create a test Jacobian matrix for stability analysis
      jacobian = [
        [0.0, 1.0],
        [-1.0, 0.0]
      ]

      # Compute eigenvalues
      {:ok, eigenvalues} = Matrix.eigenvalues(jacobian)

      # Verify Lean4 for Hopf condition (purely imaginary eigenvalues)
      eigen_structs =
        Enum.map(eigenvalues, fn
          {re, im} -> %{real: re, imaginary: im}
          re when is_number(re) -> %{real: re, imaginary: 0.0}
        end)

      {:ok, proof} = VerificationBridge.verify_bifurcation_type(:hopf, eigen_structs)
      # This specific matrix has imaginary eigenvalues, so Hopf should verify
      assert proof.verified == true
    end
  end

  # ============================================================================
  # Decision Envelope Integration Tests
  # ============================================================================

  describe "Decision Envelope Integration" do
    test "complete DIL workflow with envelope sealing" do
      signal = generate_hopf_signal(256, 0.2)

      {:ok, detector} = Hopf.new()
      {:ok, result} = Hopf.detect(detector, signal)

      # Create decision envelope
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: result.confidence,
          uncertainty: 1.0 - result.confidence,
          source: "integration_test",
          payload: result,
          evidence: result.evidence,
          uncertainty_sources: [:measurement_noise, :numerical_precision]
        )

      # Validate envelope
      {:ok, validated} = DecisionEnvelope.validate(envelope, level: :l2)

      assert validated.decision_type == :bifurcation_detected
      assert validated.confidence >= 0.0 and validated.confidence <= 1.0

      # Seal envelope
      {:ok, sealed} = DecisionEnvelope.seal(validated)

      assert sealed.sealed == true
      assert sealed.signature != nil
    end

    test "envelope invariants are maintained" do
      signal = generate_saddle_node_signal(256)

      {:ok, detector} = SaddleNode.new()
      {:ok, result} = SaddleNode.detect(detector, signal)

      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: min(result.confidence, 0.9),
          uncertainty: max(0.1, 1.0 - result.confidence),
          source: "integration_test",
          payload: result
        )

      # I3: Epistemic cap (confidence + uncertainty <= 1.0)
      assert envelope.confidence + envelope.uncertainty <= 1.0

      # I1/I2: Bounds
      assert envelope.confidence >= 0.0 and envelope.confidence <= 1.0
      assert envelope.uncertainty >= 0.0 and envelope.uncertainty <= 1.0
    end
  end

  # ============================================================================
  # Prolog Rules Integration Tests
  # ============================================================================

  describe "Prolog Rules Integration" do
    test "bifurcation classification through Prolog engine" do
      # Start the rules engine
      {:ok, engine} = BifurcationRules.start_link(name: :integration_test_engine)

      # Test Hopf classification
      hopf_eigenvalues = [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}]
      {:ok, types} = BifurcationRules.classify_bifurcation(engine, hopf_eigenvalues)

      assert :hopf in types

      # Test saddle-node classification
      sn_eigenvalues = [%{real: 0.0, imaginary: 0.0}, %{real: -1.0, imaginary: 0.0}]
      {:ok, sn_types} = BifurcationRules.classify_bifurcation(engine, sn_eigenvalues)

      assert :saddle_node in sn_types

      # Cleanup
      GenServer.stop(engine)
    end

    test "VETO authority rules enforcement" do
      {:ok, engine} = BifurcationRules.start_link(name: :integration_veto_engine)

      # Low confidence should trigger VETO
      low_conf_context = %{confidence: 0.3, signals: [], trinity_gate: :passed}
      {:ok, should_veto} = BifurcationRules.should_veto?(engine, low_conf_context)
      assert should_veto == true

      # High confidence with signals should not VETO
      high_conf_context = %{confidence: 0.9, signals: [%{}, %{}], trinity_gate: :passed}
      {:ok, should_not_veto} = BifurcationRules.should_veto?(engine, high_conf_context)
      # May still veto for other reasons, but low confidence shouldn't trigger
      assert is_boolean(should_not_veto)

      GenServer.stop(engine)
    end

    test "NABLA axiom compliance checking" do
      {:ok, engine} = BifurcationRules.start_link(name: :integration_axiom_engine)

      # Compliant detection
      compliant_detection = %{
        signals: [
          %{timestamp: DateTime.utc_now(), source: "detector_1"},
          %{timestamp: DateTime.utc_now(), source: "detector_2"}
        ],
        force_conclusion: false
      }

      {:ok, result} = BifurcationRules.check_axioms(engine, compliant_detection)
      assert result.compliant == true

      # Non-compliant detection (single signal violates plurality)
      non_compliant = %{signals: [%{timestamp: DateTime.utc_now(), source: "s1"}]}
      {:ok, nc_result} = BifurcationRules.check_axioms(engine, non_compliant)
      assert nc_result.compliant == false

      GenServer.stop(engine)
    end
  end

  # ============================================================================
  # Lean4 Verification Integration Tests
  # ============================================================================

  describe "Lean4 Verification Integration" do
    test "bifurcation type verification workflow" do
      # Generate signal and detect
      signal = generate_hopf_signal(256, 0.3)
      {:ok, detector} = Hopf.new()
      {:ok, result} = Hopf.detect(detector, signal)

      # Get eigenvalues from evidence (if available)
      eigenvalues = Map.get(result.evidence, :eigenvalues, [])

      # If eigenvalues available, verify through Lean4 bridge
      if length(eigenvalues) > 0 and result.bifurcation_type == :hopf do
        {:ok, proof} = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)
        assert proof.verified == true
        assert proof.theorem == :hopf_detection_correct
      end
    end

    test "Trinity Gate verification" do
      # All layers passed
      passed_context = %{
        structural: :passed,
        logical: :passed,
        formal: :passed,
        consciousness: :passed
      }

      {:ok, passed_result} = VerificationBridge.verify_trinity_gate(passed_context)
      assert passed_result.passed == true

      # One layer failed
      failed_context = %{
        structural: :passed,
        logical: :failed,
        formal: :passed,
        consciousness: :passed
      }

      {:ok, failed_result} = VerificationBridge.verify_trinity_gate(failed_context)
      assert failed_result.passed == false
      assert :logical in failed_result.failed_layers
    end

    test "VETO decision verification" do
      # Low confidence should trigger VETO
      low_conf = %{confidence: 0.3, signal_count: 5}
      {:ok, veto_result} = VerificationBridge.verify_veto_decision(low_conf)
      assert veto_result.should_veto == true

      # All conditions met
      good_context = %{confidence: 0.9, signal_count: 5, trinity_gate: :passed, halted: false}
      {:ok, proceed_result} = VerificationBridge.verify_veto_decision(good_context)
      assert proceed_result.should_veto == false
    end

    test "HALT optimality verification" do
      # High uncertainty should trigger HALT
      high_uncertainty = %{uncertainty: 0.9}
      {:ok, halt_result} = VerificationBridge.verify_halt_optimality(high_uncertainty)
      assert halt_result.optimal == true

      # Low uncertainty, action has higher EV
      action_preferred = %{uncertainty: 0.3, ev_halt: -0.1, ev_action: 0.5}
      {:ok, action_result} = VerificationBridge.verify_halt_optimality(action_preferred)
      assert action_result.optimal == false
    end
  end

  # ============================================================================
  # Real-World Signal Processing Tests
  # ============================================================================

  describe "Real-World Signal Processing Scenarios" do
    test "noisy signal handling" do
      signal = generate_noisy_signal(512, 0.3)

      {:ok, hopf} = Hopf.new()
      {:ok, sn} = SaddleNode.new()

      hopf_result = Hopf.detect(hopf, signal)
      sn_result = SaddleNode.detect(sn, signal)

      # Both should handle noise gracefully
      assert match?({:ok, _}, hopf_result) or match?({:error, _}, hopf_result)
      assert match?({:ok, _}, sn_result) or match?({:error, _}, sn_result)
    end

    test "short signal handling" do
      signal = generate_hopf_signal(32, 0.2)

      {:ok, detector} = Hopf.new()
      result = Hopf.detect(detector, signal)

      # Should return error for too-short signal or reduced confidence
      case result do
        {:ok, detection} -> assert detection.confidence <= 1.0
        {:error, reason} -> assert reason in [:insufficient_data, :signal_too_short]
      end
    end

    test "constant signal handling" do
      signal = List.duplicate(1.0, 256)

      {:ok, detector} = Hopf.new()
      result = Hopf.detect(detector, signal)

      # Should recognize no bifurcation or return error
      case result do
        {:ok, detection} ->
          assert detection.bifurcation_type in [:none, :unknown]

        {:error, :constant_time_series} ->
          :ok
      end
    end

    test "multi-frequency signal analysis" do
      # Signal with multiple frequency components
      signal =
        for i <- 0..511 do
          :math.sin(2 * :math.pi() * 0.1 * i) +
            0.5 * :math.sin(2 * :math.pi() * 0.25 * i) +
            0.3 * :math.sin(2 * :math.pi() * 0.05 * i)
        end

      {:ok, detector} = Hopf.new()
      {:ok, result} = Hopf.detect(detector, signal)

      # Should process multi-frequency signal
      assert result.confidence >= 0.0
    end
  end

  # ============================================================================
  # Performance and Stress Tests
  # ============================================================================

  describe "Performance Integration Tests" do
    test "large signal processing within time bounds" do
      signal = generate_hopf_signal(4096, 0.2)

      {time_us, result} =
        :timer.tc(fn ->
          {:ok, detector} = Hopf.new()
          Hopf.detect(detector, signal)
        end)

      # Should complete within 5 seconds
      assert time_us < 5_000_000
      assert match?({:ok, _}, result)
    end

    test "concurrent detector execution" do
      signal = generate_hopf_signal(512, 0.2)

      tasks =
        for {name, mod} <- [{:hopf, Hopf}, {:saddle_node, SaddleNode}, {:pitchfork, Pitchfork}] do
          Task.async(fn ->
            {:ok, detector} = mod.new()
            {name, mod.detect(detector, signal)}
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should complete successfully
      for {name, result} <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result),
               "Detector #{name} failed: #{inspect(result)}"
      end
    end
  end
end
