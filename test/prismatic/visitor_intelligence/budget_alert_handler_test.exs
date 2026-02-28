defmodule PrismaticVisitorIntelligence.BudgetAlertHandlerTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias PrismaticVisitorIntelligence.BudgetAlertHandler

  describe "handle_budget_alert/2" do
    test "handles daily threshold alerts" do
      alert_data = %{
        provider: :ip_api,
        threshold: 0.50,
        current_percentage: 0.60,
        timestamp: DateTime.utc_now()
      }

      log = capture_log(fn ->
        BudgetAlertHandler.handle_budget_alert(:daily_threshold, alert_data)
      end)

      assert log =~ "Budget Alert"
      assert log =~ "Daily Budget Alert"
    end

    test "handles monthly threshold alerts" do
      alert_data = %{
        provider: :ip_api,
        threshold: 0.75,
        current_percentage: 0.80,
        timestamp: DateTime.utc_now()
      }

      log = capture_log(fn ->
        BudgetAlertHandler.handle_budget_alert(:monthly_threshold, alert_data)
      end)

      assert log =~ "Budget Alert"
      assert log =~ "Monthly Budget Alert"
    end

    test "handles unknown alert types gracefully" do
      alert_data = %{
        provider: :unknown,
        timestamp: DateTime.utc_now()
      }

      log = capture_log(fn ->
        BudgetAlertHandler.handle_budget_alert(:unknown_type, alert_data)
      end)

      assert log =~ "Unknown budget alert type"
    end

    test "triggers emergency throttling at critical threshold" do
      alert_data = %{
        provider: :ip_api,
        threshold: 0.90,
        current_percentage: 0.95,
        timestamp: DateTime.utc_now()
      }

      log = capture_log(fn ->
        BudgetAlertHandler.handle_budget_alert(:daily_threshold, alert_data)
      end)

      # Should trigger emergency throttling at >= 90%
      assert log =~ "EMERGENCY THROTTLING" or log =~ "Circuit breaker"
    end
  end

  describe "get_budget_summary/0" do
    test "returns error when CostTracker not running" do
      # CostTracker not started, should handle gracefully
      result = BudgetAlertHandler.get_budget_summary()
      assert {:error, _reason} = result
    end
  end

  describe "get_cost_analytics/1" do
    test "returns error when CostTracker not running" do
      result = BudgetAlertHandler.get_cost_analytics(:today)
      assert {:error, _reason} = result
    end
  end
end
