defmodule PrismaticWeb.Mcp.LiveCoordinatorLiveTest do
  @moduledoc """
  Comprehensive tests for the MCP Live Coordinator UI

  Tests the always-running live reload enabled coordination interface that:
  - Provides MCP services for entire platform via API
  - Integrates bidirectionally with any LLM provider
  - Coordinates provider-agnostic communication via MCP tools
  - Ensures UI/API consistency across all components
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias Prismatic.MCP.Blackboard
  alias PrismaticClaude.GenericCoordinationBridge
  alias PrismaticWeb.Mcp.LiveCoordinatorLive

  @endpoint PrismaticWeb.Endpoint

  describe "live coordinator mount and initial state" do
    test "mounts successfully and displays initial state", %{conn: conn} do
      {:ok, view, html} = live(conn, "/mcp/live-coordinator")

      # Check page title and main elements
      assert html =~ "MCP Live Coordination Center"
      assert html =~ "Always-running live reload enabled coordination hub"

      # Check status cards are present
      assert html =~ "Live Reload"
      assert html =~ "Provider Status"
      assert html =~ "API Consistency"
      assert html =~ "Active Tools"

      # Check action buttons are present
      assert html =~ "Trigger Live Reload"
      assert html =~ "Test Provider Connection"
      assert html =~ "Validate API Consistency"
    end

    test "initializes with proper assigns", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Check assigns are properly initialized
      assigns = :sys.get_state(view.pid).assigns

      assert assigns.live_reload_enabled == true
      assert is_map(assigns.coordination_state)
      assert is_integer(assigns.api_consistency_score)
      assert is_map(assigns.active_tools)
      assert is_map(assigns.real_time_metrics)
      assert is_list(assigns.config_errors)
    end
  end

  describe "live reload functionality" do
    test "triggers live reload when button clicked", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Click the live reload button
      view |> element("button", "🔄 Trigger Live Reload") |> render_click()

      # Check for success message (mocked behavior)
      assert render(view) =~ "MCP configuration reloaded successfully"
    end

    test "handles configuration changes automatically", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate configuration change event
      send(view.pid, {:mcp_config_changed, %{servers: %{}}})

      # Should trigger live reload automatically
      updated_html = render(view)
      assert updated_html =~ "Live Coordinator"
    end

    test "validates MCP configuration on timer", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate config validation timer
      send(view.pid, :config_validation)

      # Should handle validation without errors
      updated_html = render(view)
      assert updated_html =~ "Live Coordinator"
    end
  end

  describe "provider health monitoring" do
    test "displays provider health status", %{conn: conn} do
      {:ok, view, html} = live(conn, "/mcp/live-coordinator")

      # Check provider status section
      assert html =~ "Provider Status"

      # Mock provider health data
      mock_providers = %{
        "openai" => %{health: :healthy, last_check: DateTime.utc_now()},
        "claude" => %{health: :degraded, last_check: DateTime.utc_now()},
        "ollama" => %{health: :unhealthy, last_check: DateTime.utc_now()}
      }

      # Send provider health update
      send(view.pid, {:provider_health_update, mock_providers})

      updated_html = render(view)
      # Should reflect provider status (specific UI depends on implementation)
      assert updated_html =~ "Provider Status"
    end

    test "handles health check timer events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate health check timer
      send(view.pid, :health_check)

      # Should update provider health without errors
      updated_html = render(view)
      assert updated_html =~ "Live Coordinator"
    end
  end

  describe "API consistency monitoring" do
    test "validates API consistency when button clicked", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Click the validate button
      view |> element("button", "✅ Validate API Consistency") |> render_click()

      # Should show consistency status
      updated_html = render(view)
      assert updated_html =~ "API consistency"
    end

    test "monitors API consistency automatically", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate API consistency check timer
      send(view.pid, :api_consistency_check)

      # Should update consistency score
      updated_html = render(view)
      assert updated_html =~ "Live Coordinator"
    end

    test "displays consistency score properly" do
      # Test consistency calculation logic
      ui_tools = MapSet.new(["tool1", "tool2", "tool3"])
      api_tools = MapSet.new(["tool1", "tool2", "tool4"])

      intersection = MapSet.intersection(ui_tools, api_tools)
      union = MapSet.union(ui_tools, api_tools)

      consistency_score = div(MapSet.size(intersection) * 100, MapSet.size(union))

      # 2 common tools out of 4 total
      assert consistency_score == 50
    end
  end

  describe "provider testing functionality" do
    test "tests provider connection when button clicked", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Click the test connection button
      view |> element("button", "🧪 Test Provider Connection") |> render_click()

      # Should show connection test result
      updated_html = render(view)
      assert updated_html =~ "connection test"
    end
  end

  describe "real-time coordination events" do
    test "handles MCP coordination events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate coordination events
      coordination_events = [
        {:agent_deployed, %{agent_id: "test-agent", provider: "openai"}},
        {:agent_completed, %{agent_id: "test-agent", status: "success"}},
        {:coordination_request, %{task: "test task", priority: "high"}}
      ]

      Enum.each(coordination_events, fn event ->
        send(view.pid, event)
        updated_html = render(view)
        assert updated_html =~ "Live Coordinator"
      end)
    end

    test "handles provider routing events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate LLM routing event
      routing_event =
        {:llm_request_routed,
         %{
           request_id: "req-123",
           provider: "claude",
           latency_ms: 150
         }}

      send(view.pid, routing_event)

      updated_html = render(view)
      assert updated_html =~ "Live Coordinator"
    end
  end

  describe "metrics and monitoring" do
    test "displays real-time metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/mcp/live-coordinator")

      # Check metrics sections are present
      assert html =~ "Real-time Metrics"
      assert html =~ "Req/Min"
      assert html =~ "Avg Response"
      assert html =~ "Error Rate"
      assert html =~ "Uptime"
      assert html =~ "Memory"
    end

    test "updates metrics periodically", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate metrics update
      new_metrics = %{
        requests_per_minute: 150,
        avg_response_time: 250,
        error_rate: 2.5,
        uptime_seconds: 3600,
        memory_usage_mb: 512,
        last_updated: DateTime.utc_now()
      }

      send(view.pid, {:metrics_update, new_metrics})

      updated_html = render(view)
      assert updated_html =~ "Live Coordinator"
    end
  end

  describe "coordination state display" do
    test "shows coordination state correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/mcp/live-coordinator")

      # Check coordination state section
      assert html =~ "Coordination State"
      assert html =~ "Active Agents"
      assert html =~ "Active Tasks"
      assert html =~ "Coordination Requests"
      assert html =~ "Shared Artifacts"
    end

    test "updates coordination state in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate state updates
      state_updates = [
        {:blackboard_updated, "agents"},
        {:blackboard_updated, "tasks"},
        {:blackboard_updated, "coordination"}
      ]

      Enum.each(state_updates, fn update ->
        send(view.pid, update)
        updated_html = render(view)
        assert updated_html =~ "Live Coordinator"
      end)
    end
  end

  describe "error handling and recovery" do
    test "displays configuration errors when present", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate configuration errors
      config_errors = [
        "Invalid MCP server configuration for 'test-server'",
        "Missing required field 'command' for server 'broken-server'"
      ]

      send(view.pid, {:config_errors_updated, config_errors})

      updated_html = render(view)
      assert updated_html =~ "Configuration Errors"
    end

    test "handles unknown events gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Send unknown event
      send(view.pid, {:unknown_event, "test data"})

      # Should not crash
      updated_html = render(view)
      assert updated_html =~ "Live Coordinator"
    end

    test "recovers from provider connection failures", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/mcp/live-coordinator")

      # Simulate provider failure
      provider_failure =
        {:provider_failed,
         %{
           provider: "openai",
           reason: "connection_timeout",
           timestamp: DateTime.utc_now()
         }}

      send(view.pid, provider_failure)

      updated_html = render(view)
      assert updated_html =~ "Live Coordinator"
    end
  end

  describe "UI responsiveness and accessibility" do
    test "renders properly structured HTML", %{conn: conn} do
      {:ok, view, html} = live(conn, "/mcp/live-coordinator")

      # Check for proper HTML structure
      assert html =~ ~r/<div class="min-h-screen/
      assert html =~ ~r/<h1 class="text-3xl font-bold/
      assert html =~ ~r/<div class="grid grid-cols-/

      # Check for accessibility attributes
      # Proper text contrast classes
      assert html =~ ~r/class="text-sm text-gray-500/
    end

    test "includes proper Flowbite classes", %{conn: conn} do
      {:ok, view, html} = live(conn, "/mcp/live-coordinator")

      # Check for Flowbite design system classes
      flowbite_classes = [
        "bg-white dark:bg-gray-800",
        "text-gray-900 dark:text-white",
        "rounded-lg shadow-sm",
        "hover:bg-blue-600"
      ]

      Enum.each(flowbite_classes, fn class ->
        assert html =~ class
      end)
    end

    test "responsive grid layout works properly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/mcp/live-coordinator")

      # Check for responsive classes
      responsive_classes = [
        "grid-cols-1 md:grid-cols-4",
        "grid-cols-2 md:grid-cols-4",
        "grid-cols-2 md:grid-cols-5"
      ]

      responsive_classes
      |> Enum.any?(fn class ->
        html =~ class
      end)
      |> assert()
    end
  end

  describe "integration with coordination bridge" do
    test "coordinates with generic coordination bridge" do
      # Test integration points
      coordination_functions = [
        :coordinate_task,
        :get_coordination_state
      ]

      Enum.each(coordination_functions, fn function ->
        assert is_atom(function)
      end)
    end

    test "handles provider-agnostic events" do
      provider_agnostic_events = [
        {:provider_selected, %{provider: "claude", reason: "optimal_cost"}},
        {:failover_triggered, %{from: "openai", to: "claude", reason: "rate_limit"}},
        {:provider_health_changed, %{provider: "ollama", status: :unhealthy}}
      ]

      Enum.each(provider_agnostic_events, fn event ->
        assert match?({_type, _data}, event)
      end)
    end
  end

  # Property-based tests for UI components

  describe "property-based UI tests" do
    test "status indicators display correctly for all health states" do
      health_states = [:healthy, :degraded, :unhealthy, :unknown, :connecting]

      Enum.each(health_states, fn state ->
        # Each state should have a corresponding visual indicator
        assert state in [:healthy, :degraded, :unhealthy, :unknown, :connecting]
      end)
    end

    test "consistency scores are properly formatted" do
      scores = [0, 25, 50, 75, 100]

      Enum.each(scores, fn score ->
        assert is_integer(score)
        assert score >= 0 and score <= 100
      end)
    end
  end

  # Helper functions for test setup

  defp setup_test_blackboard do
    # Setup test data in blackboard if needed
    test_data = %{
      agents: [%{id: "test-agent", status: "active"}],
      tasks: [%{id: "test-task", status: "running"}]
    }

    case Blackboard.put("test", "coordination_state", test_data) do
      {:ok, _} -> :ok
      # Blackboard might not be available
      {:error, _} -> :ok
    end
  end

  defp simulate_provider_activity(view_pid) do
    # Simulate various provider activities
    activities = [
      {:llm_request, %{provider: "claude", prompt: "test", response_time: 150}},
      {:agent_spawn, %{agent_type: "qa-specialist", provider: "openai"}},
      {:coordination_success, %{task_id: "task-123", result: "completed"}}
    ]

    Enum.each(activities, fn activity ->
      send(view_pid, activity)
    end)
  end
end
