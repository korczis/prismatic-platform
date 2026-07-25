defmodule Prismatic.MetaEvolution.PredictiveQualityTest do
  @moduledoc """
  Regression + behavioural tests for the Predictive Quality GenServer.

  The module's moduledoc is explicit that its current prediction models are
  deterministic placeholder stubs ("in production, this would use ML
  algorithms"). These tests lock in that static/deterministic behaviour so
  a future swap to real ML models is a conscious, visible change rather than
  a silent regression.
  """
  use ExUnit.Case, async: false

  alias Prismatic.MetaEvolution.PredictiveQuality

  setup do
    # Defensive: if a previous test crashed without cleanup, the named
    # process could still be registered.
    case Process.whereis(PredictiveQuality) do
      nil -> :ok
      pid -> GenServer.stop(pid)
    end

    {:ok, pid} = PredictiveQuality.start_link()

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid)
    end)

    %{pid: pid}
  end

  describe "predict_evolution_impact/1" do
    test "returns a deterministic evolution impact prediction", %{pid: _pid} do
      assert {:ok, impact} = PredictiveQuality.predict_evolution_impact(%{name: "test-plan"})

      assert_in_delta impact.expected_improvement, 0.0275, 0.0001
      assert_in_delta impact.confidence, 0.825, 0.0001
      assert impact.risk_factors == []
      assert impact.mitigation_strategies == []
      assert impact.timeline_estimate == :timer.hours(2)

      assert %{
               quality: %{impact: 0.02, confidence: 0.85},
               performance: %{impact: 0.05, confidence: 0.90},
               security: %{impact: 0.01, confidence: 0.75},
               architecture: %{impact: 0.03, confidence: 0.80}
             } = impact.detailed_predictions

      assert %DateTime{} = impact.timestamp
    end
  end

  describe "predict_quality/2" do
    test "predicts code quality degradation with the current static model" do
      assert {:ok, result} = PredictiveQuality.predict_quality(:code_quality, %{})

      assert result.model == :code_quality
      assert result.risk_level == :low
      assert result.recommendations == []
      assert result.timeline == %{horizon_days: 30}
      assert_in_delta result.confidence, 0.85, 0.0001

      prediction = result.prediction
      assert_in_delta prediction.current_quality, 0.9995, 0.0001
      assert_in_delta prediction.predicted_quality, 1.0295, 0.001
      assert prediction.degradation_risk == :low
      assert prediction.factors == []
      assert prediction.trend == %{slope: 0.001, direction: :improving}
    end

    test "predicts performance regression with the current static model" do
      assert {:ok, result} = PredictiveQuality.predict_quality(:performance, %{})

      assert result.model == :performance
      prediction = result.prediction

      assert_in_delta prediction.predicted_latency, 45.045, 0.001
      assert_in_delta prediction.predicted_throughput, 1248.75, 0.001
      assert prediction.regression_risk == :low
      assert prediction.current_performance.average_latency == 45.0
      assert prediction.current_performance.throughput == 1250.0
    end

    test "predicts security vulnerabilities with the current static model" do
      assert {:ok, result} = PredictiveQuality.predict_quality(:security, %{})

      assert result.model == :security
      prediction = result.prediction

      assert_in_delta prediction.vulnerability_probability, 0.05, 0.0001
      assert prediction.predicted_severity == :low
      assert prediction.current_security.vulnerability_count == 0
      assert prediction.trend == %{trend: :stable}
    end

    test "predicts architecture debt with the current static model" do
      assert {:ok, result} = PredictiveQuality.predict_quality(:architecture, %{})

      assert result.model == :architecture
      prediction = result.prediction

      assert_in_delta prediction.predicted_debt, 0.45, 0.0001
      assert prediction.debt_hotspots == []
      assert prediction.current_debt.total_debt == 0.15
    end

    test "predicts evolution success with the current static model" do
      assert {:ok, result} = PredictiveQuality.predict_quality(:evolution, %{})

      assert result.model == :evolution
      prediction = result.prediction

      assert_in_delta prediction.success_probability, 0.88, 0.0001
      assert prediction.failure_risks == []
      assert prediction.current_conditions == %{conditions: :favorable}
      assert prediction.historical_patterns == %{success_rate: 0.92}
    end

    test "returns an error tuple for an unsupported prediction model" do
      assert {:error, {:unsupported_model, :not_a_real_model}} =
               PredictiveQuality.predict_quality(:not_a_real_model, %{})
    end
  end

  describe "analyze_quality_trends/1" do
    test "aggregates per-model trends into an overall trend + projections" do
      assert {:ok, trends} = PredictiveQuality.analyze_quality_trends()

      assert trends.timeframe == :last_90_days
      assert trends.overall_trend == %{direction: :improving, confidence: 0.85}
      assert trends.future_projections == %{}
      assert %DateTime{} = trends.analysis_timestamp

      expected_trend = %{
        direction: :stable,
        slope: 0.0,
        confidence: 0.8,
        volatility: 0.1,
        turning_points: [],
        forecast: %{projection: :stable}
      }

      for model <- [:code_quality, :performance, :security, :architecture] do
        assert Map.fetch!(trends.model_trends, model) == expected_trend
      end
    end

    test "accepts a custom timeframe/models opt list" do
      assert {:ok, trends} =
               PredictiveQuality.analyze_quality_trends(
                 timeframe: :last_30_days,
                 models: [:security]
               )

      assert trends.timeframe == :last_30_days
      assert Map.keys(trends.model_trends) == [:security]
    end
  end

  describe "generate_recommendations/0" do
    test "returns the current (empty) proactive recommendation set" do
      assert {:ok, recommendations} = PredictiveQuality.generate_recommendations()
      assert recommendations == []
    end
  end

  describe "continuous monitoring toggle" do
    test "enable_continuous_monitoring/1 then disable_continuous_monitoring/0 flips state" do
      assert :ok = PredictiveQuality.enable_continuous_monitoring()

      # Cast + call from the same test process preserve message order, so by
      # the time this synchronous call is handled the cast above has already
      # been applied.
      status_after_enable = PredictiveQuality.get_system_status()
      assert status_after_enable.continuous_monitoring == true

      assert :ok = PredictiveQuality.disable_continuous_monitoring()

      status_after_disable = PredictiveQuality.get_system_status()
      assert status_after_disable.continuous_monitoring == false
    end
  end

  describe "get_system_status/0" do
    test "returns the expected status shape for a freshly started system" do
      status = PredictiveQuality.get_system_status()

      assert status.continuous_monitoring == false
      assert is_map(status.models)
      assert Map.has_key?(status.models, :code_quality)
      assert status.active_predictions == 0
      assert status.alerts_count == 0
      assert status.recommendations_cached == 0
      assert is_map(status.metrics)
      assert status.metrics.predictions_made == 0
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end

    test "reflects prediction activity via predictions_made" do
      {:ok, _} = PredictiveQuality.predict_quality(:code_quality, %{})
      {:ok, _} = PredictiveQuality.predict_quality(:performance, %{})

      status = PredictiveQuality.get_system_status()
      assert status.metrics.predictions_made == 2
      assert status.active_predictions == 2
    end
  end

  describe "train_models/0" do
    test "trains all five prediction models and reports success" do
      assert {:ok, results} = PredictiveQuality.train_models()

      assert results.models_trained == 5
      assert results.successful == 5
      assert results.failed == 0
      assert %DateTime{} = results.timestamp

      for model <- [:code_quality, :performance, :security, :architecture, :evolution] do
        model_result = Map.fetch!(results.results, model)
        assert model_result.status == :success
        assert model_result.model == model
        assert model_result.accuracy >= 0.7 and model_result.accuracy < 1.0
        assert is_integer(model_result.training_samples)
        assert is_integer(model_result.training_time_ms)
      end

      status = PredictiveQuality.get_system_status()
      assert status.metrics.models_trained == 5

      for model <- [:code_quality, :performance, :security, :architecture, :evolution] do
        assert is_float(status.model_performance[model])
        assert %DateTime{} = status.model_last_trained[model]
      end
    end
  end
end
