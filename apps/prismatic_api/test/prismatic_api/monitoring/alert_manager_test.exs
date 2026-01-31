defmodule PrismaticApi.Monitoring.AlertManagerTest do
  @moduledoc """
  Comprehensive tests for Alert Manager.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Monitoring.AlertManager

  setup do
    case GenServer.whereis(AlertManager) do
      nil -> start_supervised!(AlertManager)
      _pid -> :ok
    end

    :ok
  end

  describe "start_link/1" do
    test "starts the GenServer" do
      assert GenServer.whereis(AlertManager) != nil
    end
  end

  describe "trigger_alert/3" do
    test "triggers an alert with minimal params" do
      result = AlertManager.trigger_alert(:warning, "Test alert")
      assert result == :ok
    end

    test "triggers an alert with metadata" do
      result = AlertManager.trigger_alert(:error, "Error occurred", %{module: "Test"})
      assert result == :ok
    end

    test "supports different severity levels" do
      for level <- [:info, :warning, :critical, :emergency] do
        result = AlertManager.trigger_alert(level, "Test")
        assert result == :ok
      end
    end
  end

  describe "active_alerts/0" do
    test "returns list of active alerts" do
      alerts = AlertManager.active_alerts()
      assert is_list(alerts)
    end
  end

  describe "alert_history/1" do
    test "returns alert history" do
      history = AlertManager.alert_history()
      assert is_list(history)
    end

    test "respects limit parameter" do
      history = AlertManager.alert_history(5)
      assert is_list(history)
      assert length(history) <= 5
    end
  end

  describe "get_rules/0" do
    test "returns list of rules" do
      rules = AlertManager.get_rules()
      assert is_list(rules)
    end
  end

  describe "add_rule/1" do
    test "adds a new rule" do
      rule = %{
        name: "test_rule",
        metric: :custom_metric,
        threshold: 100,
        severity: :warning,
        comparison: :gt,
        cooldown_seconds: 60,
        channels: [:log]
      }

      result = AlertManager.add_rule(rule)
      assert result == :ok
    end
  end

  describe "remove_rule/1" do
    test "removes a rule by name" do
      result = AlertManager.remove_rule("test_rule")
      assert result == :ok
    end
  end

  describe "acknowledge_alert/2" do
    test "returns error for non-existent alert" do
      result = AlertManager.acknowledge_alert("nonexistent", "user")
      assert result == {:error, :not_found}
    end
  end

  describe "resolve_alert/2" do
    test "returns error for non-existent alert" do
      result = AlertManager.resolve_alert("nonexistent", "user")
      assert result == {:error, :not_found}
    end
  end

  describe "stats/0" do
    test "returns alert statistics" do
      stats = AlertManager.stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :total_triggered)
      assert Map.has_key?(stats, :active_count)
    end
  end
end
