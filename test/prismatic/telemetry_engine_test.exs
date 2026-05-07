defmodule Prismatic.TelemetryEngineTest do
  use ExUnit.Case, async: true
  alias Prismatic.TelemetryEngine

  setup do
    {:ok, pid} = TelemetryEngine.start_link()
    %{engine: pid}
  end

  test "provides sub-10ms health status response", %{engine: _pid} do
    start_time = System.monotonic_time(:microsecond)
    health = TelemetryEngine.get_health_status()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Health status response took #{response_time}ms, exceeding 10ms requirement"
    assert is_map(health)
    assert Map.has_key?(health, :status)
    assert Map.has_key?(health, :last_check)
  end

  test "records events for consciousness integration", %{engine: _pid} do
    TelemetryEngine.record_event(:test_event, %{data: "test"})

    # Allow time for async processing
    Process.sleep(10)

    health = TelemetryEngine.get_health_status()
    assert health.status in [:healthy, :warning, :degraded, :initializing]
  end

  test "provides performance metrics with trend analysis", %{engine: _pid} do
    start_time = System.monotonic_time(:microsecond)
    metrics = TelemetryEngine.get_performance_metrics()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Performance metrics response took #{response_time}ms"
    assert is_map(metrics)
    assert Map.has_key?(metrics, :avg_response_ms)
    assert Map.has_key?(metrics, :last_updated)
  end

  test "generates quality forecast predictions", %{engine: _pid} do
    start_time = System.monotonic_time(:microsecond)
    forecast = TelemetryEngine.get_quality_forecast()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Quality forecast response took #{response_time}ms"
    assert is_map(forecast)
    assert Map.has_key?(forecast, :prediction)
    assert Map.has_key?(forecast, :confidence)
  end
end
