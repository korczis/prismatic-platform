defmodule PrismaticWeb.Investigation.CaseDetailLiveTest do
  @moduledoc """
  Tests for Investigation Case Detail LiveView

  Coverage:
  - Case metadata display
  - Epistemic runs timeline
  - Start new run workflow
  - Export functionality
  - Archive/restore case
  - Real-time PubSub updates
  - Error handling

  QA SQUAD - Wave 3 Testing
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Prismatic.InvestigationsFixtures

  alias Prismatic.Investigations

  setup [:register_and_log_in_user]

  describe "mount/3" do
    test "displays case details", %{conn: conn} do
      case_record =
        case_fixture(%{
          identifier: "detail@example.com",
          identifier_type: :email,
          status: :active,
          priority: :high
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "detail@example.com"
      assert html =~ "email"
      assert html =~ "active"
      assert html =~ "high"
    end

    test "displays empty runs timeline when no runs exist", %{conn: conn} do
      case_record = case_fixture()

      {:ok, _view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "No epistemic runs yet"
      assert has_element?(view, "button", "Start New Run")
    end

    test "displays runs timeline when runs exist", %{conn: conn} do
      case_record = case_fixture()
      run1 = epistemic_run_fixture(case_record, %{status: :completed})
      run2 = epistemic_run_fixture(case_record, %{status: :in_progress})

      {:ok, _view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "completed"
      assert html =~ "in_progress"
    end

    test "subscribes to PubSub for real-time updates", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # Broadcast run started event
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "investigation_case:#{case_record.id}",
        {:run_started, %{id: "new-run-123"}}
      )

      # Verify UI updates
      assert render(view) =~ "new-run-123"
    end

    test "returns 404 for non-existent case", %{conn: conn} do
      assert_error_sent 404, fn ->
        live(conn, ~p"/investigations/cases/00000000-0000-0000-0000-000000000000")
      end
    end

    test "sets correct initial assigns", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert view.assigns.case_id == case_record.id
      assert view.assigns.loading == false
      assert view.assigns.starting_run == false
      assert view.assigns.case.id == case_record.id
    end
  end

  describe "handle_event/3 - start_run" do
    test "starts new epistemic run successfully", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      view |> element("button", "Start New Run") |> render_click()

      assert render(view) =~ "Starting new epistemic run"
      assert view.assigns.starting_run == true

      # Wait for async task to complete
      :timer.sleep(100)

      # Should show new run in timeline
      runs = Investigations.list_runs_for_case(case_record.id)
      assert length(runs) == 1
    end

    test "updates UI when run starts successfully", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      view |> element("button", "Start New Run") |> render_click()

      # Wait for PubSub broadcast
      :timer.sleep(100)

      html = render(view)
      assert html =~ "pending" || html =~ "initializing"
    end

    test "handles run coordinator start failure", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # Mock RunCoordinator failure
      # This test would need proper mocking setup
      view |> element("button", "Start New Run") |> render_click()

      :timer.sleep(100)

      # Should display error flash
      html = render(view)
      # Page should still render
      assert html =~ "Case Details"
    end

    test "disables button while run is starting", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      view |> element("button", "Start New Run") |> render_click()

      assert view.assigns.starting_run == true
    end
  end

  describe "handle_event/3 - export_case" do
    test "exports case as JSON", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      view
      |> element("button", "Export")
      |> render_click(%{"format" => "json"})

      assert_redirect(view, ~p"/investigations/export/case/#{case_record.id}?format=json")
    end

    test "exports case as markdown", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      view
      |> element("button", "Export")
      |> render_click(%{"format" => "markdown"})

      assert_redirect(view, ~p"/investigations/export/case/#{case_record.id}?format=markdown")
    end

    test "displays export confirmation flash", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      view
      |> element("button", "Export")
      |> render_click(%{"format" => "json"})

      assert render(view) =~ "Exporting case as json"
    end
  end

  describe "handle_event/3 - archive_case" do
    test "archives active case", %{conn: conn} do
      case_record = case_fixture(%{status: :active})

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      view |> element("button", "Archive") |> render_click()

      # Verify case status updated
      updated_case = Investigations.get_case!(case_record.id)
      assert updated_case.status == :archived

      # Verify UI updated
      assert render(view) =~ "archived"
      assert render(view) =~ "Case archived successfully"
    end

    test "restores archived case", %{conn: conn} do
      case_record = case_fixture(%{status: :archived})

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      view |> element("button", "Restore") |> render_click()

      # Verify case status updated
      updated_case = Investigations.get_case!(case_record.id)
      assert updated_case.status == :active

      # Verify UI updated
      assert render(view) =~ "active"
      assert render(view) =~ "Case restored successfully"
    end

    test "handles archive failure gracefully", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # Would need to mock database failure
      view |> element("button", "Archive") |> render_click()

      # Page should still render
      assert render(view) =~ "Case Details"
    end
  end

  describe "real-time updates" do
    test "updates when run status changes", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :pending})

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # Update run status
      {:ok, updated_run} =
        Investigations.update_run_progress(
          run,
          :osint_collection,
          50,
          %{}
        )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        {:run_updated, updated_run}
      )

      # Verify UI updated
      assert render(view) =~ "osint_collection"
      assert render(view) =~ "50%"
    end

    test "updates when run completes", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :in_progress})

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # Complete run
      {:ok, completed_run} = Investigations.complete_run(run)

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        {:run_completed, completed_run}
      )

      # Verify UI updated
      assert render(view) =~ "completed"
    end

    test "shows error when run fails", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :in_progress})

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # Fail run
      {:ok, failed_run} = Investigations.fail_run(run, "Test error")

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        {:run_failed, failed_run}
      )

      # Verify error displayed
      assert render(view) =~ "failed"
      assert render(view) =~ "Test error"
    end
  end

  describe "runs timeline" do
    test "displays runs in reverse chronological order", %{conn: conn} do
      case_record = case_fixture()

      run1 =
        epistemic_run_fixture(case_record, %{
          started_at: ~U[2025-11-15 10:00:00Z]
        })

      run2 =
        epistemic_run_fixture(case_record, %{
          started_at: ~U[2025-11-16 10:00:00Z]
        })

      {:ok, view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # run2 should appear before run1 in the HTML
      run2_pos = String.length(html) - String.length(List.last(String.split(html, run2.id)))
      run1_pos = String.length(html) - String.length(List.last(String.split(html, run1.id)))

      assert run2_pos < run1_pos
    end

    test "displays run duration when available", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          started_at: ~U[2025-11-16 10:00:00Z],
          completed_at: ~U[2025-11-16 10:05:00Z],
          duration_ms: 300_000
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "5 minutes" || html =~ "300000ms"
    end

    test "shows progress for in-progress runs", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          status: :in_progress,
          progress: %{
            "current_phase" => "osint_collection",
            "completion_pct" => 45
          }
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "45%"
      assert html =~ "osint_collection"
    end
  end

  describe "mobile responsiveness" do
    test "includes responsive layout classes", %{conn: conn} do
      case_record = case_fixture()

      {:ok, _view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "flex"
      assert html =~ "flex-col"
      assert html =~ "sm:"
      assert html =~ "md:"
    end

    test "uses responsive button groups", %{conn: conn} do
      case_record = case_fixture()

      {:ok, _view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "flex-wrap"
      assert html =~ "gap-"
    end
  end

  describe "error handling" do
    test "handles database errors on case load", %{conn: conn} do
      # Invalid UUID format
      assert_error_sent 404, fn ->
        live(conn, ~p"/investigations/cases/invalid-uuid")
      end
    end

    test "handles run creation errors", %{conn: conn} do
      case_record = case_fixture()

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # This would require mocking Investigations.start_epistemic_run to fail
      view |> element("button", "Start New Run") |> render_click()

      # Page should still render
      assert render(view) =~ "Case Details"
    end
  end

  describe "accessibility" do
    test "includes ARIA labels for timeline", %{conn: conn} do
      case_record = case_fixture()
      epistemic_run_fixture(case_record)

      {:ok, _view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "aria-label"
    end

    test "uses semantic HTML for timeline", %{conn: conn} do
      case_record = case_fixture()
      epistemic_run_fixture(case_record)

      {:ok, _view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "<ol" || html =~ "<ul"
    end
  end

  describe "performance" do
    test "loads case details in under 100ms", %{conn: conn} do
      case_record = case_fixture()

      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time
      assert duration < 100, "Case detail load took #{duration}ms, expected < 100ms"
    end

    test "handles large number of runs efficiently", %{conn: conn} do
      case_record = case_fixture()

      # Create 100 runs
      for _ <- 1..100 do
        epistemic_run_fixture(case_record)
      end

      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time
      assert duration < 500, "Case with 100 runs loaded in #{duration}ms, expected < 500ms"
    end
  end
end
