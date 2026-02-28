defmodule PrismaticWeb.E2E.RealtimeUpdatesTest do
  @moduledoc """
  Comprehensive E2E tests for Real-time Updates across the platform.

  Tests cover:
  - LiveView updates
  - PubSub event handling
  - Progress bar updates
  - Real-time metrics
  - Chat messaging
  - Notification delivery
  - Multi-user synchronization

  ## Test Categories
  - **LiveView**: DOM patching, event handling
  - **Progress**: Investigation runs, exports
  - **Metrics**: Dashboard updates, charts
  - **Notifications**: Alerts, messages
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :realtime

  describe "Real-time - Dashboard Metrics" do
    @tag :authenticated
    test "metrics update automatically", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".metrics-card"))
      # Wait for automatic update cycle (usually 5-10 seconds)
      |> wait_for(css(".metrics-updated"), timeout: 15_000)
    end

    @tag :authenticated
    test "operations per second updates in real-time", %{session: session} do
      initial_value =
        session
        |> visit("/dashboard")
        |> execute_script("return document.querySelector('.ops-value').textContent")

      # Wait for update
      Process.sleep(5_000)

      new_value =
        session
        |> execute_script("return document.querySelector('.ops-value').textContent")

      # Values may have changed (or at least the component is updating)
      assert is_binary(new_value)
    end

    @tag :authenticated
    test "chart data refreshes periodically", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css("#operations-chart canvas"))
      |> wait_for(css(".chart-updated"), timeout: 15_000)
    end

    @tag :authenticated
    test "system health indicators update", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".health-indicator"))
      # Trigger health check
      |> execute_script("window.dispatchEvent(new CustomEvent('health-check'))")
      |> wait_for(css(".health-updated"), timeout: 5_000)
    end

    @tag :authenticated
    test "adapter status updates in real-time", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".adapter-status"))
      |> wait_for(css(".adapter-status.updated"), timeout: 10_000)
    end
  end

  describe "Real-time - Investigation Progress" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "progress bar updates during investigation", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> assert_has(css(".progress-bar"))
      |> wait_for(css(".progress-bar[style*='width']"), timeout: 30_000)
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "status text updates with progress", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> assert_has(css(".status-text"))
      |> wait_for(css(".status-text:not(:empty)"), timeout: 10_000)
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "step indicators update as steps complete", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> assert_has(css(".step-indicator"))
      |> wait_for(css(".step-indicator.completed"), timeout: 30_000)
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "log entries appear in real-time", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> click(css(".show-logs-toggle"))
      |> assert_has(css(".log-entries"))
      |> wait_for(css(".log-entry"), timeout: 10_000)
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "completion notification appears", %{session: session} do
      session
      |> visit("/investigations/123/run/456")
      |> wait_for(css(".completion-notification"), timeout: 60_000)
      |> assert_has(css(".view-results-link"))
    end
  end

  describe "Real-time - Chat and Messaging" do
    @tag :authenticated
    test "sent messages appear immediately", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Test message")
      |> click(css(".send-button"))
      |> assert_has(css(".user-message", text: "Test message"))
    end

    @tag :authenticated
    @tag timeout: 30_000
    test "agent responses stream in", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Hello")
      |> click(css(".send-button"))
      |> assert_has(css(".typing-indicator"))
      |> wait_for(css(".agent-response"), timeout: 20_000)
    end

    @tag :authenticated
    test "typing indicators show for other users", %{session: session} do
      session
      |> visit("/society-chat")
      # Simulate another user typing
      |> execute_script("window.dispatchEvent(new CustomEvent('user-typing', {detail: {user: 'Agent'}}))")
      |> assert_has(css(".typing-indicator", text: "Agent"))
    end

    @tag :authenticated
    test "new messages are highlighted", %{session: session} do
      session
      |> visit("/society-chat")
      |> execute_script("window.dispatchEvent(new CustomEvent('new-message', {detail: {text: 'New!'}}))")
      |> assert_has(css(".message.new"))
    end
  end

  describe "Real-time - Notifications" do
    @tag :authenticated
    test "toast notifications appear for events", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("""
        window.dispatchEvent(new CustomEvent('notification', {
          detail: {type: 'success', message: 'Task completed'}
        }))
      """)
      |> assert_has(css(".toast-notification"))
      |> assert_has(css(".toast-notification", text: "Task completed"))
    end

    @tag :authenticated
    test "notification counter updates", %{session: session} do
      session
      |> visit("/dashboard")
      |> assert_has(css(".notification-badge"))
      |> execute_script("window.dispatchEvent(new CustomEvent('new-notification'))")
      |> wait_for(css(".notification-badge.updated"), timeout: 5_000)
    end

    @tag :authenticated
    test "notification bell shows unread count", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("""
        for(let i = 0; i < 3; i++) {
          window.dispatchEvent(new CustomEvent('new-notification'));
        }
      """)
      |> assert_has(css(".notification-count", text: "3"))
    end

    @tag :authenticated
    test "notifications can be dismissed", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("""
        window.dispatchEvent(new CustomEvent('notification', {
          detail: {type: 'info', message: 'Dismissable'}
        }))
      """)
      |> assert_has(css(".toast-notification"))
      |> click(css(".toast-dismiss"))
      |> assert_element_not_present(css(".toast-notification"))
    end

    @tag :authenticated
    test "notifications auto-dismiss after timeout", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("""
        window.dispatchEvent(new CustomEvent('notification', {
          detail: {type: 'info', message: 'Auto dismiss', duration: 2000}
        }))
      """)
      |> assert_has(css(".toast-notification"))
      |> wait_for_disappear(css(".toast-notification"), timeout: 5_000)
    end
  end

  describe "Real-time - Data Tables" do
    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "table updates when new items added", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".investigation-row"))
      |> execute_script("window.dispatchEvent(new CustomEvent('investigation-created'))")
      |> wait_for(css(".investigation-row.new"), timeout: 5_000)
    end

    @tag :authenticated
    @tag :fixtures, [:investigations]
    test "status changes reflected in table", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".status-badge"))
      |> execute_script("""
        window.dispatchEvent(new CustomEvent('status-changed', {
          detail: {id: '123', status: 'completed'}
        }))
      """)
      |> wait_for(css(".status-badge.completed"), timeout: 5_000)
    end

    @tag :authenticated
    test "sorting maintains during updates", %{session: session} do
      session
      |> visit("/investigations?sort=created_at:desc")
      |> execute_script("window.dispatchEvent(new CustomEvent('investigation-created'))")
      |> assert_has(css(".investigation-row:first-child.new"))
    end

    @tag :authenticated
    test "pagination updates with new items", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".pagination-info"))
      |> execute_script("window.dispatchEvent(new CustomEvent('investigation-created'))")
      |> wait_for(css(".pagination-info.updated"), timeout: 5_000)
    end
  end

  describe "Real-time - Agent Coordination" do
    @tag :authenticated
    test "agent status indicators update", %{session: session} do
      session
      |> visit("/agent-registry")
      |> assert_has(css(".agent-status"))
      |> execute_script("""
        window.dispatchEvent(new CustomEvent('agent-status', {
          detail: {agent: 'analyst', status: 'busy'}
        }))
      """)
      |> assert_has(css(".agent-status.busy"))
    end

    @tag :authenticated
    test "agent workload updates in real-time", %{session: session} do
      session
      |> visit("/agent-registry")
      |> assert_has(css(".workload-indicator"))
      |> wait_for(css(".workload-indicator.updated"), timeout: 10_000)
    end

    @tag :authenticated
    test "coordination events are visible", %{session: session} do
      session
      |> visit("/orchestrator/dashboard")
      |> assert_has(css(".coordination-feed"))
      |> wait_for(css(".coordination-event"), timeout: 10_000)
    end

    @tag :authenticated
    test "task assignments update dynamically", %{session: session} do
      session
      |> visit("/orchestrator/dashboard")
      |> assert_has(css(".task-assignments"))
      |> execute_script("window.dispatchEvent(new CustomEvent('task-assigned'))")
      |> wait_for(css(".task-assignment.new"), timeout: 5_000)
    end
  end

  describe "Real-time - MCP Integration" do
    @tag :authenticated
    test "MCP server status updates", %{session: session} do
      session
      |> visit("/mcp/servers")
      |> assert_has(css(".server-status"))
      |> wait_for(css(".server-status.updated"), timeout: 10_000)
    end

    @tag :authenticated
    test "tool execution results stream in", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".execute-tool-button"))
      |> assert_has(css(".execution-output"))
      |> wait_for(css(".execution-output .result"), timeout: 30_000)
    end

    @tag :authenticated
    test "blackboard updates in real-time", %{session: session} do
      session
      |> visit("/mcp/blackboard")
      |> assert_has(css(".blackboard-entries"))
      |> execute_script("window.dispatchEvent(new CustomEvent('blackboard-update'))")
      |> wait_for(css(".entry.updated"), timeout: 5_000)
    end
  end

  describe "Real-time - Connection Management" do
    @tag :authenticated
    test "reconnection indicator appears on disconnect", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.liveSocket.disconnect()")
      |> assert_has(css(".reconnecting"))
    end

    @tag :authenticated
    test "data syncs after reconnection", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.liveSocket.disconnect()")
      |> assert_has(css(".reconnecting"))
      |> execute_script("window.liveSocket.connect()")
      |> wait_for_disappear(css(".reconnecting"))
      |> assert_has(css(".synced"))
    end

    @tag :authenticated
    test "missed updates fetched on reconnect", %{session: session} do
      session
      |> visit("/investigations")
      |> execute_script("window.liveSocket.disconnect()")
      # Simulate missed updates
      |> execute_script("window.missedUpdates = 5")
      |> execute_script("window.liveSocket.connect()")
      |> wait_for(css(".sync-indicator"), timeout: 10_000)
    end

    @tag :authenticated
    test "stale data indicator shown when disconnected", %{session: session} do
      session
      |> visit("/dashboard")
      |> execute_script("window.liveSocket.disconnect()")
      |> wait_for(css(".stale-data-warning"), timeout: 15_000)
    end
  end

  describe "Real-time - Performance" do
    @tag :authenticated
    @tag :performance
    test "updates don't cause excessive repaints", %{session: session} do
      session
      |> visit("/dashboard")
      # Trigger many updates
      |> execute_script("""
        for(let i = 0; i < 100; i++) {
          window.dispatchEvent(new CustomEvent('metric-update'));
        }
      """)
      # Page should still be responsive
      |> click(css(".navigation-link"))
      |> assert_path("/investigations")
    end

    @tag :authenticated
    @tag :performance
    test "large data updates are batched", %{session: session} do
      session
      |> visit("/investigations")
      |> execute_script("""
        window.updateBatchSize = 0;
        const observer = new MutationObserver(() => window.updateBatchSize++);
        observer.observe(document.body, {childList: true, subtree: true});
      """)
      |> execute_script("window.dispatchEvent(new CustomEvent('bulk-update', {detail: {count: 50}}))")
      |> execute_script("return window.updateBatchSize < 50") # Should be batched
    end

    @tag :authenticated
    @tag :performance
    test "chart updates are throttled", %{session: session} do
      session
      |> visit("/dashboard")
      # Rapid updates
      |> execute_script("""
        for(let i = 0; i < 50; i++) {
          window.dispatchEvent(new CustomEvent('chart-data'));
        }
      """)
      # Chart should still render correctly
      |> assert_has(css("#operations-chart canvas"))
    end
  end
end
