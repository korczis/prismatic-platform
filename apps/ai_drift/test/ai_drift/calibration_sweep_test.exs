defmodule AiDrift.CalibrationSweepTest do
  @moduledoc """
  Calibration sweep validation using the full L1→L2→L4 pipeline.

  This test runs the golden dataset through L1 (Ensemble) to obtain realistic
  raw magnitudes, trains calibration (L2) on those magnitudes, then sweeps
  cost ratios (L4) to find the optimal operating point.

  This validates the complete detection→calibration→policy chain end-to-end.
  No magic constants — every threshold is derived from the cost model.
  """
  use ExUnit.Case, async: true

  alias AiDrift.{Calibrator, CostModel, Ensemble, GoldenDataset, InvariantGates, Policy}

  @moduletag :integration

  describe "full calibration sweep on golden dataset" do
    setup do
      # L1: Run every golden case through ensemble to get real raw magnitudes
      {:ok, golden_cases} = GoldenDataset.load()

      ensemble_results =
        Enum.map(golden_cases, fn case_data ->
          {:ok, result} = Ensemble.run(case_data.reference, case_data.observed, [:ks, :psi])
          {case_data, result.aggregate_magnitude}
        end)

      # Extract scores and labels for calibration training
      scores = Enum.map(ensemble_results, fn {_, mag} -> mag end)
      labels = Enum.map(ensemble_results, fn {case_data, _} -> if case_data.expected_drift, do: 1, else: 0 end)

      # L2: Train Platt calibration on real L1 magnitudes
      {:ok, cal_params} = Calibrator.train(scores, labels, :platt)

      # Calibrate all scores
      calibrated =
        Enum.map(ensemble_results, fn {case_data, mag} ->
          {:ok, result} = Calibrator.calibrate(mag, cal_params)
          {case_data, result.probability}
        end)

      %{
        golden_cases: golden_cases,
        ensemble_results: ensemble_results,
        cal_params: cal_params,
        calibrated: calibrated,
        scores: scores,
        labels: labels
      }
    end

    test "calibration params are non-degenerate", %{cal_params: cal_params} do
      assert is_number(cal_params.a)
      assert is_number(cal_params.b)
      assert abs(cal_params.a) < 1000.0, "Degenerate a=#{cal_params.a}"
      assert abs(cal_params.b) < 1000.0, "Degenerate b=#{cal_params.b}"
    end

    test "calibrated probabilities separate classes", %{calibrated: calibrated} do
      no_drift_probs = for {case_data, p} <- calibrated, !case_data.expected_drift, do: p
      drift_probs = for {case_data, p} <- calibrated, case_data.expected_drift, do: p

      avg_no_drift = Enum.sum(no_drift_probs) / length(no_drift_probs)
      avg_drift = Enum.sum(drift_probs) / length(drift_probs)

      assert avg_drift > avg_no_drift,
             "DRIFT avg P=#{avg_drift} not > NO_DRIFT avg P=#{avg_no_drift}"
    end

    test "cost model sweep finds operating point with FPR <= 10%", %{calibrated: calibrated} do
      # Sweep cost ratios to find the best enterprise-safe operating point
      # cost_fn/cost_fp ratio determines threshold via Bayes rule
      cost_ratios = [1, 2, 3, 5, 7, 10, 15, 20, 50, 100]

      results =
        Enum.map(cost_ratios, fn ratio ->
          cost_fp = 1.0
          cost_fn = ratio * 1.0
          {:ok, threshold} = CostModel.optimal_threshold(cost_fp, cost_fn)

          # Apply threshold
          decisions =
            Enum.map(calibrated, fn {case_data, prob} ->
              detected = prob >= threshold
              {case_data.expected_drift, detected}
            end)

          # Compute confusion matrix
          tp = Enum.count(decisions, fn {true, true} -> true; _ -> false end)
          fp = Enum.count(decisions, fn {false, true} -> true; _ -> false end)
          tn = Enum.count(decisions, fn {false, false} -> true; _ -> false end)
          fn_ = Enum.count(decisions, fn {true, false} -> true; _ -> false end)

          total_negatives = tn + fp
          total_positives = tp + fn_

          fpr = if total_negatives > 0, do: fp / total_negatives, else: 0.0
          tpr = if total_positives > 0, do: tp / total_positives, else: 0.0

          %{
            cost_ratio: ratio,
            threshold: threshold,
            tp: tp,
            fp: fp,
            tn: tn,
            fn: fn_,
            fpr: fpr,
            tpr: tpr
          }
        end)

      # Find operating point where FPR <= 10% and TPR is maximized
      acceptable = Enum.filter(results, fn r -> r.fpr <= 0.10 end)

      assert acceptable != [],
             "No operating point found with FPR <= 10%. Results: #{inspect(results, pretty: true)}"

      best = Enum.max_by(acceptable, & &1.tpr)

      assert best.tpr >= 0.50,
             "Best TPR at FPR<=10% is only #{best.tpr} (threshold=#{best.threshold}). " <>
               "Calibration may need improvement."

      # Verify not always-true or always-false
      assert best.tn > 0, "No true negatives — always-true regression"
      assert best.tp > 0, "No true positives — always-false regression"
    end

    test "balanced policy (cost_fp=cost_fn) gives reasonable results", %{calibrated: calibrated} do
      {:ok, policy} =
        Policy.new(%{
          version: "sweep-balanced",
          cost_fp: 1.0,
          cost_fn: 1.0,
          profile: :balanced,
          tests: [:ks, :psi],
          calibration_method: :platt
        })

      assert policy.derived_threshold == 0.5

      decisions =
        Enum.map(calibrated, fn {case_data, prob} ->
          detected = prob >= policy.derived_threshold
          {case_data.expected_drift, detected}
        end)

      tp = Enum.count(decisions, fn {true, true} -> true; _ -> false end)
      fp = Enum.count(decisions, fn {false, true} -> true; _ -> false end)
      tn = Enum.count(decisions, fn {false, false} -> true; _ -> false end)
      fn_ = Enum.count(decisions, fn {true, false} -> true; _ -> false end)

      total_neg = tn + fp
      total_pos = tp + fn_
      fpr = if total_neg > 0, do: fp / total_neg, else: 0.0
      tpr = if total_pos > 0, do: tp / total_pos, else: 0.0

      # At balanced threshold, we should have reasonable separation
      assert fpr < 1.0, "FPR=1.0 at balanced threshold — always-true regression"
      assert tpr > 0.0, "TPR=0.0 at balanced threshold — always-false regression"
      assert tn > 0, "No true negatives at balanced threshold"
    end

    test "conservative policy has lower FPR than aggressive", %{calibrated: calibrated} do
      policies =
        for {profile, cost_fp, cost_fn} <- [
              {:conservative, 100.0, 10.0},
              {:aggressive, 1.0, 100.0}
            ] do
          {:ok, policy} =
            Policy.new(%{
              version: "sweep-#{profile}",
              cost_fp: cost_fp,
              cost_fn: cost_fn,
              profile: profile,
              tests: [:ks, :psi],
              calibration_method: :platt
            })

          # FPR from no-drift subset
          no_drift_decisions =
            calibrated
            |> Enum.filter(fn {cd, _} -> !cd.expected_drift end)
            |> Enum.map(fn {_, prob} -> prob >= policy.derived_threshold end)

          fp_count = Enum.count(no_drift_decisions, & &1)
          fpr = fp_count / length(no_drift_decisions)

          {profile, policy.derived_threshold, fpr}
        end

      [{:conservative, conservative_threshold, conservative_fpr},
       {:aggressive, aggressive_threshold, aggressive_fpr}] = policies

      assert conservative_threshold > aggressive_threshold,
             "Conservative threshold (#{conservative_threshold}) should be > aggressive (#{aggressive_threshold})"

      assert conservative_fpr <= aggressive_fpr,
             "Conservative FPR (#{conservative_fpr}) should be <= aggressive (#{aggressive_fpr})"
    end

    test "invariant gates pass for all golden dataset decisions", %{calibrated: calibrated} do
      {:ok, policy} =
        Policy.new(%{
          version: "sweep-gates",
          cost_fp: 10.0,
          cost_fn: 100.0,
          profile: :balanced,
          tests: [:ks, :psi],
          calibration_method: :platt
        })

      decisions =
        Enum.map(calibrated, fn {_case_data, prob} ->
          detected = prob >= policy.derived_threshold
          %AiDrift.Decision{
            detected: detected,
            probability: prob,
            threshold: policy.derived_threshold,
            policy_version: policy.version,
            gates_passed: false,
            ensemble: nil,
            calibration: nil,
            uncertainty: nil,
            monitoring: nil,
            artifact: nil
          }
        end)

      # Individual gate checks
      for decision <- decisions do
        assert {:ok, :all_passed} = InvariantGates.check(decision)
      end

      # Batch guard: must not be always-true
      detected_count = Enum.count(decisions, & &1.detected)
      assert detected_count < length(decisions),
             "Always-true: #{detected_count}/#{length(decisions)} detected"
    end

    test "score distributions show expected bimodal pattern", %{
      ensemble_results: ensemble_results
    } do
      no_drift_mags =
        for {case_data, mag} <- ensemble_results, !case_data.expected_drift, do: mag

      drift_mags =
        for {case_data, mag} <- ensemble_results, case_data.expected_drift, do: mag

      avg_no_drift_mag = Enum.sum(no_drift_mags) / length(no_drift_mags)
      avg_drift_mag = Enum.sum(drift_mags) / length(drift_mags)

      # Drift magnitudes should be clearly higher than no-drift
      assert avg_drift_mag > avg_no_drift_mag * 2.0,
             "Drift magnitudes (avg=#{avg_drift_mag}) not clearly separated " <>
               "from no-drift (avg=#{avg_no_drift_mag})"
    end
  end
end
