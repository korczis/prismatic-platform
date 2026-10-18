defmodule Prismatic.Safety.Prediction.QualityPredictionEngineTest do
  @moduledoc """
  Comprehensive test suite for the Quality Prediction Engine.

  Tests ML-based quality prediction, temporal analysis, feature extraction,
  and early warning systems with simulated temporal data.

  DOCTRINE: NO MERCY, NO DOUBTS - Test quality prediction without compromise.
  """

  # async: false - the integration-feature tests depend on whether the globally named
  # PrismaticSafety.CrossAppIntegrationMapper is running, and start one themselves;
  # CrossAppIntegrationMapperTest starts and stops the same name.
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Prismatic.Safety.Prediction.QualityPredictionEngine

  @mapper PrismaticSafety.CrossAppIntegrationMapper
  # Directory names the mapper turns into atoms with String.to_existing_atom/1; the
  # literals here make sure those atoms exist.
  @fixture_apps [:qpe_fixture_alpha, :qpe_fixture_beta]

  @moduletag :prediction_engine

  # Timeout for GenServer calls in tests
  @test_timeout 10_000

  setup do
    # Check if the engine is already running from the application
    case Process.whereis(QualityPredictionEngine) do
      nil ->
        # Start the engine with test-optimized configuration
        opts = [
          feature_extraction_interval: :timer.hours(1),
          prediction_interval: :timer.hours(1),
          model_update_interval: :timer.hours(1),
          enable_alerts: false,
          enable_auto_evolution: false
        ]

        {:ok, pid} = start_supervised({QualityPredictionEngine, opts})

        # Wait for initialization
        Process.sleep(100)

        %{pid: pid}

      pid ->
        # Engine is already running from the application supervisor
        # Just wait for it to be ready
        Process.sleep(100)
        %{pid: pid}
    end
  end

  describe "start_link/1" do
    test "starts the engine successfully" do
      assert Process.whereis(QualityPredictionEngine) != nil
    end

    test "engine initializes with correct default state" do
      {:ok, status} = QualityPredictionEngine.get_status()

      # These may have counts if the app was already running
      assert is_integer(status.prediction_count)
      assert is_integer(status.alert_count)
      assert status.current_alert_level in [:optimal, :watch, :warning, :critical, :emergency]
      assert is_map(status.config)
    end
  end

  describe "get_predictions/0" do
    test "returns predictions for all four horizons" do
      {:ok, predictions} = QualityPredictionEngine.get_predictions()

      assert length(predictions) == 4

      horizons = Enum.map(predictions, & &1.horizon)
      assert :hour_1 in horizons
      assert :hour_4 in horizons
      assert :hour_24 in horizons
      assert :day_7 in horizons
    end

    test "each prediction has required fields" do
      {:ok, predictions} = QualityPredictionEngine.get_predictions()

      for prediction <- predictions do
        assert is_binary(prediction.id)
        assert prediction.horizon in [:hour_1, :hour_4, :hour_24, :day_7]
        assert is_integer(prediction.horizon_seconds)
        assert is_float(prediction.predicted_score)
        assert prediction.predicted_score >= 0.0
        assert prediction.predicted_score <= 100.0
        assert is_list(prediction.confidence_intervals)
        assert prediction.trend in [:improving, :stable, :degrading, :critical]
        assert is_list(prediction.features_used)
        assert prediction.model_type == :holt_winters_with_features
        assert %DateTime{} = prediction.prediction_time
        assert %DateTime{} = prediction.target_time
        assert prediction.alert_level in [:optimal, :watch, :warning, :critical, :emergency]
        assert is_list(prediction.recommendations)
      end
    end

    test "confidence intervals are properly structured" do
      {:ok, predictions} = QualityPredictionEngine.get_predictions()

      for prediction <- predictions do
        assert length(prediction.confidence_intervals) == 3

        for interval <- prediction.confidence_intervals do
          assert is_float(interval.lower)
          assert is_float(interval.upper)
          assert interval.confidence in [0.90, 0.95, 0.99]
          assert interval.lower <= interval.upper
          assert interval.lower >= 0.0
          assert interval.upper <= 100.0
        end
      end
    end

    test "target_time is correctly calculated for each horizon" do
      {:ok, predictions} = QualityPredictionEngine.get_predictions()

      for prediction <- predictions do
        expected_seconds =
          case prediction.horizon do
            :hour_1 -> 3600
            :hour_4 -> 4 * 3600
            :hour_24 -> 24 * 3600
            :day_7 -> 7 * 24 * 3600
          end

        actual_diff = DateTime.diff(prediction.target_time, prediction.prediction_time, :second)

        # Allow 5 second tolerance for timing variations
        assert abs(actual_diff - expected_seconds) < 5
      end
    end
  end

  describe "get_prediction/1" do
    test "returns prediction for specific horizon" do
      {:ok, prediction} = QualityPredictionEngine.get_prediction(:hour_1)

      assert prediction.horizon == :hour_1
      assert prediction.horizon_seconds == 3600
    end

    test "returns different predictions for different horizons" do
      {:ok, pred_1h} = QualityPredictionEngine.get_prediction(:hour_1)
      {:ok, pred_24h} = QualityPredictionEngine.get_prediction(:hour_24)

      assert pred_1h.horizon != pred_24h.horizon
      assert pred_1h.horizon_seconds != pred_24h.horizon_seconds
    end
  end

  describe "get_alert_status/0" do
    test "returns alert status with required fields" do
      {:ok, status} = QualityPredictionEngine.get_alert_status()

      assert status.level in [:optimal, :watch, :warning, :critical, :emergency]
      assert is_list(status.predictions)
      assert is_list(status.critical_predictions)
      assert is_list(status.recommendations)
      assert %DateTime{} = status.timestamp
    end

    test "critical_predictions only contains concerning predictions" do
      {:ok, status} = QualityPredictionEngine.get_alert_status()

      for pred <- status.critical_predictions do
        assert pred.alert_level in [:warning, :critical, :emergency]
      end
    end
  end

  describe "get_current_features/0" do
    test "returns feature set with all expected fields" do
      {:ok, features} = QualityPredictionEngine.get_current_features()

      assert %DateTime{} = features.timestamp
      assert is_number(features.quality_score) or is_nil(features.quality_score)
      assert is_integer(features.violation_count)
      assert features.trend_direction in [:improving, :stable, :degrading, :critical]
      # nil when CrossAppIntegrationMapper is not running: unmeasured, not 1.0 / 0.0.
      assert is_float(features.integration_health) or is_nil(features.integration_health)
      assert is_float(features.coupling_score) or is_nil(features.coupling_score)
      assert is_float(features.healing_rate)
      assert is_float(features.failure_rate)
      assert is_float(features.memory_usage)
      assert is_integer(features.process_count)
    end

    test "feature values are within expected ranges" do
      {:ok, features} = QualityPredictionEngine.get_current_features()

      if is_number(features.quality_score) do
        assert features.quality_score >= 0.0
        assert features.quality_score <= 100.0
      end

      assert features.violation_count >= 0
      # Guarded: in Erlang term order nil is greater than every number, so an
      # unguarded `>= 0.0` would pass vacuously on an unmeasured value.
      if is_number(features.integration_health) do
        assert features.integration_health >= 0.0 and features.integration_health <= 1.0
      end

      if is_number(features.coupling_score) do
        assert features.coupling_score >= 0.0
      end

      assert features.healing_rate >= 0.0 and features.healing_rate <= 1.0
      assert features.failure_rate >= 0.0 and features.failure_rate <= 1.0
      assert features.memory_usage >= 0.0 and features.memory_usage <= 1.0
      # Process count may be 0 in test isolation, just verify it's non-negative
      assert features.process_count >= 0
    end
  end

  describe "get_model_status/0" do
    test "returns model status with training information" do
      {:ok, status} = QualityPredictionEngine.get_model_status()

      assert is_map(status.model_state)
      assert is_integer(status.training_samples)
      assert is_float(status.model_accuracy)
      assert status.model_accuracy >= 0.0 and status.model_accuracy <= 1.0
      assert is_map(status.parameters)
    end

    test "model parameters are correctly set" do
      {:ok, status} = QualityPredictionEngine.get_model_status()

      assert is_float(status.parameters.ewma_alpha)
      assert is_float(status.parameters.holt_winters_alpha)
      assert is_float(status.parameters.holt_winters_beta)
      assert is_integer(status.parameters.seasonality_period)
    end
  end

  describe "get_status/0" do
    test "returns comprehensive engine status" do
      {:ok, status} = QualityPredictionEngine.get_status()

      assert %DateTime{} = status.started_at
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
      assert is_integer(status.prediction_count)
      assert is_integer(status.alert_count)
      assert status.current_alert_level in [:optimal, :watch, :warning, :critical, :emergency]
      assert is_integer(status.history_size)
      assert is_integer(status.feature_cache_size)
      assert is_map(status.config)
    end
  end

  describe "predict_now/0" do
    test "generates predictions immediately" do
      {:ok, predictions} = QualityPredictionEngine.predict_now()

      assert length(predictions) == 4

      for prediction <- predictions do
        assert is_binary(prediction.id)
        assert is_float(prediction.predicted_score)
      end
    end

    test "increments prediction count" do
      {:ok, initial_status} = QualityPredictionEngine.get_status()
      initial_count = initial_status.prediction_count

      {:ok, _} = QualityPredictionEngine.predict_now()

      {:ok, new_status} = QualityPredictionEngine.get_status()
      assert new_status.prediction_count == initial_count + 4
    end
  end

  describe "extract_features_now/0" do
    test "extracts features immediately" do
      {:ok, features} = QualityPredictionEngine.extract_features_now()

      assert %DateTime{} = features.timestamp
      assert is_integer(features.process_count)
    end

    test "updates last_feature_extraction timestamp" do
      {:ok, _} = QualityPredictionEngine.extract_features_now()
      {:ok, status} = QualityPredictionEngine.get_status()

      assert status.last_feature_extraction != nil
    end
  end

  describe "get_dashboard_metrics/0" do
    test "returns dashboard-ready metrics" do
      {:ok, metrics} = QualityPredictionEngine.get_dashboard_metrics()

      assert metrics.current_alert_level in [:optimal, :watch, :warning, :critical, :emergency]
      assert is_list(metrics.predictions)
      assert is_map(metrics.features)
      assert is_list(metrics.score_history)
      assert is_map(metrics.model)
      assert is_map(metrics.statistics)
      assert %DateTime{} = metrics.timestamp
    end

    test "predictions in dashboard format have simplified structure" do
      {:ok, metrics} = QualityPredictionEngine.get_dashboard_metrics()

      for pred <- metrics.predictions do
        assert pred.horizon in [:hour_1, :hour_4, :hour_24, :day_7]
        assert is_float(pred.predicted_score)
        assert pred.alert_level in [:optimal, :watch, :warning, :critical, :emergency]
        assert pred.trend in [:improving, :stable, :degrading, :critical]
        assert is_map(pred.confidence_95)
      end
    end
  end

  describe "simulate_score/1" do
    test "simulates optimal score correctly" do
      {:ok, result} = QualityPredictionEngine.simulate_score(99.5)

      assert result.simulated_score == 99.5
      assert result.alert_level == :optimal
      assert is_list(result.recommendations)
      assert is_boolean(result.would_trigger_evolution)
    end

    test "simulates warning score correctly" do
      {:ok, result} = QualityPredictionEngine.simulate_score(92.0)

      assert result.simulated_score == 92.0
      assert result.alert_level == :warning
    end

    test "simulates critical score correctly" do
      {:ok, result} = QualityPredictionEngine.simulate_score(85.0)

      assert result.simulated_score == 85.0
      assert result.alert_level == :critical
    end

    test "simulates emergency score correctly" do
      {:ok, result} = QualityPredictionEngine.simulate_score(75.0)

      assert result.simulated_score == 75.0
      assert result.alert_level == :emergency
    end

    test "generates appropriate recommendations for low scores" do
      {:ok, result} = QualityPredictionEngine.simulate_score(70.0)

      assert not Enum.empty?(result.recommendations)

      priorities = Enum.map(result.recommendations, & &1.priority)
      assert :critical in priorities or :high in priorities
    end

    test "returns confidence intervals for simulated score" do
      {:ok, result} = QualityPredictionEngine.simulate_score(90.0)

      assert is_list(result.confidence_intervals)
      assert length(result.confidence_intervals) == 3
    end
  end

  describe "get_prediction_history/1" do
    test "returns empty list initially" do
      {:ok, history} = QualityPredictionEngine.get_prediction_history()

      # May have predictions from predict_now calls in other tests
      assert is_list(history)
    end

    test "returns predictions after prediction cycle" do
      {:ok, _} = QualityPredictionEngine.predict_now()
      {:ok, history} = QualityPredictionEngine.get_prediction_history()

      assert length(history) >= 4
    end

    test "respects limit option" do
      {:ok, _} = QualityPredictionEngine.predict_now()
      {:ok, _} = QualityPredictionEngine.predict_now()

      {:ok, history} = QualityPredictionEngine.get_prediction_history(limit: 2)

      assert length(history) <= 2
    end

    test "filters by horizon" do
      {:ok, _} = QualityPredictionEngine.predict_now()

      {:ok, history} = QualityPredictionEngine.get_prediction_history(horizon: :hour_1)

      for pred <- history do
        assert pred.horizon == :hour_1
      end
    end
  end

  describe "alert level determination" do
    test "score >= 99 is optimal" do
      {:ok, result} = QualityPredictionEngine.simulate_score(99.0)
      assert result.alert_level == :optimal
    end

    test "score 95-99 is watch" do
      {:ok, result} = QualityPredictionEngine.simulate_score(96.0)
      assert result.alert_level == :watch
    end

    test "score 90-95 is warning" do
      {:ok, result} = QualityPredictionEngine.simulate_score(93.0)
      assert result.alert_level == :warning
    end

    test "score 80-90 is critical" do
      {:ok, result} = QualityPredictionEngine.simulate_score(85.0)
      assert result.alert_level == :critical
    end

    test "score < 80 is emergency" do
      {:ok, result} = QualityPredictionEngine.simulate_score(79.0)
      assert result.alert_level == :emergency
    end
  end

  describe "confidence interval properties" do
    test "wider intervals for longer horizons" do
      {:ok, pred_1h} = QualityPredictionEngine.get_prediction(:hour_1)
      {:ok, pred_7d} = QualityPredictionEngine.get_prediction(:day_7)

      # Get 95% confidence intervals
      interval_1h = Enum.find(pred_1h.confidence_intervals, &(&1.confidence == 0.95))
      interval_7d = Enum.find(pred_7d.confidence_intervals, &(&1.confidence == 0.95))

      width_1h = interval_1h.upper - interval_1h.lower
      width_7d = interval_7d.upper - interval_7d.lower

      # 7-day prediction should have wider confidence interval
      assert width_7d > width_1h
    end

    test "higher confidence has wider intervals" do
      {:ok, prediction} = QualityPredictionEngine.get_prediction(:hour_1)

      interval_90 = Enum.find(prediction.confidence_intervals, &(&1.confidence == 0.90))
      interval_99 = Enum.find(prediction.confidence_intervals, &(&1.confidence == 0.99))

      width_90 = interval_90.upper - interval_90.lower
      width_99 = interval_99.upper - interval_99.lower

      # 99% confidence should be wider than 90%
      assert width_99 > width_90
    end
  end

  describe "temporal data simulation" do
    test "multiple feature extractions update model" do
      # Simulate multiple feature extraction cycles
      for _ <- 1..5 do
        {:ok, _} = QualityPredictionEngine.extract_features_now()
        Process.sleep(50)
      end

      {:ok, status} = QualityPredictionEngine.get_status()
      # Feature cache stores by timestamp, so rapid extractions may deduplicate
      # Just verify at least one feature was stored
      assert status.feature_cache_size >= 1
    end

    test "multiple prediction cycles build history" do
      for _ <- 1..3 do
        {:ok, _} = QualityPredictionEngine.predict_now()
        Process.sleep(50)
      end

      {:ok, history} = QualityPredictionEngine.get_prediction_history(limit: 20)
      assert length(history) >= 12
    end
  end

  describe "recommendation generation" do
    test "emergency score generates emergency recommendations" do
      {:ok, result} = QualityPredictionEngine.simulate_score(70.0)

      types = Enum.map(result.recommendations, & &1.type)

      assert :emergency_intervention in types or :emergency_protocol in types
    end

    test "critical score generates escalation recommendations" do
      {:ok, result} = QualityPredictionEngine.simulate_score(82.0)

      types = Enum.map(result.recommendations, & &1.type)

      assert :proactive_healing in types or :escalation in types
    end

    test "recommendations are sorted by priority" do
      {:ok, result} = QualityPredictionEngine.simulate_score(75.0)

      if length(result.recommendations) > 1 do
        priorities = Enum.map(result.recommendations, & &1.priority)

        priority_values =
          Enum.map(priorities, fn
            :critical -> 0
            :high -> 1
            :medium -> 2
            :low -> 3
          end)

        # Should be sorted (non-decreasing)
        assert priority_values == Enum.sort(priority_values)
      end
    end
  end

  describe "trend detection" do
    test "trend is one of valid values" do
      {:ok, predictions} = QualityPredictionEngine.get_predictions()

      for prediction <- predictions do
        assert prediction.trend in [:improving, :stable, :degrading, :critical]
      end
    end
  end

  describe "error handling" do
    test "handles missing dependent services gracefully" do
      # The engine should handle missing services without crashing
      {:ok, features} = QualityPredictionEngine.get_current_features()

      # Should return default values when services are unavailable
      assert is_number(features.quality_score) or features.quality_score == 100.0
      assert is_float(features.integration_health) or is_nil(features.integration_health)
    end
  end

  describe "concurrency" do
    test "handles concurrent prediction requests" do
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            QualityPredictionEngine.get_predictions()
          end)
        end

      results = Task.await_many(tasks, @test_timeout)

      for {:ok, predictions} <- results do
        assert length(predictions) == 4
      end
    end

    test "handles concurrent feature extraction requests" do
      tasks =
        for _ <- 1..3 do
          Task.async(fn ->
            QualityPredictionEngine.extract_features_now()
          end)
        end

      results = Task.await_many(tasks, @test_timeout)

      for {:ok, features} <- results do
        assert %DateTime{} = features.timestamp
      end
    end
  end

  describe "integration features come from the registered mapper (#2029)" do
    # The engine used to call Process.whereis/1 on the Prismatic.Safety.* namespace
    # delegate, which is never a registered name, so integration_health was always an
    # invented 1.0 and coupling_score an invented 0.0, whether or not the mapper ran.

    test "with no mapper running both features are nil, not 1.0 and 0.0" do
      assert Process.whereis(@mapper) == nil, "precondition: no mapper may be running"

      assert {:ok, features} = QualityPredictionEngine.extract_features_now()
      assert features.integration_health == nil
      assert features.coupling_score == nil

      # The stored feature set is what predictions, the dashboard and GraphQL read.
      assert {:ok, current} = QualityPredictionEngine.get_current_features()
      assert current.integration_health == nil
      assert current.coupling_score == nil
    end

    test "with the mapper running the features are the mapper's own measurements" do
      dir = cyclic_apps_fixture!()
      start_supervised!({@mapper, apps_path: dir, scan_interval: :timer.hours(24)})

      # Preconditions: the fixture yields values the old code could never produce by
      # accident - not :healthy (old fallback 1.0) and coupling above 0.0.
      assert {:ok, %{overall_health: :warning}} = @mapper.generate_health_report()
      assert {:ok, %{metrics: %{average_coupling: coupling}}} = @mapper.get_integration_map()
      assert coupling > 0.0

      assert {:ok, features} = QualityPredictionEngine.extract_features_now()
      assert features.integration_health == 0.7
      assert features.coupling_score == coupling
    end

    test "a mapper whose scan read nothing yields nil, not a perfect score" do
      # An unreadable apps directory gives zero apps, no cycles and no coupling, which
      # the mapper's report calls :healthy with average_coupling 0.0.
      missing = Path.join(System.tmp_dir!(), "qpe_missing_apps_#{System.unique_integer()}")
      start_supervised!({@mapper, apps_path: missing, scan_interval: :timer.hours(24)})

      assert {:ok, %{overall_health: :healthy, complete_scan: false}} =
               @mapper.generate_health_report()

      assert {:ok, features} = QualityPredictionEngine.extract_features_now()
      assert features.integration_health == nil
      assert features.coupling_score == nil
    end

    test "mix quality.predict prints unmeasured features instead of crashing" do
      assert Process.whereis(@mapper) == nil, "precondition: no mapper may be running"
      assert {:ok, _features} = QualityPredictionEngine.extract_features_now()

      # The dashboard reads build_dashboard_metrics/1, not the feature set directly.
      dashboard = capture_io(fn -> Mix.Tasks.Quality.Predict.run(["--dashboard"]) end)
      assert dashboard =~ "Integration Health: unmeasured"

      extracted = capture_io(fn -> Mix.Tasks.Quality.Predict.run(["--extract"]) end)
      assert extracted =~ "Integration Health: unmeasured"
      assert extracted =~ "Coupling Score: unmeasured"
    end
  end

  # Two umbrella-style apps that depend on each other: the mapper reports the cycle
  # (overall_health :warning) and an average coupling of 1.0.
  defp cyclic_apps_fixture! do
    dir = Path.join(System.tmp_dir!(), "qpe_apps_#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf(dir) end)
    [alpha, beta] = @fixture_apps

    for {app, dep} <- [{alpha, beta}, {beta, alpha}] do
      app_dir = Path.join(dir, Atom.to_string(app))
      File.mkdir_p!(app_dir)

      File.write!(Path.join(app_dir, "mix.exs"), """
      defmodule Fixture.MixProject do
        def project, do: [deps: [{:#{dep}, in_umbrella: true}]]
      end
      """)
    end

    dir
  end
end
