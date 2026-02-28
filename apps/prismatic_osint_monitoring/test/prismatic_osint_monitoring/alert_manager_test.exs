defmodule PrismaticOsintMonitoring.AlertManagerTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintMonitoring.AlertManager

  setup do
    # Save original config for restoration
    original_api_key = Application.get_env(:prismatic_osint_monitoring, :pagerduty_api_key)

    original_integration_key =
      Application.get_env(:prismatic_osint_monitoring, :pagerduty_integration_key)

    original_cooldown = Application.get_env(:prismatic_osint_monitoring, :alert_cooldown_seconds)

    # Start with no PagerDuty credentials to test logging mode
    Application.put_env(:prismatic_osint_monitoring, :pagerduty_api_key, nil)
    Application.put_env(:prismatic_osint_monitoring, :pagerduty_integration_key, nil)
    Application.put_env(:prismatic_osint_monitoring, :alert_cooldown_seconds, 1)

    {:ok, pid} = start_supervised(AlertManager)

    on_exit(fn ->
      # Restore original config to avoid leaking into other tests
      if original_api_key do
        Application.put_env(:prismatic_osint_monitoring, :pagerduty_api_key, original_api_key)
      else
        Application.delete_env(:prismatic_osint_monitoring, :pagerduty_api_key)
      end

      if original_integration_key do
        Application.put_env(
          :prismatic_osint_monitoring,
          :pagerduty_integration_key,
          original_integration_key
        )
      else
        Application.delete_env(:prismatic_osint_monitoring, :pagerduty_integration_key)
      end

      if original_cooldown do
        Application.put_env(
          :prismatic_osint_monitoring,
          :alert_cooldown_seconds,
          original_cooldown
        )
      else
        Application.delete_env(:prismatic_osint_monitoring, :alert_cooldown_seconds)
      end
    end)

    {:ok, manager: pid}
  end

  describe "send_alert/3" do
    test "sends critical alert" do
      assert :ok = AlertManager.send_alert(:critical, "Test critical alert", %{test: true})
    end

    test "sends error alert" do
      assert :ok = AlertManager.send_alert(:error, "Test error alert", %{test: true})
    end

    test "sends warning alert" do
      assert :ok = AlertManager.send_alert(:warning, "Test warning alert", %{test: true})
    end

    test "sends info alert" do
      assert :ok = AlertManager.send_alert(:info, "Test info alert", %{test: true})
    end

    test "returns logged status when PagerDuty not configured" do
      assert {:ok, :logged} = AlertManager.send_alert(:info, "Test", %{})
    end

    test "suppresses duplicate alerts within cooldown period" do
      AlertManager.send_alert(:warning, "Duplicate alert", %{})

      # Second alert immediately - should be suppressed
      assert {:ok, :suppressed} = AlertManager.send_alert(:warning, "Duplicate alert", %{})
    end

    test "allows alerts after cooldown period" do
      AlertManager.send_alert(:warning, "Test alert", %{})

      # Wait for cooldown (1 second in test)
      Process.sleep(1100)

      # Should allow second alert
      assert {:ok, :logged} = AlertManager.send_alert(:warning, "Test alert", %{})
    end

    test "different alerts are not suppressed" do
      assert {:ok, :logged} = AlertManager.send_alert(:warning, "Alert 1", %{})
      assert {:ok, :logged} = AlertManager.send_alert(:warning, "Alert 2", %{})
    end
  end
end
