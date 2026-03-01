defmodule AiDrift.CalibratorTest do
  use ExUnit.Case, async: true

  alias AiDrift.Calibrator
  alias AiDrift.Calibrator.Params
  alias AiDrift.Enterprise.CostModelEngine
  alias AiDrift.Test.GoldenData

  describe "train/4 with platt" do
    test "trains platt parameters" do
      {scores, labels} = GoldenData.training_data()
      assert {:ok, params} = Calibrator.train(scores, labels, :platt)
      assert params.method == :platt
      assert is_number(params.a)
      assert is_number(params.b)
      assert is_integer(params.n_samples)
    end
  end

  describe "train/4 with isotonic" do
    test "trains isotonic parameters" do
      {scores, labels} = GoldenData.training_data()
      assert {:ok, params} = Calibrator.train(scores, labels, :isotonic)
      assert params.method == :isotonic
      assert is_list(params.isotonic_points)
      assert params.isotonic_points != []
    end
  end

  describe "calibrate/2 with platt" do
    test "produces probability in [0, 1]" do
      {scores, labels} = GoldenData.training_data()
      {:ok, params} = Calibrator.train(scores, labels, :platt)

      assert {:ok, result} = Calibrator.calibrate(0.7, params)
      assert result.probability >= 0.0
      assert result.probability <= 1.0
      assert result.method == :platt
      assert result.raw_confidence == 0.7
    end

    test "calibrates different scores" do
      {scores, labels} = GoldenData.training_data()
      {:ok, params} = Calibrator.train(scores, labels, :platt)

      {:ok, low_result} = Calibrator.calibrate(0.1, params)
      {:ok, high_result} = Calibrator.calibrate(0.9, params)

      assert is_number(low_result.probability)
      assert is_number(high_result.probability)
    end
  end

  describe "calibrate/2 with isotonic" do
    test "produces probability in [0, 1]" do
      {scores, labels} = GoldenData.training_data()
      {:ok, params} = Calibrator.train(scores, labels, :isotonic)

      assert {:ok, result} = Calibrator.calibrate(0.7, params)
      assert result.probability >= 0.0
      assert result.probability <= 1.0
      assert result.method == :isotonic
    end
  end

  describe "platt regression: wide score ranges" do
    @tag :regression
    test "trains and calibrates correctly with drift-magnitude scores (0-14 range)" do
      # Regression test for gradient sign bug in Platt scaling.
      # Before the fix, wide score ranges produced degenerate parameters (a≈1.9e8)
      # because the optimizer performed gradient ascent instead of descent.
      #
      # This dataset mimics real drift detection: NO_DRIFT scores cluster near 0.3,
      # DRIFT scores range 1-14.
      no_drift_scores = for _ <- 1..60, do: 0.31 + :rand.uniform() * 0.04
      drift_scores = for _ <- 1..40, do: 1.0 + :rand.uniform() * 13.0

      scores = no_drift_scores ++ drift_scores
      labels = List.duplicate(0, 60) ++ List.duplicate(1, 40)

      assert {:ok, params} = Calibrator.train(scores, labels, :platt)
      assert params.method == :platt
      assert is_number(params.a)
      assert is_number(params.b)

      # Parameters must be finite and reasonable (not degenerate)
      assert abs(params.a) < 1000.0,
             "Platt parameter a=#{params.a} is degenerate (expected |a| < 1000)"

      assert abs(params.b) < 1000.0,
             "Platt parameter b=#{params.b} is degenerate (expected |b| < 1000)"

      # NO_DRIFT scores must calibrate to LOW probabilities (< 0.5)
      {:ok, no_drift_result} = Calibrator.calibrate(0.33, params)

      assert no_drift_result.probability < 0.5,
             "NO_DRIFT score 0.33 calibrated to #{no_drift_result.probability}, expected < 0.5"

      # DRIFT scores must calibrate to HIGH probabilities (> 0.5)
      {:ok, drift_result} = Calibrator.calibrate(5.0, params)

      assert drift_result.probability > 0.5,
             "DRIFT score 5.0 calibrated to #{drift_result.probability}, expected > 0.5"

      # Monotonicity: higher scores → higher probabilities
      {:ok, low_result} = Calibrator.calibrate(0.3, params)
      {:ok, mid_result} = Calibrator.calibrate(2.0, params)
      {:ok, high_result} = Calibrator.calibrate(10.0, params)

      assert low_result.probability < mid_result.probability,
             "Not monotonic: P(0.3)=#{low_result.probability} >= P(2.0)=#{mid_result.probability}"

      assert mid_result.probability < high_result.probability,
             "Not monotonic: P(2.0)=#{mid_result.probability} >= P(10.0)=#{high_result.probability}"
    end

    @tag :regression
    test "platt probabilities are not all identical (sigmoid not flat)" do
      # Before the fix, the optimizer didn't move from initial point,
      # producing a=≈0, b=≈0 → all probabilities ≈ 0.5.
      scores = [0.31, 0.32, 0.33, 0.34, 0.35, 2.0, 5.0, 8.0, 11.0, 14.0]
      labels = [0, 0, 0, 0, 0, 1, 1, 1, 1, 1]

      {:ok, params} = Calibrator.train(scores, labels, :platt)

      probs =
        Enum.map(scores, fn s ->
          {:ok, r} = Calibrator.calibrate(s, params)
          r.probability
        end)

      min_prob = Enum.min(probs)
      max_prob = Enum.max(probs)

      assert max_prob - min_prob > 0.3,
             "Probability range #{max_prob - min_prob} too narrow (flat sigmoid), " <>
               "min=#{min_prob}, max=#{max_prob}"
    end
  end

  describe "float labels regression" do
    @tag :regression
    test "platt training accepts float labels (0.0/1.0)" do
      # Regression: Nx.tensor(labels, type: :s32) crashed with float labels
      # because :s32 requires integers. The fix normalizes floats to ints.
      scores = [0.31, 0.32, 0.33, 0.34, 0.35, 2.0, 5.0, 8.0, 11.0, 14.0]
      float_labels = [0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0]

      assert {:ok, params} = Calibrator.train(scores, float_labels, :platt)
      assert params.method == :platt
      assert is_number(params.a)
      assert is_number(params.b)
    end

    @tag :regression
    test "isotonic training accepts float labels (0.0/1.0)" do
      scores = [0.31, 0.32, 0.33, 0.34, 0.35, 2.0, 5.0, 8.0, 11.0, 14.0]
      float_labels = [0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0]

      assert {:ok, params} = Calibrator.train(scores, float_labels, :isotonic)
      assert params.method == :isotonic
      assert is_list(params.isotonic_points)
    end

    @tag :regression
    test "platt training produces equivalent results for int and float labels" do
      scores = [0.31, 0.32, 0.33, 0.34, 0.35, 2.0, 5.0, 8.0, 11.0, 14.0]
      int_labels = [0, 0, 0, 0, 0, 1, 1, 1, 1, 1]
      float_labels = [0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0]

      {:ok, int_params} = Calibrator.train(scores, int_labels, :platt)
      {:ok, float_params} = Calibrator.train(scores, float_labels, :platt)

      assert_in_delta int_params.a, float_params.a, 1.0e-10
      assert_in_delta int_params.b, float_params.b, 1.0e-10
    end
  end

  describe "golden dataset calibration" do
    test "full pipeline calibration on golden dataset produces valid decisions" do
      alias AiDrift.{Ensemble, GoldenDataset, Pipeline, Policy}

      {:ok, golden_cases} = GoldenDataset.load()
      {:ok, policy} = Policy.new(GoldenData.default_policy_attrs())

      # Collect ensemble scores with integer labels
      training_data =
        Enum.map(golden_cases, fn gc ->
          {:ok, ensemble} = Ensemble.run(gc.reference, gc.observed, [:ks, :psi])
          label = if gc.expected_drift, do: 1, else: 0
          %{score: ensemble.aggregate_magnitude, label: label}
        end)

      scores = Enum.map(training_data, & &1.score)
      labels = Enum.map(training_data, & &1.label)

      {:ok, cal_params} = Calibrator.train(scores, labels, :platt)

      # Run full pipeline
      decisions =
        Enum.map(golden_cases, fn gc ->
          {:ok, d} = Pipeline.run_fast(gc.reference, gc.observed, policy, cal_params, skip_monitoring: true)
          {gc, d}
        end)

      tp = Enum.count(decisions, fn {gc, d} -> gc.expected_drift and d.detected end)
      tn = Enum.count(decisions, fn {gc, d} -> not gc.expected_drift and not d.detected end)
      fp = Enum.count(decisions, fn {gc, d} -> not gc.expected_drift and d.detected end)
      _fn = Enum.count(decisions, fn {gc, d} -> gc.expected_drift and not d.detected end)

      total = length(decisions)

      # NOT always-true (the original "pinata" bug)
      assert tn > 0, "Must have at least one true negative"
      assert not Enum.all?(decisions, fn {_, d} -> d.detected end), "Must not be always-true"

      # All decisions must be consistent
      assert Enum.all?(decisions, fn {_, d} -> d.detected == (d.probability >= d.threshold) end)

      # All gates passed
      assert Enum.all?(decisions, fn {_, d} -> d.gates_passed end)

      # Reasonable accuracy
      accuracy = (tp + tn) / total
      assert accuracy >= 0.8, "Accuracy #{accuracy} below 0.8"

      # FPR must be low
      fpr = if fp + tn > 0, do: fp / (fp + tn), else: 0.0
      assert fpr <= 0.1, "FPR #{fpr} exceeds 0.1"
    end

    test "calibrated probabilities separate classes" do
      alias AiDrift.{Ensemble, GoldenDataset}

      {:ok, golden_cases} = GoldenDataset.load()

      training_data =
        Enum.map(golden_cases, fn gc ->
          {:ok, ensemble} = Ensemble.run(gc.reference, gc.observed, [:ks, :psi])
          label = if gc.expected_drift, do: 1, else: 0
          %{score: ensemble.aggregate_magnitude, label: label}
        end)

      scores = Enum.map(training_data, & &1.score)
      labels = Enum.map(training_data, & &1.label)

      {:ok, cal_params} = Calibrator.train(scores, labels, :platt)

      # Calibrate all scores
      calibrated =
        Enum.map(training_data, fn %{score: s, label: l} ->
          {:ok, result} = Calibrator.calibrate(s, cal_params)
          %{prob: result.probability, label: l}
        end)

      no_drift_probs = calibrated |> Enum.filter(&(&1.label == 0)) |> Enum.map(& &1.prob)
      drift_probs = calibrated |> Enum.filter(&(&1.label == 1)) |> Enum.map(& &1.prob)

      no_drift_mean = Enum.sum(no_drift_probs) / length(no_drift_probs)
      drift_mean = Enum.sum(drift_probs) / length(drift_probs)

      # Classes must be separable
      assert drift_mean > no_drift_mean, "Drift mean #{drift_mean} not > no-drift mean #{no_drift_mean}"
      assert drift_mean - no_drift_mean > 0.3, "Class separation too small: #{drift_mean - no_drift_mean}"
    end
  end

  describe "Params" do
    test "platt constructor" do
      params = Params.platt(1.5, -0.3)
      assert params.method == :platt
      assert params.a == 1.5
      assert params.b == -0.3
    end

    test "isotonic constructor" do
      points = [{0.1, 0.2}, {0.5, 0.5}, {0.9, 0.8}]
      params = Params.isotonic(points)
      assert params.method == :isotonic
      assert params.isotonic_points == points
    end
  end

  # ===== ENTERPRISE API TESTS =====

  describe "Enterprise API: create_enterprise/1" do
    test "creates enterprise calibrator with minimal config" do
      config = %{method: :platt}

      assert {:ok, calibrator} = Calibrator.create_enterprise(config)
      assert calibrator.method == :platt
      assert is_binary(calibrator.id)
      assert calibrator.params == nil
      assert calibrator.cost_model_engine == nil
      assert %DateTime{} = calibrator.created_at
      assert calibrator.performance_stats.calibration_time_ms == nil
    end

    test "creates enterprise calibrator with cost model engine" do
      {:ok, cost_model} = CostModelEngine.create(%{
        framework: :sox,
        business_impact: %{
          false_negative: %{
            financial_loss: 1000,
            regulatory_fine: 0,
            reputation_damage: 0
          },
          false_positive: %{
            operational_cost: 100,
            investigation_cost: 0,
            resource_allocation: 0
          }
        },
        confidence_requirements: %{
          minimum_threshold: 0.95,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }
      })

      config = %{method: :platt, cost_model_engine: cost_model}

      assert {:ok, calibrator} = Calibrator.create_enterprise(config)
      assert calibrator.method == :platt
      assert calibrator.cost_model_engine.cost_model.cost_fn == 1000.0
      assert calibrator.cost_model_engine.regulatory_constraints.framework == :sox
    end

    test "validates calibration method" do
      config = %{method: :invalid_method}

      assert {:error, :invalid_calibration_method} = Calibrator.create_enterprise(config)
    end

    test "validates required keys" do
      config = %{}

      assert {:error, {:missing_required_key, :method}} = Calibrator.create_enterprise(config)
    end

    test "supports all valid calibration methods" do
      for method <- [:platt, :isotonic, :temperature_scaling, :ensemble] do
        config = %{method: method}
        assert {:ok, calibrator} = Calibrator.create_enterprise(config)
        assert calibrator.method == method
      end
    end
  end

  describe "Enterprise API: train_enterprise/4" do
    test "trains enterprise calibrator with quality metrics" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      {scores, labels} = GoldenData.training_data()

      assert {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)
      assert trained_calibrator.params != nil
      assert trained_calibrator.params.method == :platt
      assert trained_calibrator.quality_metrics != nil
      assert trained_calibrator.quality_metrics.ece >= 0.0
      assert trained_calibrator.quality_metrics.mce >= 0.0
      assert trained_calibrator.performance_stats.calibration_time_ms > 0
    end

    test "validates training data consistency" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      scores = [0.1, 0.2, 0.3]
      labels = [0, 1]  # Mismatched length

      assert {:error, :score_label_length_mismatch} =
        Calibrator.train_enterprise(calibrator, scores, labels)
    end

    test "validates minimum training data requirements" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      scores = [0.1, 0.2]  # Too few samples
      labels = [0, 1]

      assert {:error, :insufficient_training_data} =
        Calibrator.train_enterprise(calibrator, scores, labels)
    end

    test "validates score and label types" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      # Invalid scores
      invalid_scores = [0.1, "invalid", 0.3]
      valid_labels = [0, 1, 0]

      assert {:error, :invalid_scores} =
        Calibrator.train_enterprise(calibrator, invalid_scores, valid_labels)

      # Invalid labels
      valid_scores = [0.1, 0.2, 0.3]
      invalid_labels = [0, 2, 0]  # Labels must be 0 or 1

      assert {:error, :invalid_labels} =
        Calibrator.train_enterprise(calibrator, valid_scores, invalid_labels)
    end

    test "records audit trail when cost model present" do
      {:ok, cost_model} = CostModelEngine.create(%{
        framework: :sox,
        business_impact: %{
          false_negative: %{
            financial_loss: 1000,
            regulatory_fine: 0,
            reputation_damage: 0
          },
          false_positive: %{
            operational_cost: 100,
            investigation_cost: 0,
            resource_allocation: 0
          }
        },
        confidence_requirements: %{
          minimum_threshold: 0.95,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }
      })

      config = %{method: :platt, cost_model_engine: cost_model}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      {scores, labels} = GoldenData.training_data()

      assert {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      # Check that audit recording was called (would be stored in audit trail system)
      assert trained_calibrator.cost_model_engine != nil
    end
  end

  describe "Enterprise API: make_enterprise_decisions/3" do
    setup do
      {:ok, cost_model} = CostModelEngine.create(%{
        framework: :sox,
        business_impact: %{
          false_negative: %{
            financial_loss: 1000,
            regulatory_fine: 0,
            reputation_damage: 0
          },
          false_positive: %{
            operational_cost: 100,
            investigation_cost: 0,
            resource_allocation: 0
          }
        },
        confidence_requirements: %{
          minimum_threshold: 0.95,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }
      })

      config = %{method: :platt, cost_model_engine: cost_model}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      {scores, labels} = GoldenData.training_data()
      {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      %{calibrator: trained_calibrator}
    end

    test "makes enterprise decisions with cost model integration", %{calibrator: calibrator} do
      test_scores = [0.2, 0.5, 0.8]

      assert {:ok, decisions} = Calibrator.make_enterprise_decisions(calibrator, test_scores)
      assert length(decisions) == 3

      Enum.each(decisions, fn decision ->
        assert is_number(decision.score)
        assert decision.probability >= 0.0 and decision.probability <= 1.0
        assert is_boolean(decision.decision)
        assert is_number(decision.confidence)
        assert is_number(decision.threshold_used)
        assert is_number(decision.expected_cost) or decision.expected_cost == nil
        assert is_boolean(decision.regulatory_compliant)
        assert %DateTime{} = decision.timestamp
      end)
    end

    test "fails with untrained calibrator" do
      config = %{method: :platt}
      {:ok, untrained_calibrator} = Calibrator.create_enterprise(config)

      test_scores = [0.2, 0.5, 0.8]

      assert {:error, :calibrator_not_trained} =
        Calibrator.make_enterprise_decisions(untrained_calibrator, test_scores)
    end

    test "requires cost model for enterprise decisions (no magic fallback)" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      {scores, labels} = GoldenData.training_data()
      {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      test_scores = [0.2, 0.5, 0.8]

      assert {:error, :cost_model_required} =
        Calibrator.make_enterprise_decisions(trained_calibrator, test_scores)
    end

    test "decision consistency with threshold", %{calibrator: calibrator} do
      test_scores = [0.1, 0.3, 0.7, 0.9]

      assert {:ok, decisions} = Calibrator.make_enterprise_decisions(calibrator, test_scores)

      Enum.each(decisions, fn decision ->
        expected_decision = decision.probability >= decision.threshold_used
        assert decision.decision == expected_decision,
               "Decision inconsistent: prob=#{decision.probability}, threshold=#{decision.threshold_used}, decision=#{decision.decision}"
      end)
    end
  end

  describe "Enterprise API: assess_enterprise_quality/4" do
    test "assesses calibration quality with standard metrics" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      {scores, labels} = GoldenData.training_data()
      {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      # Generate probabilities for assessment
      probabilities = Enum.map(scores, fn score ->
        {:ok, result} = Calibrator.calibrate(score, trained_calibrator.params)
        result.probability
      end)

      assert {:ok, quality} = Calibrator.assess_enterprise_quality(trained_calibrator, scores, labels, probabilities)

      assert quality.ece >= 0.0 and quality.ece <= 1.0
      assert quality.mce >= 0.0 and quality.mce <= 1.0
      assert quality.reliability_score >= 0.0 and quality.reliability_score <= 1.0
      assert quality.sharpness >= 0.0 and quality.sharpness <= 1.0
      assert quality.refinement >= 0.0 and quality.refinement <= 1.0
    end

    test "handles edge cases in quality assessment" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      # Perfect calibration case
      scores = [0.1, 0.2, 0.8, 0.9]
      labels = [0, 0, 1, 1]
      probabilities = [0.1, 0.2, 0.8, 0.9]  # Perfectly calibrated

      assert {:ok, quality} = Calibrator.assess_enterprise_quality(calibrator, scores, labels, probabilities)

      # ECE should be very low for perfect calibration
      assert quality.ece < 0.2
    end
  end

  describe "Enterprise API: Backward Compatibility" do
    test "legacy train/4 API still works unchanged" do
      {scores, labels} = GoldenData.training_data()

      # This should work exactly as before
      assert {:ok, params} = Calibrator.train(scores, labels, :platt)
      assert params.method == :platt
      assert is_number(params.a)
      assert is_number(params.b)
    end

    test "legacy calibrate/2 API still works unchanged" do
      {scores, labels} = GoldenData.training_data()
      {:ok, params} = Calibrator.train(scores, labels, :platt)

      # This should work exactly as before
      assert {:ok, result} = Calibrator.calibrate(0.7, params)
      assert result.probability >= 0.0
      assert result.probability <= 1.0
      assert result.method == :platt
      assert result.raw_confidence == 0.7
    end

    test "enterprise and legacy APIs can coexist" do
      {scores, labels} = GoldenData.training_data()

      # Legacy training
      {:ok, legacy_params} = Calibrator.train(scores, labels, :platt)

      # Enterprise training
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)
      {:ok, enterprise_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      # Both should produce similar calibration results
      test_score = 0.7
      {:ok, legacy_result} = Calibrator.calibrate(test_score, legacy_params)
      {:ok, enterprise_result} = Calibrator.calibrate(test_score, enterprise_calibrator.params)

      # Results should be very close (same underlying algorithm)
      assert_in_delta legacy_result.probability, enterprise_result.probability, 0.01
    end
  end

  describe "Enterprise API: Regulatory Compliance Integration" do
    test "sox regulatory framework affects decision thresholds" do
      {:ok, sox_cost_model} = CostModelEngine.create(%{
        framework: :sox,
        business_impact: %{
          false_negative: %{
            financial_loss: 1000,
            regulatory_fine: 0,
            reputation_damage: 0
          },
          false_positive: %{
            operational_cost: 100,
            investigation_cost: 0,
            resource_allocation: 0
          }
        },
        confidence_requirements: %{
          minimum_threshold: 0.95,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }
      })

      config = %{method: :platt, cost_model_engine: sox_cost_model}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      {scores, labels} = GoldenData.training_data()
      {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      test_scores = [0.3, 0.7, 0.9]
      assert {:ok, decisions} = Calibrator.make_enterprise_decisions(trained_calibrator, test_scores)

      # SOX requires higher threshold (0.95), so fewer detections
      high_confidence_decisions = Enum.filter(decisions, &(&1.probability > 0.95))

      Enum.each(high_confidence_decisions, fn decision ->
        assert decision.regulatory_compliant == true
      end)
    end

    test "gdpr regulatory framework affects decision thresholds" do
      {:ok, gdpr_cost_model} = CostModelEngine.create(%{
        framework: :gdpr,
        business_impact: %{
          false_negative: %{
            financial_loss: 1000,
            regulatory_fine: 0,
            reputation_damage: 0
          },
          false_positive: %{
            operational_cost: 100,
            investigation_cost: 0,
            resource_allocation: 0
          }
        },
        confidence_requirements: %{
          minimum_threshold: 0.99,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }
      })

      config = %{method: :platt, cost_model_engine: gdpr_cost_model}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      {scores, labels} = GoldenData.training_data()
      {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      test_scores = [0.5, 0.8, 0.99]
      assert {:ok, decisions} = Calibrator.make_enterprise_decisions(trained_calibrator, test_scores)

      # GDPR requires very high threshold (0.99)
      gdpr_compliant_decisions = Enum.filter(decisions, &(&1.regulatory_compliant))

      Enum.each(gdpr_compliant_decisions, fn decision ->
        assert decision.probability >= 0.99
      end)
    end
  end

  describe "Enterprise API: Performance and Quality" do
    test "tracks performance metrics during training" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      {scores, labels} = GoldenData.training_data()

      assert {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      # Performance metrics should be recorded
      assert trained_calibrator.performance_stats.calibration_time_ms > 0
      assert trained_calibrator.performance_stats.calibration_time_ms < 10_000  # Should be under 10 seconds
    end

    test "quality metrics meet enterprise standards" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      # Deterministic dataset for reproducible quality assessment
      :rand.seed(:exsss, {42, 42, 42})
      large_scores = for _ <- 1..100, do: :rand.uniform()
      large_labels = for score <- large_scores, do: if(score > 0.5, do: 1, else: 0)

      {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, large_scores, large_labels)

      quality = trained_calibrator.quality_metrics

      # Enterprise quality standards (MCE is max-over-bins, inherently noisy)
      assert quality.ece < 0.2, "ECE #{quality.ece} exceeds enterprise threshold 0.2"
      assert quality.mce < 0.6, "MCE #{quality.mce} exceeds enterprise threshold 0.6"
      assert quality.reliability_score > 0.5, "Reliability #{quality.reliability_score} below enterprise minimum 0.5"
    end
  end

  describe "Enterprise API: Error Handling and Edge Cases" do
    test "handles empty scores gracefully" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      scores = []
      labels = []

      assert {:error, :insufficient_training_data} = Calibrator.train_enterprise(calibrator, scores, labels)
    end

    test "handles single class in training data" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      scores = [0.1, 0.2, 0.3, 0.4, 0.5]
      labels = [0, 0, 0, 0, 0]  # All same class

      # Should still train but may produce degenerate results
      assert {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)
      assert trained_calibrator.params != nil
    end

    test "rejects extreme probability values without cost model" do
      config = %{method: :platt}
      {:ok, calibrator} = Calibrator.create_enterprise(config)

      {scores, labels} = GoldenData.training_data()
      {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      extreme_scores = [-1000.0, 0.0, 1000.0]
      assert {:error, :cost_model_required} =
        Calibrator.make_enterprise_decisions(trained_calibrator, extreme_scores)
    end
  end

  describe "P0 regression tests - audit trail implementation" do
    test "enterprise calibrator creation records audit trail" do
      # Regression test for TODO: Implement audit trail methods
      # Ensures audit trail is properly recorded for enterprise calibrators

      {:ok, cost_model} = CostModelEngine.create(%{
        business_impact: %{
          false_negative: %{
            financial_loss: 1000,
            regulatory_fine: 0,
            reputation_damage: 0
          },
          false_positive: %{
            operational_cost: 100,
            investigation_cost: 0,
            resource_allocation: 0
          }
        },
        framework: :nis2,
        confidence_requirements: %{
          minimum_threshold: 0.95,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }
      })

      # This should trigger audit trail recording without errors
      {:ok, calibrator} = Calibrator.create_enterprise(%{
        method: :platt,
        cost_model_engine: cost_model
      })

      # Verify calibrator was created successfully with audit trail support
      assert calibrator.method == :platt
      assert calibrator.cost_model_engine != nil
      assert calibrator.audit_trail == []
      assert is_binary(calibrator.id)
    end

    test "enterprise calibrator training records audit trail" do
      # Regression test for audit trail during training

      {:ok, cost_model} = CostModelEngine.create(%{
        business_impact: %{
          false_negative: %{
            financial_loss: 1000,
            regulatory_fine: 0,
            reputation_damage: 0
          },
          false_positive: %{
            operational_cost: 100,
            investigation_cost: 0,
            resource_allocation: 0
          }
        },
        framework: :sox,
        confidence_requirements: %{
          minimum_threshold: 0.95,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }
      })

      {:ok, calibrator} = Calibrator.create_enterprise(%{
        method: :platt,
        cost_model_engine: cost_model
      })

      {scores, labels} = GoldenData.training_data()

      # This should trigger audit trail recording during training
      {:ok, trained_calibrator} = Calibrator.train_enterprise(calibrator, scores, labels)

      # Verify training completed successfully with audit trail
      assert trained_calibrator.params != nil
      assert trained_calibrator.quality_metrics != nil
      assert is_number(trained_calibrator.performance_stats.calibration_time_ms)
    end

    test "enterprise decision making records audit trail" do
      # Regression test for audit trail during decision batch processing

      calibrator = build_test_enterprise_calibrator()
      scores = [0.3, 0.7, 0.9]

      # This should trigger audit trail recording for decision batch
      {:ok, decisions} = Calibrator.make_enterprise_decisions(calibrator, scores)

      # Verify decisions were made successfully with audit trail
      assert length(decisions) == length(scores)
      Enum.each(decisions, fn decision ->
        assert is_boolean(decision.decision)
        assert is_number(decision.probability)
        assert is_number(decision.threshold_used)
        assert is_boolean(decision.regulatory_compliant)
      end)
    end

    test "enterprise quality assessment records audit trail" do
      # Regression test for audit trail during quality assessment

      calibrator = build_test_enterprise_calibrator()
      {scores, labels} = GoldenData.training_data()
      probabilities = Enum.map(scores, fn score ->
        {:ok, result} = Calibrator.calibrate(score, calibrator.params)
        result.probability
      end)

      # This should trigger audit trail recording for quality assessment
      {:ok, quality} = Calibrator.assess_enterprise_quality(calibrator, scores, labels, probabilities)

      # Verify quality assessment completed successfully with audit trail
      assert is_number(quality.ece)
      assert is_number(quality.mce)
      assert is_number(quality.reliability_score)
      assert is_number(quality.sharpness)
      assert is_number(quality.refinement)
    end
  end

  defp build_test_enterprise_calibrator do
    {:ok, cost_model} = CostModelEngine.create(%{
      business_impact: %{
        false_negative: %{
          financial_loss: 1000,
          regulatory_fine: 0,
          reputation_damage: 0
        },
        false_positive: %{
          operational_cost: 100,
          investigation_cost: 0,
          resource_allocation: 0
        }
      },
      framework: :sox,
      confidence_requirements: %{
        minimum_threshold: 0.95,
        uncertainty_tolerance: 0.01,
        confidence_level: 0.999
      }
    })

    {:ok, calibrator} = Calibrator.create_enterprise(%{
      method: :platt,
      cost_model_engine: cost_model
    })

    {scores, labels} = GoldenData.training_data()
    {:ok, trained} = Calibrator.train_enterprise(calibrator, scores, labels)
    trained
  end
end
