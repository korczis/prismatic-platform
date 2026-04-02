defmodule PrismaticWeb.Routes.OsintDdRoutesTest do
  @moduledoc """
  Route tests for OSINT and DD (Due Diligence) dynamic routes.

  Tests key OSINT and DD routes under the /hub scope with authentication enforcement:
  - `/hub/osint/*` - OSINT toolbox, tools, investigations, graph, cases
  - `/hub/dd/*` - DD dashboard, cases, decisions, pipeline, graph, entities, dataroom

  ## Test Strategy

  All routes are within the authenticated :hub live_session scope.
  Unauthenticated requests should receive a 302 redirect.
  Authenticated requests should receive 200 or 302 (internal redirect).
  """

  use PrismaticWeb.ConnCase, async: false

  @moduletag :route_test
  @moduletag :osint_dd

  # ============================================
  # SETUP
  # ============================================

  setup %{conn: conn} do
    user = %{
      id: 1,
      email: "osint_dd_route_test@example.com",
      role: :admin,
      confirmed_at: DateTime.utc_now()
    }

    authenticated_conn =
      conn
      |> Plug.Test.init_test_session(%{user_id: user.id})
      |> Plug.Conn.assign(:current_user, user)
      |> put_req_header("accept", "text/html")

    {:ok, conn: conn, authenticated_conn: authenticated_conn, user: user}
  end

  # ============================================
  # OSINT ROUTES
  # ============================================

  describe "GET /hub/osint (OSINT dashboard)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/tools (toolbox index)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/tools")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/tools")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/tools/:category (tool category - dynamic)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/tools/czech")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request with valid category", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/tools/czech")
      assert conn.status in [200, 302, 404]
    end

    test "authenticated request with nonexistent category", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/tools/nonexistent-category-xyz")
      assert conn.status in [200, 302, 404]
    end
  end

  describe "GET /hub/osint/tools/:category/:slug (tool detail - dynamic)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/tools/czech/czech-ares")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request with valid tool slug", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/tools/czech/czech-ares")
      assert conn.status in [200, 302, 404]
    end

    test "authenticated request with nonexistent slug", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/tools/czech/nonexistent-tool-xyz")
      assert conn.status in [200, 302, 404]
    end
  end

  describe "GET /hub/osint/cases (OSINT cases)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/cases")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/cases")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/investigations (OSINT investigations)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/investigations")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/investigations")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/graph (OSINT graph)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/graph")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/graph")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/reports (OSINT reports)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/reports")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/reports")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/health (OSINT source health)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/health")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/health")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/settings (OSINT settings)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/settings")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/settings")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/email (email investigation)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/email")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/email")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/email/:email (email investigation - dynamic)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/email/test@example.com")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request with email target", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/email/test@example.com")
      assert conn.status in [200, 302, 404]
    end
  end

  describe "GET /hub/osint/analyze (OSINT analyze)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/analyze")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/analyze")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/darkweb (dark web intelligence)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/darkweb")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/darkweb")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/eu/providers (EU OSINT providers)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/eu/providers")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/eu/providers")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/czech-legal (Czech legal OSINT)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/czech-legal")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/czech-legal")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/osint/google-dorks (Google dorks)" do
    @tag :osint

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/osint/google-dorks")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/osint/google-dorks")
      assert conn.status in [200, 302]
    end
  end

  # ============================================
  # DD (DUE DILIGENCE) ROUTES
  # ============================================

  describe "GET /hub/dd (DD dashboard)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/cases (DD cases list)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/cases")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/cases")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/cases/new (DD create case)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/cases/new")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/cases/new")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/cases/:id (DD case detail - dynamic)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/cases/test-case-123")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request with case ID", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/cases/test-case-123")
      assert conn.status in [200, 302, 404]
    end
  end

  describe "GET /hub/dd/decisions (DD decisions dashboard)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/decisions")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/decisions")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/decisions/calibration (DD calibration)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/decisions/calibration")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/decisions/calibration")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/decisions/:id (DD decision detail - dynamic)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/decisions/test-decision-123")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request with decision ID", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/decisions/test-decision-123")
      assert conn.status in [200, 302, 404]
    end
  end

  describe "GET /hub/dd/pipeline (DD pipeline dashboard)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/pipeline")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/pipeline")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/graph (DD graph explorer)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/graph")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/graph")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/entities (DD entities list)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/entities")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/entities")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/entities/new (DD create entity)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/entities/new")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/entities/new")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/entities/:id (DD entity detail - dynamic)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/entities/test-entity-123")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request with entity ID", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/entities/test-entity-123")
      assert conn.status in [200, 302, 404]
    end
  end

  describe "GET /hub/dd/dataroom (DD dataroom overview)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/dataroom")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/dataroom")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/dataroom/:deal_id (DD dataroom deal - dynamic)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/dataroom/test-deal-123")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request with deal ID", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/dataroom/test-deal-123")
      assert conn.status in [200, 302, 404]
    end
  end

  describe "GET /hub/dd/investigate (DD quick investigate)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/investigate")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/investigate")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/capital (DD capital intake)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/capital")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/capital")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/bulk (DD bulk seeding)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/bulk")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/bulk")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/legacy (DD legacy dashboard)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/legacy")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/legacy")
      assert conn.status in [200, 302]
    end
  end

  describe "GET /hub/dd/legacy/cases (DD legacy cases)" do
    @tag :dd

    test "unauthenticated request gets redirected", %{conn: conn} do
      conn = get(conn, "/hub/dd/legacy/cases")
      assert conn.status in [302, 401, 403]
    end

    test "authenticated request succeeds or redirects", %{authenticated_conn: conn} do
      conn = get(conn, "/hub/dd/legacy/cases")
      assert conn.status in [200, 302]
    end
  end

  # ============================================
  # COVERAGE REPORT HELPER
  # ============================================

  @doc """
  Returns coverage statistics for this test module.
  """
  @spec coverage_report() :: map()
  def coverage_report do
    %{
      module: __MODULE__,
      osint_routes_tested: 16,
      dd_routes_tested: 18,
      total_routes: 34,
      test_categories: [:authentication, :route_accessibility, :dynamic_params],
      coverage_notes: "All routes under /hub scope with :secure_authenticated_browser pipeline"
    }
  end
end
