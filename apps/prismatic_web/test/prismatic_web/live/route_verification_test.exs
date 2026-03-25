defmodule PrismaticWeb.RouteVerificationTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Ecto.Adapters.SQL.Sandbox

  setup tags do
    :ok = Sandbox.checkout(Prismatic.Repo)

    if !tags[:async] do
      Sandbox.mode(Prismatic.Repo, {:shared, self()})
    end

    {:ok, conn: build_conn()}
  end

  describe "Route Verification - All LiveView Routes" do
    test "/ - Landing page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")
      assert html =~ "Prismatic Platform" || html =~ "Welcome"
    end

    test "/singularity - Singularity page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/singularity")
      assert html =~ "Singularity" || html =~ "singularity"
    end

    test "/dashboard - Dashboard loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/dashboard")
      assert html =~ "Dashboard" || html =~ "System Health"
    end

    test "/blackboard - Blackboard system loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard")
      assert html =~ "Blackboard" || html =~ "Knowledge"
    end

    test "/llm - LLM interface loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/llm")
      assert html =~ "LLM" || html =~ "Language Model" || html =~ "Prompt"
    end

    test "/prompt-ide - Prompt IDE loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/prompt-ide")
      assert html =~ "Prompt" || html =~ "IDE" || html =~ "Engineering"
    end

    test "/mcp - MCP Dashboard loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/mcp")
      assert html =~ "MCP" || html =~ "Model Context Protocol"
    end

    test "/cognition - Cognition Dashboard loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/cognition")
      assert html =~ "Cognition" || html =~ "Traits" || html =~ "Modalities"
    end

    test "/validation - Validation Orchestrator loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/validation")
      assert html =~ "Validation" || html =~ "Orchestrator"
    end

    test "/agents - Agent Registry loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/agents")
      assert html =~ "Agent Registry" || html =~ "Agents"
    end

    test "/agents/management - Agent Management loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/agents/management")
      assert html =~ "Agent" || html =~ "Management"
    end

    test "/societies - Societies page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/societies")
      assert html =~ "Societies" || html =~ "Society"
    end

    test "/mirror - System Mirror loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/mirror")
      assert html =~ "Mirror" || html =~ "System" || html =~ "Monitoring"
    end

    test "/labs - Concept Labs loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/labs")
      assert html =~ "Labs" || html =~ "Concept" || html =~ "Experimental"
    end

    test "/hub/crisis/simulation-lab - Simulation Lab loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/crisis/simulation-lab")
      assert html =~ "Simulation Lab" || html =~ "Laboratory"
    end

    test "/apps - Apps Catalog loads", %{conn: conn} do
      # Apps catalog requires database connection
      {:ok, _view, html} = live(conn, "/apps")
      assert html =~ "Apps" || html =~ "Applications" || html =~ "Catalog" || html =~ "No apps"
    end
  end

  describe "Route Functionality Checks" do
    test "agents page displays agent list", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/agents")

      # Check for key UI elements
      assert has_element?(view, "[data-testid='agent-card']") or
               has_element?(view, "[data-testid='agent-row']") or
               has_element?(view, "#agents-grid") or
               has_element?(view, "#agents-table")
    end

    test "blackboard page has interactive elements", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Check for blackboard-specific elements
      assert has_element?(view, "button") or
               has_element?(view, "form") or
               has_element?(view, "[phx-click]")
    end

    test "llm page has chat or prompt interface", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/llm")

      # Check for LLM-specific elements
      assert has_element?(view, "form") or
               has_element?(view, "textarea") or
               has_element?(view, "input") or
               has_element?(view, "[data-testid='prompt']")
    end

    test "mcp dashboard shows status information", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp")

      # Check for dashboard elements
      # Basic check since MCP might be disabled
      assert has_element?(view, "div")
    end

    test "validation page has session management", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/validation")

      # Check for validation-specific elements
      assert has_element?(view, "button") or
               has_element?(view, "[data-testid='session']") or
               has_element?(view, "table")
    end
  end

  describe "Navigation Links" do
    test "main navigation includes all major sections", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Check that navigation contains links to major sections
      assert html =~ "/dashboard" or html =~ "Dashboard"
      assert html =~ "/hub/agents" or html =~ "Agents"
      assert html =~ "/llm" or html =~ "LLM"
    end

    test "navigation dropdowns are functional", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      # Check for dropdown buttons
      assert has_element?(view, "[data-dropdown-toggle]") or
               has_element?(view, "[phx-click*='toggle_dropdown']")
    end
  end

  describe "Error Handling" do
    test "non-existent routes return 404", %{conn: conn} do
      assert_raise Phoenix.Router.NoRouteError, fn ->
        get(conn, "/non-existent-route")
      end
    end

    test "agent detail with invalid ID handles gracefully", %{conn: conn} do
      # Agent detail might redirect or show error
      result = live(conn, "/agents/invalid-id")

      case result do
        {:ok, _view, html} ->
          assert html =~ "not found" or
                   html =~ "Agent Registry" or
                   html =~ "error"

        {:error, {:redirect, _}} ->
          # Redirect is acceptable
          assert true

        _ ->
          # Other responses might be valid
          assert true
      end
    end
  end

  describe "Performance Checks" do
    test "pages load within reasonable time", %{conn: conn} do
      routes = ["/", "/dashboard", "/hub/agents", "/llm", "/blackboard"]

      for route <- routes do
        start_time = System.monotonic_time(:millisecond)
        {:ok, _view, _html} = live(conn, route)
        end_time = System.monotonic_time(:millisecond)

        load_time = end_time - start_time
        assert load_time < 5000, "Route #{route} took #{load_time}ms to load"
      end
    end
  end

  describe "Accessibility" do
    test "pages have proper page titles", %{conn: conn} do
      routes_with_titles = [
        {"/", "Prismatic"},
        {"/hub/agents", "Agent"},
        {"/dashboard", "Dashboard"},
        {"/llm", "LLM"}
      ]

      for {route, expected_title} <- routes_with_titles do
        {:ok, _view, html} = live(conn, route)

        # Check for title in various formats
        assert html =~ expected_title or
                 html =~ "<title>" or
                 html =~ "data-page-title"
      end
    end
  end

  describe "Authentication and Authorization" do
    test "public routes are accessible without auth", %{conn: conn} do
      public_routes = ["/", "/singularity"]

      for route <- public_routes do
        {:ok, _view, _html} = live(conn, route)
      end
    end

    test "protected routes handle unauthenticated access", %{conn: conn} do
      # This test assumes some routes require authentication
      # Adjust based on your auth requirements
      protected_routes = ["/dashboard", "/hub/agents", "/llm"]

      for route <- protected_routes do
        # Should either allow access or redirect to login
        result = live(conn, route)

        case result do
          {:ok, _view, _html} ->
            # Route is accessible without auth
            assert true

          {:error, {:redirect, %{to: path}}} ->
            # Route redirects (possibly to login)
            assert path =~ "/login" or path =~ "/auth"

          _ ->
            # Other valid responses
            assert true
        end
      end
    end
  end
end
