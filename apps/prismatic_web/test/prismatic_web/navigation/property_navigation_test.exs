defmodule PrismaticWeb.Navigation.PropertyNavigationTest do
  @moduledoc """
  Property-based navigation tests using PropCheck generators to validate
  navigation consistency across random route selections.

  Uses regular tests with random sampling since PropCheck properties
  cannot access ExUnit context (conn).
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  @hub_routes [
    "/hub/dashboard",
    "/hub/agents",
    "/hub/glossary",
    "/hub/academy",
    "/hub/adapters",
    "/hub/dd/cases",
    "/hub/dd/entities",
    "/hub/osint/tools",
    "/hub/health-dashboard",
    "/hub/mcp",
    "/hub/blackboard",
    "/hub/llm",
    "/hub/kernel"
  ]

  describe "randomized navigation consistency" do
    test "random hub routes return valid status", %{conn: conn} do
      sampled = Enum.take_random(@hub_routes, min(5, length(@hub_routes)))

      for route <- sampled do
        result = get(conn, route)

        assert result.status in [200, 302, 429],
               "Route #{route} returned unexpected status #{result.status}"
      end
    end

    test "random hub routes contain navigation elements", %{conn: conn} do
      sampled = Enum.take_random(@hub_routes, min(3, length(@hub_routes)))

      for route <- sampled do
        case live(conn, route) do
          {:ok, _view, html} ->
            assert html =~ "Prismatic" or html =~ "nav",
                   "Route #{route} missing navigation elements"

          {:error, {:redirect, _}} ->
            :ok

          {:error, {:live_redirect, _}} ->
            :ok
        end
      end
    end
  end

  describe "sidebar section consistency" do
    @sections ["Investigate", "Monitor", "Decide", "Learn", "System"]

    test "all 5 sections present on dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      for section <- @sections do
        assert html =~ section, "Missing section: #{section}"
      end
    end

    test "all 5 sections present on agents page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/agents")

      for section <- @sections do
        assert html =~ section, "Missing section: #{section}"
      end
    end
  end
end
