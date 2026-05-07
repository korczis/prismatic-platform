defmodule PrismaticWeb.Alerts.EngineTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Alerts.Alert
  alias PrismaticWeb.Alerts.Engine
  alias PrismaticWeb.Alerts.Rule

  setup do
    # Start a test alert engine process
    {:ok, pid} = GenServer.start_link(Engine, [])
    %{engine: pid}
  end

  describe "alert rule management" do
    test "creates alert rule successfully", %{engine: engine} do
      rule_params = %{
        name: "Test High Latency",
        description: "Test alert for high latency",
        metric_name: "average_latency",
        threshold: 1000,
        operator: :gt,
        severity: :warning,
        enabled: true
      }

      assert {:ok, rule} = GenServer.call(engine, {:create_alert_rule, rule_params}, 5_000)
      assert rule.name == "Test High Latency"
      assert rule.threshold == 1000
      assert rule.operator == :gt
      assert rule.enabled == true
    end

    test "validates alert rule parameters", %{engine: engine} do
      invalid_params = %{
        # Invalid: empty name
        name: "",
        metric_name: "test_metric",
        # Invalid: not a number
        threshold: "not_a_number",
        # Invalid: not a valid operator
        operator: :invalid_operator
      }

      assert {:error, _reason} = GenServer.call(engine, {:create_alert_rule, invalid_params}, 5_000)
    end

    test "updates existing alert rule", %{engine: engine} do
      # Create initial rule
      rule_params = %{
        name: "Test Rule",
        metric_name: "test_metric",
        threshold: 100,
        operator: :gt,
        severity: :warning
      }

      {:ok, rule} = GenServer.call(engine, {:create_alert_rule, rule_params}, 5_000)

      # Update the rule
      update_params = %{
        threshold: 200,
        severity: :critical
      }

      assert {:ok, updated_rule} = GenServer.call(engine, {:update_alert_rule, rule.id, update_params}, 5_000)
      assert updated_rule.threshold == 200
      assert updated_rule.severity == :critical
      # Unchanged
      assert updated_rule.name == "Test Rule"
    end

    test "deletes alert rule", %{engine: engine} do
      # Create rule
      rule_params = %{
        name: "Test Rule",
        metric_name: "test_metric",
        threshold: 100,
        operator: :gt
      }

      {:ok, rule} = GenServer.call(engine, {:create_alert_rule, rule_params}, 5_000)

      # Delete rule
      assert {:ok, deleted_rule} = GenServer.call(engine, {:delete_alert_rule, rule.id}, 5_000)
      assert deleted_rule.id == rule.id

      # Verify it's gone
      assert {:error, :not_found} = GenServer.call(engine, {:delete_alert_rule, rule.id}, 5_000)
    end

    test "lists alert rules", %{engine: engine} do
      # Create multiple rules
      rule1_params = %{name: "Rule 1", metric_name: "metric1", threshold: 100, operator: :gt}
      rule2_params = %{name: "Rule 2", metric_name: "metric2", threshold: 200, operator: :lt}

      {:ok, _rule1} = GenServer.call(engine, {:create_alert_rule, rule1_params}, 5_000)
      {:ok, _rule2} = GenServer.call(engine, {:create_alert_rule, rule2_params}, 5_000)

      rules = GenServer.call(engine, :list_alert_rules, 5_000)
      assert length(rules) >= 2
      assert Enum.any?(rules, &(&1.name == "Rule 1"))
      assert Enum.any?(rules, &(&1.name == "Rule 2"))
    end
  end

  describe "alert management" do
    test "acknowledges active alert", %{engine: engine} do
      # Create a rule and trigger an alert
      rule_params = %{
        name: "Test Rule",
        metric_name: "test_metric",
        threshold: 100,
        operator: :gt
      }

      {:ok, rule} = GenServer.call(engine, {:create_alert_rule, rule_params}, 5_000)

      # Manually trigger alert for testing
      GenServer.cast(engine, {:trigger_test_alert, rule.id, 150})

      :timer.sleep(10)

      # Get active alerts
      alerts = GenServer.call(engine, :list_active_alerts, 5_000)
      assert alerts != []

      alert = hd(alerts)
      user_id = "test_user"

      # Acknowledge the alert
      assert {:ok, ack_alert} = GenServer.call(engine, {:acknowledge_alert, alert.id, user_id}, 5_000)
      assert ack_alert.status == :acknowledged
      assert ack_alert.acknowledged_by == user_id
      assert ack_alert.acknowledged_at
    end

    test "resolves active alert", %{engine: engine} do
      # Create a rule and trigger an alert
      rule_params = %{
        name: "Test Rule",
        metric_name: "test_metric",
        threshold: 100,
        operator: :gt
      }

      {:ok, rule} = GenServer.call(engine, {:create_alert_rule, rule_params}, 5_000)

      # Manually trigger alert for testing
      GenServer.cast(engine, {:trigger_test_alert, rule.id, 150})

      :timer.sleep(10)

      # Get active alerts
      alerts = GenServer.call(engine, :list_active_alerts, 5_000)
      alert = hd(alerts)

      user_id = "test_user"
      resolution_note = "Issue resolved by restarting service"

      # Resolve the alert
      assert {:ok, resolved_alert} = GenServer.call(engine, {:resolve_alert, alert.id, user_id, resolution_note}, 5_000)
      assert resolved_alert.status == :resolved
      assert resolved_alert.resolved_by == user_id
      assert resolved_alert.resolution_note == resolution_note
      assert resolved_alert.resolved_at

      # Verify it's no longer in active alerts
      updated_alerts = GenServer.call(engine, :list_active_alerts, 5_000)
      refute Enum.any?(updated_alerts, &(&1.id == alert.id))
    end

    test "handles non-existent alert operations", %{engine: engine} do
      non_existent_id = "non_existent_alert"
      user_id = "test_user"

      assert {:error, :not_found} = GenServer.call(engine, {:acknowledge_alert, non_existent_id, user_id}, 5_000)
      assert {:error, :not_found} = GenServer.call(engine, {:resolve_alert, non_existent_id, user_id, nil}, 5_000)
    end
  end

  describe "threshold monitoring" do
    test "triggers alert when threshold is violated", %{engine: engine} do
      # Create a rule
      rule_params = %{
        name: "High Latency Alert",
        metric_name: "average_latency",
        threshold: 500,
        operator: :gt,
        severity: :warning
      }

      {:ok, rule} = GenServer.call(engine, {:create_alert_rule, rule_params}, 5_000)

      # Simulate threshold violation
      send(engine, {:threshold_violation, "average_latency", 500, 750, %{source: "test"}})

      :timer.sleep(10)

      alerts = GenServer.call(engine, :list_active_alerts, 5_000)
      assert alerts != []

      alert = Enum.find(alerts, &(&1.rule_id == rule.id))
      assert alert
      assert alert.actual_value == 750
      assert alert.severity == :warning
    end

    test "does not trigger alert when threshold is not violated", %{engine: engine} do
      # Create a rule
      rule_params = %{
        name: "High Latency Alert",
        metric_name: "average_latency",
        threshold: 500,
        operator: :gt
      }

      {:ok, rule} = GenServer.call(engine, {:create_alert_rule, rule_params}, 5_000)

      initial_alerts = GenServer.call(engine, :list_active_alerts, 5_000)
      initial_count = length(initial_alerts)

      # Simulate value below threshold
      send(engine, {:threshold_violation, "average_latency", 500, 300, %{source: "test"}})

      :timer.sleep(10)

      alerts = GenServer.call(engine, :list_active_alerts, 5_000)
      # Should not have triggered new alert
      assert length(alerts) == initial_count
    end

    test "respects disabled alert rules", %{engine: engine} do
      # Create disabled rule
      rule_params = %{
        name: "Disabled Rule",
        metric_name: "test_metric",
        threshold: 100,
        operator: :gt,
        enabled: false
      }

      {:ok, rule} = GenServer.call(engine, {:create_alert_rule, rule_params}, 5_000)

      initial_alerts = GenServer.call(engine, :list_active_alerts, 5_000)
      initial_count = length(initial_alerts)

      # Simulate threshold violation
      send(engine, {:threshold_violation, "test_metric", 100, 150, %{source: "test"}})

      :timer.sleep(10)

      alerts = GenServer.call(engine, :list_active_alerts, 5_000)
      # Should not have triggered alert because rule is disabled
      assert length(alerts) == initial_count
    end
  end

  describe "rate limiting" do
    test "prevents alert spam with rate limiting", %{engine: engine} do
      # Create a rule
      rule_params = %{
        name: "Test Rule",
        metric_name: "test_metric",
        threshold: 100,
        operator: :gt
      }

      {:ok, rule} = GenServer.call(engine, {:create_alert_rule, rule_params}, 5_000)

      # Trigger multiple alerts rapidly
      Enum.each(1..15, fn i ->
        GenServer.cast(engine, {:trigger_test_alert, rule.id, 100 + i})
      end)

      :timer.sleep(50)

      alerts = GenServer.call(engine, :list_active_alerts, 5_000)
      # Should be rate limited to max 10 alerts per window
      assert length(alerts) <= 10
    end
  end
end
