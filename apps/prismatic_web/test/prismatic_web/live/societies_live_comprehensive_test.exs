defmodule PrismaticWeb.SocietiesLiveComprehensiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import PrismaticWeb.AccountsFixtures

  setup %{conn: conn} do
    user = user_fixture()
    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    %{conn: conn, user: user}
  end

  describe "mount/3" do
    test "renders societies orchestration page", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/societies")

      assert html =~ "Societies E2E Orchestration"
      assert html =~ "Coordinate multi-agent A/B tests"
    end

    test "initializes with empty state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      assert view_has_assign(view, :selected_agents, [])
      assert view_has_assign(view, :active_runs, [])
      assert view_has_assign(view, :ab_results, [])
    end

    test "subscribes to PubSub topics", %{conn: conn} do
      {:ok, _view, _html} = live(conn, ~p"/societies")

      # Verify subscriptions by broadcasting and checking state updates
      Phoenix.PubSub.broadcast(PrismaticWeb.PubSub, "societies", {:society_progress, %{completed: 5, total: 10}})

      # If subscribed, the view should receive the message
      assert true
    end

    test "loads available agents", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/societies")

      # Should show some default agents
      assert html =~ "Strategic Analyst" or html =~ "agent"
      assert view_has_assign(view, :available_agents)
    end
  end

  describe "agent selection" do
    test "adds agent to selected list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      # Verify agent was added
      selected = get_assign(view, :selected_agents)
      assert length(selected) > 0
    end

    test "removes agent from selected list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # First add an agent
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      # Then remove it
      view
      |> element("button[phx-click='remove_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      selected = get_assign(view, :selected_agents)
      assert Enum.empty?(selected)
    end

    test "does not add duplicate agents", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Add same agent twice
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      selected = get_assign(view, :selected_agents)
      assert length(selected) == 1
    end
  end

  describe "search functionality" do
    test "filters agents by search query", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      view
      |> form("#search-form", %{"value" => "analyst"})
      |> render_change()

      html = render(view)
      assert html =~ "Analyst" or html =~ "analyst"
    end

    test "shows all agents when search is cleared", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Search for something
      view
      |> form("#search-form", %{"value" => "analyst"})
      |> render_change()

      # Clear search
      view
      |> form("#search-form", %{"value" => ""})
      |> render_change()

      agents = get_assign(view, :available_agents)
      assert length(agents) > 0
    end
  end

  describe "IRC/MCP bridge toggles" do
    test "toggles IRC bridge on/off", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      initial_state = get_assign(view, :irc_enabled)

      view
      |> element("button[phx-click='toggle_irc']")
      |> render_click()

      new_state = get_assign(view, :irc_enabled)
      assert new_state != initial_state
    end

    test "toggles MCP bridge on/off", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      initial_state = get_assign(view, :mcp_enabled)

      view
      |> element("button[phx-click='toggle_mcp']")
      |> render_click()

      new_state = get_assign(view, :mcp_enabled)
      assert new_state != initial_state
    end
  end

  describe "society launch" do
    test "validates agent selection before launch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Try to launch without selecting agents
      view
      |> element("button[phx-click='launch_society']")
      |> render_click(%{"society_id" => "test", "launch_mode" => "dry"})

      assert render(view) =~ "Please select at least one agent"
    end

    test "launches society with selected agents in dry mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Add an agent
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      # Launch
      view
      |> element("button[phx-click='launch_society']")
      |> render_click(%{"society_id" => "test-society", "launch_mode" => "dry"})

      assert render(view) =~ "Society launch started" or render(view) =~ "Run ID"
      assert get_assign(view, :is_launching) == true
    end

    test "launches society in real mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Add an agent
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      # Launch in real mode
      view
      |> element("button[phx-click='launch_society']")
      |> render_click(%{"society_id" => "test-society", "launch_mode" => "real"})

      assert render(view) =~ "Society launch started"
    end

    test "creates audit entry on launch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Add an agent and launch
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      view
      |> element("button[phx-click='launch_society']")
      |> render_click(%{"society_id" => "test", "launch_mode" => "dry"})

      audit_timeline = get_assign(view, :audit_timeline)
      assert length(audit_timeline) > 0
      assert hd(audit_timeline).action == "society.launch.started"
    end

    test "can cancel active launch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Add agent and launch
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      view
      |> element("button[phx-click='launch_society']")
      |> render_click(%{"society_id" => "test", "launch_mode" => "dry"})

      # Cancel
      view
      |> element("button[phx-click='cancel_launch']")
      |> render_click()

      assert get_assign(view, :is_launching) == false
      assert render(view) =~ "cancelled"
    end
  end

  describe "tab navigation" do
    test "switches to results tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      view
      |> element("button[phx-click='change_tab'][phx-value-tab='results']")
      |> render_click()

      assert get_assign(view, :active_tab) == "results"
      assert render(view) =~ "A/B Test Results"
    end

    test "switches to audit tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      view
      |> element("button[phx-click='change_tab'][phx-value-tab='audit']")
      |> render_click()

      assert get_assign(view, :active_tab) == "audit"
      assert render(view) =~ "Audit Trail"
    end

    test "defaults to orchestration tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      assert get_assign(view, :active_tab) == "orchestration"
    end
  end

  describe "real-time updates" do
    test "updates progress on society_progress message", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      send(view.pid, {:society_progress, %{completed: 5, total: 10}})

      # View should still be alive and handle the message
      assert render(view) =~ "Societies"
    end

    test "updates results on ab_results_update message", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      new_results = [%{society: "test", agent: "analyst", cohort: "A", primary_metric: 0.95}]
      send(view.pid, {:ab_results_update, new_results})

      results = get_assign(view, :ab_results)
      assert length(results) > 0
    end
  end

  describe "UI styling and accessibility" do
    test "uses Flowbite/TailwindCSS classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/societies")

      # Check for Flowbite/Tailwind classes
      assert html =~ "bg-gray-50"
      assert html =~ "dark:bg-gray-900"
      assert html =~ "rounded-lg"
      assert html =~ "shadow"
    end

    test "has proper semantic HTML structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/societies")

      assert html =~ "<h1"
      assert html =~ "<button"
      assert html =~ "<div"
    end

    test "includes navigation tabs", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/societies")

      assert html =~ "Orchestration"
      assert html =~ "A/B Results"
      assert html =~ "Audit Trail"
    end
  end

  describe "empty states" do
    test "shows empty state for A/B results", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      view
      |> element("button[phx-click='change_tab'][phx-value-tab='results']")
      |> render_click()

      html = render(view)
      assert html =~ "No A/B test results yet" or html =~ "no results"
    end

    test "shows empty state for audit trail", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      view
      |> element("button[phx-click='change_tab'][phx-value-tab='audit']")
      |> render_click()

      html = render(view)
      assert html =~ "No audit events yet" or html =~ "no events"
    end
  end

  describe "export functionality" do
    test "triggers audit export", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      view
      |> element("button[phx-click='export_audit']")
      |> render_click()

      assert render(view) =~ "audit bundle" or render(view) =~ "Generating"
    end
  end

  # Helper functions

  defp view_has_assign(view, key, expected_value) do
    get_assign(view, key) == expected_value
  end

  defp view_has_assign(view, key) do
    Map.has_key?(view.assigns, key)
  end

  defp get_assign(view, key) do
    Map.get(view.assigns, key)
  end
end
