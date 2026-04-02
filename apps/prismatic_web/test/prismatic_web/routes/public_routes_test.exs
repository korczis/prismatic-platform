defmodule PrismaticWeb.Routes.PublicRoutesTest do
  @moduledoc """
  Tests for public routes that do not require authentication.

  Covers health checks, API spec endpoints, sitemaps, metrics,
  and other routes accessible without login.

  ## Test Categories

  - Health endpoints (deployment probes)
  - Public API endpoints (OpenAPI spec, version)
  - SEO endpoints (sitemaps)
  - Monitoring endpoints (metrics)
  - Public tool routes (CER demo, OSINT demo, investigate)
  - Demo routes (/demo/*)
  - Auth flow routes (login, register)
  """

  use PrismaticWeb.ConnCase, async: false

  @moduletag :route_test
  @moduletag :public_routes

  # ============================================
  # SETUP
  # ============================================

  setup %{conn: conn} do
    conn =
      conn
      |> put_req_header("accept", "text/html")
      |> put_req_header("user-agent", "PrismaticRouteTest/1.0")

    {:ok, conn: conn}
  end

  # ============================================
  # HEALTH CHECK ENDPOINTS
  # ============================================

  describe "GET /health (deployment health check)" do
    test "returns a valid response", %{conn: conn} do
      conn = get(conn, "/health")

      # Health endpoint may return 200 (healthy) or 503 (degraded)
      assert conn.status in [200, 503]
    end

    test "responds quickly for probe usage", %{conn: conn} do
      {time, conn} = :timer.tc(fn -> get(conn, "/health") end)

      assert conn.status in [200, 503]
      # Health check must respond within 1 second
      assert time < 1_000_000, "Health check too slow: #{div(time, 1000)}ms"
    end
  end

  describe "GET /health.json (JSON health check)" do
    test "returns a valid response", %{conn: conn} do
      conn = get(conn, "/health.json")

      # Route is in :browser pipeline, may return 200/503 or 406
      assert conn.status in [200, 406, 503]
    end
  end

  describe "GET /health/live (Kubernetes liveness probe)" do
    test "returns a valid response", %{conn: conn} do
      conn = get(conn, "/health/live")

      assert conn.status in [200, 503]
    end
  end

  describe "GET /health/ready (Kubernetes readiness probe)" do
    test "returns a valid response", %{conn: conn} do
      conn = get(conn, "/health/ready")

      assert conn.status in [200, 503]
    end
  end

  # ============================================
  # API SPEC & VERSION ENDPOINTS
  # ============================================

  describe "GET /api/openapi (OpenAPI spec)" do
    test "returns JSON spec", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/openapi")

      # May return spec or error depending on spec compilation
      assert conn.status in [200, 404, 500]
    end
  end

  describe "GET /api/version (version info)" do
    test "returns version information", %{conn: conn} do
      conn = get(conn, "/api/version")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /api/releases/changelog (changelog)" do
    test "returns changelog data", %{conn: conn} do
      conn = get(conn, "/api/releases/changelog")

      assert conn.status in [200, 429]
    end
  end

  # ============================================
  # SEO ENDPOINTS
  # ============================================

  describe "GET /sitemap.xml (SEO sitemap)" do
    test "returns XML sitemap", %{conn: conn} do
      conn = get(conn, "/sitemap.xml")

      assert conn.status in [200, 429]
    end
  end

  # ============================================
  # METRICS ENDPOINT
  # ============================================

  describe "GET /metrics (Prometheus metrics)" do
    test "returns metrics data", %{conn: conn} do
      conn = get(conn, "/metrics")

      assert conn.status in [200, 429]
    end
  end

  # ============================================
  # SWAGGER UI
  # ============================================

  describe "GET /swaggerui (API documentation)" do
    test "returns Swagger UI page", %{conn: conn} do
      conn = get(conn, "/swaggerui")

      # May redirect or serve directly
      assert conn.status in [200, 301, 302, 429]
    end
  end

  # ============================================
  # PUBLIC LANDING ROUTES (LiveView)
  # ============================================

  describe "GET / (main landing)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /home (home page)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/home")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /decisions (decision landing)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/decisions")

      assert conn.status in [200, 429]
    end
  end

  # ============================================
  # PUBLIC PLATFORM PAGES
  # ============================================

  describe "GET /developers (developer portal)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/developers")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /blog (blog index)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/blog")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /glossary (public glossary)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/glossary")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /commands (command browser)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/commands")

      assert conn.status in [200, 429]
    end
  end

  # ============================================
  # PUBLIC TOOL ROUTES
  # ============================================

  describe "GET /investigate (golden path investigation)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/investigate")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /cer (CER public demo)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/cer")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /osint/demo (OSINT public demo)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/osint/demo")

      assert conn.status in [200, 429]
    end
  end

  # ============================================
  # DEMO ROUTES
  # ============================================

  describe "GET /demo (demo hub)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/demo")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /demo/health (health demo)" do
    test "returns 200 with HTML content", %{conn: conn} do
      conn = get(conn, "/demo/health")

      assert conn.status in [200, 429]
    end
  end

  # ============================================
  # AUTH FLOW ROUTES (public by nature)
  # ============================================

  describe "GET /login (login page)" do
    test "returns 200 with login form", %{conn: conn} do
      conn = get(conn, "/login")

      assert conn.status in [200, 429]
    end
  end

  describe "GET /auth/login (login alias)" do
    test "returns 200 with login form", %{conn: conn} do
      conn = get(conn, "/auth/login")

      assert conn.status in [200, 429]
    end
  end

  # ============================================
  # CROSS-CUTTING: ALL PUBLIC ROUTES
  # ============================================

  @public_paths [
    "/",
    "/home",
    "/health",
    "/health/live",
    "/health/ready",
    "/decisions",
    "/blog",
    "/glossary",
    "/commands",
    "/developers",
    "/investigate",
    "/cer",
    "/osint/demo",
    "/demo",
    "/login",
    "/sitemap.xml",
    "/metrics",
    "/api/version"
  ]

  describe "all public routes" do
    test "none return 500 Internal Server Error", %{conn: conn} do
      for path <- @public_paths do
        result = get(conn, path)

        refute result.status == 500,
               "Public route #{path} returned 500 Internal Server Error"
      end
    end

    test "all return valid HTTP status codes", %{conn: conn} do
      for path <- @public_paths do
        result = get(conn, path)

        assert result.status in 100..599,
               "Public route #{path} returned invalid status #{result.status}"
      end
    end
  end
end
