defmodule PrismaticApi.Analytics.UsagePredictorTest do
  @moduledoc """
  Comprehensive tests for Usage Predictor.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Analytics.UsagePredictor

  setup do
    case GenServer.whereis(UsagePredictor) do
      nil -> start_supervised!(UsagePredictor)
      _pid -> :ok
    end

    :ok
  end

  describe "record_metric/1" do
    test "records a usage metric" do
      metric = %{
        timestamp: DateTime.utc_now(),
        requests_per_minute: 100.0,
        response_time_p50: 50.0,
        response_time_p95: 150.0,
        error_rate: 0.01,
        active_connections: 50
      }

      result = UsagePredictor.record_metric(metric)
      assert result == :ok
    end
  end

  describe "predict/0" do
    test "returns predictions list" do
      result = UsagePredictor.predict()
      assert is_list(result)
    end
  end

  describe "predict/1" do
    test "returns predictions for specified minutes" do
      result = UsagePredictor.predict(30)
      assert is_list(result)
    end
  end

  describe "predict_capacity/1" do
    test "returns capacity prediction for date" do
      future_date = Date.add(Date.utc_today(), 7)
      result = UsagePredictor.predict_capacity(future_date)
      assert is_map(result)
      assert Map.has_key?(result, :date)
      assert Map.has_key?(result, :confidence)
    end
  end

  describe "detect_anomalies/0" do
    test "returns list of anomalies" do
      result = UsagePredictor.detect_anomalies()
      assert is_list(result)
    end
  end

  describe "current_stats/0" do
    test "returns current statistics" do
      result = UsagePredictor.current_stats()
      assert is_map(result)
      assert Map.has_key?(result, :period_minutes)
    end
  end

  describe "analyze_trend/1" do
    test "returns trend analysis for metric" do
      result = UsagePredictor.analyze_trend(:requests_per_minute)
      assert is_map(result)
      assert Map.has_key?(result, :metric)
    end
  end

  describe "analyze_trend/2" do
    test "returns trend analysis with custom window" do
      result = UsagePredictor.analyze_trend(:response_time_p95, 120)
      assert is_map(result)
      assert result.window_minutes == 120
    end
  end

  describe "all_metrics/0" do
    test "returns all stored metrics" do
      result = UsagePredictor.all_metrics()
      assert is_list(result)
    end
  end

  describe "predicted_peak_time/0" do
    test "returns predicted peak time or nil" do
      result = UsagePredictor.predicted_peak_time()
      assert result == nil or is_struct(result, DateTime)
    end
  end
end
