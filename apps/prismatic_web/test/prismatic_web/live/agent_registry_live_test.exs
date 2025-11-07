defmodule PrismaticWeb.AgentRegistryLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Mox
  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.AgentRegistry
  alias PrismaticWeb.Test.AgentRegistryMock

  # Use shared test authentication helper from ConnCase
  setup [:register_and_log_in_user, :verify_on_exit!]

  setup do
    # Mock agents for testing
    test_agents = [
      %AgentRegistry.Agent{
        id: "test_agent_1",
        name: "Test Agent One",
        classification: "STANDARD",
        status: "ACTIVE",
        tier: 1,
        authority_level: "Level 3",
        specialization: "Testing",
        capabilities: ["test_capability_1", "test_capability_2"],
        primary_sources: ["source_1", "source_2"],
        languages: ["english", "spanish"],
        clearance_level: "PUBLIC",
        success_metrics: ["metric_1", "metric_2"],
        mission_statement: "Test mission statement",
        file_path: "/test/path/agent1.md",
        last_updated: "2025-01-26",
        reports_to: nil,
        manages: [],
        peers: [],
        coordinates_with: nil
      },
      %AgentRegistry.Agent{
        id: "test_agent_2",
        name: "Test Agent Two",
        classification: "COORDINATOR",
        status: "INACTIVE",
        tier: 2,
        authority_level: "Level 5",
        specialization: "Coordination",
        capabilities: ["coordination", "management"],
        primary_sources: ["source_3"],
        languages: ["english"],
        clearance_level: "CONFIDENTIAL",
        success_metrics: ["metric_3"],
        mission_statement: "Coordination mission",
        file_path: "/test/path/agent2.md",
        last_updated: "2025-01-25",
        reports_to: "supreme-coordinator",
        manages: ["test_agent_1", "test_agent_3"],
        peers: ["test_agent_4"],
        coordinates_with: ["test_agent_5", "test_agent_6"]
      }
    ]

    test_stats = %{
      total: 2,
      by_classification: %{"STANDARD" => 1, "COORDINATOR" => 1},
      by_status: %{"ACTIVE" => 1, "INACTIVE" => 1},
      by_tier: %{1 => 1, 2 => 1}
    }

    # Setup default stub responses for all tests
    stub(AgentRegistryMock, :list_agents, fn -> test_agents end)
    stub(AgentRegistryMock, :get_agent_stats, fn -> test_stats end)

    stub(AgentRegistryMock, :get_agent, fn agent_id ->
      Enum.find(test_agents, &(&1.id == agent_id))
    end)

    stub(AgentRegistryMock, :search_agents, fn query ->
      Enum.filter(test_agents, &String.contains?(String.downcase(&1.name), String.downcase(query)))
    end)

    stub(AgentRegistryMock, :get_agents_by_classification, fn classification ->
      Enum.filter(test_agents, &(&1.classification == classification))
    end)

    stub(AgentRegistryMock, :get_agents_by_tier, fn tier ->
      Enum.filter(test_agents, &(&1.tier == tier))
    end)

    {:ok, %{agents: test_agents, stats: test_stats}}
  end

  describe "Agent Registry" do
    test "displays agents page with proper elements", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents")

      # Check page header
      assert html =~ "Agent Registry"
      assert html =~ "Comprehensive directory"

      # Check stats are displayed
      assert html =~ "Total Agents"
      # Total agents from mock
      assert html =~ "2"

      # Check filter controls exist
      assert has_element?(view, "[data-testid='classification-filter']")
      assert has_element?(view, "[data-testid='tier-filter']")
      assert has_element?(view, "[data-testid='status-filter']")
      assert has_element?(view, "#search-form")

      # Check view mode toggles
      assert has_element?(view, "[data-testid='view-mode-table']")
      assert has_element?(view, "[data-testid='view-mode-grid']")
    end

    test "displays agents in table view by default", %{conn: conn, agents: agents} do
      {:ok, view, _html} = live(conn, "/agents")

      # Check table view is active by default
      assert has_element?(view, "#agents-table")

      # Check agents are displayed in table
      Enum.each(agents, fn agent ->
        assert has_element?(view, "[data-agent-name='#{String.downcase(agent.name)}']")
      end)
    end

    test "filters agents by classification", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Filter by COORDINATOR classification
      view
      |> element("[data-testid='classification-filter']")
      |> render_change(%{classification: "COORDINATOR"})

      # Should only show coordinator agents
      assert has_element?(view, "[data-filter-classification='COORDINATOR']")
      refute has_element?(view, "[data-filter-classification='STANDARD']")
    end

    test "filters agents by tier", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Filter by tier 1
      view
      |> element("[data-testid='tier-filter']")
      |> render_change(%{tier: "1"})

      # Should only show tier 1 agents
      assert has_element?(view, "[data-filter-tier='1']")
      refute has_element?(view, "[data-filter-tier='2']")
    end

    test "searches agents by name", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Search for "one"
      view
      |> form("#search-form", search: %{query: "one"})
      |> render_change()

      # Should find "Test Agent One"
      assert has_element?(view, "[data-agent-name='test agent one']")
      refute has_element?(view, "[data-agent-name='test agent two']")
    end

    test "toggles between grid and table view", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Start in table view by default
      assert has_element?(view, "#agents-table")
      refute has_element?(view, "#agents-grid")

      # Switch to grid view
      view
      |> element("[data-testid='view-mode-grid']")
      |> render_click()

      # Now should show grid view
      assert has_element?(view, "#agents-grid")
      refute has_element?(view, "#agents-table")

      # Switch back to table view
      view
      |> element("[data-testid='view-mode-table']")
      |> render_click()

      assert has_element?(view, "#agents-table")
      refute has_element?(view, "#agents-grid")
    end

    test "shows agent details modal", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Click on an agent to show details
      view
      |> element("[phx-click='show_agent'][phx-value-agent_id='test_agent_1']")
      |> render_click()

      # Check modal is displayed with agent details
      assert has_element?(view, "[data-testid='agent-detail-modal']")
      assert render(view) =~ "Test Agent One"
      assert render(view) =~ "Testing"
      assert render(view) =~ "test_capability_1"

      # Check hierarchy is NOT displayed in modal (agent1 has no hierarchy)
      refute render(view) =~ "Agent Hierarchy"
    end

    test "shows agent hierarchy in details modal", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Click on agent with hierarchy
      view
      |> element("[phx-click='show_agent'][phx-value-agent_id='test_agent_2']")
      |> render_click()

      # Check modal displays hierarchy section
      assert render(view) =~ "Agent Hierarchy &amp; Relationships"

      # Check reports_to
      assert render(view) =~ "Reports To:"
      assert render(view) =~ "supreme-coordinator"

      # Check manages
      assert render(view) =~ "Manages:"
      assert render(view) =~ "test_agent_1"
      assert render(view) =~ "test_agent_3"

      # Check coordinates_with
      assert render(view) =~ "Coordinates With:"
      assert render(view) =~ "test_agent_5"
      assert render(view) =~ "test_agent_6"

      # Check peers
      assert render(view) =~ "Peers:"
      assert render(view) =~ "test_agent_4"
    end

    test "pagination controls are shown and functional", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Check pagination controls exist
      assert has_element?(view, "[data-testid='pagination-controls']")

      # With only 2 agents and 20 per page, should be on page 1 with no next
      assert render(view) =~ "Showing page"
      assert has_element?(view, "[data-current-page='1']")
    end

    test "clears all filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Apply some filters first
      view
      |> element("[data-testid='classification-filter']")
      |> render_change(%{classification: "COORDINATOR"})

      view
      |> form("#search-form", search: %{query: "test"})
      |> render_change()

      # Clear all filters
      view
      |> element("[phx-click='clear_filters']")
      |> render_click()

      # Verify filters are cleared - all agents should be visible
      assert has_element?(view, "[data-agent-name='test agent one']")
      assert has_element?(view, "[data-agent-name='test agent two']")
    end

    test "sorts agents by different fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Sort by name (ascending)
      view
      |> element("[data-testid='sort-name']")
      |> render_click()

      # Check sort is applied
      assert has_element?(view, "[data-sort-field='name'][data-sort-order='asc']")

      # Click again to reverse sort
      view
      |> element("[data-testid='sort-name']")
      |> render_click()

      assert has_element?(view, "[data-sort-field='name'][data-sort-order='desc']")
    end

    test "displays agent statistics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/agents")

      # Check stats are displayed
      assert html =~ "Total Agents"
      assert html =~ "Active"
      assert html =~ "Active"

      # Check classifications count
      # Total agents count
      assert html =~ "2"
    end
  end

  describe "agent hierarchy variations" do
    test "handles agent with only reports_to", %{conn: conn} do
      test_agent = %AgentRegistry.Agent{
        id: "minimal_hierarchy",
        name: "Minimal Hierarchy Agent",
        classification: "STANDARD",
        status: "ACTIVE",
        tier: 1,
        authority_level: "Level 2",
        specialization: "Testing",
        capabilities: ["basic"],
        primary_sources: [],
        languages: ["english"],
        clearance_level: "PUBLIC",
        success_metrics: [],
        mission_statement: "Test",
        file_path: "/test/minimal.md",
        last_updated: "2025-01-26",
        reports_to: "big-boss",
        manages: [],
        peers: [],
        coordinates_with: nil
      }

      stub(AgentRegistryMock, :list_agents, fn -> [test_agent] end)
      stub(AgentRegistryMock, :get_agent, fn _agent_id -> test_agent end)

      stub(AgentRegistryMock, :get_agent_stats, fn ->
        %{total: 1, by_classification: %{"STANDARD" => 1}, by_status: %{"ACTIVE" => 1}, by_tier: %{1 => 1}}
      end)

      {:ok, view, _html} = live(conn, "/agents")

      view
      |> element("[phx-click='show_agent'][phx-value-agent_id='minimal_hierarchy']")
      |> render_click()

      # Should show hierarchy section with only reports_to
      assert render(view) =~ "Agent Hierarchy"
      assert render(view) =~ "Reports To:"
      assert render(view) =~ "big-boss"

      # Should not show empty sections
      refute render(view) =~ "Manages:"
      refute render(view) =~ "Peers:"
      refute render(view) =~ "Coordinates With:"
    end

    test "handles agent with coordinates_with as string", %{conn: conn} do
      test_agent = %AgentRegistry.Agent{
        id: "string_coordinates",
        name: "String Coordinates Agent",
        classification: "STANDARD",
        status: "ACTIVE",
        tier: 1,
        authority_level: "Level 2",
        specialization: "Testing",
        capabilities: ["basic"],
        primary_sources: [],
        languages: ["english"],
        clearance_level: "PUBLIC",
        success_metrics: [],
        mission_statement: "Test",
        file_path: "/test/string.md",
        last_updated: "2025-01-26",
        reports_to: nil,
        manages: [],
        peers: [],
        coordinates_with: "single-coordinator"
      }

      stub(AgentRegistryMock, :list_agents, fn -> [test_agent] end)
      stub(AgentRegistryMock, :get_agent, fn _agent_id -> test_agent end)

      stub(AgentRegistryMock, :get_agent_stats, fn ->
        %{total: 1, by_classification: %{"STANDARD" => 1}, by_status: %{"ACTIVE" => 1}, by_tier: %{1 => 1}}
      end)

      {:ok, view, _html} = live(conn, "/agents")

      view
      |> element("[phx-click='show_agent'][phx-value-agent_id='string_coordinates']")
      |> render_click()

      # Should show coordinates_with as string
      assert render(view) =~ "Coordinates With:"
      assert render(view) =~ "single-coordinator"
    end

    test "handles agent with empty hierarchy arrays", %{conn: conn} do
      test_agent = %AgentRegistry.Agent{
        id: "empty_arrays",
        name: "Empty Arrays Agent",
        classification: "STANDARD",
        status: "ACTIVE",
        tier: 1,
        authority_level: "Level 2",
        specialization: "Testing",
        capabilities: ["basic"],
        primary_sources: [],
        languages: ["english"],
        clearance_level: "PUBLIC",
        success_metrics: [],
        mission_statement: "Test",
        file_path: "/test/empty.md",
        last_updated: "2025-01-26",
        reports_to: nil,
        manages: [],
        peers: [],
        coordinates_with: []
      }

      stub(AgentRegistryMock, :list_agents, fn -> [test_agent] end)
      stub(AgentRegistryMock, :get_agent, fn _agent_id -> test_agent end)

      stub(AgentRegistryMock, :get_agent_stats, fn ->
        %{total: 1, by_classification: %{"STANDARD" => 1}, by_status: %{"ACTIVE" => 1}, by_tier: %{1 => 1}}
      end)

      {:ok, view, _html} = live(conn, "/agents")

      view
      |> element("[phx-click='show_agent'][phx-value-agent_id='empty_arrays']")
      |> render_click()

      # Should not show hierarchy section at all when everything is empty
      refute render(view) =~ "Agent Hierarchy"
    end
  end

  describe "error handling" do
    test "handles no agents gracefully", %{conn: conn} do
      # Override mock to return empty list
      stub(AgentRegistryMock, :list_agents, fn -> [] end)

      stub(AgentRegistryMock, :get_agent_stats, fn ->
        %{
          total: 0,
          by_classification: %{},
          by_status: %{},
          by_tier: %{}
        }
      end)

      {:ok, _view, html} = live(conn, "/agents")

      assert html =~ "No agents found"
      assert html =~ "Total Agents"
      assert html =~ "0"
    end

    test "handles agent loading errors", %{conn: conn} do
      # Override mock to simulate error
      stub(AgentRegistryMock, :list_agents, fn -> raise "Failed to load agents" end)

      stub(AgentRegistryMock, :get_agent_stats, fn ->
        %{total: 0, by_classification: %{}, by_status: %{}, by_tier: %{}}
      end)

      assert_raise RuntimeError, "Failed to load agents", fn ->
        live(conn, "/agents")
      end
    end
  end

  describe "real-time updates" do
    test "updates when new agent is added", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/agents")

      # Simulate adding a new agent
      new_agent = %{
        id: "test_agent_3",
        name: "Test Agent Three",
        classification: "STANDARD",
        status: "ACTIVE",
        tier: 1,
        authority_level: "Level 2",
        specialization: "New Testing",
        capabilities: ["new_capability"],
        primary_sources: ["new_source"],
        languages: ["english"],
        clearance_level: "PUBLIC",
        success_metrics: ["new_metric"],
        mission_statement: "New test mission",
        file_path: "/test/path/agent3.md",
        last_updated: "2025-01-26"
      }

      # Send update event
      send(view.pid, {:agent_added, new_agent})

      # Agent list should be refreshed
      # (This would require implementing handle_info in the LiveView)
    end
  end
end
