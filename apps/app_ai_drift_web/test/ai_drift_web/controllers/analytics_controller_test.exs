defmodule AppAiDriftWeb.AnalyticsControllerTest do
  use AppAiDriftWeb.ConnCase
  alias AppAiDrift.Storage.EventStore

  setup %{conn: conn} do
    # Create test data
    system_id = "test-system"
    tenant_id = "test-tenant"
    now = DateTime.utc_now()

    for i <- 0..9 do
      EventStore.insert_event(%{
        event_id: "test-event-#{i}",
        event_type: "inference",
        system_id: system_id,
        tenant_id: tenant_id,
        timestamp: DateTime.add(now, -i * 86400, :second),
        payload: %{
          "confidence" => 0.7 + :rand.uniform() * 0.2,
          "latency" => 100 + :rand.uniform() * 50,
          "accuracy" => 0.85 + :rand.uniform() * 0.1
        },
        metadata: %{}
      })
    end

    {:ok, conn: put_req_header(conn, "x-api-key", "test-key")}
  end

  describe "GET /api/v1/analytics/trends" do
    test "returns trend data for valid metric", %{conn: conn} do
      conn =
        get(conn, "/api/v1/analytics/trends", %{
          system_id: "test-system",
          tenant_id: "test-tenant",
          metric: "confidence"
        })

      assert response = json_response(conn, 200)
      assert response["system_id"] == "test-system"
      assert response["tenant_id"] == "test-tenant"
      assert response["metric"] == "confidence"
      assert is_list(response["data_points"])
      assert response["trend"] in ["increasing", "decreasing", "stable"]
      assert is_map(response["statistics"])
      assert is_float(response["statistics"]["mean"])
      assert is_float(response["statistics"]["std"])
      assert is_float(response["statistics"]["slope"])
    end

    test "handles date range parameters", %{conn: conn} do
      start_date = DateTime.utc_now() |> DateTime.add(-7, :day) |> DateTime.to_iso8601()
      end_date = DateTime.utc_now() |> DateTime.to_iso8601()

      conn =
        get(conn, "/api/v1/analytics/trends", %{
          system_id: "test-system",
          tenant_id: "test-tenant",
          metric: "latency",
          start_date: start_date,
          end_date: end_date
        })

      assert response = json_response(conn, 200)
      assert response["period"]["start"] == start_date
      assert String.starts_with?(response["period"]["end"], String.slice(end_date, 0, 10))
    end

    test "returns error for invalid date format", %{conn: conn} do
      conn =
        get(conn, "/api/v1/analytics/trends", %{
          system_id: "test-system",
          tenant_id: "test-tenant",
          metric: "confidence",
          start_date: "not-a-date"
        })

      assert response = json_response(conn, 400)
      assert response["error"]["code"] == "invalid_date_format"
    end

    test "returns empty data for non-existent system", %{conn: conn} do
      conn =
        get(conn, "/api/v1/analytics/trends", %{
          system_id: "non-existent",
          tenant_id: "test-tenant",
          metric: "confidence"
        })

      assert response = json_response(conn, 200)
      assert response["data_points"] == []
      assert response["statistics"]["mean"] == 0.0
    end
  end

  describe "GET /api/v1/analytics/distribution" do
    test "returns distribution data for valid metric", %{conn: conn} do
      conn =
        get(conn, "/api/v1/analytics/distribution", %{
          system_id: "test-system",
          tenant_id: "test-tenant",
          metric: "confidence"
        })

      assert response = json_response(conn, 200)
      assert response["system_id"] == "test-system"
      assert response["tenant_id"] == "test-tenant"
      assert response["metric"] == "confidence"
      assert is_list(response["histogram"])
      assert is_map(response["percentiles"])
      assert is_map(response["statistics"])

      # Check statistics fields
      stats = response["statistics"]
      assert is_float(stats["mean"])
      assert is_float(stats["median"])
      assert is_float(stats["std"])
      assert is_float(stats["skewness"])
      assert is_float(stats["kurtosis"])
      assert is_float(stats["min"])
      assert is_float(stats["max"])
      assert is_integer(stats["count"])

      # Check percentiles
      percentiles = response["percentiles"]
      assert Map.has_key?(percentiles, "p25")
      assert Map.has_key?(percentiles, "p50")
      assert Map.has_key?(percentiles, "p75")
      assert Map.has_key?(percentiles, "p90")
      assert Map.has_key?(percentiles, "p95")
      assert Map.has_key?(percentiles, "p99")
    end

    test "handles metric with no data", %{conn: conn} do
      conn =
        get(conn, "/api/v1/analytics/distribution", %{
          system_id: "empty-system",
          tenant_id: "test-tenant",
          metric: "confidence"
        })

      assert response = json_response(conn, 200)
      assert response["statistics"]["count"] == 0
    end

    test "validates required parameters", %{conn: conn} do
      conn = get(conn, "/api/v1/analytics/distribution", %{})
      # OpenApiSpex should handle validation, but if not, we get a 400
      assert conn.status in [400, 422]
    end
  end
end
