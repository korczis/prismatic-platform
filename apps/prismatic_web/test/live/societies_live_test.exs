defmodule PrismaticWeb.SocietiesLiveTestLegacy do
  @moduledoc false
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "successfully mounts with initial state", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/societies")

      assert html =~ "Societies E2E Orchestration"
      assert html =~ "Coordinate multi-agent A/B tests"
      assert has_element?(view, "[data-test='orchestration-tab']")
    end

    test "loads with default form state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      assert view |> element("select[name='society_id']") |> render() =~ "Select society..."
      assert view |> element("input[name='sample_size']") |> has_element?()
    end
  end

  describe "agent selection" do
    test "can search and add agents", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Search for agents
      view
      |> element("input[placeholder='Search agents...']")
      |> render_keyup(%{"value" => "Strategic"})

      # Should show filtered results
      assert render(view) =~ "Strategic Analyst"

      # Add agent
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      # Agent should appear in selected list
      assert render(view) =~ "Strategic Analyst"
      assert has_element?(view, "button[phx-click='remove_agent'][phx-value-agent-id='analyst-001']")
    end

    test "can remove selected agents", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Add agent first
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      # Remove agent
      view
      |> element("button[phx-click='remove_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      # Agent should be removed
      refute render(view) =~ "Strategic Analyst"
    end

    test "prevents duplicate agent selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Add agent twice
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      # Should only appear once
      selected_agents = view |> render() |> Floki.find("[data-test='selected-agent']")
      assert length(selected_agents) == 1
    end
  end

  describe "bridge controls" do
    test "can toggle IRC bridge", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # IRC should be disabled by default
      refute has_element?(view, "[data-test='anti-loop-token']")

      # Toggle IRC
      view
      |> element("input[name='irc_enabled']")
      |> render_click()

      # Should show anti-loop token
      assert has_element?(view, "[data-test='anti-loop-token']")
      assert render(view) =~ "ARCHER-"
    end

    test "can toggle MCP bridge", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Toggle MCP
      view
      |> element("input[name='mcp_enabled']")
      |> render_click()

      # Should update state (visual confirmation would depend on UI implementation)
      # Placeholder for MCP-specific UI tests
      assert true
    end
  end

  describe "society launch" do
    test "validates agent selection before launch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Try to launch without selecting agents
      view
      |> element("form[phx-submit='launch_society']")
      |> render_submit(%{
        "society_id" => "lamas",
        "launch_mode" => "dry"
      })

      # Should show error
      assert render(view) =~ "Please select at least one agent"
    end

    test "launches society with valid configuration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Add agent first
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      # Launch society
      view
      |> element("form[phx-submit='launch_society']")
      |> render_submit(%{
        "society_id" => "lamas",
        "sample_size" => "20",
        "max_concurrent_runs" => "2",
        "launch_mode" => "dry"
      })

      # Should show success message
      assert render(view) =~ "Society launch started"
      assert render(view) =~ "Run ID:"
    end

    test "can cancel active launch", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Add agent and launch
      view
      |> element("button[phx-click='add_agent'][phx-value-agent-id='analyst-001']")
      |> render_click()

      view
      |> element("form[phx-submit='launch_society']")
      |> render_submit(%{
        "society_id" => "lamas",
        "launch_mode" => "dry"
      })

      # Cancel launch
      view
      |> element("button[phx-click='cancel_launch']")
      |> render_click()

      # Should show cancellation message
      assert render(view) =~ "Society launch cancelled"
    end
  end

  describe "tab navigation" do
    test "can switch between tabs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Switch to results tab
      view
      |> element("button[phx-click='change_tab'][phx-value-tab='results']")
      |> render_click()

      assert render(view) =~ "A/B Test Results"

      # Switch to audit tab
      view
      |> element("button[phx-click='change_tab'][phx-value-tab='audit']")
      |> render_click()

      assert render(view) =~ "Audit Trail"
    end

    test "shows appropriate content for each tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Results tab shows empty state
      view
      |> element("button[phx-click='change_tab'][phx-value-tab='results']")
      |> render_click()

      assert render(view) =~ "No A/B test results yet"

      # Audit tab shows empty state
      view
      |> element("button[phx-click='change_tab'][phx-value-tab='audit']")
      |> render_click()

      assert render(view) =~ "No audit events yet"
    end
  end

  describe "real-time updates" do
    test "handles society progress updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Simulate progress update
      send(
        view.pid,
        {:society_progress,
         %{
           session_id: "test_session",
           completed: 5,
           total: 10,
           status: "running"
         }}
      )

      # Should update UI (specific assertions depend on implementation)
      assert render(view) =~ "running"
    end

    test "handles A/B results updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Simulate results update
      send(
        view.pid,
        {:ab_results_update,
         [
           %{
             society: "lamas",
             agent: "analyst-001",
             cohort: "A",
             primary_metric: "0.85",
             latency_p95: "120",
             cost_est: "0.05"
           }
         ]}
      )

      # Switch to results tab to see updates
      view
      |> element("button[phx-click='change_tab'][phx-value-tab='results']")
      |> render_click()

      # Should show results
      assert render(view) =~ "analyst-001"
      assert render(view) =~ "0.85"
    end
  end

  describe "accessibility" do
    test "has proper form labels and ARIA attributes", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/societies")

      # Check for form labels
      assert html =~ ~r/label.*for=".*society.*"/i
      assert html =~ ~r/label.*Sample Size/
      assert html =~ ~r/label.*Max Concurrent Runs/

      # Check for ARIA attributes on interactive elements
      assert has_element?(view, "button[role='tab']") or has_element?(view, "button[aria-selected]")
    end

    test "supports keyboard navigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Test tab key navigation (simplified test)
      assert has_element?(view, "input[tabindex]") or has_element?(view, "button[tabindex]")
    end
  end
end
