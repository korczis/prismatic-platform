defmodule PrismaticWeb.API.PerimeterControllerTest do
  @moduledoc """
  Comprehensive tests for Prismatic Perimeter API endpoints.

  Tests verify:
  - All 15 API endpoints (discover, rating, risk, compliance, monitoring, exposure, CVE, breaches, remediation, audit)
  - Success and error paths for each endpoint
  - Request validation
  - Response structure
  - Authentication bypass in test mode

  Uses stub modules for PrismaticPerimeter backend to isolate controller logic.
  """

  use PrismaticWeb.ConnCase, async: false

  alias PrismaticWeb.Test.AuditExporterStub
  alias PrismaticWeb.Test.BreachDetectorStub
  alias PrismaticWeb.Test.CVEInferenceStub
  alias PrismaticWeb.Test.ExposureAnalyzerStub
  alias PrismaticWeb.Test.PerimeterStub
  alias PrismaticWeb.Test.RemediationRecommenderStub

  setup do
    # Enable auth bypass for testing
    Application.put_env(:prismatic_web, :env, :test)
    Application.put_env(:prismatic_cer, :skip_api_auth, true)

    # Configure stub modules for backend
    Application.put_env(:prismatic_web, :perimeter_module, PerimeterStub)
    Application.put_env(:prismatic_web, :exposure_analyzer_module, ExposureAnalyzerStub)
    Application.put_env(:prismatic_web, :cve_inference_module, CVEInferenceStub)
    Application.put_env(:prismatic_web, :breach_detector_module, BreachDetectorStub)
    Application.put_env(:prismatic_web, :remediation_recommender_module, RemediationRecommenderStub)
    Application.put_env(:prismatic_web, :audit_exporter_module, AuditExporterStub)

    on_exit(fn ->
      Application.delete_env(:prismatic_web, :env)
      Application.delete_env(:prismatic_cer, :skip_api_auth)
      Application.delete_env(:prismatic_web, :perimeter_module)
      Application.delete_env(:prismatic_web, :exposure_analyzer_module)
      Application.delete_env(:prismatic_web, :cve_inference_module)
      Application.delete_env(:prismatic_web, :breach_detector_module)
      Application.delete_env(:prismatic_web, :remediation_recommender_module)
      Application.delete_env(:prismatic_web, :audit_exporter_module)
    end)

    :ok
  end

  setup %{conn: conn} do
    conn =
      conn
      |> put_req_header("content-type", "application/json")
      |> put_req_header("accept", "application/json")

    {:ok, conn: conn}
  end

  # ============================================================================
  # HEALTH ENDPOINT TESTS
  # ============================================================================

  describe "GET /api/perimeter/health" do
    test "returns health status", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/health")

      assert %{
               "status" => "ok",
               "service" => "prismatic-perimeter",
               "version" => "1.0.0"
             } = json_response(conn, 200)
    end

    test "health endpoint returns proper JSON structure", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/health")
      response = json_response(conn, 200)

      assert Map.has_key?(response, "status")
      assert Map.has_key?(response, "service")
      assert Map.has_key?(response, "version")
      assert Map.has_key?(response, "timestamp")
    end
  end

  # ============================================================================
  # DISCOVERY ENDPOINT TESTS
  # ============================================================================

  describe "POST /api/perimeter/discover" do
    test "successfully discovers attack surface for valid domain", %{conn: conn} do
      conn = post(conn, ~p"/api/perimeter/discover", %{domain: "success.com"})
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["domain"] == "success.com"
      assert is_list(response["data"]["assets"])
      assert response["data"]["score"] == 85
      assert Map.has_key?(response, "timestamp")
    end

    test "returns error for unreachable domain", %{conn: conn} do
      conn = post(conn, ~p"/api/perimeter/discover", %{domain: "error.com"})
      response = json_response(conn, 400)

      assert response["success"] == false
      assert response["error"] =~ "domain_not_resolvable"
    end

    test "accepts discovery options", %{conn: conn} do
      conn =
        post(conn, ~p"/api/perimeter/discover", %{
          domain: "success.com",
          depth: "deep",
          include: ["domains", "ips"],
          timeout: 120
        })

      assert json_response(conn, 200)["success"] == true
    end
  end

  # ============================================================================
  # RATING ENDPOINT TESTS
  # ============================================================================

  describe "GET /api/perimeter/rating/:domain" do
    test "returns security rating for valid domain", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/rating/success.com")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["grade"] == "A"
      assert response["data"]["score"] == 850
      assert response["data"]["industry_percentile"] == 92
      assert Map.has_key?(response["data"], "categories")
    end

    test "returns 404 for unknown domain", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/rating/error.com")
      response = json_response(conn, 404)

      assert response["success"] == false
      assert response["error"] =~ "not_found"
    end

    test "returns default rating for new domains", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/rating/newdomain.com")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["grade"] == "C"
      assert response["data"]["score"] == 650
    end
  end

  # ============================================================================
  # RISK ASSESSMENT ENDPOINT TESTS
  # ============================================================================

  describe "GET /api/perimeter/risk/:domain" do
    test "returns risk assessment for valid domain", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/risk/success.com")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["score"] == 0.25
      assert response["data"]["level"] == "low"
      assert response["data"]["trend"] == "improving"
      assert is_list(response["data"]["risk_factors"])
      assert is_list(response["data"]["evidence_chain"])
    end

    test "returns 404 for failed assessment", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/risk/error.com")
      response = json_response(conn, 404)

      assert response["success"] == false
      assert response["error"] =~ "assessment_failed"
    end
  end

  # ============================================================================
  # COMPLIANCE ENDPOINT TESTS
  # ============================================================================

  describe "POST /api/perimeter/compliance/:domain" do
    test "returns NIS2 and ZKB compliance assessment", %{conn: conn} do
      conn =
        post(conn, ~p"/api/perimeter/compliance/success.com", %{
          frameworks: ["nis2", "zkb"]
        })

      response = json_response(conn, 200)

      assert response["success"] == true
      assert Map.has_key?(response["data"]["frameworks"], "nis2")
      assert Map.has_key?(response["data"]["frameworks"], "zkb")
      assert response["data"]["overall_score"] == 92
    end

    test "defaults to both frameworks when not specified", %{conn: conn} do
      conn = post(conn, ~p"/api/perimeter/compliance/success.com", %{})
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["overall_score"] == 92
    end

    test "returns error for invalid frameworks", %{conn: conn} do
      conn =
        post(conn, ~p"/api/perimeter/compliance/error.com", %{
          frameworks: ["invalid"]
        })

      response = json_response(conn, 400)

      assert response["success"] == false
      assert response["error"] =~ "invalid_framework"
    end
  end

  # ============================================================================
  # MONITORING ENDPOINT TESTS
  # ============================================================================

  describe "POST /api/perimeter/monitoring/:domain/start" do
    test "starts monitoring for valid domain", %{conn: conn} do
      conn =
        post(conn, ~p"/api/perimeter/monitoring/success.com/start", %{
          check_interval: 60,
          alert_threshold: "medium"
        })

      response = json_response(conn, 201)

      assert response["success"] == true
      assert response["data"]["domain"] == "success.com"
      assert response["data"]["status"] == "active"
      assert is_binary(response["data"]["monitor_id"])
    end

    test "returns error when monitoring fails", %{conn: conn} do
      conn = post(conn, ~p"/api/perimeter/monitoring/error.com/start", %{})
      response = json_response(conn, 400)

      assert response["success"] == false
      assert response["error"] =~ "monitoring_failed"
    end

    test "accepts optional monitoring configuration", %{conn: conn} do
      conn =
        post(conn, ~p"/api/perimeter/monitoring/success.com/start", %{
          check_interval: 120,
          alert_threshold: "high",
          webhook_url: "https://example.com/webhook",
          email_alerts: true
        })

      assert json_response(conn, 201)["success"] == true
    end
  end

  describe "DELETE /api/perimeter/monitoring/:monitor_id/stop" do
    test "stops monitoring successfully", %{conn: conn} do
      conn = delete(conn, ~p"/api/perimeter/monitoring/valid-monitor-id/stop")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["message"] == "Monitoring stopped"
    end

    test "returns 404 for unknown monitor", %{conn: conn} do
      conn = delete(conn, ~p"/api/perimeter/monitoring/error-monitor-id/stop")
      response = json_response(conn, 404)

      assert response["success"] == false
      assert response["error"] =~ "not_found"
    end
  end

  describe "GET /api/perimeter/monitoring/:monitor_id/status" do
    test "returns monitoring status", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/monitoring/valid-monitor-id/status")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["monitor_id"] == "valid-monitor-id"
      assert response["data"]["status"] == "active"
      assert response["data"]["checks_performed"] == 42
    end

    test "returns 404 for unknown monitor", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/monitoring/error-monitor-id/status")
      response = json_response(conn, 404)

      assert response["success"] == false
      assert response["error"] =~ "not_found"
    end
  end

  # ============================================================================
  # EXPOSURE ENDPOINT TESTS
  # ============================================================================

  describe "GET /api/perimeter/exposure/:domain" do
    test "returns exposure analysis", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/exposure/success.com")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["ssl_grade"] == "A"
      assert response["data"]["headers_score"] == 85
      assert response["data"]["dns_security"]["spf"] == true
      assert response["data"]["dns_security"]["dkim"] == true
      assert response["data"]["dns_security"]["dmarc"] == true
    end

    test "returns 500 for analysis failure", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/exposure/error.com")
      response = json_response(conn, 500)

      assert response["success"] == false
      assert response["error"] =~ "analysis_failed"
    end
  end

  # ============================================================================
  # CVE INFERENCE ENDPOINT TESTS
  # ============================================================================

  describe "GET /api/perimeter/cve/:domain" do
    test "returns CVE inference results", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/cve/success.com")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert is_list(response["data"]["technologies"])
      assert is_list(response["data"]["potential_cves"])

      [cve | _] = response["data"]["potential_cves"]
      assert cve["cve_id"] == "CVE-2023-44487"
      assert cve["severity"] == "high"
      assert cve["in_kev"] == true
    end

    test "returns 500 for inference failure", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/cve/error.com")
      response = json_response(conn, 500)

      assert response["success"] == false
      assert response["error"] =~ "inference_failed"
    end

    test "returns empty results for clean domains", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/cve/cleandomain.com")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["technologies"] == []
      assert response["data"]["potential_cves"] == []
    end
  end

  # ============================================================================
  # BREACH DETECTION ENDPOINT TESTS
  # ============================================================================

  describe "GET /api/perimeter/breaches/:domain" do
    test "returns breach detection results", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/breaches/success.com")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["breaches_found"] == 2
      assert is_list(response["data"]["breaches"])

      [breach | _] = response["data"]["breaches"]
      assert breach["source"] == "haveibeenpwned"
      assert breach["records_exposed"] == 1000
    end

    test "returns 500 for detection failure", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/breaches/error.com")
      response = json_response(conn, 500)

      assert response["success"] == false
      assert response["error"] =~ "detection_failed"
    end

    test "returns zero breaches for clean domains", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/breaches/cleandomain.com")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["breaches_found"] == 0
      assert response["data"]["breaches"] == []
    end
  end

  # ============================================================================
  # REMEDIATION ENDPOINT TESTS
  # ============================================================================

  describe "GET /api/perimeter/remediation/:domain" do
    test "returns remediation recommendations", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/remediation/success.com")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["domain"] == "success.com"
      assert is_list(response["data"]["recommendations"])
      assert Map.has_key?(response["data"], "generated_at")

      [rec | _] = response["data"]["recommendations"]
      assert rec["priority"] == "high"
      assert rec["effort_hours"] == 4
      assert is_list(rec["compliance_impact"])
    end

    test "returns 404 for failed assessment", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/remediation/error.com")
      response = json_response(conn, 404)

      assert response["success"] == false
      assert response["error"] =~ "assessment_failed"
    end

    test "accepts optional parameters", %{conn: conn} do
      conn =
        get(conn, ~p"/api/perimeter/remediation/success.com", %{
          include_implementation: true,
          priority_threshold: "high"
        })

      assert json_response(conn, 200)["success"] == true
    end
  end

  # ============================================================================
  # AUDIT EXPORT ENDPOINT TESTS
  # ============================================================================

  describe "GET /api/perimeter/audit/:domain/export" do
    test "exports audit report in JSON format", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/audit/success.com/export")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["domain"] == "success.com"
      assert response["data"]["format"] == "json"
      assert is_binary(response["data"]["integrity_hash"])
      assert Map.has_key?(response["data"], "export")
    end

    test "supports multiple export formats", %{conn: conn} do
      for format <- ["json", "xml", "csv", "html"] do
        conn = get(conn, ~p"/api/perimeter/audit/success.com/export", %{format: format})
        response = json_response(conn, 200)

        assert response["success"] == true
        assert response["data"]["format"] == format
      end
    end

    test "returns 404 for failed assessment", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/audit/error.com/export")
      response = json_response(conn, 404)

      assert response["success"] == false
      assert response["error"] =~ "assessment_failed"
    end

    test "accepts evidence and signing options", %{conn: conn} do
      conn =
        get(conn, ~p"/api/perimeter/audit/success.com/export", %{
          include_evidence: true,
          sign: true
        })

      assert json_response(conn, 200)["success"] == true
    end
  end

  describe "POST /api/perimeter/audit/:domain/snapshot" do
    test "creates a snapshot", %{conn: conn} do
      conn = post(conn, ~p"/api/perimeter/audit/success.com/snapshot", %{})
      response = json_response(conn, 201)

      assert response["success"] == true
      assert is_binary(response["data"]["snapshot_id"])
      assert response["data"]["domain"] == "success.com"
      assert is_binary(response["data"]["integrity_hash"])
    end

    test "returns 400 for failed snapshot", %{conn: conn} do
      conn = post(conn, ~p"/api/perimeter/audit/error.com/snapshot", %{})
      response = json_response(conn, 400)

      assert response["success"] == false
      assert response["error"] =~ "assessment_failed"
    end
  end

  describe "GET /api/perimeter/audit/replay/:snapshot_id" do
    test "replays a snapshot", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/audit/replay/valid-snapshot-id")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["data"]["snapshot_id"] == "valid-snapshot-id"
      assert response["data"]["verification_status"] == "verified"
      assert response["data"]["integrity_valid"] == true
    end

    test "returns 404 for unknown snapshot", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/audit/replay/invalid-snapshot-id")
      response = json_response(conn, 404)

      assert response["success"] == false
      assert response["error"] =~ "snapshot_not_found"
    end
  end

  # ============================================================================
  # AUTHENTICATION TESTS
  # ============================================================================

  describe "authentication bypass in test mode" do
    test "health requests pass through with dev auth bypass enabled", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/health")
      # Should NOT get 401 Unauthorized
      refute conn.status == 401
      assert conn.status == 200
    end

    test "API endpoints work with auth bypass", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/rating/success.com")
      refute conn.status == 401
      assert conn.status == 200
    end
  end

  # ============================================================================
  # API VERSIONING TESTS
  # ============================================================================

  describe "API versioning" do
    test "health endpoint returns version 1.0.0", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/health")
      response = json_response(conn, 200)

      assert response["version"] == "1.0.0"
    end
  end

  # ============================================================================
  # EDGE CASES AND VALIDATION
  # ============================================================================

  describe "edge cases" do
    test "handles empty domain gracefully", %{conn: conn} do
      conn = post(conn, ~p"/api/perimeter/discover", %{domain: ""})
      response = json_response(conn, 200)

      # Empty string is handled by stub - returns empty result
      assert response["success"] == true
    end

    test "handles special characters in domain", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/rating/test-domain.example.com")
      response = json_response(conn, 200)

      assert response["success"] == true
    end

    test "handles non-list frameworks value gracefully", %{conn: conn} do
      # This exercises the parse_frameworks(_) catch-all clause
      conn =
        post(conn, ~p"/api/perimeter/compliance/success.com", %{
          frameworks: "invalid_string"
        })

      response = json_response(conn, 200)

      # Should default to [:nis2, :zkb] when invalid value provided
      assert response["success"] == true
    end

    test "handles nil options in discover", %{conn: conn} do
      conn =
        post(conn, ~p"/api/perimeter/discover", %{
          domain: "success.com",
          depth: nil,
          include: nil,
          timeout: nil
        })

      assert json_response(conn, 200)["success"] == true
    end

    test "handles nil options in monitoring", %{conn: conn} do
      conn =
        post(conn, ~p"/api/perimeter/monitoring/success.com/start", %{
          check_interval: nil,
          alert_threshold: nil,
          webhook_url: nil,
          email_alerts: nil
        })

      assert json_response(conn, 201)["success"] == true
    end
  end
end
