defmodule PrismaticWeb.EnterpriseRiskRouteRegressionTest do
  @moduledoc """
  Regression test for /enterprise/risk/:tab 404.

  Bug (caught 2026-05-06): EnterpriseRiskLive at line 59 + breadcrumb at
  enterprise_risk_live.html.heex:6 used `~p"/enterprise/risk/#{tab}"` (bare
  path). The route is actually mounted at `/hub/enterprise/risk/:tab` per
  router.ex line 552 `scope "/hub", PrismaticWeb`. Browser GET on the bare
  path returned 404 → user couldn't switch tabs.

  Fix: prefix with `/hub` in both push_navigate target + breadcrumb path.

  This test verifies the route resolves and rejects the regression. Uses
  Phoenix.Router introspection so it doesn't depend on a running server.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Router

  describe "Enterprise Risk routes (regression for bare /enterprise/risk 404)" do
    test "/hub/enterprise/risk resolves to EnterpriseRiskLive :index" do
      assert %{plug_opts: :index} = route_info("/hub/enterprise/risk")
    end

    test "/hub/enterprise/risk/threats resolves to EnterpriseRiskLive :show" do
      assert %{plug_opts: :show, path_params: %{"tab" => "threats"}} =
               route_info("/hub/enterprise/risk/threats")
    end

    test "/hub/enterprise/risk/overview resolves with tab=overview" do
      assert %{path_params: %{"tab" => "overview"}} =
               route_info("/hub/enterprise/risk/overview")
    end

    test "BARE /enterprise/risk does NOT resolve (regression: would 404)" do
      # The bare path was the bug — confirm it doesn't accidentally
      # resolve via some other route alias.
      assert :no_route = route_info("/enterprise/risk")
    end

    test "BARE /enterprise/risk/threats does NOT resolve (regression: would 404)" do
      assert :no_route = route_info("/enterprise/risk/threats")
    end
  end

  defp route_info(path) do
    case Phoenix.Router.route_info(Router, "GET", path, "localhost") do
      :error -> :no_route
      info -> info
    end
  end
end
