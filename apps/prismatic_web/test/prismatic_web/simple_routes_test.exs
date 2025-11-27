defmodule PrismaticWeb.SimpleRoutesTest do
  @moduledoc """
  Simple route tests that verify route compilation and basic structure
  without requiring full application startup.

  This test suite validates:
  - Router compilation and route definitions
  - Route path matching and recognition
  - Basic route structure without LiveView mounting
  """

  use ExUnit.Case, async: true

  alias Phoenix.Router
  alias PrismaticWeb.Router

  describe "Route Compilation and Structure" do
    test "router compiles successfully" do
      # Test that the router module is loaded and functional
      assert function_exported?(Router, :__routes__, 0)
    end

    test "public routes are defined" do
      routes = Router.__routes__()

      # Check for key public routes
      route_paths = Enum.map(routes, & &1.path)

      assert "/" in route_paths, "Root route should be defined"
      assert "/health" in route_paths, "Health check route should be defined"
    end

    test "authenticated routes are defined" do
      routes = Router.__routes__()
      route_paths = Enum.map(routes, & &1.path)

      # Check for authenticated routes
      assert "/dashboard" in route_paths, "Dashboard route should be defined"
      assert "/users/log_in" in route_paths, "Login route should be defined"
      assert "/users/register" in route_paths, "Registration route should be defined"
    end

    test "admin routes are defined" do
      routes = Router.__routes__()
      route_paths = Enum.map(routes, & &1.path)

      # Check for admin routes
      assert "/admin/console" in route_paths, "Admin console route should be defined"
    end

    test "api routes are defined" do
      routes = Router.__routes__()

      # Filter API routes (those starting with /api)
      api_routes =
        Enum.filter(routes, fn route ->
          String.starts_with?(route.path, "/api")
        end)

      assert length(api_routes) > 0, "At least one API route should be defined"

      # Check for specific API routes
      api_paths = Enum.map(api_routes, & &1.path)
      assert "/api/health" in api_paths, "API health route should be defined"
    end

    test "route methods are properly defined" do
      routes = Router.__routes__()

      # Find the health route and verify it accepts GET
      health_routes = Enum.filter(routes, fn route -> route.path == "/health" end)

      assert length(health_routes) > 0, "Health route should exist"

      health_route = hd(health_routes)
      assert health_route.verb in [:get, :*], "Health route should accept GET requests"
    end

    test "LiveView routes are properly structured" do
      routes = Router.__routes__()

      # Find LiveView routes (they should have specific plug configuration)
      liveview_routes =
        Enum.filter(routes, fn route ->
          route.kind == :live
        end)

      assert length(liveview_routes) > 0, "At least one LiveView route should be defined"

      # Verify dashboard is a LiveView
      dashboard_routes =
        Enum.filter(liveview_routes, fn route ->
          route.path == "/dashboard"
        end)

      assert length(dashboard_routes) > 0, "Dashboard should be a LiveView route"
    end

    test "route coverage analysis" do
      routes = Router.__routes__()

      # Count different types of routes
      total_routes = length(routes)
      live_routes = Enum.count(routes, &(&1.kind == :live))
      regular_routes = total_routes - live_routes

      # Verify we have a reasonable number of routes
      assert total_routes > 20, "Should have substantial route coverage (found #{total_routes})"
      assert live_routes > 10, "Should have multiple LiveView routes (found #{live_routes})"
      assert regular_routes > 5, "Should have regular routes for auth/api (found #{regular_routes})"

      # Group by path prefix to verify coverage areas
      path_prefixes =
        routes
        |> Enum.map(& &1.path)
        |> Enum.map(&String.split(&1, "/", parts: 3))
        |> Enum.map(fn
          ["", prefix | _] when prefix != "" -> "/#{prefix}"
          _ -> "/"
        end)
        |> Enum.uniq()

      expected_prefixes = [
        "/",
        "/users",
        "/admin",
        "/api",
        "/system",
        "/analytics",
        "/investigations",
        "/osint",
        "/mcp",
        "/agents",
        "/ops",
        "/adapters",
        "/migrations"
      ]

      covered_prefixes = Enum.filter(expected_prefixes, &(&1 in path_prefixes))
      coverage_ratio = length(covered_prefixes) / length(expected_prefixes)

      assert coverage_ratio > 0.8,
             "Route coverage should be >80% (#{Float.round(coverage_ratio * 100, 1)}%). " <>
               "Covered: #{inspect(covered_prefixes)}, Missing: #{inspect(expected_prefixes -- covered_prefixes)}"
    end
  end
end
