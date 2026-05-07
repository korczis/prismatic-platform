defmodule Prismatic.QualityPredictorTest do
  use ExUnit.Case, async: true
  alias Prismatic.QualityPredictor

  setup do
    {:ok, pid} = QualityPredictor.start_link()
    %{predictor: pid}
  end

  test "provides sub-10ms quality predictions", %{predictor: _pid} do
    start_time = System.monotonic_time(:microsecond)
    predictions = QualityPredictor.get_quality_predictions()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Quality predictions took #{response_time}ms, exceeding 10ms requirement"
    assert is_list(predictions)
    assert length(predictions) == 3  # short, medium, long term

    # Verify prediction structure
    prediction = List.first(predictions)
    assert Map.has_key?(prediction, :horizon)
    assert Map.has_key?(prediction, :predicted_score)
    assert Map.has_key?(prediction, :confidence)
    assert Map.has_key?(prediction, :risk_factors)
  end

  test "generates trend analysis with confidence intervals", %{predictor: _pid} do
    start_time = System.monotonic_time(:microsecond)
    analysis = QualityPredictor.get_trend_analysis()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Trend analysis took #{response_time}ms"
    assert is_map(analysis)
    assert Map.has_key?(analysis, :trend)
    assert Map.has_key?(analysis, :confidence)
    assert Map.has_key?(analysis, :direction)
  end

  test "provides specific time predictions", %{predictor: _pid} do
    future_timestamp = System.monotonic_time(:millisecond) + 10 * 60 * 1000  # 10 minutes

    prediction = QualityPredictor.predict_quality_at(future_timestamp)

    assert is_map(prediction)
    assert Map.has_key?(prediction, :predicted_score)
    assert Map.has_key?(prediction, :confidence)
    assert prediction.predicted_score >= 0
    assert prediction.predicted_score <= 100
  end

  test "generates healing recommendations", %{predictor: _pid} do
    start_time = System.monotonic_time(:microsecond)
    recommendations = QualityPredictor.get_healing_recommendations()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Healing recommendations took #{response_time}ms"
    assert is_list(recommendations)

    # If recommendations exist, verify structure
    if not Enum.empty?(recommendations) do
      rec = List.first(recommendations)
      assert Map.has_key?(rec, :type)
      assert Map.has_key?(rec, :urgency)
      assert Map.has_key?(rec, :healing_actions)
    end
  end

  test "records quality measurements for learning", %{predictor: _pid} do
    measurement = %{
      base_score: 95,
      compilation_warnings: 0,
      composite_score: 95
    }

    QualityPredictor.record_quality_measurement(measurement)
    Process.sleep(10)

    # Measurement recording is async, verify it doesn't crash
    assert true
  end
end
