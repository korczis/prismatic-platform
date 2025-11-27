defmodule PrismaticWeb.E2E.AgentDashboardTest do
  @moduledoc """
  Comprehensive E2E tests for Agent Dashboard.

  Tests cover:
  - Agent registry display
  - Agent status monitoring
  - Execution metrics visualization
  - Agent configuration management
  - Health check status
  - Performance history charts

  ## Test Categories
  - **Registry Display**: Agent list, status cards
  - **Status Monitoring**: Health checks, availability
  - **Metrics Visualization**: Execution stats, performance
  - **Configuration**: Agent settings management
  - **Performance**: Chart rendering, load times
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :dashboard
  @moduletag :agents

  describe "Agent Dashboard - Registry Display" do
    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "displays agent registry with grid layout", %{session: session} do
      session
      |> visit("/agents")
      |> assert_has(css("h1", text: "Agent Registry"))
      |> assert_has(css(".agent-registry"))
      |> assert_has(css(".agent-grid"))
      |> assert_load_time(1000)
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "agent cards show key information", %{session: session} do
      session
      |> visit("/agents")
      |> assert_has(css(".agent-card", count: :any))
      |> assert_has(css(".agent-name"))
      |> assert_has(css(".agent-status"))
      |> assert_has(css(".agent-type"))
      |> assert_has(css(".agent-version"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "displays total agent count", %{session: session} do
      session
      |> visit("/agents")
      |> assert_has(css(".total-agents"))
      |> assert_has(css(".active-agents"))
      |> assert_has(css(".available-agents"))

      total = get_total_agent_count(session)
      assert total > 0
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "filters agents by status", %{session: session} do
      session
      |> visit("/agents")
      |> click(css("#filter-status"))
      |> click(css("option[value='active']"))
      |> wait_for(css(".agent-card.status-active"))
      |> assert_element_not_present(css(".agent-card.status-idle"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "filters agents by type", %{session: session} do
      session
      |> visit("/agents")
      |> click(css("#filter-type"))
      |> click(css("option[value='osint']"))
      |> wait_for(css(".agent-card.type-osint"))
      |> assert_element_not_present(css(".agent-card.type-llm"))
    end
  end

  describe "Agent Dashboard - Status Monitoring" do
    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "displays agent health status badges", %{session: session} do
      session
      |> visit("/agents")
      |> assert_has(css(".health-badge.healthy"))
      |> assert_has(css(".health-badge", count: :any))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "shows last health check timestamp", %{session: session} do
      session
      |> visit("/agents")
      |> assert_has(css(".last-health-check"))

      timestamp = get_last_health_check(session)
      assert timestamp != nil
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "indicates agent availability", %{session: session} do
      session
      |> visit("/agents")
      |> assert_has(css(".availability-indicator.available"))
      |> assert_has(css(".availability-percentage"))

      availability = get_agent_availability(session)
      assert availability >= 0 and availability <= 100
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "displays error count for unhealthy agents", %{session: session} do
      session
      |> visit("/agents")
      |> assert_has(css(".agent-card.unhealthy .error-count"))

      # Verify error count is visible
      session
      |> assert_has(css(".error-badge"))
    end
  end

  describe "Agent Dashboard - Execution Metrics" do
    @tag :authenticated
    @tag :fixtures, [:users, :agents, :agent_executions]
    test "displays total executions metric", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card", count: 1))
      |> assert_has(css(".agent-detail-modal"))
      |> assert_has(css(".total-executions"))

      executions = get_total_executions(session)
      assert executions >= 0
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents, :agent_executions]
    test "displays success rate percentage", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card", count: 1))
      |> assert_has(css(".success-rate"))

      success_rate = get_success_rate(session)
      assert success_rate >= 0 and success_rate <= 100
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents, :agent_executions]
    test "displays average execution time", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card", count: 1))
      |> assert_has(css(".avg-execution-time"))

      avg_time = get_avg_execution_time(session)
      assert avg_time >= 0
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents, :agent_executions]
    test "displays recent executions list", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card", count: 1))
      |> assert_has(css(".recent-executions"))
      |> assert_has(css(".execution-row", count: :any))
      |> assert_has(css(".execution-timestamp"))
      |> assert_has(css(".execution-duration"))
      |> assert_has(css(".execution-status"))
    end
  end

  describe "Agent Dashboard - Configuration Management" do
    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "opens agent configuration modal", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card .config-button", count: 1))
      |> assert_has(css(".config-modal"))
      |> assert_has(css(".modal-title", text: "Agent Configuration"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "displays current configuration values", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card .config-button", count: 1))
      |> assert_has(css(".config-modal"))
      |> assert_has(css(".config-timeout"))
      |> assert_has(css(".config-retry-count"))
      |> assert_has(css(".config-priority"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "updates agent configuration", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card .config-button", count: 1))
      |> assert_has(css(".config-modal"))
      |> fill_in(text_field("Timeout"), with: "30000")
      |> click(button("Save Configuration"))
      |> assert_flash(:info, "Agent configuration updated")
      |> assert_element_not_present(css(".config-modal"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    test "validates configuration inputs", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card .config-button", count: 1))
      |> assert_has(css(".config-modal"))
      |> fill_in(text_field("Timeout"), with: "-100")
      |> click(button("Save Configuration"))
      |> assert_has(css(".error-message", text: "must be positive"))
    end
  end

  describe "Agent Dashboard - Performance History Charts" do
    @tag :authenticated
    @tag :fixtures, [:users, :agents, :agent_metrics]
    test "displays execution timeline chart", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card", count: 1))
      |> assert_has(css(".agent-detail-modal"))
      |> wait_for(css("canvas.execution-timeline-chart"), timeout: @chart_timeout)

      # Verify Chart.js canvas is rendered
      session
      |> assert_has(css("canvas.execution-timeline-chart"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents, :agent_metrics]
    test "displays success rate trend chart", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card", count: 1))
      |> wait_for(css("canvas.success-rate-chart"), timeout: @chart_timeout)

      # Verify chart renders
      session
      |> assert_has(css("canvas.success-rate-chart"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents, :agent_metrics]
    test "displays latency distribution chart", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card", count: 1))
      |> wait_for(css("canvas.latency-chart"), timeout: @chart_timeout)

      session
      |> assert_has(css("canvas.latency-chart"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents, :agent_metrics]
    test "charts update when time range changes", %{session: session} do
      session
      |> visit("/agents")
      |> click(css(".agent-card", count: 1))
      |> wait_for(css("canvas.execution-timeline-chart"))
      |> click(css("#time-range-select"))
      |> click(css("option[value='7d']"))
      |> wait_for(css(".chart-updated"), timeout: 3000)

      # Verify chart data refreshed
      session
      |> assert_has(css("canvas.execution-timeline-chart"))
    end
  end

  describe "Agent Dashboard - Real-Time Updates (LiveView)" do
    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    @tag :liveview
    test "receives real-time agent status updates", %{session: session} do
      session
      |> visit("/agents")
      |> wait_for(css("[data-phx-main]"))
      |> assert_has(css(".agent-status.idle"))

      # Wait for status change via PubSub
      session
      |> wait_for(css(".agent-status.active"), timeout: 10_000)
      |> assert_has(css(".agent-status.active"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    @tag :liveview
    test "execution metrics update in real-time", %{session: session} do
      initial_count = session
        |> visit("/agents")
        |> wait_for(css("[data-phx-main]"))
        |> click(css(".agent-card", count: 1))
        |> get_total_executions()

      # Wait for new execution
      session
      |> wait_for(css(".executions-updated"), timeout: 5000)

      new_count = get_total_executions(session)
      assert new_count >= initial_count
    end
  end

  describe "Agent Dashboard - Responsive Design" do
    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    @tag :responsive
    test "renders agent cards in mobile grid (375x667)", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/agents")
      |> assert_has(css(".agent-grid.mobile"))
      |> assert_has(css(".agent-card-compact"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    @tag :responsive
    test "renders agent cards in tablet grid (768x1024)", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/agents")
      |> assert_has(css(".agent-grid.tablet"))
      |> assert_has(css(".agent-card"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :agents]
    @tag :responsive
    test "renders full desktop layout (1920x1080)", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/agents")
      |> assert_has(css(".agent-grid.desktop"))
      |> assert_has(css(".agent-card-expanded"))
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_total_agent_count(session) do
    session
    |> execute_script("return parseInt(document.querySelector('.total-agents').textContent)")
  end

  defp get_last_health_check(session) do
    session
    |> execute_script("return document.querySelector('.last-health-check').textContent")
  end

  defp get_agent_availability(session) do
    session
    |> execute_script("return parseFloat(document.querySelector('.availability-percentage').textContent)")
  end

  defp get_total_executions(session) do
    session
    |> execute_script("return parseInt(document.querySelector('.total-executions').textContent)")
  end

  defp get_success_rate(session) do
    session
    |> execute_script("return parseFloat(document.querySelector('.success-rate').textContent)")
  end

  defp get_avg_execution_time(session) do
    session
    |> execute_script("return parseFloat(document.querySelector('.avg-execution-time').textContent)")
  end
end
