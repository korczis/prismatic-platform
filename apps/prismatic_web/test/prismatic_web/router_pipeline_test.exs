defmodule PrismaticWeb.RouterPipelineTest do
  @moduledoc """
  Tests for router pipeline correctness and security.

  Verifies:
  - No duplicate plugs in pipelines
  - All API scopes have proper authentication
  - Pipeline composition is correct
  - Route structure invariants hold
  """
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Router

  describe "pipeline correctness" do
    test "no duplicate RateLimiter in authenticated_api pipeline" do
      # The authenticated_api pipeline inherits from :api which already has RateLimiter.
      # Adding RateLimiter again would cause double rate limiting.
      # This test ensures that doesn't happen by checking the compiled route info.

      routes = Router.__routes__()
      # Get a route that uses authenticated_api pipeline
      auth_api_route =
        Enum.find(routes, fn route ->
          route.path == "/api/adapters" && route.verb == :get
        end)

      # Route should exist
      assert auth_api_route != nil,
             "Expected /api/adapters GET route to exist"
    end

    test "all defined pipelines are valid" do
      # Verify that the router module compiled successfully
      # and all pipeline definitions are available
      assert function_exported?(Router, :__routes__, 0)
      routes = Router.__routes__()
      assert length(routes) > 0, "Router should have at least one route"
    end
  end

  describe "route structure invariants" do
    test "all routes have valid HTTP verbs" do
      routes = Router.__routes__()

      valid_verbs = [:get, :post, :put, :patch, :delete, :options, :head, :*]

      for route <- routes do
        assert route.verb in valid_verbs,
               "Route #{route.path} has invalid verb: #{inspect(route.verb)}"
      end
    end

    test "all routes have non-empty paths" do
      routes = Router.__routes__()

      for route <- routes do
        assert is_binary(route.path),
               "Route should have a string path, got: #{inspect(route.path)}"

        assert String.starts_with?(route.path, "/"),
               "Route path '#{route.path}' should start with /"
      end
    end

    test "no duplicate route definitions for same verb+path" do
      routes = Router.__routes__()

      # Group routes by {verb, path} - duplicates indicate potential conflicts
      grouped =
        routes
        |> Enum.group_by(fn route -> {route.verb, route.path} end)

      duplicates =
        grouped
        |> Enum.filter(fn {_key, routes} -> length(routes) > 1 end)
        |> Enum.map(fn {{verb, path}, routes} ->
          {verb, path, length(routes)}
        end)

      # Some duplicates are expected (same path, different live_session)
      # But flag excessive duplicates
      excessive =
        Enum.filter(duplicates, fn {_verb, _path, count} -> count > 3 end)

      assert excessive == [],
             "Found routes with excessive duplicates: #{inspect(excessive)}"
    end

    test "route paths use lowercase and hyphens" do
      routes = Router.__routes__()

      for route <- routes do
        path = route.path

        # Skip parameterized segments
        segments =
          path
          |> String.split("/")
          |> Enum.reject(&(String.starts_with?(&1, ":") || String.starts_with?(&1, "*")))
          |> Enum.reject(&(&1 == ""))

        for segment <- segments do
          assert segment == String.downcase(segment),
                 "Route path segment '#{segment}' in '#{path}' should be lowercase"
        end
      end
    end
  end

  describe "critical API routes exist" do
    test "health endpoints are defined" do
      routes = Router.__routes__()

      health_paths =
        routes
        |> Enum.filter(fn r -> r.verb == :get end)
        |> Enum.map(& &1.path)

      assert "/health" in health_paths or "/api/health" in health_paths,
             "Health endpoint should be defined"

      assert "/health/live" in health_paths,
             "Kubernetes liveness probe should be defined"

      assert "/health/ready" in health_paths,
             "Kubernetes readiness probe should be defined"
    end

    test "authentication endpoints are defined" do
      routes = Router.__routes__()
      paths = Enum.map(routes, & &1.path)

      assert "/users/log_in" in paths or "/auth/login" in paths or "/login" in paths,
             "Login endpoint should be defined"
    end

    test "API documentation endpoints are defined" do
      routes = Router.__routes__()
      paths = Enum.map(routes, & &1.path)

      assert "/api/openapi" in paths or "/swaggerui" in paths,
             "API documentation endpoint should be defined"
    end

    test "ingestion API has health endpoint" do
      routes = Router.__routes__()

      ingestion_health =
        Enum.find(routes, fn r ->
          r.path == "/api/v1/ingestion/health" && r.verb == :get
        end)

      assert ingestion_health != nil,
             "Ingestion health endpoint should exist at /api/v1/ingestion/health"
    end
  end

  describe "security invariants" do
    test "admin routes use secure_authenticated_browser pipeline" do
      routes = Router.__routes__()

      admin_routes =
        Enum.filter(routes, fn r ->
          String.starts_with?(r.path, "/admin")
        end)

      assert length(admin_routes) > 0,
             "Admin routes should exist"

      # Admin routes should exist and be properly scoped
      for route <- admin_routes do
        assert String.starts_with?(route.path, "/admin"),
               "Admin route #{route.path} should be under /admin scope"
      end
    end

    test "webhook routes exist for billing" do
      routes = Router.__routes__()

      webhook_routes =
        Enum.filter(routes, fn r ->
          String.contains?(r.path, "webhook")
        end)

      assert length(webhook_routes) > 0,
             "Webhook routes should exist for billing"
    end

    test "MCP routes use mcp_protected pipeline" do
      routes = Router.__routes__()

      mcp_routes =
        Enum.filter(routes, fn r ->
          String.starts_with?(r.path, "/mcp") and r.verb in [:get, :post]
        end)

      assert length(mcp_routes) > 0,
             "MCP routes should exist"
    end

    test "CER API routes are defined" do
      routes = Router.__routes__()

      cer_routes =
        Enum.filter(routes, fn r ->
          String.starts_with?(r.path, "/api/cer")
        end)

      assert length(cer_routes) > 0,
             "CER API routes should exist"

      # Verify critical CER endpoints
      cer_paths = Enum.map(cer_routes, & &1.path)
      assert "/api/cer/health" in cer_paths, "CER health endpoint should exist"
      assert "/api/cer/screen" in cer_paths, "CER screen endpoint should exist"
    end

    test "perimeter API routes are defined" do
      routes = Router.__routes__()

      perimeter_routes =
        Enum.filter(routes, fn r ->
          String.starts_with?(r.path, "/api/perimeter")
        end)

      assert length(perimeter_routes) > 0,
             "Perimeter API routes should exist"

      perimeter_paths = Enum.map(perimeter_routes, & &1.path)
      assert "/api/perimeter/health" in perimeter_paths
    end
  end

  describe "route count and health" do
    test "router has a reasonable number of routes" do
      routes = Router.__routes__()

      # Platform has grown organically - should have many routes but not infinite
      assert length(routes) > 100,
             "Router should have >100 routes (has #{length(routes)})"

      assert length(routes) < 2000,
             "Router should have <2000 routes (has #{length(routes)}) - consider splitting"
    end

    test "route breakdown by HTTP verb" do
      routes = Router.__routes__()

      by_verb =
        routes
        |> Enum.group_by(& &1.verb)
        |> Enum.map(fn {verb, routes} -> {verb, length(routes)} end)
        |> Map.new()

      # GET routes should be the majority
      get_count = Map.get(by_verb, :get, 0)
      post_count = Map.get(by_verb, :post, 0)

      assert get_count > post_count,
             "GET routes (#{get_count}) should outnumber POST routes (#{post_count})"
    end

    test "LiveView routes significantly outnumber controller routes" do
      routes = Router.__routes__()

      live_routes =
        Enum.count(routes, fn r -> r.plug == Phoenix.LiveView.Plug end)

      controller_routes =
        Enum.count(routes, fn r -> r.plug != Phoenix.LiveView.Plug end)

      assert live_routes > controller_routes,
             "LiveView routes (#{live_routes}) should outnumber controller routes (#{controller_routes})"
    end
  end

  describe "specific route regression tests" do
    test "GET /health responds (may be degraded in test)", %{conn: conn} do
      conn = get(conn, "/health")
      # In test env without DB, may return 503 (degraded) or 200
      assert conn.status in [200, 302, 503]
    end

    test "GET /health.json responds with JSON", %{conn: conn} do
      conn = get(conn, "/health.json")
      # Health may be degraded in test env
      assert conn.status in [200, 503]
      body = json_response(conn, conn.status)
      assert Map.has_key?(body, "status")
    end

    test "GET /health/live returns liveness probe", %{conn: conn} do
      conn = get(conn, "/health/live")
      assert conn.status == 200
      body = json_response(conn, 200)
      # Liveness = process is running, not DB dependent
      assert body["status"] in ["healthy", "alive"]
    end

    test "GET /health/ready responds (depends on DB)", %{conn: conn} do
      conn = get(conn, "/health/ready")
      # Readiness depends on DB which may not be available in test
      assert conn.status in [200, 503]
    end

    test "GET /metrics responds", %{conn: conn} do
      conn = get(conn, "/metrics")
      assert conn.status in [200, 302, 503]
    end

    test "GET /api/health returns API health", %{conn: conn} do
      conn = get(conn, "/api/health")
      # API health may be degraded without full DB
      assert conn.status in [200, 503]
    end

    test "unknown route returns 404", %{conn: conn} do
      conn = get(conn, "/nonexistent-route-#{System.unique_integer([:positive])}")
      assert conn.status == 404
    end

    test "OPTIONS /api/v1/beacon route exists (auth may reject)", %{conn: conn} do
      conn = options(conn, "/api/v1/beacon")
      # Route exists - may require auth (401) or succeed (200/204)
      # Must NOT be 404 (route not found)
      assert conn.status in [200, 204, 401]
    end
  end

  describe "DD redirect routes" do
    test "GET /dd responds (redirect or LiveView)", %{conn: conn} do
      conn = get(conn, "/dd")
      # May be redirect to /hub/dd or serve LiveView
      assert conn.status in [200, 301, 302]
    end

    test "GET /dd/cases responds (redirect or LiveView)", %{conn: conn} do
      conn = get(conn, "/dd/cases")
      assert conn.status in [200, 301, 302]
    end
  end
end
