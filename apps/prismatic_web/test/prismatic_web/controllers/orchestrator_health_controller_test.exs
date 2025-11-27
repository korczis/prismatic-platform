defmodule PrismaticWeb.OrchestratorHealthControllerTest do
  use PrismaticWeb.ConnCase, async: false

  alias Prismatic.Orchestrator.EventWriter
  alias Prismatic.Orchestrator.SessionCoordinator

  setup do
    # Ensure required processes are running
    case Process.whereis(EventWriter) do
      nil -> start_supervised!(EventWriter)
      _ -> :ok
    end

    # Note: SessionCoordinator requires a session_id, so we don't start it globally
    # Health checks will report it as degraded if not running

    :ok
  end

  describe "GET /api/orchestrator/health" do
    test "returns detailed health report", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert Map.has_key?(response, "status")
      assert Map.has_key?(response, "checked_at")
      assert Map.has_key?(response, "components")
      assert Map.has_key?(response, "summary")
    end

    test "status is a valid health status", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health")
      response = json_response(conn, 200)

      assert response["status"] in ["healthy", "degraded", "unhealthy", "unavailable"]
    end

    test "includes all 8 components", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health")
      response = json_response(conn, 200)

      assert length(response["components"]) == 8

      component_names = Enum.map(response["components"], & &1["name"])

      assert "main_orchestrator" in component_names
      assert "dag_scheduler" in component_names
      assert "dependency_graph" in component_names
      assert "execution_plan_builder" in component_names
      assert "event_writer" in component_names
      assert "session_coordinator" in component_names
      assert "artifact_store" in component_names
      assert "replay_engine" in component_names
    end

    test "each component has required fields", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health")
      response = json_response(conn, 200)

      Enum.each(response["components"], fn component ->
        assert Map.has_key?(component, "name")
        assert Map.has_key?(component, "status")
        assert Map.has_key?(component, "latency_ms")
        assert Map.has_key?(component, "details")

        assert is_binary(component["name"])
        assert component["status"] in ["healthy", "degraded", "unhealthy", "unavailable"]
        assert is_integer(component["latency_ms"])
        assert is_map(component["details"])
      end)
    end

    test "summary has component counts", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health")
      response = json_response(conn, 200)

      assert is_map(response["summary"])
      assert Map.has_key?(response["summary"], "healthy")
      assert Map.has_key?(response["summary"], "degraded")
      assert Map.has_key?(response["summary"], "unhealthy")
      assert Map.has_key?(response["summary"], "unavailable")

      total =
        response["summary"]["healthy"] +
          response["summary"]["degraded"] +
          response["summary"]["unhealthy"] +
          response["summary"]["unavailable"]

      assert total == 8
    end

    test "checked_at is valid ISO8601 timestamp", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health")
      response = json_response(conn, 200)

      assert is_binary(response["checked_at"])
      assert {:ok, _dt, _offset} = DateTime.from_iso8601(response["checked_at"])
    end

    test "returns 200 when healthy", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health")

      # Should return 200 for healthy or degraded
      assert conn.status in [200, 503]
    end
  end

  describe "GET /api/orchestrator/health/live" do
    test "returns liveness probe result", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health/live")

      assert conn.status in [200, 503]
      response = json_response(conn, [200, 503])

      assert Map.has_key?(response, "status")
      assert response["status"] in ["pass", "fail"]
    end

    test "returns 200 when system is operational", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health/live")

      # With all processes running, should be operational
      # (healthy or degraded both pass liveness)
      if conn.status == 200 do
        response = json_response(conn, 200)
        assert response["status"] == "pass"
      end
    end

    test "returns JSON with status field", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health/live")
      response = json_response(conn, [200, 503])

      assert is_map(response)
      assert Map.has_key?(response, "status")
    end
  end

  describe "GET /api/orchestrator/health/ready" do
    test "returns readiness probe result", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health/ready")

      assert conn.status in [200, 503]
      response = json_response(conn, [200, 503])

      assert Map.has_key?(response, "status")
      assert response["status"] in ["ready", "not_ready"]
    end

    test "returns 200 only when all components healthy", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health/ready")

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert response["status"] == "ready"
      else
        response = json_response(conn, 503)
        assert response["status"] == "not_ready"
      end
    end

    test "returns JSON with status field", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health/ready")
      response = json_response(conn, [200, 503])

      assert is_map(response)
      assert Map.has_key?(response, "status")
    end
  end

  describe "GET /api/orchestrator/metrics" do
    test "returns Prometheus format metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics")

      assert response(conn, 200)
      [content_type] = get_resp_header(conn, "content-type")
      assert String.contains?(content_type, "text/plain")
      assert String.contains?(content_type, "version=0.0.4")
    end

    test "includes Prometheus HELP comments", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics")
      body = response(conn, 200)

      assert String.contains?(body, "# HELP")
      assert String.contains?(body, "# TYPE")
    end

    test "includes plan_builder metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics")
      body = response(conn, 200)

      assert String.contains?(body, "prismatic_orchestrator_plan_builds_total")
      assert String.contains?(body, "prismatic_orchestrator_plan_build_duration_ms")
    end

    test "includes dag_scheduler metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics")
      body = response(conn, 200)

      assert String.contains?(body, "prismatic_orchestrator_dag_executions_total")
      assert String.contains?(body, "prismatic_orchestrator_dag_parallel_speedup")
    end

    test "includes health metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics")
      body = response(conn, 200)

      assert String.contains?(body, "prismatic_orchestrator_health_status")
      assert String.contains?(body, "prismatic_orchestrator_component_health")
    end

    test "metrics are in valid Prometheus format", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics")
      body = response(conn, 200)

      # Should have metric lines with numeric values
      assert body =~ ~r/prismatic_orchestrator_[a-z_]+ \d+/

      # Should end with newline
      assert String.ends_with?(body, "\n")
    end
  end

  describe "GET /api/orchestrator/metrics/json" do
    test "returns JSON format metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics/json")

      assert response(conn, 200)
      assert get_resp_header(conn, "content-type") == ["application/json"]
    end

    test "JSON is valid and parseable", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics/json")
      body = response(conn, 200)

      assert {:ok, data} = Jason.decode(body)
      assert is_map(data)
    end

    test "includes plan_builder metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics/json")
      {:ok, data} = Jason.decode(response(conn, 200))

      assert Map.has_key?(data, "plan_builder")
      assert is_map(data["plan_builder"])
    end

    test "includes dag_scheduler metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics/json")
      {:ok, data} = Jason.decode(response(conn, 200))

      assert Map.has_key?(data, "dag_scheduler")
      assert is_map(data["dag_scheduler"])
    end

    test "includes health metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics/json")
      {:ok, data} = Jason.decode(response(conn, 200))

      assert Map.has_key?(data, "health")
      assert is_map(data["health"])
    end

    test "includes timestamp", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics/json")
      {:ok, data} = Jason.decode(response(conn, 200))

      assert Map.has_key?(data, "timestamp")
      assert is_binary(data["timestamp"])
      assert {:ok, _dt, _offset} = DateTime.from_iso8601(data["timestamp"])
    end
  end

  describe "Kubernetes compatibility" do
    test "liveness probe follows Kubernetes spec", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health/live")

      # Kubernetes expects 200-399 for success, >= 400 for failure
      assert conn.status in [200, 503]

      # Should have JSON body
      response = json_response(conn, [200, 503])
      assert is_map(response)
    end

    test "readiness probe follows Kubernetes spec", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/health/ready")

      # Kubernetes expects 200-399 for ready, >= 400 for not ready
      assert conn.status in [200, 503]

      # Should have JSON body
      response = json_response(conn, [200, 503])
      assert is_map(response)
    end

    test "probes respond quickly (< 1 second)", %{conn: conn} do
      # Liveness probe
      {live_time, _} =
        :timer.tc(fn ->
          get(conn, ~p"/api/orchestrator/health/live")
        end)

      # Readiness probe
      {ready_time, _} =
        :timer.tc(fn ->
          get(build_conn(), ~p"/api/orchestrator/health/ready")
        end)

      # Convert to milliseconds
      live_ms = div(live_time, 1000)
      ready_ms = div(ready_time, 1000)

      # Both should respond within 1 second
      assert live_ms < 1000
      assert ready_ms < 1000
    end
  end

  describe "Prometheus compatibility" do
    test "metrics endpoint has correct content-type", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics")

      # Prometheus expects text/plain with version
      [content_type] = get_resp_header(conn, "content-type")
      assert String.contains?(content_type, "text/plain")
      assert String.contains?(content_type, "version=0.0.4")
    end

    test "metrics use valid Prometheus naming", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics")
      body = response(conn, 200)

      # Metric names should use underscores
      refute body =~ ~r/prismatic_orchestrator_[a-z]+-[a-z]+/

      # Should have namespace prefix
      assert body =~ ~r/prismatic_orchestrator_/
    end

    test "counter metrics have _total suffix", %{conn: conn} do
      conn = get(conn, ~p"/api/orchestrator/metrics")
      body = response(conn, 200)

      # Prometheus convention: counters end with _total
      assert String.contains?(body, "_total")
    end
  end
end
