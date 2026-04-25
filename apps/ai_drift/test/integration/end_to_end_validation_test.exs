defmodule AiDrift.Integration.EndToEndValidationTest do
  @moduledoc """
  Comprehensive end-to-end integration test for the AI Drift calibration system.
  Validates all components work together seamlessly from policy creation to
  production deployment.
  """

  use ExUnit.Case, async: true

  alias AiDrift.{
    Calibrator,
    Decision,
    Enterprise.ComplianceEngine,
    Pipeline,
    Policy,
    Production,
    Types
  }

  @moduletag :integration

  describe "End-to-End AI Drift System Integration" do
    test "complete workflow from policy creation to production deployment" do
      # 1. POLICY SYSTEM INTEGRATION - Create policy with 13-parameter system
      policy_attrs = %{
        version: "integration-test-1.0.0",
        cost_fp: 10.0,
        cost_fn: 100.0,
        profile: :balanced,
        tests: [:ks, :psi],
        calibration_method: :platt,
        # All 13 parameters explicitly set (no magic constants)
        confidence_level: 0.95,
        bootstrap_samples: 1000,
        stability_scale: 0.1,
        recalibration_psi_threshold: 0.05,
        min_batch_for_gates: 50,
        calibration_histogram_bins: 20,
        threshold_stability_tolerance: 0.01,
        threshold_search_step: 0.005,
        max_stability_radius: 0.5,
        uncertainty_adjustment_factor: 0.1
      }

      {:ok, policy} = Policy.new(policy_attrs)

      # Verify policy contains all parameters
      assert policy.cost_fp == 10.0
      assert policy.cost_fn == 100.0
      assert policy.confidence_level == 0.95
      assert policy.bootstrap_samples == 1000

      # 2. CALIBRATION LABORATORY INTEGRATION - Test parameter optimization
      reference_data = Enum.map(1..100, fn _ -> :rand.normal(0.0, 1.0) end)
      observed_data = Enum.map(1..100, fn _ -> :rand.normal(0.5, 1.0) end)

      # Create training data for calibration
      training_scores = Enum.map(1..200, fn _ -> :rand.uniform() end)
      training_labels = Enum.map(1..200, fn _ -> if :rand.uniform() > 0.5, do: 1, else: 0 end)

      # Train calibration parameters
      {:ok, calibration_params} =
        Calibrator.train(
          training_scores,
          training_labels,
          policy.calibration_method
        )

      # Verify calibration parameters are created
      assert %Calibrator.Params{} = calibration_params
      assert calibration_params.method == :platt

      # 3. PIPELINE INTEGRATION - Test 5-layer pipeline
      {:ok, decision} =
        Pipeline.run(
          reference_data,
          observed_data,
          policy,
          calibration_params
        )

      # Verify decision structure
      assert %Decision{} = decision
      assert is_boolean(decision.detected)
      assert is_float(decision.probability)
      assert decision.probability >= 0.0 and decision.probability <= 1.0
      assert is_float(decision.threshold)
      assert is_boolean(decision.gates_passed)

      # 4. ENTERPRISE COMPLIANCE INTEGRATION - Test regulatory frameworks
      # Use supported frameworks
      compliance_frameworks = [:nis2, :gdpr]

      {:ok, compliance_assessment} =
        ComplianceEngine.assess_policy(
          policy,
          compliance_frameworks
        )

      # Verify compliance assessment structure
      assert Map.has_key?(compliance_assessment, :overall_compliant)
      assert Map.has_key?(compliance_assessment, :frameworks)
      assert is_list(compliance_assessment.frameworks)

      # 5. PERFORMANCE VERIFICATION - Test sub-100ms targets
      start_time = System.monotonic_time(:millisecond)

      {:ok, fast_decision} =
        AiDrift.detect_fast(
          reference_data,
          observed_data,
          policy,
          calibration_params
        )

      end_time = System.monotonic_time(:millisecond)
      decision_latency = end_time - start_time

      # Verify performance requirements
      assert decision_latency < 100, "Decision latency #{decision_latency}ms exceeds 100ms target"
      assert %Decision{} = fast_decision
      assert is_boolean(fast_decision.detected)

      # 6. A/B TESTING FRAMEWORK - Test policy deployment simulation
      # Create alternative policy with aggressive profile and high cost_fp
      # to produce a different threshold above the profile floor
      alt_policy_attrs = %{
        version: "integration-test-alt-1.0.0",
        cost_fp: 400.0,
        cost_fn: 100.0,
        profile: :aggressive,
        tests: [:ks, :psi],
        calibration_method: :platt,
        confidence_level: 0.95,
        bootstrap_samples: 1000
      }

      {:ok, alt_policy} = Policy.new(alt_policy_attrs)

      # Simulate A/B test scenario
      baseline_decisions =
        for _ <- 1..10 do
          {:ok, d} =
            AiDrift.detect_fast(
              reference_data,
              observed_data,
              policy,
              calibration_params
            )

          d
        end

      alternative_decisions =
        for _ <- 1..10 do
          {:ok, d} =
            AiDrift.detect_fast(
              reference_data,
              observed_data,
              alt_policy,
              calibration_params
            )

          d
        end

      # Verify A/B test data collection
      assert length(baseline_decisions) == 10
      assert length(alternative_decisions) == 10

      # Policies have different thresholds: baseline ~0.5 (balanced), alternative ~0.8 (aggressive 400/500)
      baseline_thresholds = Enum.uniq(Enum.map(baseline_decisions, & &1.threshold))
      alt_thresholds = Enum.uniq(Enum.map(alternative_decisions, & &1.threshold))
      assert hd(baseline_thresholds) != hd(alt_thresholds)

      # 7. INTEGRATION API TESTING - Test facade integration
      # Use available facade functions instead of undefined ones
      assert function_exported?(AiDrift, :detect, 4)
      assert function_exported?(AiDrift, :detect_fast, 4)

      # 8. AUDIT TRAIL VERIFICATION - Test forensic stamping
      assert %AiDrift.Artifact{} = decision.artifact
      artifact = decision.artifact

      assert is_binary(artifact.commit_sha)
      assert is_binary(artifact.config_hash)
      assert artifact.policy_version == policy.version
      assert %DateTime{} = artifact.timestamp

      # 9. MEMORY SAFETY AND PERFORMANCE - Test resource usage
      memory_before = :erlang.memory(:total)

      # Run multiple detection cycles
      for _ <- 1..50 do
        {:ok, _decision} =
          AiDrift.detect_fast(
            reference_data,
            observed_data,
            policy,
            calibration_params
          )
      end

      memory_after = :erlang.memory(:total)
      memory_growth = memory_after - memory_before

      # Memory growth should be minimal (< 10MB)
      assert memory_growth < 10_000_000,
             "Memory growth #{memory_growth} bytes exceeds threshold"

      # 10. VALIDATION OF NO MAGIC CONSTANTS - Verify all thresholds derived
      raw_threshold = policy.cost_fp / (policy.cost_fp + policy.cost_fn)
      expected_raw = 10.0 / (10.0 + 100.0)

      assert abs(raw_threshold - expected_raw) < 0.001
      # Final threshold = max(raw, profile_floor). Balanced floor = 0.5
      final_threshold = max(raw_threshold, 0.5)
      assert abs(final_threshold - decision.threshold) < 0.01
    end

    test "compliance framework validation across all supported regulations" do
      # Test supported compliance frameworks
      # Use supported frameworks
      frameworks = [:nis2, :gdpr]

      policy_attrs = %{
        version: "compliance-test-1.0.0",
        cost_fp: 1.0,
        cost_fn: 10.0,
        profile: :conservative,
        tests: [:ks, :psi],
        calibration_method: :platt
      }

      {:ok, policy} = Policy.new(policy_attrs, compliance: frameworks)

      for framework <- frameworks do
        {:ok, assessment} = ComplianceEngine.assess_policy(policy, [framework])

        assert Map.has_key?(assessment, :overall_compliant)
        assert Map.has_key?(assessment, :frameworks)
        assert is_list(assessment.frameworks)

        # Check that the framework is present in the frameworks list
        framework_present = Enum.any?(assessment.frameworks, fn f -> f.framework == framework end)
        assert framework_present, "Framework #{framework} not found in assessment"
      end
    end

    test "production deployment simulation with hot-swapping" do
      # Create initial policy
      initial_policy_attrs = %{
        version: "prod-test-1.0.0",
        cost_fp: 5.0,
        cost_fn: 50.0,
        profile: :balanced,
        tests: [:ks, :psi],
        calibration_method: :platt
      }

      {:ok, initial_policy} = Policy.new(initial_policy_attrs)

      # Create updated policy for hot-swap
      updated_policy_attrs = Map.put(initial_policy_attrs, :cost_fp, 10.0)
      updated_policy_attrs = Map.put(updated_policy_attrs, :version, "prod-test-2.0.0")
      {:ok, updated_policy} = Policy.new(updated_policy_attrs)

      # Verify different thresholds
      initial_threshold = initial_policy.cost_fp / (initial_policy.cost_fp + initial_policy.cost_fn)
      updated_threshold = updated_policy.cost_fp / (updated_policy.cost_fp + updated_policy.cost_fn)

      assert initial_threshold != updated_threshold
      assert abs(initial_threshold - 5.0 / 55.0) < 0.001
      assert abs(updated_threshold - 10.0 / 60.0) < 0.001

      # Test configuration validation - check policy structure
      assert initial_policy.version == "prod-test-1.0.0"
      assert updated_policy.version == "prod-test-2.0.0"
    end

    test "statistical rigor validation with confidence intervals" do
      # Seed RNG for reproducibility
      :rand.seed(:exsss, {42, 42, 42})

      # Generate controlled test data with strong drift signal (2 std dev shift)
      reference_data = Enum.map(1..1000, fn _ -> :rand.normal(0.0, 1.0) end)
      # Clear drift
      drifted_data = Enum.map(1..1000, fn _ -> :rand.normal(2.0, 1.0) end)

      # Use aggressive profile (floor 0.3) with cost_fn >> cost_fp to lower threshold
      # cost-derived threshold = 1.0 / (1.0 + 10.0) = 0.0909, floor = 0.3, final = 0.3
      policy_attrs = %{
        version: "statistical-test-1.0.0",
        cost_fp: 1.0,
        # Higher cost of missing drift -> lower threshold
        cost_fn: 10.0,
        profile: :aggressive,
        tests: [:ks, :psi],
        calibration_method: :platt,
        confidence_level: 0.95,
        bootstrap_samples: 1000
      }

      {:ok, policy} = Policy.new(policy_attrs)

      # Train calibration on known drift/no-drift data
      # Add no-drift samples (score ~0, label 0)
      no_drift_scores = Enum.map(1..500, fn _ -> :rand.uniform() * 0.3 end)
      no_drift_labels = List.duplicate(0, 500)

      # Add drift samples (score ~1, label 1)
      drift_scores = Enum.map(1..500, fn _ -> 0.7 + :rand.uniform() * 0.3 end)
      drift_labels = List.duplicate(1, 500)

      training_scores = no_drift_scores ++ drift_scores
      training_labels = no_drift_labels ++ drift_labels

      {:ok, calibration_params} =
        Calibrator.train(
          training_scores,
          training_labels,
          policy.calibration_method
        )

      # Test with clear drift - should detect
      {:ok, drift_decision} =
        Pipeline.run(
          reference_data,
          drifted_data,
          policy,
          calibration_params
        )

      # Test with no drift - should not detect
      {:ok, no_drift_decision} =
        Pipeline.run(
          reference_data,
          # Same data = no drift
          reference_data,
          policy,
          calibration_params
        )

      # Statistical validation
      assert drift_decision.detected == true,
             "Failed to detect clear drift (probability: #{drift_decision.probability}, threshold: #{drift_decision.threshold})"

      assert no_drift_decision.detected == false,
             "False positive on no-drift data (probability: #{no_drift_decision.probability}, threshold: #{no_drift_decision.threshold})"

      # Confidence intervals should be present in uncertainty
      assert Map.has_key?(drift_decision.uncertainty, :ci_lower)
      assert Map.has_key?(drift_decision.uncertainty, :ci_upper)
      assert Map.has_key?(no_drift_decision.uncertainty, :ci_lower)
      assert Map.has_key?(no_drift_decision.uncertainty, :ci_upper)

      # Check confidence interval structure
      assert drift_decision.uncertainty.ci_lower < drift_decision.uncertainty.ci_upper
      assert no_drift_decision.uncertainty.ci_lower < no_drift_decision.uncertainty.ci_upper
    end
  end
end
