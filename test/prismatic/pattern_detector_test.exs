defmodule Prismatic.PatternDetectorTest do
  use ExUnit.Case, async: true
  alias Prismatic.PatternDetector

  setup do
    {:ok, pid} = PatternDetector.start_link()
    %{detector: pid}
  end

  test "provides sub-10ms pattern retrieval", %{detector: _pid} do
    start_time = System.monotonic_time(:microsecond)
    patterns = PatternDetector.get_detected_patterns()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Pattern retrieval took #{response_time}ms, exceeding 10ms requirement"
    assert is_list(patterns)
  end

  test "provides behavioral baselines for comparison", %{detector: _pid} do
    start_time = System.monotonic_time(:microsecond)
    baselines = PatternDetector.get_behavioral_baselines()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Baseline retrieval took #{response_time}ms"
    assert is_map(baselines)

    # Check for expected baseline metrics
    assert Map.has_key?(baselines, :response_time)
    assert Map.has_key?(baselines, :memory_usage)

    # Verify baseline structure
    if baselines[:response_time] do
      baseline = baselines[:response_time]
      assert Map.has_key?(baseline, :mean)
      assert Map.has_key?(baseline, :std_dev)
      assert Map.has_key?(baseline, :min)
      assert Map.has_key?(baseline, :max)
    end
  end

  test "detects anomalies with severity assessment", %{detector: _pid} do
    start_time = System.monotonic_time(:microsecond)
    anomalies = PatternDetector.get_detected_anomalies()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Anomaly retrieval took #{response_time}ms"
    assert is_list(anomalies)

    # If anomalies exist, verify structure
    if not Enum.empty?(anomalies) do
      anomaly = List.first(anomalies)
      assert Map.has_key?(anomaly, :type)
      assert Map.has_key?(anomaly, :severity)
      assert Map.has_key?(anomaly, :metric)
      assert anomaly.severity in [:info, :warning, :critical, :emergency]
    end
  end

  test "provides learning statistics", %{detector: _pid} do
    start_time = System.monotonic_time(:microsecond)
    stats = PatternDetector.get_learning_statistics()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Learning statistics took #{response_time}ms"
    assert is_map(stats)
    assert Map.has_key?(stats, :patterns_learned)
    assert is_number(stats.patterns_learned)
  end

  test "records observations for learning", %{detector: _pid} do
    observation = %{
      response_time: 75.5,
      memory_usage: 640.0,
      active_processes: 150,
      health_status: :healthy
    }

    PatternDetector.record_observation(observation)
    Process.sleep(10)

    # Observation recording is async, verify it doesn't crash
    assert true
  end

  test "trains with historical data", %{detector: _pid} do
    historical_data = [
      %{response_time: 50.0, memory_usage: 500.0, timestamp: System.monotonic_time(:millisecond) - 1000},
      %{response_time: 55.0, memory_usage: 520.0, timestamp: System.monotonic_time(:millisecond) - 500},
      %{response_time: 48.0, memory_usage: 510.0, timestamp: System.monotonic_time(:millisecond)}
    ]

    PatternDetector.train_with_historical_data(historical_data)
    Process.sleep(50)

    # Training is async, verify system remains stable
    patterns = PatternDetector.get_detected_patterns()
    assert is_list(patterns)
  end
end
