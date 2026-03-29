defmodule PrismaticWeb.Navigation.HubNavigationRegressionTest do
  @moduledoc """
  Regression tests for hub navigation route accessibility.

  Prevents the specific bug where non-LiveView GET redirect routes defined
  in the hub scope intercepted LiveView routes at the same paths, because
  Phoenix matches routes in declaration order.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag :route_test
  @moduletag :regression
  @moduletag :navigation
  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  describe "DD routes at /hub/dd/* are not intercepted by redirect routes" do
    @tag :critical

    test "GET /hub/dd routes return 200 or login redirect (not /dd redirect)", %{conn: conn} do
      dd_routes = ["/hub/dd/entities", "/hub/dd/cases", "/hub/dd/investigate", "/hub/dd/graph"]

      for path <- dd_routes do
        result = get(conn, path)

        case result.status do
          200 ->
            :ok

          302 ->
            location = result |> get_resp_header("location") |> List.first()
            base = String.replace(path, "/hub", "")

            refute location == base,
                   "REGRESSION: #{path} redirected to #{base} by intercepting GET route"

          status ->
            assert status in [200, 302, 429],
                   "Unexpected status #{status} for #{path}"
        end
      end
    end
  end

  describe "OSINT routes at /hub/osint/* are not intercepted" do
    @tag :critical

    test "GET /hub/osint routes return properly", %{conn: conn} do
      osint_routes = ["/hub/osint/cases", "/hub/osint/tools"]

      for path <- osint_routes do
        result = get(conn, path)

        case result.status do
          200 ->
            :ok

          302 ->
            location = result |> get_resp_header("location") |> List.first()
            base = String.replace(path, "/hub", "")

            refute location == base,
                   "REGRESSION: #{path} redirected to #{base}"

          status ->
            assert status in [200, 302, 429],
                   "Unexpected status #{status} for #{path}"
        end
      end
    end
  end

  describe "router does not have intercepting redirect routes" do
    test "no non-LiveView GET routes intercept hub LiveView paths" do
      routes = PrismaticWeb.Router.__routes__()

      critical_paths = ["/hub/dd", "/hub/osint", "/hub/academy", "/hub/agents"]

      intercepting_routes =
        Enum.filter(routes, fn route ->
          route.verb == :get and
            route.path in critical_paths and
            route.plug != Phoenix.LiveView.Plug
        end)

      assert intercepting_routes == [],
             "REGRESSION: Non-LiveView GET routes intercept hub routes: " <>
               inspect(Enum.map(intercepting_routes, &{&1.path, &1.plug}))
    end

    test "DD LiveView routes exist in the router" do
      routes = PrismaticWeb.Router.__routes__()

      dd_paths =
        routes
        |> Enum.filter(fn r -> String.starts_with?(r.path, "/hub/dd") end)
        |> Enum.map(& &1.path)
        |> Enum.uniq()

      assert "/hub/dd/entities" in dd_paths, "Missing /hub/dd/entities route"
      assert "/hub/dd/cases" in dd_paths, "Missing /hub/dd/cases route"
      assert "/hub/dd/investigate" in dd_paths, "Missing /hub/dd/investigate route"
      assert "/hub/dd/graph" in dd_paths, "Missing /hub/dd/graph route"
    end
  end

  describe "sidebar navigation links resolve to valid routes" do
    test "critical sidebar links are routable", %{conn: conn} do
      critical_links = [
        "/hub/dashboard",
        "/hub/dd/cases",
        "/hub/dd/entities",
        "/hub/dd/graph",
        "/hub/osint/tools",
        "/hub/agents",
        "/hub/glossary",
        "/hub/academy"
      ]

      for path <- critical_links do
        result = get(conn, path)

        assert result.status in [200, 302, 429],
               "Sidebar link #{path} returned #{result.status}"
      end
    end
  end
end
