defmodule PrismaticWeb.E2E.OrchestratorDashboardTest do
  @moduledoc """
  Comprehensive E2E tests for Orchestrator Dashboard.

  Tests cover:
  - Workflow monitoring view
  - Job status visualization
  - Real-time progress updates
  - DAG visualization rendering
  - Resource utilization metrics
  - Error dashboard and alerts

  ## Test Categories
  - **Multi-Tab Interface**: Jobs, Workflows, Agents, Health tabs
  - **Real-Time Updates**: LiveView job progress, metrics
  - **Interactive Controls**: Pause/resume jobs, trigger workflows
  - **Performance Monitoring**: CPU, memory, network metrics
  - **Error Handling**: Failed jobs, alerts
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :dashboard
  @moduletag :orchestrator

  describe "Orchestrator Dashboard - Multi-Tab Interface" do
    @tag :authenticated
    test "dashboard renders with Jobs tab by default", %{session: session} do
      session
      |> visit("/admin/orchestrator")
      |> assert_has(css("h1", text: "Orchestrator Dashboard"))
      |> assert_has(css("[data-tab='jobs'].active"))
      |> assert_has(css("#job-monitoring"))
      |> assert_load_time(1000)
    end

    @tag :authenticated
    test "switches to Workflows tab", %{session: session} do
      session
      |> visit("/admin/orchestrator")
      |> click(css("[data-tab-btn='workflows']"))
      |> assert_path("/admin/orchestrator?tab=workflows")
      |> assert_has(css(".workflow-builder"))
      |> assert_has(css("h3", text: "Workflow Builder"))
    end

    @tag :authenticated
    test "switches to Agents tab", %{session: session} do
      session
      |> visit("/admin/orchestrator")
      |> click(css("[data-tab-btn='agents']"))
      |> assert_path("/admin/orchestrator?tab=agents")
      |> assert_has(css(".agent-registry"))
      |> assert_has(css("h3", text: "Agent Registry"))
    end

    @tag :authenticated
    test "switches to System Health tab", %{session: session} do
      session
      |> visit("/admin/orchestrator")
      |> click(css("[data-tab-btn='health']"))
      |> assert_path("/admin/orchestrator?tab=health")
      |> assert_has(css(".system-health"))
      |> assert_has(css(".cpu-usage"))
      |> assert_has(css(".memory-usage"))
      |> assert_has(css(".network-io"))
    end
  end

  describe "Orchestrator Dashboard - Metrics Summary" do
    @tag :authenticated
    test "displays key metrics cards", %{session: session} do
      session
      |> visit("/admin/orchestrator")
      |> assert_has(css(".metric-card", count: 4))
      |> assert_has(css(".metric-active-jobs"))
      |> assert_has(css(".metric-completed-today"))
      |> assert_has(css(".metric-avg-completion"))
      |> assert_has(css(".metric-success-rate"))
    end

    @tag :authenticated
    test "shows resource gauges in header", %{session: session} do
      session
      |> visit("/admin/orchestrator")
      |> assert_has(css(".resource-gauge.cpu"))
      |> assert_has(css(".resource-gauge.memory"))

      # Verify gauges show percentage values
      cpu_percent = get_gauge_value(session, ".resource-gauge.cpu")
      assert cpu_percent >= 0 and cpu_percent <= 100
    end

    @tag :authenticated
    test "refresh button updates metrics", %{session: session} do
      initial_value = session
        |> visit("/admin/orchestrator")
        |> get_metric_value(".metric-active-jobs")

      session
      |> click(button("Refresh"))
      |> wait_for(css(".metrics-updated"), timeout: 2000)

      # Metric value should be refreshed (may or may not change)
      new_value = get_metric_value(session, ".metric-active-jobs")
      assert new_value >= 0
    end
  end

  describe "Orchestrator Dashboard - Job Monitoring" do
    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    test "displays job list with proper columns", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=jobs")
      |> assert_has(css("table.job-list"))
      |> assert_has(css("th", text: "Job ID"))
      |> assert_has(css("th", text: "Workflow"))
      |> assert_has(css("th", text: "Status"))
      |> assert_has(css("th", text: "Progress"))
      |> assert_has(css("th", text: "Actions"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    test "job row displays status badge", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=jobs")
      |> assert_has(css(".job-status-badge.running"))
      |> assert_has(css(".job-status-badge.completed"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    test "job row displays progress bar", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=jobs")
      |> assert_has(css(".job-progress-bar"))
      |> assert_has(css(".progress-percentage"))

      # Verify progress is between 0-100%
      progress = get_first_job_progress(session)
      assert progress >= 0 and progress <= 100
    end

    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    test "clicking job opens detail modal", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=jobs")
      |> click(css(".job-row", count: 1))
      |> assert_has(css(".modal.job-detail"))
      |> assert_has(css(".modal-title", text: "Job Details"))
      |> assert_has(css(".job-id"))
      |> assert_has(css(".job-status"))
      |> assert_has(css(".job-progress"))
    end
  end

  describe "Orchestrator Dashboard - Job Actions" do
    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    test "pause running job", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=jobs")
      |> click(css(".job-row.running", count: 1))
      |> assert_has(css(".modal.job-detail"))
      |> click(button("Pause"))
      |> assert_flash(:info, "Job paused successfully")
      |> assert_has(css(".job-status-badge.paused"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    test "resume paused job", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=jobs")
      |> click(css(".job-row.paused", count: 1))
      |> assert_has(css(".modal.job-detail"))
      |> click(button("Resume"))
      |> assert_flash(:info, "Job resumed successfully")
      |> assert_has(css(".job-status-badge.running"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    test "cancel job shows confirmation and executes", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=jobs")
      |> click(css(".job-row.running", count: 1))
      |> assert_has(css(".modal.job-detail"))
      |> click(button("Cancel"))
      |> assert_flash(:info, "Job cancelled successfully")
      |> assert_element_not_present(css(".modal.job-detail"))
    end
  end

  describe "Orchestrator Dashboard - Real-Time Updates (LiveView)" do
    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    @tag :liveview
    test "receives real-time job status updates", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=jobs")
      |> wait_for(css("[data-phx-main]"))
      |> assert_has(css(".job-status-badge.running"))

      # Wait for LiveView update (simulated job completion)
      session
      |> wait_for(css(".job-status-badge.completed"), timeout: 10_000)
      |> assert_has(css(".job-status-badge.completed"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    @tag :liveview
    test "real-time progress bar updates", %{session: session} do
      initial_progress = session
        |> visit("/admin/orchestrator?tab=jobs")
        |> wait_for(css("[data-phx-main]"))
        |> get_first_job_progress()

      # Wait for progress update
      session
      |> wait_for(css(".progress-updated"), timeout: 5000)

      new_progress = get_first_job_progress(session)
      assert new_progress >= initial_progress
    end

    @tag :authenticated
    @tag :fixtures, [:users, :orchestrator_jobs]
    @tag :liveview
    test "metrics update in real-time", %{session: session} do
      session
      |> visit("/admin/orchestrator")
      |> wait_for(css("[data-phx-main]"))

      # Metrics should update via PubSub
      session
      |> wait_for(css(".metrics-updated"), timeout: 5000)
      |> assert_has(css(".metric-active-jobs"))
    end
  end

  describe "Orchestrator Dashboard - Workflow Management" do
    @tag :authenticated
    @tag :fixtures, [:users, :workflows]
    test "displays available workflows", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=workflows")
      |> assert_has(css(".workflow-card", count: :any))
      |> assert_has(css(".workflow-name"))
      |> assert_has(css(".workflow-description"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :workflows]
    test "trigger workflow creates new job", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=workflows")
      |> click(css(".workflow-card button", count: 1))
      |> assert_flash(:info, "Workflow triggered successfully")
      |> assert_has(css(".job-id"))
    end
  end

  describe "Orchestrator Dashboard - System Health" do
    @tag :authenticated
    test "displays CPU usage metrics", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=health")
      |> assert_has(css(".cpu-usage"))
      |> assert_has(css(".cpu-percent"))

      cpu_percent = get_cpu_usage(session)
      assert cpu_percent >= 0 and cpu_percent <= 100
    end

    @tag :authenticated
    test "displays memory usage metrics", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=health")
      |> assert_has(css(".memory-usage"))
      |> assert_has(css(".memory-percent"))

      memory_percent = get_memory_usage(session)
      assert memory_percent >= 0 and memory_percent <= 100
    end

    @tag :authenticated
    test "displays system status indicators", %{session: session} do
      session
      |> visit("/admin/orchestrator?tab=health")
      |> assert_has(css(".system-status"))
      |> assert_has(css(".uptime"))
      |> assert_has(css(".process-count"))
      |> assert_has(css(".load-average"))
      |> assert_has(css(".health-badge"))
    end
  end

  describe "Orchestrator Dashboard - Performance" do
    @tag :authenticated
    @tag :perf
    test "dashboard loads within 1 second SLA", %{session: session} do
      {duration, session} =
        measure_time(session, fn s ->
          s
          |> visit("/admin/orchestrator")
          |> wait_for(css(".orchestrator-dashboard"))
        end)

      assert duration < 1000,
             "Dashboard load exceeded SLA: #{duration}ms (expected < 1000ms)"

      session
    end

    @tag :authenticated
    @tag :perf
    test "tab switching is instant (<200ms)", %{session: session} do
      session
      |> visit("/admin/orchestrator")

      {duration, session} =
        measure_time(session, fn s ->
          s
          |> click(css("[data-tab-btn='workflows']"))
          |> wait_for(css(".workflow-builder"))
        end)

      assert duration < 200, "Tab switch too slow: #{duration}ms"

      session
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_gauge_value(session, selector) do
    session
    |> execute_script("return parseFloat(document.querySelector('#{selector}').dataset.value)")
  end

  defp get_metric_value(session, selector) do
    session
    |> execute_script("return parseInt(document.querySelector('#{selector}').textContent)")
  end

  defp get_first_job_progress(session) do
    session
    |> execute_script("return parseInt(document.querySelector('.job-progress-bar').dataset.progress)")
  end

  defp get_cpu_usage(session) do
    session
    |> execute_script("return parseFloat(document.querySelector('.cpu-percent').textContent)")
  end

  defp get_memory_usage(session) do
    session
    |> execute_script("return parseFloat(document.querySelector('.memory-percent').textContent)")
  end
end
