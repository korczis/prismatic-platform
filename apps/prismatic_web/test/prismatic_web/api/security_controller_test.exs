defmodule PrismaticWeb.API.SecurityControllerTest do
  @moduledoc """
  Tests for dynamic CSP configuration API endpoints and CSP manager integration.

  Verifies that the security configuration system works correctly
  for runtime domain management and CSP generation.
  """

  use PrismaticWeb.ConnCase

  alias PrismaticWeb.Security.ContentSecurityPolicy
  alias PrismaticWeb.Security.DomainDetector

  describe "GET /api/security/csp-config" do
    test "returns current CSP configuration", %{conn: conn} do
      conn = get(conn, ~p"/api/security/csp-config")
      response = json_response(conn, 200)

      assert Map.has_key?(response, "csp_header")
      assert Map.has_key?(response, "allowed_domains")
      assert Map.has_key?(response, "script_sources")
      assert Map.has_key?(response, "environment")

      # Verify CSP header contains required directives
      assert response["csp_header"] =~ "default-src"
      assert response["csp_header"] =~ "script-src"
      assert response["csp_header"] =~ "connect-src"
    end

    test "CSP header includes Chart.js and D3.js CDN sources", %{conn: conn} do
      conn = get(conn, ~p"/api/security/csp-config")
      response = json_response(conn, 200)

      csp = response["csp_header"]

      # Chart.js requirements
      assert csp =~ "'unsafe-eval'"
      assert csp =~ "cdn.jsdelivr.net"
      assert csp =~ "d3js.org"

      # WebSocket connections for LiveView
      assert csp =~ "ws:"
      assert csp =~ "wss:"
    end
  end

  describe "PUT /api/security/csp-config" do
    test "updates CSP configuration with new domains", %{conn: conn} do
      new_config = %{
        "allowed_domains" => ["example.com", "test.com"]
      }

      conn = put(conn, ~p"/api/security/csp-config", %{"config" => new_config})
      response = json_response(conn, 200)

      assert response["success"] == true
      assert response["message"] =~ "updated successfully"
    end
  end

  describe "GET /api/security/domains" do
    test "returns current domain configuration", %{conn: conn} do
      conn = get(conn, ~p"/api/security/domains")
      response = json_response(conn, 200)

      assert Map.has_key?(response, "primary_domain")
      assert Map.has_key?(response, "allowed_domains")
      assert Map.has_key?(response, "environment")
      assert is_list(response["allowed_domains"])
    end
  end

  describe "POST /api/security/domains/detect" do
    test "detects domains automatically", %{conn: conn} do
      conn = post(conn, ~p"/api/security/domains/detect")
      response = json_response(conn, 200)

      assert response["success"] == true
      assert Map.has_key?(response, "detected_domains")
      assert Map.has_key?(response, "environment")
    end
  end

  describe "GET /api/security/status" do
    test "returns security system health status", %{conn: conn} do
      conn = get(conn, ~p"/api/security/status")
      response = json_response(conn, 200)

      assert Map.has_key?(response, "csp_manager")
      assert Map.has_key?(response, "domain_detector")
      assert Map.has_key?(response, "config_valid")
    end
  end

  describe "CSP manager integration" do
    test "can add and remove domains dynamically" do
      test_domain = "test-dynamic-#{System.unique_integer([:positive])}.com"

      # Add domain
      {:ok, updated_config} = ContentSecurityPolicy.add_domain(test_domain)
      assert test_domain in updated_config.allowed_domains

      # Remove domain
      {:ok, updated_config} = ContentSecurityPolicy.remove_domain(test_domain)
      refute test_domain in updated_config.allowed_domains
    end

    test "domain detector identifies environment correctly" do
      {:ok, result} = DomainDetector.detect_current_environment()

      assert Map.has_key?(result, :environment)
      assert Map.has_key?(result, :domains)
      assert Map.has_key?(result, :platform)
      assert is_list(result.domains)
    end

    test "CSP manager validates configuration" do
      assert ContentSecurityPolicy.validate_current_config() == true
    end
  end

  describe "CSP header generation" do
    test "generated header is valid CSP format" do
      header = ContentSecurityPolicy.generate_csp_header()

      assert is_binary(header)
      assert header =~ "default-src"
      assert header =~ "script-src"
      refute String.contains?(header, "\n")

      directives = String.split(header, "; ")
      assert length(directives) > 5
    end

    test "header includes all required directives for glossary charts" do
      header = ContentSecurityPolicy.generate_csp_header()

      required_directives = [
        "default-src",
        "script-src",
        "style-src",
        "img-src",
        "font-src",
        "connect-src",
        "worker-src",
        "object-src"
      ]

      for directive <- required_directives do
        assert header =~ directive, "Missing required directive: #{directive}"
      end
    end
  end
end
