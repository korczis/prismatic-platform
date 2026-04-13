defmodule PrismaticDd.Decision.CalibrationLoopTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Decision.CalibrationLoop
  alias PrismaticDd.Decision.WeightUpdater

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp pipeline_output(confidence, verdict \\ "proceed", risk \\ "low", score \\ 75, epistemic \\ 0.1) do
    %{
      recommendation: %{confidence: confidence, verdict: verdict, risk_level: risk},
      scorecard: %{overall_score: score},
      uncertainty: %{epistemic: epistemic}
    }
  end

  defp state_with_predictions_and_outcomes(pairs) do
    state = CalibrationLoop.new()

    Enum.reduce(pairs, state, fn {case_id, confidence, correctness}, acc ->
      output = pipeline_output(confidence)
      acc = CalibrationLoop.record_prediction(acc, case_id, output)

      {:ok, acc} =
        CalibrationLoop.record_outcome(acc, case_id, %{
          correctness: correctness,
          actual_outcome: if(correctness == "correct", do: "positive", else: "negative")
        })

      acc
    end)
  end

  # ---------------------------------------------------------------------------
  # new/1
  # ---------------------------------------------------------------------------

  describe "new/1" do
    test "creates state with default weights" do
      state = CalibrationLoop.new()

      assert state.predictions == %{}
      assert state.outcomes == []
      assert state.calibration_events == []
      assert state.weights == WeightUpdater.default_weights()
      assert state.weight_history == []
      assert %DateTime{} = state.created_at
    end

    test "creates state with custom weights" do
      custom = %{legal: 0.4, financial: 0.2, integrity: 0.2, evidence: 0.2}
      state = CalibrationLoop.new(weights: custom)

      assert state.weights == custom
    end
  end

  # ---------------------------------------------------------------------------
  # record_prediction/3
  # ---------------------------------------------------------------------------

  describe "record_prediction/3" do
    test "stores prediction keyed by case_id" do
      state = CalibrationLoop.new()
      output = pipeline_output(0.85, "proceed", "low", 78, 0.12)

      updated = CalibrationLoop.record_prediction(state, "case-42", output)

      assert Map.has_key?(updated.predictions, "case-42")
      pred = updated.predictions["case-42"]
      assert pred.case_id == "case-42"
      assert pred.confidence == 0.85
      assert pred.verdict == "proceed"
      assert pred.risk_level == "low"
      assert pred.overall_score == 78
      assert pred.epistemic_uncertainty == 0.12
      assert %DateTime{} = pred.recorded_at
    end

    test "handles missing pipeline output fields with defaults" do
      state = CalibrationLoop.new()
      updated = CalibrationLoop.record_prediction(state, "sparse", %{})

      pred = updated.predictions["sparse"]
      assert pred.confidence == 0.5
      assert pred.verdict == "unknown"
      assert pred.risk_level == "unknown"
      assert pred.overall_score == 0
      assert pred.epistemic_uncertainty == 0.0
    end

    test "overwrites prediction for same case_id" do
      state = CalibrationLoop.new()
      state = CalibrationLoop.record_prediction(state, "c1", pipeline_output(0.6))
      state = CalibrationLoop.record_prediction(state, "c1", pipeline_output(0.9))

      assert state.predictions["c1"].confidence == 0.9
      assert map_size(state.predictions) == 1
    end
  end

  # ---------------------------------------------------------------------------
  # record_outcome/3
  # ---------------------------------------------------------------------------

  describe "record_outcome/3" do
    test "records outcome for existing prediction" do
      state =
        CalibrationLoop.new()
        |> CalibrationLoop.record_prediction("c1", pipeline_output(0.8))

      {:ok, updated} =
        CalibrationLoop.record_outcome(state, "c1", %{
          correctness: "correct",
          actual_outcome: "positive"
        })

      assert length(updated.outcomes) == 1
      outcome = hd(updated.outcomes)
      assert outcome.case_id == "c1"
      assert outcome.correctness == "correct"
      assert outcome.actual_outcome == "positive"
      assert outcome.recommended_confidence == 0.8
      assert outcome.recommended_verdict == "proceed"
      assert %DateTime{} = outcome.recorded_at
    end

    test "creates calibration event on outcome recording" do
      state =
        CalibrationLoop.new()
        |> CalibrationLoop.record_prediction("c1", pipeline_output(0.8))

      {:ok, updated} =
        CalibrationLoop.record_outcome(state, "c1", %{
          correctness: "correct",
          actual_outcome: "positive"
        })

      assert length(updated.calibration_events) == 1
      event = hd(updated.calibration_events)
      assert event.predicted_confidence == 0.8
      assert event.observed_success == 1.0
      assert is_binary(event.bucket)
      assert is_binary(event.model_version)
    end

    test "maps correctness values to observed success scores" do
      state =
        CalibrationLoop.new()
        |> CalibrationLoop.record_prediction("c1", pipeline_output(0.8))
        |> CalibrationLoop.record_prediction("c2", pipeline_output(0.8))
        |> CalibrationLoop.record_prediction("c3", pipeline_output(0.8))

      {:ok, s1} =
        CalibrationLoop.record_outcome(state, "c1", %{correctness: "correct", actual_outcome: "positive"})

      {:ok, s2} =
        CalibrationLoop.record_outcome(state, "c2", %{correctness: "incorrect", actual_outcome: "negative"})

      {:ok, s3} =
        CalibrationLoop.record_outcome(state, "c3", %{correctness: "partially_correct", actual_outcome: "mixed"})

      assert hd(s1.calibration_events).observed_success == 1.0
      assert hd(s2.calibration_events).observed_success == 0.0
      assert hd(s3.calibration_events).observed_success == 0.5
    end

    test "returns error for missing prediction" do
      state = CalibrationLoop.new()

      assert {:error, :prediction_not_found} =
               CalibrationLoop.record_outcome(state, "missing", %{
                 correctness: "correct",
                 actual_outcome: "positive"
               })
    end
  end

  # ---------------------------------------------------------------------------
  # calibrate/2
  # ---------------------------------------------------------------------------

  describe "calibrate/2" do
    test "returns error with insufficient data" do
      state = CalibrationLoop.new()
      assert {:error, :insufficient_data} = CalibrationLoop.calibrate(state)
    end

    test "returns error when outcomes below min_samples" do
      pairs = for i <- 1..3, do: {"c#{i}", 0.7, "correct"}
      state = state_with_predictions_and_outcomes(pairs)

      assert {:error, :insufficient_data} = CalibrationLoop.calibrate(state, min_samples: 5)
    end

    test "succeeds with custom min_samples" do
      pairs = for i <- 1..3, do: {"c#{i}", 0.7, "correct"}
      state = state_with_predictions_and_outcomes(pairs)

      assert {:ok, report, _state} = CalibrationLoop.calibrate(state, min_samples: 2)
      assert report.sample_size == 3
    end

    test "produces valid calibration report with sufficient data" do
      pairs =
        for i <- 1..10 do
          correctness = if rem(i, 3) == 0, do: "incorrect", else: "correct"
          {"c#{i}", 0.7 + i * 0.01, correctness}
        end

      state = state_with_predictions_and_outcomes(pairs)

      assert {:ok, report, returned_state} = CalibrationLoop.calibrate(state)

      assert is_float(report.brier_score)
      assert report.brier_score >= 0.0
      assert is_map(report.calibration_stats)
      assert report.calibrator_health == :healthy or
               match?({:needs_attention, [_ | _]}, report.calibrator_health)
      assert is_boolean(report.overconfidence)
      assert is_boolean(report.drift_detected)
      assert is_float(report.drift_magnitude)
      assert report.sample_size == 10
      assert %DateTime{} = report.computed_at
      assert returned_state == state
    end

    test "detects overconfidence when predicted confidence far exceeds accuracy" do
      # All predictions at 0.95 confidence but only 50% correct
      pairs =
        for i <- 1..10 do
          correctness = if rem(i, 2) == 0, do: "correct", else: "incorrect"
          {"c#{i}", 0.95, correctness}
        end

      state = state_with_predictions_and_outcomes(pairs)
      {:ok, report, _state} = CalibrationLoop.calibrate(state)

      # mean confidence = 0.95, accuracy = 0.5, gap = 0.45 > 0.15
      assert report.overconfidence == true
    end

    test "does not flag overconfidence when well-calibrated" do
      # All predictions at 0.7 confidence and ~70% correct
      pairs =
        for i <- 1..10 do
          correctness = if i <= 7, do: "correct", else: "incorrect"
          {"c#{i}", 0.7, correctness}
        end

      state = state_with_predictions_and_outcomes(pairs)
      {:ok, report, _state} = CalibrationLoop.calibrate(state)

      assert report.overconfidence == false
    end

    test "computes brier score consistent with OutcomeProcessor" do
      pairs = [
        {"c1", 0.9, "correct"},
        {"c2", 0.8, "correct"},
        {"c3", 0.3, "incorrect"},
        {"c4", 0.6, "incorrect"},
        {"c5", 0.5, "correct"}
      ]

      state = state_with_predictions_and_outcomes(pairs)
      {:ok, report, _state} = CalibrationLoop.calibrate(state)

      direct_brier = PrismaticDd.Decision.OutcomeProcessor.brier_score(state.outcomes)
      assert report.brier_score == direct_brier
    end
  end

  # ---------------------------------------------------------------------------
  # apply_adaptation/2
  # ---------------------------------------------------------------------------

  describe "apply_adaptation/2" do
    test "applies weight changes from signals" do
      state = CalibrationLoop.new()
      original_financial = state.weights.financial

      signals = [
        %{
          category: :evidence,
          direction: :add_coverage,
          target: "financial",
          magnitude: 0.5,
          reason: "gap detected"
        }
      ]

      updated = CalibrationLoop.apply_adaptation(state, signals)
      assert updated.weights.financial > original_financial
    end

    test "records weight history entry" do
      state = CalibrationLoop.new()

      signals = [
        %{
          category: :evidence,
          direction: :add_coverage,
          target: "legal",
          magnitude: 0.3,
          reason: "legal gap"
        }
      ]

      updated = CalibrationLoop.apply_adaptation(state, signals)

      assert length(updated.weight_history) == 1
      entry = hd(updated.weight_history)
      assert is_map(entry.weights)
      assert %DateTime{} = entry.changed_at
      assert is_binary(entry.reason)
      assert String.contains?(entry.reason, "evidence")
    end

    test "no-op with empty signals preserves weights" do
      state = CalibrationLoop.new()
      updated = CalibrationLoop.apply_adaptation(state, [])

      assert updated.weights == state.weights
      assert length(updated.weight_history) == 1
    end
  end

  # ---------------------------------------------------------------------------
  # current_scoring_opts/1
  # ---------------------------------------------------------------------------

  describe "current_scoring_opts/1" do
    test "returns keyword list for ScoringEngine" do
      state = CalibrationLoop.new()
      opts = CalibrationLoop.current_scoring_opts(state)

      assert Keyword.get(opts, :legal_weight) == 0.30
      assert Keyword.get(opts, :financial_weight) == 0.25
      assert Keyword.get(opts, :integrity_weight) == 0.25
      assert Keyword.get(opts, :evidence_weight) == 0.20
    end

    test "reflects adapted weights" do
      state = CalibrationLoop.new(weights: %{legal: 0.4, financial: 0.3, integrity: 0.2, evidence: 0.1})
      opts = CalibrationLoop.current_scoring_opts(state)

      assert Keyword.get(opts, :legal_weight) == 0.4
    end
  end

  # ---------------------------------------------------------------------------
  # confidence_adjustment/2
  # ---------------------------------------------------------------------------

  describe "confidence_adjustment/2" do
    test "returns zero with no calibration events" do
      state = CalibrationLoop.new()
      assert CalibrationLoop.confidence_adjustment(state, 0.75) == 0.0
    end

    test "returns adjustment based on calibration events" do
      state = CalibrationLoop.new()

      # Manually add calibration events simulating systematic over-confidence
      events =
        for _ <- 1..5 do
          PrismaticDd.Core.Calibrator.compute_event(0.8, 0.6, "v1")
        end

      state = Map.put(state, :calibration_events, events)
      adj = CalibrationLoop.confidence_adjustment(state, 0.85)

      # Should suggest negative adjustment (over-confident)
      assert adj < 0.0
    end
  end

  # ---------------------------------------------------------------------------
  # statistics/1
  # ---------------------------------------------------------------------------

  describe "statistics/1" do
    test "returns complete statistics for empty state" do
      state = CalibrationLoop.new()
      stats = CalibrationLoop.statistics(state)

      assert stats.total_predictions == 0
      assert stats.total_outcomes == 0
      assert stats.current_weights == WeightUpdater.default_weights()
      assert stats.weight_changes_count == 0
      assert stats.oldest_prediction == nil
      assert stats.newest_outcome == nil
    end

    test "returns complete statistics for populated state" do
      pairs = [{"c1", 0.8, "correct"}, {"c2", 0.6, "incorrect"}]
      state = state_with_predictions_and_outcomes(pairs)

      stats = CalibrationLoop.statistics(state)

      assert stats.total_predictions == 2
      assert stats.total_outcomes == 2
      assert is_map(stats.current_weights)
      assert stats.weight_changes_count == 0
      assert %DateTime{} = stats.oldest_prediction
      assert %DateTime{} = stats.newest_outcome
    end
  end

  # ---------------------------------------------------------------------------
  # Full cycle integration
  # ---------------------------------------------------------------------------

  describe "full calibration cycle" do
    test "record predictions -> outcomes -> calibrate -> adapt" do
      # Step 1: Create state
      state = CalibrationLoop.new()
      assert CalibrationLoop.statistics(state).total_predictions == 0

      # Step 2: Record predictions
      predictions =
        for i <- 1..8 do
          {"case-#{i}", 0.5 + i * 0.05}
        end

      state =
        Enum.reduce(predictions, state, fn {id, conf}, acc ->
          CalibrationLoop.record_prediction(acc, id, pipeline_output(conf))
        end)

      assert CalibrationLoop.statistics(state).total_predictions == 8

      # Step 3: Record outcomes
      outcomes =
        for {id, _conf} <- predictions do
          correctness = if :rand.uniform() > 0.4, do: "correct", else: "incorrect"
          {id, %{correctness: correctness, actual_outcome: "positive"}}
        end

      state =
        Enum.reduce(outcomes, state, fn {id, data}, acc ->
          {:ok, updated} = CalibrationLoop.record_outcome(acc, id, data)
          updated
        end)

      assert CalibrationLoop.statistics(state).total_outcomes == 8

      # Step 4: Calibrate
      {:ok, report, state} = CalibrationLoop.calibrate(state)
      assert report.sample_size == 8
      assert is_float(report.brier_score)

      # Step 5: Apply adaptation
      signals = [
        %{
          category: :scoring,
          direction: :recalibrate,
          target: "overall_scoring_weights",
          magnitude: 0.3,
          reason: "post-calibration recalibration"
        }
      ]

      state = CalibrationLoop.apply_adaptation(state, signals)
      assert CalibrationLoop.statistics(state).weight_changes_count == 1

      # Step 6: Verify scoring opts reflect new weights
      opts = CalibrationLoop.current_scoring_opts(state)
      assert is_list(opts)
      assert length(opts) == 4
    end
  end
end
