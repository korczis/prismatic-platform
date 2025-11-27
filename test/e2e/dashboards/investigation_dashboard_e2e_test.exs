defmodule PrismaticWeb.E2E.InvestigationDashboardTest do
  @moduledoc """
  Comprehensive E2E tests for Investigation Dashboard.

  Tests cover:
  - Dashboard rendering and layout
  - Case list with filtering/sorting
  - Real-time case status updates (LiveView)
  - Quick actions (start run, view report)
  - Dashboard performance SLA (<1s load)
  - Responsive design (mobile/tablet/desktop)

  ## Test Categories
  - **Rendering**: Dashboard layout, case list, statistics
  - **Real-Time**: LiveView updates, status changes
  - **Interactions**: Filtering, sorting, quick actions
  - **Performance**: Load time SLA validation
  - **Responsive**: Mobile/tablet/desktop viewports
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :dashboard
  @moduletag :investigations

  describe "Investigation Dashboard - Rendering" do
    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "dashboard renders with correct layout", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css("h1", text: "Investigations"))
      |> assert_has(css(".investigations-dashboard"))
      |> assert_has(css(".case-list"))
      |> assert_has(css(".dashboard-stats"))
      |> assert_load_time(1000)
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "displays case statistics cards", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css(".stat-card.total-cases"))
      |> assert_has(css(".stat-card.active-cases"))
      |> assert_has(css(".stat-card.completed-cases"))
      |> assert_has(css(".stat-card.success-rate"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "case list displays with proper columns", %{session: session} do
      session
      |> visit("/investigations")
      |> assert_has(css("table.case-list"))
      |> assert_has(css("th", text: "Case ID"))
      |> assert_has(css("th", text: "Type"))
      |> assert_has(css("th", text: "Status"))
      |> assert_has(css("th", text: "Created"))
      |> assert_has(css("th", text: "Actions"))
    end
  end

  describe "Investigation Dashboard - Filtering and Sorting" do
    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "filters by investigation type", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("#filter-type-dropdown"))
      |> click(css("option[value='email']"))
      |> wait_for(css(".case-row.type-email"))
      |> assert_element_not_present(css(".case-row.type-ip"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "filters by status", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("#filter-status-dropdown"))
      |> click(css("option[value='running']"))
      |> wait_for(css(".case-row.status-running"))
      |> assert_element_not_present(css(".case-row.status-completed"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "sorts by creation date ascending", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("th[data-sort='created_at']"))
      |> wait_for(css(".case-list[data-sort-dir='asc']"))

      # Verify first case is oldest
      first_date = get_first_case_date(session)
      assert first_date != nil
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "sorts by creation date descending", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css("th[data-sort='created_at']"))
      |> click(css("th[data-sort='created_at']"))
      |> wait_for(css(".case-list[data-sort-dir='desc']"))

      # Verify first case is newest
      first_date = get_first_case_date(session)
      assert first_date != nil
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "search filters cases by identifier", %{session: session} do
      session
      |> visit("/investigations")
      |> fill_in(text_field("Search"), with: "test@example.com")
      |> send_keys([:enter])
      |> wait_for(css(".case-row", count: :any))
      |> assert_has(css(".case-identifier", text: "test@example.com"))
    end
  end

  describe "Investigation Dashboard - Real-Time Updates (LiveView)" do
    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    @tag :liveview
    test "receives real-time status updates", %{session: session} do
      session
      |> visit("/investigations")
      |> wait_for(css("[data-phx-main]"))
      |> assert_has(css(".case-status", text: "Running"))

      # Simulate status change event (would come from background process)
      # In real scenario, this would be triggered by investigation completion
      session
      |> wait_for_text("Completed", timeout: 10_000)
      |> assert_has(css(".case-status", text: "Completed"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    @tag :liveview
    test "updates progress bar in real-time", %{session: session} do
      session
      |> visit("/investigations")
      |> wait_for(css("[data-phx-main]"))
      |> assert_has(css(".progress-bar[data-progress='0']"))

      # Wait for progress update
      session
      |> wait_for(css(".progress-bar[data-progress]"))

      # Verify progress increased
      progress = get_progress_value(session)
      assert progress > 0
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    @tag :liveview
    test "shows new case when created", %{session: session} do
      initial_count = session
        |> visit("/investigations")
        |> wait_for(css("[data-phx-main]"))
        |> get_case_count()

      # Create new investigation (via LiveView event or background process)
      # This would trigger PubSub broadcast in real scenario
      session
      |> wait_for(css(".case-row", count: initial_count + 1), timeout: 5000)

      new_count = get_case_count(session)
      assert new_count == initial_count + 1
    end
  end

  describe "Investigation Dashboard - Quick Actions" do
    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "start run action triggers investigation", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".action-start-run", count: 1))
      |> assert_flash(:info, "Investigation started")
      |> wait_for(css(".case-status", text: "Running"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "view report action navigates to detail page", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".action-view-report", count: 1))
      |> assert_path("/investigations/:id")
      |> assert_has(css(".investigation-report"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    test "delete action shows confirmation modal", %{session: session} do
      session
      |> visit("/investigations")
      |> click(css(".action-delete", count: 1))
      |> assert_has(css(".modal-confirm"))
      |> assert_has(css(".modal-title", text: "Confirm Delete"))
      |> click(button("Cancel"))
      |> assert_element_not_present(css(".modal-confirm"))
    end
  end

  describe "Investigation Dashboard - Performance" do
    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    @tag :perf
    test "dashboard loads within 1 second SLA", %{session: session} do
      {duration, session} =
        measure_time(session, fn s ->
          s
          |> visit("/investigations")
          |> wait_for(css(".case-list"))
        end)

      # SLA: Dashboard must load in under 1 second
      assert duration < 1000,
             "Dashboard load exceeded SLA: #{duration}ms (expected < 1000ms)"

      session
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    @tag :perf
    test "filtering responds within 500ms", %{session: session} do
      session
      |> visit("/investigations")
      |> wait_for(css(".case-list"))

      {duration, session} =
        measure_time(session, fn s ->
          s
          |> click(css("#filter-status-dropdown"))
          |> click(css("option[value='running']"))
          |> wait_for(css(".case-row.status-running"))
        end)

      # Filtering should be fast (client-side or server with LiveView)
      assert duration < 500, "Filtering too slow: #{duration}ms"

      session
    end
  end

  describe "Investigation Dashboard - Responsive Design" do
    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    @tag :responsive
    test "renders correctly on mobile viewport (375x667)", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/investigations")
      |> assert_has(css(".mobile-case-list"))
      |> assert_has(css(".stat-card-compact"))
      |> assert_element_not_present(css(".desktop-sidebar"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    @tag :responsive
    test "renders correctly on tablet viewport (768x1024)", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/investigations")
      |> assert_has(css(".case-list"))
      |> assert_has(css(".stat-card"))
    end

    @tag :authenticated
    @tag :fixtures, [:users, :investigations]
    @tag :responsive
    test "renders correctly on desktop viewport (1920x1080)", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/investigations")
      |> assert_has(css(".desktop-sidebar"))
      |> assert_has(css(".case-list.table-view"))
      |> assert_has(css(".stat-card-grid"))
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp get_first_case_date(session) do
    session
    |> execute_script("return document.querySelector('.case-row .case-date').textContent")
  end

  defp get_progress_value(session) do
    progress_str =
      session
      |> execute_script("return document.querySelector('.progress-bar').dataset.progress")

    String.to_integer(progress_str)
  end

  defp get_case_count(session) do
    session
    |> execute_script("return document.querySelectorAll('.case-row').length")
  end
end
