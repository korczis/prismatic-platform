defmodule AppAiDrift.Alerting.AlertManagerTest do
  use AppAiDrift.DataCase
  alias AppAiDrift.Alerting.AlertManager

  describe "create_alert/1" do
    test "creates alert with valid params" do
      params = %{
        "system_id" => "test-system",
        "tenant_id" => "test-tenant",
        "alert_type" => "drift_detected",
        "severity" => "high",
        "name" => "Test Alert",
        "description" => "Test alert description",
        "webhook_url" => "https://example.com/webhook",
        "threshold" => %{"confidence" => 0.9}
      }

      assert {:ok, alert} = AlertManager.create_alert(params)
      assert alert.system_id == "test-system"
      assert alert.tenant_id == "test-tenant"
      assert alert.alert_type == "drift_detected"
      assert alert.severity == "high"
      assert alert.name == "Test Alert"
      assert alert.enabled == true
      assert alert.status == "active"
    end

    test "fails with missing required fields" do
      params = %{
        "system_id" => "test-system",
        "alert_type" => "drift_detected"
        # Missing tenant_id and severity
      }

      assert {:error, :missing_required_fields} = AlertManager.create_alert(params)
    end

    test "sets default threshold based on alert type" do
      params = %{
        "system_id" => "test-system",
        "tenant_id" => "test-tenant",
        "alert_type" => "anomaly_detected",
        "severity" => "medium"
      }

      assert {:ok, alert} = AlertManager.create_alert(params)
      assert alert.threshold == %{"score" => 0.7}
    end

    test "validates webhook URL format" do
      params = %{
        "system_id" => "test-system",
        "tenant_id" => "test-tenant",
        "alert_type" => "drift_detected",
        "severity" => "low",
        "webhook_url" => "not-a-url"
      }

      # The validation happens during create_alert
      assert {:error, %Ecto.Changeset{} = changeset} = AlertManager.create_alert(params)
      assert changeset.errors[:webhook_url] != nil
    end
  end

  describe "list_alerts/1" do
    setup do
      # Create test alerts
      alerts =
        for i <- 1..3 do
          {:ok, alert} =
            AlertManager.create_alert(%{
              "system_id" => "system-#{i}",
              "tenant_id" => "tenant-1",
              "alert_type" => "drift_detected",
              "severity" => Enum.at(["low", "medium", "high"], i - 1),
              "name" => "Alert #{i}"
            })

          alert
        end

      {:ok, %{alerts: alerts}}
    end

    test "lists all alerts without filters", %{alerts: _alerts} do
      assert {:ok, alerts} = AlertManager.list_alerts()
      assert length(alerts) >= 3
    end

    test "filters by tenant_id", %{alerts: _alerts} do
      assert {:ok, alerts} = AlertManager.list_alerts(%{tenant_id: "tenant-1"})
      assert Enum.all?(alerts, &(&1.tenant_id == "tenant-1"))
    end

    test "filters by severity", %{alerts: _alerts} do
      assert {:ok, alerts} = AlertManager.list_alerts(%{severity: "high"})
      assert Enum.all?(alerts, &(&1.severity == "high"))
    end

    test "filters by multiple criteria", %{alerts: _alerts} do
      assert {:ok, alerts} =
               AlertManager.list_alerts(%{
                 tenant_id: "tenant-1",
                 severity: "medium"
               })

      assert Enum.all?(alerts, fn alert ->
               alert.tenant_id == "tenant-1" && alert.severity == "medium"
             end)
    end
  end

  describe "get_alert/2" do
    setup do
      {:ok, alert} =
        AlertManager.create_alert(%{
          "system_id" => "test-system",
          "tenant_id" => "test-tenant",
          "alert_type" => "drift_detected",
          "severity" => "high",
          "name" => "Test Alert"
        })

      {:ok, %{alert: alert}}
    end

    test "retrieves existing alert", %{alert: created_alert} do
      assert {:ok, alert} = AlertManager.get_alert(created_alert.id, created_alert.tenant_id)
      assert alert.id == created_alert.id
      assert alert.name == "Test Alert"
    end

    test "returns error for non-existent alert" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = AlertManager.get_alert(fake_id, "test-tenant")
    end

    test "enforces tenant isolation" do
      {:ok, alert} =
        AlertManager.create_alert(%{
          "system_id" => "test-system",
          "tenant_id" => "tenant-a",
          "alert_type" => "drift_detected",
          "severity" => "high"
        })

      # Try to access with different tenant
      assert {:error, :not_found} = AlertManager.get_alert(alert.id, "tenant-b")
    end
  end

  describe "update_alert/3" do
    setup do
      {:ok, alert} =
        AlertManager.create_alert(%{
          "system_id" => "test-system",
          "tenant_id" => "test-tenant",
          "alert_type" => "drift_detected",
          "severity" => "high",
          "name" => "Original Name",
          "status" => "active"
        })

      {:ok, %{alert: alert}}
    end

    test "updates alert status", %{alert: alert} do
      assert {:ok, updated} =
               AlertManager.update_alert(alert.id, alert.tenant_id, %{
                 "status" => "acknowledged"
               })

      assert updated.status == "acknowledged"
      # Unchanged
      assert updated.name == "Original Name"
    end

    test "updates multiple fields", %{alert: alert} do
      updates = %{
        "name" => "Updated Name",
        "severity" => "critical",
        "enabled" => false
      }

      assert {:ok, updated} = AlertManager.update_alert(alert.id, alert.tenant_id, updates)
      assert updated.name == "Updated Name"
      assert updated.severity == "critical"
      assert updated.enabled == false
    end

    test "ignores non-allowed fields", %{alert: alert} do
      updates = %{
        "id" => "different-id",
        "tenant_id" => "different-tenant",
        "name" => "Valid Update"
      }

      assert {:ok, updated} = AlertManager.update_alert(alert.id, alert.tenant_id, updates)
      # Unchanged
      assert updated.id == alert.id
      # Unchanged
      assert updated.tenant_id == alert.tenant_id
      # Changed
      assert updated.name == "Valid Update"
    end

    test "returns error for non-existent alert" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = AlertManager.update_alert(fake_id, "test-tenant", %{})
    end
  end

  describe "delete_alert/2" do
    setup do
      {:ok, alert} =
        AlertManager.create_alert(%{
          "system_id" => "test-system",
          "tenant_id" => "test-tenant",
          "alert_type" => "drift_detected",
          "severity" => "high"
        })

      {:ok, %{alert: alert}}
    end

    test "deletes existing alert", %{alert: alert} do
      assert :ok = AlertManager.delete_alert(alert.id, alert.tenant_id)
      assert {:error, :not_found} = AlertManager.get_alert(alert.id, alert.tenant_id)
    end

    test "returns error for non-existent alert" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = AlertManager.delete_alert(fake_id, "test-tenant")
    end
  end

  describe "trigger_alert/2" do
    setup do
      {:ok, alert} =
        AlertManager.create_alert(%{
          "system_id" => "test-system",
          "tenant_id" => "test-tenant",
          "alert_type" => "drift_detected",
          "severity" => "high",
          "threshold" => %{"confidence" => 0.8},
          "webhook_url" => "https://example.com/webhook"
        })

      {:ok, %{alert: alert}}
    end

    test "triggers alert when threshold is met", %{alert: alert} do
      detection_data = %{
        tenant_id: alert.tenant_id,
        confidence: 0.95,
        drift_type: "distribution_shift"
      }

      assert {:ok, notification} = AlertManager.trigger_alert(alert.id, detection_data)
      assert notification.notifications_sent != []
    end

    test "skips alert when threshold is not met", %{alert: alert} do
      detection_data = %{
        tenant_id: alert.tenant_id,
        # Below threshold
        confidence: 0.5,
        drift_type: "minor_shift"
      }

      assert {:ok, result} = AlertManager.trigger_alert(alert.id, detection_data)
      assert result.skipped == true
      assert result.reason == "threshold_not_met"
    end
  end

  describe "check_alerts/3" do
    setup do
      tenant_id = "test-tenant"
      system_id = "test-system"

      # Create multiple alerts with different thresholds
      alerts =
        for i <- 1..3 do
          {:ok, alert} =
            AlertManager.create_alert(%{
              "system_id" => system_id,
              "tenant_id" => tenant_id,
              "alert_type" => "drift_detected",
              "severity" => "high",
              "name" => "Alert #{i}",
              "threshold" => %{"confidence" => 0.6 + i * 0.1}
            })

          alert
        end

      {:ok, %{alerts: alerts, system_id: system_id, tenant_id: tenant_id}}
    end

    test "checks multiple alerts against detection results", %{
      system_id: system_id,
      tenant_id: tenant_id
    } do
      detection_results = %{
        tenant_id: tenant_id,
        # Will trigger alerts with threshold <= 0.75
        confidence: 0.75
      }

      assert {:ok, results} = AlertManager.check_alerts(system_id, tenant_id, detection_results)
      assert is_list(results)

      triggered_count = Enum.count(results, & &1.triggered)
      assert triggered_count >= 1
    end
  end
end
