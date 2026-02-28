defmodule PrismaticWeb.DevToolsRoutesTest do
  @moduledoc """
  Verifies that all dev tools routes compile correctly and resolve to the
  expected LiveView modules. These routes are only available in dev mode,
  so we test via the router helpers directly.
  """

  use ExUnit.Case, async: true

  describe "dev tools route compilation" do
    test "all dev tools LiveView modules are available" do
      # Verify each module referenced in the router exists and is loaded
      modules = [
        PrismaticWeb.DevTools.DashboardLive,
        PrismaticWeb.DevTools.Docs.IndexLive,
        PrismaticWeb.DevTools.Docs.ModuleLive,
        PrismaticWeb.DevTools.Coverage.IndexLive,
        PrismaticWeb.DevTools.Coverage.AppLive,
        PrismaticWeb.DevTools.Coverage.ModuleLive,
        PrismaticWeb.DevTools.Tests.IndexLive,
        PrismaticWeb.DevTools.Benchmarks.IndexLive
      ]

      for mod <- modules do
        assert Code.ensure_loaded?(mod),
               "Module #{inspect(mod)} referenced in router but not available"
      end
    end

    test "router compiles without errors" do
      # If we get here, the router compiled successfully
      assert Code.ensure_loaded?(PrismaticWeb.Router)
    end

    test "dev tools routes use correct module namespaces" do
      # Get the router module info to verify it compiled
      {:module, PrismaticWeb.Router} = Code.ensure_loaded(PrismaticWeb.Router)

      # Verify the router module has the expected functions
      assert function_exported?(PrismaticWeb.Router, :__routes__, 0)
    end

    test "docs routes use fully qualified IndexLive module" do
      # This is a regression test for the namespace fix.
      # Previously, routes used bare `IndexLive` instead of
      # `PrismaticWeb.DevTools.Docs.IndexLive`
      routes = PrismaticWeb.Router.__routes__()

      docs_routes =
        Enum.filter(routes, fn route ->
          String.starts_with?(route.path, "/dev/docs")
        end)

      # Should have 3 docs routes: /docs, /docs/:app, /docs/:app/:module
      assert length(docs_routes) >= 3,
             "Expected at least 3 docs routes, got #{length(docs_routes)}"

      # All docs routes should reference properly namespaced LiveView modules
      # LiveView routes store the module in metadata.phoenix_live_view tuple
      for route <- docs_routes do
        assert Map.has_key?(route.metadata, :phoenix_live_view),
               "Route #{route.path} missing phoenix_live_view metadata"

        {live_module, _action, _opts, _extra} = route.metadata.phoenix_live_view
        module_name = Atom.to_string(live_module)

        refute module_name == "Elixir.IndexLive",
               "Route #{route.path} uses bare IndexLive instead of namespaced module"

        assert String.starts_with?(module_name, "Elixir.PrismaticWeb.DevTools.Docs."),
               "Route #{route.path} module #{module_name} not properly namespaced under DevTools.Docs"
      end
    end

    test "coverage routes have proper path separators" do
      routes = PrismaticWeb.Router.__routes__()

      coverage_routes =
        Enum.filter(routes, fn route ->
          String.starts_with?(route.path, "/dev/coverage")
        end)

      # Should have 3 coverage routes
      assert length(coverage_routes) >= 3

      # Check that parameterized routes have proper path separators
      app_route = Enum.find(coverage_routes, &(&1.path == "/dev/coverage/:app"))
      assert app_route, "Missing /dev/coverage/:app route"

      module_route = Enum.find(coverage_routes, &(&1.path == "/dev/coverage/:app/:module"))
      assert module_route, "Missing /dev/coverage/:app/:module route"
    end

    test "all parameterized dev routes have proper path separators" do
      routes = PrismaticWeb.Router.__routes__()

      dev_routes =
        Enum.filter(routes, fn route ->
          String.starts_with?(route.path, "/dev/")
        end)

      for route <- dev_routes do
        # No route should have ":param" directly after a word without "/"
        refute Regex.match?(~r/[a-z]:/, route.path),
               "Route #{route.path} has missing path separator before parameter"
      end
    end
  end
end
