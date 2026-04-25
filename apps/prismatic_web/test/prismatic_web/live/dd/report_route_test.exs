defmodule PrismaticWeb.DD.ReportRouteTest do
  @moduledoc """
  Route existence and configuration tests for NBS Report.

  Validates that the route is registered, uses the right LiveView module,
  and that helper routes used by the LiveView are also present.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Router

  describe "NBS Report route" do
    test "/hub/dd/decisions/:id/report is registered" do
      routes = Router.__routes__()

      route =
        Enum.find(routes, fn r ->
          r.path == "/hub/dd/decisions/:id/report"
        end)

      assert route != nil, "Route /hub/dd/decisions/:id/report not found"
    end

    test "route resolves to ReportLive module" do
      routes = Router.__routes__()

      route = Enum.find(routes, &(&1.path == "/hub/dd/decisions/:id/report"))

      assert route, "NBS report route missing"
      assert route.plug == Phoenix.LiveView.Plug
      assert route.metadata.log_module == PrismaticWeb.DD.ReportLive
    end

    test "route has a live_action" do
      routes = Router.__routes__()

      route = Enum.find(routes, &(&1.path == "/hub/dd/decisions/:id/report"))
      assert is_atom(route.plug_opts)
    end

    test "route uses GET verb" do
      routes = Router.__routes__()

      route = Enum.find(routes, &(&1.path == "/hub/dd/decisions/:id/report"))
      assert route.verb == :get
    end
  end

  describe "related routes" do
    test "decision detail route exists (backlink target)" do
      routes = Router.__routes__()
      route = Enum.find(routes, &(&1.path == "/hub/dd/decisions/:id"))
      assert route != nil
    end

    test "decisions list route exists (backlink target)" do
      routes = Router.__routes__()
      route = Enum.find(routes, &(&1.path == "/hub/dd/decisions"))
      assert route != nil
    end
  end
end
