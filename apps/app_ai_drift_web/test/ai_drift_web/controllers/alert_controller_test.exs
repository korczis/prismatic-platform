defmodule AppAiDriftWeb.AlertControllerTest do
  use AppAiDriftWeb.ConnCase
  alias AppAiDrift.Alerting.AlertManager

  setup %{conn: conn} do
    {:ok, conn: put_req_header(conn, "x-api-key", "test-key")}
  end

  describe "POST /api/v1/alerts" do
    test "creates alert with valid params", %{conn: conn} do
      alert_params = %{
        system_id: "test-system",
        tenant_id: "test-tenant",
        alert_type: "drift_detected",
        severity: "high",
        name: "Test Alert",
        description: "Alert for testing",
        threshold: %{confidence: 0.9},
        webhook_url: "https://example.com/webhook"
      }

      conn = post(conn, "/api/v1/alerts", alert_params)

      assert response = json_response(conn, 200)
      assert response["message"] == "Alert configured successfully"
      assert alert = response["alert"]
      assert alert["system_id"] == "test-system"
      assert alert["tenant_id"] == "test-tenant"
      assert alert["alert_type"] == "drift_detected"
      assert alert["severity"] == "high"
      assert alert["name"] == "Test Alert"
      assert alert["status"] == "active"
      assert alert["enabled"] == true
      assert is_binary(alert["id"])
    end

    test "returns error for invalid params", %{conn: conn} do
      # Missing required fields
      alert_params = %{
        system_id: "test-system"
      }

      conn = post(conn, "/api/v1/alerts", alert_params)

      assert response = json_response(conn, 422)
      assert response["error"]["code"] == "alert_creation_failed"
    end

    test "validates alert type", %{conn: conn} do
      alert_params = %{
        system_id: "test-system",
        tenant_id: "test-tenant",
        alert_type: "invalid_type",
        severity: "high",
        name: "Test Alert"
      }

      conn = post(conn, "/api/v1/alerts", alert_params)

      assert response = json_response(conn, 422)
      assert response["error"]["code"] == "validation_error"
    end
  end

  describe "GET /api/v1/alerts" do
    setup do
      # Create test alerts
      for i <- 1..3 do
        AlertManager.create_alert(%{
          "system_id" => "system-#{i}",
          "tenant_id" => "test-tenant",
          "alert_type" => "drift_detected",
          "severity" => Enum.at(["low", "medium", "high"], i - 1),
          "name" => "Alert #{i}"
        })
      end

      :ok
    end

    test "lists all alerts", %{conn: conn} do
      conn = get(conn, "/api/v1/alerts")

      assert response = json_response(conn, 200)
      assert is_list(response["alerts"])
      assert length(response["alerts"]) >= 3
    end

    test "filters alerts by system_id", %{conn: conn} do
      conn = get(conn, "/api/v1/alerts", %{system_id: "system-1"})

      assert response = json_response(conn, 200)
      assert alerts = response["alerts"]

      Enum.each(alerts, fn alert ->
        assert alert["system_id"] == "system-1"
      end)
    end

    test "filters alerts by severity", %{conn: conn} do
      conn = get(conn, "/api/v1/alerts", %{severity: "high"})

      assert response = json_response(conn, 200)
      assert alerts = response["alerts"]

      Enum.each(alerts, fn alert ->
        assert alert["severity"] == "high"
      end)
    end

    test "filters alerts by status", %{conn: conn} do
      conn = get(conn, "/api/v1/alerts", %{status: "active"})

      assert response = json_response(conn, 200)
      assert alerts = response["alerts"]

      Enum.each(alerts, fn alert ->
        assert alert["status"] == "active"
      end)
    end
  end

  describe "GET /api/v1/alerts/:id" do
    setup do
      {:ok, alert} =
        AlertManager.create_alert(%{
          "system_id" => "test-system",
          "tenant_id" => "test-tenant",
          "alert_type" => "drift_detected",
          "severity" => "high",
          "name" => "Test Alert",
          "description" => "Test description",
          "webhook_url" => "https://example.com/webhook"
        })

      {:ok, alert: alert}
    end

    test "retrieves alert by id", %{conn: conn, alert: alert} do
      conn = get(conn, "/api/v1/alerts/#{alert.id}", %{tenant_id: alert.tenant_id})

      assert response = json_response(conn, 200)
      assert response["id"] == alert.id
      assert response["name"] == "Test Alert"
      assert response["description"] == "Test description"
      assert response["webhook_url"] == "https://example.com/webhook"
    end

    test "returns 404 for non-existent alert", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, "/api/v1/alerts/#{fake_id}", %{tenant_id: "test-tenant"})

      assert response = json_response(conn, 404)
      assert response["error"]["code"] == "not_found"
    end

    test "requires tenant_id", %{conn: conn, alert: alert} do
      conn = get(conn, "/api/v1/alerts/#{alert.id}")

      assert response = json_response(conn, 400)
      assert response["error"]["code"] == "missing_tenant_id"
    end

    test "accepts tenant_id from header", %{conn: conn, alert: alert} do
      conn =
        conn
        |> put_req_header("x-tenant-id", alert.tenant_id)
        |> get("/api/v1/alerts/#{alert.id}")

      assert response = json_response(conn, 200)
      assert response["id"] == alert.id
    end
  end

  describe "PUT /api/v1/alerts/:id" do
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

      {:ok, alert: alert}
    end

    test "updates alert status", %{conn: conn, alert: alert} do
      conn =
        put(conn, "/api/v1/alerts/#{alert.id}", %{
          tenant_id: alert.tenant_id,
          status: "acknowledged"
        })

      assert response = json_response(conn, 200)
      assert response["message"] == "Alert updated successfully"
      assert response["alert"]["status"] == "acknowledged"
      assert response["alert"]["name"] == "Original Name"
    end

    test "updates multiple fields", %{conn: conn, alert: alert} do
      conn =
        put(conn, "/api/v1/alerts/#{alert.id}", %{
          tenant_id: alert.tenant_id,
          name: "Updated Name",
          severity: "critical",
          enabled: false
        })

      assert response = json_response(conn, 200)
      assert response["alert"]["name"] == "Updated Name"
      assert response["alert"]["severity"] == "critical"
      assert response["alert"]["enabled"] == false
    end

    test "returns 404 for non-existent alert", %{conn: conn} do
      fake_id = Ecto.UUID.generate()

      conn =
        put(conn, "/api/v1/alerts/#{fake_id}", %{
          tenant_id: "test-tenant",
          status: "resolved"
        })

      assert response = json_response(conn, 404)
      assert response["error"]["code"] == "not_found"
    end

    test "requires tenant_id", %{conn: conn, alert: alert} do
      conn = put(conn, "/api/v1/alerts/#{alert.id}", %{status: "resolved"})

      assert response = json_response(conn, 400)
      assert response["error"]["code"] == "missing_tenant_id"
    end
  end
end
