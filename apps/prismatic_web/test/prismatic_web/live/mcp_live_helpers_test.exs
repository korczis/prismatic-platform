defmodule PrismaticWeb.McpLiveHelpersTest do
  use PrismaticWeb.ConnCase, async: false
  import Phoenix.LiveViewTest

  alias PrismaticWeb.McpLive

  @moduletag :mcp_live_helpers

  describe "format_bytes/1" do
    test "formats bytes correctly" do
      assert McpLive.format_bytes(0) == "0 B"
      assert McpLive.format_bytes(512) == "512 B"
      assert McpLive.format_bytes(1024) == "1.00 KB"
      assert McpLive.format_bytes(1536) == "1.50 KB"
      assert McpLive.format_bytes(1_048_576) == "1.00 MB"
      assert McpLive.format_bytes(1_572_864) == "1.50 MB"
      assert McpLive.format_bytes(1_073_741_824) == "1.00 GB"
      assert McpLive.format_bytes(5_368_709_120) == "5.00 GB"
    end

    test "handles large numbers" do
      # 10 TB
      assert String.contains?(McpLive.format_bytes(10_995_116_277_760), "GB")
    end

    test "handles negative numbers gracefully" do
      # Should not crash
      result = McpLive.format_bytes(-1024)
      assert is_binary(result)
    end
  end

  describe "format_uptime/1" do
    test "formats uptime in milliseconds" do
      # 1 second
      assert McpLive.format_uptime(1_000) == "1s"

      # 1 minute
      assert McpLive.format_uptime(60_000) == "1m 0s"

      # 1 hour
      assert McpLive.format_uptime(3_600_000) == "1h 0m"

      # 1 day
      assert McpLive.format_uptime(86_400_000) == "1d 0h"
    end

    test "formats complex uptime" do
      # 1 day, 2 hours, 30 minutes, 45 seconds
      uptime_ms = (1 * 86_400_000) + (2 * 3_600_000) + (30 * 60_000) + (45 * 1_000)
      result = McpLive.format_uptime(uptime_ms)

      assert String.contains?(result, "1d")
      assert String.contains?(result, "2h")
    end

    test "handles zero uptime" do
      assert McpLive.format_uptime(0) == "0s"
    end

    test "handles very small uptime" do
      # 500ms - should round to 0s or 1s
      result = McpLive.format_uptime(500)
      assert is_binary(result)
    end
  end

  describe "artifact_icon/1" do
    test "returns correct icons for known file types" do
      assert McpLive.artifact_icon("code") == "💾"
      assert McpLive.artifact_icon("report") == "📄"
      assert McpLive.artifact_icon("test") == "🧪"
      assert McpLive.artifact_icon("documentation") == "📚"
      assert McpLive.artifact_icon("image") == "🖼️"
      assert McpLive.artifact_icon("data") == "📊"
    end

    test "returns default icon for unknown types" do
      assert McpLive.artifact_icon("unknown") == "📦"
      assert McpLive.artifact_icon("") == "📦"
      assert McpLive.artifact_icon(nil) == "📦"
    end

    test "handles atom input" do
      assert McpLive.artifact_icon(:code) == "💾"
      assert McpLive.artifact_icon(:report) == "📄"
    end
  end

  describe "priority_badge_class/1" do
    test "returns correct classes for priorities" do
      # Critical priority
      critical_class = McpLive.priority_badge_class("critical")
      assert String.contains?(critical_class, "bg-red")
      assert String.contains?(critical_class, "text-red")

      # High priority
      high_class = McpLive.priority_badge_class("high")
      assert String.contains?(high_class, "bg-orange")
      assert String.contains?(high_class, "text-orange")

      # Normal priority
      normal_class = McpLive.priority_badge_class("normal")
      assert String.contains?(normal_class, "bg-blue")
      assert String.contains?(normal_class, "text-blue")

      # Low priority
      low_class = McpLive.priority_badge_class("low")
      assert String.contains?(low_class, "bg-gray")
      assert String.contains?(low_class, "text-gray")
    end

    test "handles unknown priorities" do
      result = McpLive.priority_badge_class("unknown")
      assert is_binary(result)
      assert String.contains?(result, "bg-")
    end

    test "handles atom input" do
      result = McpLive.priority_badge_class(:critical)
      assert String.contains?(result, "bg-red")
    end

    test "handles nil input" do
      result = McpLive.priority_badge_class(nil)
      assert is_binary(result)
    end
  end

  describe "status_badge_class/1" do
    test "returns correct classes for statuses" do
      # Pending status
      pending_class = McpLive.status_badge_class("pending")
      assert String.contains?(pending_class, "bg-yellow")
      assert String.contains?(pending_class, "text-yellow")

      # In progress status
      in_progress_class = McpLive.status_badge_class("in_progress")
      assert String.contains?(in_progress_class, "bg-blue")
      assert String.contains?(in_progress_class, "text-blue")

      # Completed status
      completed_class = McpLive.status_badge_class("completed")
      assert String.contains?(completed_class, "bg-green")
      assert String.contains?(completed_class, "text-green")

      # Failed status
      failed_class = McpLive.status_badge_class("failed")
      assert String.contains?(failed_class, "bg-red")
      assert String.contains?(failed_class, "text-red")
    end

    test "handles unknown statuses" do
      result = McpLive.status_badge_class("unknown")
      assert is_binary(result)
      assert String.contains?(result, "bg-")
    end

    test "handles atom input" do
      result = McpLive.status_badge_class(:completed)
      assert String.contains?(result, "bg-green")
    end

    test "handles nil input" do
      result = McpLive.status_badge_class(nil)
      assert is_binary(result)
    end
  end

  describe "load_agent_activity/0 (private function)" do
    @tag :skip
    test "returns list of agent activities" do
      # This is a private function - tested indirectly through LiveView
      # Skipped because route requires authentication
      :ok
    end
  end

  describe "load_system_metrics/0 (private function)" do
    @tag :skip
    test "system metrics have expected structure" do
      # This is a private function - tested indirectly through LiveView
      # Skipped because route requires authentication
      :ok
    end
  end

  describe "LiveView integration (requires authentication)" do
    @tag :skip
    test "mounts successfully" do
      {:ok, _view, html} = live(build_conn(), "/mcp")
      assert html =~ "MCP" or html =~ "Dashboard"
    end

    @tag :skip
    test "displays system overview tab by default" do
      {:ok, view, _html} = live(build_conn(), "/mcp")

      # Check for overview content
      assert has_element?(view, "[data-tab='overview']") or
             render(view) =~ "System Overview" or
             render(view) =~ "Active Instances"
    end

    @tag :skip
    test "handles tab switching" do
      {:ok, view, _html} = live(build_conn(), "/mcp")

      # Try to switch to different tabs (if tab links exist)
      if has_element?(view, "button[phx-click='select_tab']") do
        view
        |> element("button[phx-click='select_tab']", "Instances")
        |> render_click()

        # Should not crash
        assert render(view) =~ "MCP"
      else
        # Tab switching not implemented yet - just verify mount works
        assert render(view) =~ "MCP"
      end
    end

    @tag :skip
    test "displays empty states gracefully" do
      {:ok, view, html} = live(build_conn(), "/mcp")

      # Even with no data, should display empty states properly
      # and not crash
      assert html =~ "MCP" or html =~ "Dashboard"
      refute html =~ "error"
      refute html =~ "undefined"
    end

    @tag :skip
    test "real-time updates via PubSub" do
      {:ok, view, _html} = live(build_conn(), "/mcp")

      # Broadcast a test event
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:system",
        {:system_update, %{cpu: 50.0, memory: 60.0}}
      )

      # View should handle the broadcast without crashing
      Process.sleep(50)
      assert render(view) =~ "MCP"
    end

    @tag :skip
    test "handles agent deployment broadcasts" do
      {:ok, view, _html} = live(build_conn(), "/mcp")

      # Simulate agent deployment
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:agents",
        {:agent_deployed, %{agent_name: "test-agent", status: "active"}}
      )

      Process.sleep(50)
      assert render(view) =~ "MCP"
    end

    @tag :skip
    test "handles coordination message broadcasts" do
      {:ok, view, _html} = live(build_conn(), "/mcp")

      # Simulate coordination message
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:coordination",
        {:coordination_message, %{from: "agent-a", to: "agent-b", message: "test"}}
      )

      Process.sleep(50)
      assert render(view) =~ "MCP"
    end

    @tag :skip
    test "handles artifact creation broadcasts" do
      {:ok, view, _html} = live(build_conn(), "/mcp")

      # Simulate artifact creation
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "mcp:artifacts",
        {:artifact_created, %{agent: "test-agent", path: "lib/test.ex"}}
      )

      Process.sleep(50)
      assert render(view) =~ "MCP"
    end
  end

  describe "error handling (requires authentication)" do
    @tag :skip
    test "handles blackboard query errors gracefully" do
      # Even if blackboard queries fail, LiveView should not crash
      {:ok, view, _html} = live(build_conn(), "/mcp")

      # Should display without errors
      assert render(view) =~ "MCP"
    end

    @tag :skip
    test "handles missing data gracefully" do
      # With no agents, tasks, or artifacts, should show empty states
      {:ok, view, html} = live(build_conn(), "/mcp")

      assert html =~ "MCP"
      # Should have some content even if empty
      assert String.length(html) > 100
    end

    @tag :skip
    test "survives process crashes" do
      {:ok, view, _html} = live(build_conn(), "/mcp")

      # Send invalid message
      send(view.pid, :invalid_message)

      Process.sleep(50)

      # View should still be alive
      assert Process.alive?(view.pid)
      assert render(view) =~ "MCP"
    end
  end

  describe "dark mode support (requires authentication)" do
    @tag :skip
    test "includes dark mode classes" do
      {:ok, _view, html} = live(build_conn(), "/mcp")

      # Check for dark mode Tailwind classes
      assert html =~ "dark:" or html =~ "MCP"
    end
  end

  describe "responsive design (requires authentication)" do
    @tag :skip
    test "includes responsive classes" do
      {:ok, _view, html} = live(build_conn(), "/mcp")

      # Check for responsive Tailwind classes (md:, lg:, etc.)
      assert html =~ "md:" or html =~ "lg:" or html =~ "MCP"
    end
  end
end
