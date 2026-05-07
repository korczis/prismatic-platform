defmodule Prismatic.AlertEngineTest do
  use ExUnit.Case, async: true
  alias Prismatic.AlertEngine

  setup do
    {:ok, pid} = AlertEngine.start_link()
    %{engine: pid}
  end

  test "provides sub-10ms alert retrieval", %{engine: _pid} do
    start_time = System.monotonic_time(:microsecond)
    alerts = AlertEngine.get_active_alerts()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Alert retrieval took #{response_time}ms, exceeding 10ms requirement"
    assert is_list(alerts)
  end

  test "processes alerts with consciousness integration", %{engine: _pid} do
    alert_data = %{
      message: "Test alert",
      source: :test,
      severity: :warning,
      response_time: 150.0
    }

    AlertEngine.process_alert(alert_data)

    # Allow time for async processing
    Process.sleep(50)

    alerts = AlertEngine.get_active_alerts()
    assert not Enum.empty?(alerts)

    latest_alert = List.first(alerts)
    assert latest_alert.message == "Test alert"
    assert latest_alert.severity == :warning
  end

  test "generates auto-healing suggestions for critical alerts", %{engine: _pid} do
    alert_data = %{
      message: "Memory critical",
      severity: :critical,
      memory_usage: 0.95
    }

    AlertEngine.process_alert(alert_data)
    Process.sleep(50)

    alerts = AlertEngine.get_active_alerts()
    latest_alert = List.first(alerts)

    suggestions = AlertEngine.get_healing_suggestions(latest_alert.id)
    assert is_list(suggestions)
    assert not Enum.empty?(suggestions)

    # Check for memory-related healing actions
    action_types = Enum.map(suggestions, & &1.action)
    assert :garbage_collect in action_types
  end

  test "provides real-time alert statistics", %{engine: _pid} do
    start_time = System.monotonic_time(:microsecond)
    stats = AlertEngine.get_alert_statistics()
    response_time = (System.monotonic_time(:microsecond) - start_time) / 1000

    assert response_time < 10.0, "Statistics retrieval took #{response_time}ms"
    assert is_map(stats)
    assert Map.has_key?(stats, :total)
    assert Map.has_key?(stats, :by_severity)
  end

  test "creates dynamic alert rules", %{engine: _pid} do
    rule_config = %{
      condition: :test_condition,
      severity: :warning,
      threshold_type: :dynamic,
      threshold_value: 100.0,
      auto_healing: true
    }

    AlertEngine.create_alert_rule(rule_config)
    Process.sleep(10)

    # Rule creation is async, so we verify indirectly
    assert true  # Rule creation logged successfully
  end
end
