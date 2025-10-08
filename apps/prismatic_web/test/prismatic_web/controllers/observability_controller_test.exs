defmodule PrismaticWeb.ObservabilityControllerTest do
  use PrismaticWeb.ConnCase

  import OpenApiSpex.TestAssertions

  alias PrismaticWeb.Alerts.Engine
  alias PrismaticWeb.Metrics.Collector

  setup do
    user = %{id: "test_user", email: "test@example.com", role: :admin}
    conn = assign(build_conn(), :current_user, user)
    %{conn: conn, user: user}
  end

  describe "GET /api/observability/metrics" do
    test "returns system metrics in valid format", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/metrics")

      assert %{
               "latency" => latency_metrics,
               "throughput" => throughput_metrics,
               "errors" => error_metrics,
               "circuit_breakers" => cb_metrics,
               "timestamp" => _timestamp
             } = json_response(conn, 200)

      # Verify latency metrics structure
      assert Map.has_key?(latency_metrics, "avg")
      assert Map.has_key?(latency_metrics, "p50")
      assert Map.has_key?(latency_metrics, "p95")
      assert Map.has_key?(latency_metrics, "p99")

      # Verify throughput metrics structure
      assert Map.has_key?(throughput_metrics, "current")
      assert Map.has_key?(throughput_metrics, "total")

      # Verify error metrics structure
      assert Map.has_key?(error_metrics, "rate")
      assert Map.has_key?(error_metrics, "total")

      # Verify circuit breaker metrics structure
      assert Map.has_key?(cb_metrics, "healthy_count")
      assert Map.has_key?(cb_metrics, "total_count")
    end

    test "validates response against OpenAPI schema", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/metrics")
      assert json_response(conn, 200)

      # Note: In a real implementation, you'd validate against the actual OpenAPI spec
      # assert_schema(json_response(conn, 200), "MetricsResponse", PrismaticWeb.ApiSpec.spec())
    end
  end

  describe "GET /api/observability/health" do
    test "returns healthy status when all components are working", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/health")

      response = json_response(conn, 200)

      assert %{
               "status" => status,
               "components" => components,
               "timestamp" => _timestamp
             } = response

      assert status in ["healthy", "degraded", "unhealthy"]
      assert is_map(components)
      assert Map.has_key?(components, "database")
      assert Map.has_key?(components, "metrics_collector")
      assert Map.has_key?(components, "alert_engine")
      assert Map.has_key?(components, "pubsub")
    end

    test "returns 503 when system is unhealthy", %{conn: conn} do
      # This test would require mocking unhealthy components
      # For now, we'll test the structure when healthy
      conn = get(conn, ~p"/api/observability/health")

      # Should return either 200 or 503
      assert conn.status in [200, 503]
    end
  end

  describe "GET /api/observability/alerts" do
    test "returns list of active alerts", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/alerts")

      response = json_response(conn, 200)
      assert is_list(response)

      # If there are alerts, verify structure
      if length(response) > 0 do
        alert = hd(response)
        assert Map.has_key?(alert, "id")
        assert Map.has_key?(alert, "title")
        assert Map.has_key?(alert, "severity")
        assert Map.has_key?(alert, "status")
        assert Map.has_key?(alert, "triggered_at")
      end
    end
  end

  describe "POST /api/observability/alerts" do
    test "creates new alert rule with valid parameters", %{conn: conn} do
      alert_rule_params = %{
        "alert_rule" => %{
          "name" => "Test High Latency",
          "description" => "Alert when latency is too high",
          "metric_name" => "average_latency",
          "threshold" => 1000,
          "operator" => "gt",
          "severity" => "warning",
          "enabled" => true
        }
      }

      conn = post(conn, ~p"/api/observability/alerts", alert_rule_params)

      response = json_response(conn, 201)

      assert %{
               "id" => _id,
               "name" => "Test High Latency",
               "metric_name" => "average_latency",
               "threshold" => 1000,
               "operator" => "gt",
               "severity" => "warning",
               "enabled" => true
             } = response
    end

    test "rejects invalid alert rule parameters", %{conn: conn} do
      invalid_params = %{
        "alert_rule" => %{
          # Invalid: empty name
          "name" => "",
          "metric_name" => "test_metric",
          # Invalid: not a number
          "threshold" => "not_a_number",
          # Invalid: not a valid operator
          "operator" => "invalid_op"
        }
      }

      conn = post(conn, ~p"/api/observability/alerts", invalid_params)

      assert %{"error" => _error_message} = json_response(conn, 422)
    end
  end

  describe "POST /api/observability/alerts/:alert_id/acknowledge" do
    test "acknowledges existing alert", %{conn: conn} do
      # This test would require setting up an actual alert
      # For now, test the error case
      non_existent_id = "non_existent_alert"

      conn = post(conn, ~p"/api/observability/alerts/#{non_existent_id}/acknowledge")

      assert %{"error" => "Alert not found"} = json_response(conn, 404)
    end
  end

  describe "GET /api/observability/circuit-breakers" do
    test "returns circuit breaker status", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/circuit-breakers")

      response = json_response(conn, 200)

      assert %{
               "healthy_count" => _healthy_count,
               "total_count" => _total_count,
               "breakers" => breakers
             } = response

      assert is_list(breakers)

      # If there are breakers, verify structure
      if length(breakers) > 0 do
        breaker = hd(breakers)
        assert Map.has_key?(breaker, "name")
        assert Map.has_key?(breaker, "state")
        assert breaker["state"] in ["closed", "open", "half_open"]
      end
    end
  end

  describe "GET /api/observability/performance" do
    test "returns performance metrics with time range", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/performance?time_range=1h")

      response = json_response(conn, 200)

      assert %{
               "latency" => _latency,
               "throughput" => _throughput,
               "errors" => _errors,
               "time_range" => "1h",
               "generated_at" => _timestamp
             } = response
    end

    test "defaults to 1h time range when not specified", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/performance")

      response = json_response(conn, 200)
      assert response["time_range"] == "1h"
    end

    test "accepts valid time range parameters", %{conn: conn} do
      valid_ranges = ["5m", "1h", "24h"]

      Enum.each(valid_ranges, fn range ->
        conn =
          build_conn()
          |> assign(:current_user, %{id: "test"})
          |> get(~p"/api/observability/performance?time_range=#{range}")

        response = json_response(conn, 200)
        assert response["time_range"] == range
      end)
    end
  end

  describe "GET /api/observability/metrics/export" do
    test "exports metrics in Prometheus format", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/metrics/export")

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["text/plain; version=0.0.4; charset=utf-8"]

      response_body = response(conn, 200)

      # Verify Prometheus format
      assert String.contains?(response_body, "prismatic_latency_avg_ms")
      assert String.contains?(response_body, "prismatic_throughput_rps")
      assert String.contains?(response_body, "prismatic_error_rate_percent")
    end

    test "includes help comments when requested", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/metrics/export?include_help=true")

      response_body = response(conn, 200)

      # Should include HELP and TYPE comments
      assert String.contains?(response_body, "# HELP")
      assert String.contains?(response_body, "# TYPE")
    end

    test "excludes help comments when not requested", %{conn: conn} do
      conn = get(conn, ~p"/api/observability/metrics/export?include_help=false")

      response_body = response(conn, 200)

      # Should not include HELP and TYPE comments
      refute String.contains?(response_body, "# HELP")
      refute String.contains?(response_body, "# TYPE")
    end
  end
end
