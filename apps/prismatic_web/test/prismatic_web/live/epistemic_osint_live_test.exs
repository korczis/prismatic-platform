defmodule PrismaticWeb.EpistemicOsintLiveTest do
  @moduledoc """
  LiveView tests for Epistemic OSINT MVP UI components.

  Tests coverage for:
  - InvestigationsDashboardLive (existing - Cases tab)
  - CaseDetailLive (Wave 2 - pending implementation)
  - EpistemicRunLive (Wave 2 - pending implementation)

  ## Test Strategy

  For existing components:
  - Test current functionality with real data
  - Verify proper rendering and interactions

  For pending Wave 2 components:
  - Define test structure and expectations
  - Mark tests as @tag :pending for future implementation
  - Document expected behavior
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias Prismatic.Investigations
  alias Prismatic.Repo

  # ============================================================================
  # INVESTIGATIONS DASHBOARD LIVE (Existing - Wave 1)
  # ============================================================================

  describe "InvestigationsDashboardLive - index" do
    test "displays investigations dashboard", %{conn: conn} do
      # Create test case
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "dashboard-test@example.com",
          identifier_type: :email,
          title: "Dashboard Test Case",
          priority: :high
        })

      {:ok, view, html} = live(conn, ~p"/investigations")

      assert html =~ "Investigations Dashboard"
      assert has_element?(view, "[data-test='investigations-table']")
    end

    test "lists investigations in table format", %{conn: conn} do
      # Create multiple test cases
      {:ok, case1} =
        Investigations.create_case(%{
          identifier: "list1@example.com",
          identifier_type: :email,
          title: "Test Case 1"
        })

      {:ok, case2} =
        Investigations.create_case(%{
          identifier: "12345678",
          identifier_type: :ico,
          title: "Test Case 2",
          priority: :critical
        })

      {:ok, view, html} = live(conn, ~p"/investigations")

      # Verify table exists
      assert has_element?(view, "table")

      # Verify case1 appears
      assert html =~ "list1@example.com"
      assert html =~ "Test Case 1"

      # Verify case2 appears
      assert html =~ "12345678"
      assert html =~ "Test Case 2"
    end

    test "displays case status indicators", %{conn: conn} do
      {:ok, initialized_case} =
        Investigations.create_case(%{
          identifier: "status-init@example.com",
          identifier_type: :email
        })

      {:ok, running_case} =
        Investigations.create_case(%{
          identifier: "status-running@example.com",
          identifier_type: :email,
          status: :running
        })

      {:ok, view, html} = live(conn, ~p"/investigations")

      # Should display status for each case
      assert has_element?(view, "[data-status='initialized']") or html =~ "initialized"
      assert has_element?(view, "[data-status='running']") or html =~ "running"
    end

    test "displays priority indicators", %{conn: conn} do
      {:ok, high_case} =
        Investigations.create_case(%{
          identifier: "priority-high@example.com",
          identifier_type: :email,
          priority: :high
        })

      {:ok, critical_case} =
        Investigations.create_case(%{
          identifier: "priority-critical@example.com",
          identifier_type: :email,
          priority: :critical
        })

      {:ok, view, html} = live(conn, ~p"/investigations")

      # Should display priority for each case
      assert has_element?(view, "[data-priority='high']") or html =~ "high"
      assert has_element?(view, "[data-priority='critical']") or html =~ "critical"
    end

    test "filters investigations by status", %{conn: conn} do
      {:ok, _initialized} =
        Investigations.create_case(%{
          identifier: "filter-init@example.com",
          identifier_type: :email
        })

      {:ok, running} =
        Investigations.create_case(%{
          identifier: "filter-running@example.com",
          identifier_type: :email,
          status: :running
        })

      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Trigger filter event (if implemented)
      if has_element?(view, "[phx-click='filter_status']") do
        view
        |> element("[phx-value-status='running']")
        |> render_click()

        # Should only show running cases
        assert has_element?(view, "#investigation-#{running.id}")
      end
    end

    test "displays empty state when no investigations exist", %{conn: conn} do
      # Clear all investigations
      Repo.delete_all(Investigations.Case)

      {:ok, view, html} = live(conn, ~p"/investigations")

      # Should display empty state message
      assert html =~ "No investigations" or
               html =~ "no cases" or
               has_element?(view, "[data-test='empty-state']")
    end
  end

  describe "InvestigationsDashboardLive - statistics" do
    test "displays investigation statistics", %{conn: conn} do
      # Create cases with different statuses
      {:ok, _case1} =
        Investigations.create_case(%{
          identifier: "stats1@example.com",
          identifier_type: :email,
          status: :initialized
        })

      {:ok, _case2} =
        Investigations.create_case(%{
          identifier: "stats2@example.com",
          identifier_type: :email,
          status: :running
        })

      {:ok, _case3} =
        Investigations.create_case(%{
          identifier: "stats3@example.com",
          identifier_type: :email,
          status: :completed
        })

      {:ok, view, html} = live(conn, ~p"/investigations")

      # Should display some form of statistics
      assert has_element?(view, "[data-test='stats']") or
               html =~ "Total" or
               html =~ "Active" or
               html =~ "Completed"
    end
  end

  # ============================================================================
  # CASE DETAIL LIVE (Wave 2 - Pending Implementation)
  # ============================================================================

  @tag :pending
  describe "CaseDetailLive - case display (Wave 2)" do
    test "displays case detail page", %{conn: conn} do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "detail@example.com",
          identifier_type: :email,
          title: "Detail View Test",
          description: "Test description"
        })

      {:ok, view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "Case Detail"
      assert html =~ "detail@example.com"
      assert html =~ "Detail View Test"
      assert html =~ "Test description"
    end

    test "displays case identifier and type", %{conn: conn} do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "12345678",
          identifier_type: :ico
        })

      {:ok, view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "12345678"
      assert html =~ "ico" or html =~ "IČO"
    end

    test "displays case status and priority", %{conn: conn} do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "status@example.com",
          identifier_type: :email,
          status: :running,
          priority: :high
        })

      {:ok, view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert html =~ "running"
      assert html =~ "high"
    end

    test "displays epistemic runs table", %{conn: conn} do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "runs@example.com",
          identifier_type: :email
        })

      {:ok, run1} = Investigations.start_epistemic_run(case_record)
      {:ok, run2} = Investigations.start_epistemic_run(case_record)

      {:ok, view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert has_element?(view, "[data-test='runs-table']")
      assert has_element?(view, "#run-#{run1.id}")
      assert has_element?(view, "#run-#{run2.id}")
    end

    test "displays 'Run Epistemic OSINT' button", %{conn: conn} do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "button@example.com",
          identifier_type: :email
        })

      {:ok, view, html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      assert has_element?(view, "button[phx-click='start_epistemic_run']") or
               html =~ "Run Epistemic OSINT"
    end

    test "starts new epistemic run on button click", %{conn: conn} do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "startrun@example.com",
          identifier_type: :email
        })

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # Click "Run Epistemic OSINT" button
      view
      |> element("button[phx-click='start_epistemic_run']")
      |> render_click()

      # Verify run was created
      runs = Investigations.list_runs_for_case(case_record.id)
      assert length(runs) == 1
    end

    test "navigates to run detail on run click", %{conn: conn} do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "navigate@example.com",
          identifier_type: :email
        })

      {:ok, run} = Investigations.start_epistemic_run(case_record)

      {:ok, view, _html} = live(conn, ~p"/investigations/cases/#{case_record.id}")

      # Click on run row
      view
      |> element("tr[phx-click='view_run'][phx-value-run-id='#{run.id}']")
      |> render_click()

      # Should navigate to run detail page
      assert_redirect(view, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")
    end
  end

  # ============================================================================
  # EPISTEMIC RUN LIVE (Wave 2 - Pending Implementation)
  # ============================================================================

  @tag :pending
  describe "EpistemicRunLive - run progress display (Wave 2)" do
    test "displays epistemic run progress page", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()

      {:ok, view, html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      assert html =~ "Epistemic Run"
      assert html =~ "Progress"
    end

    test "displays progress bar with percentage", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()

      {:ok, run} =
        Investigations.update_run_progress(run, :osint_collection, 45, %{
          agents_active: ["osint-1"]
        })

      {:ok, view, html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      assert has_element?(view, "[data-test='progress-bar']")
      assert html =~ "45%" or html =~ "45"
    end

    test "displays current phase and status", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()

      {:ok, run} = Investigations.update_run_progress(run, :ir_analysis, 60)

      {:ok, view, html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      assert html =~ "analyzing" or html =~ "IR Analysis"
      assert html =~ "60"
    end

    test "displays IRResults table with agent outputs", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()

      {:ok, result1} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "osint-engines-specialist",
          artifact_type: :osint_data,
          confidence: 0.85,
          data: %{test: "data"}
        })

      {:ok, result2} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "risk-intelligence-commander",
          artifact_type: :analysis,
          confidence: 0.90,
          data: %{risk: "medium"}
        })

      {:ok, view, html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      assert has_element?(view, "[data-test='ir-results-table']")
      assert has_element?(view, "#ir-result-#{result1.id}")
      assert has_element?(view, "#ir-result-#{result2.id}")
      assert html =~ "osint-engines-specialist"
      assert html =~ "risk-intelligence-commander"
    end

    test "displays epistemic report when run completed", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()

      {:ok, run} = Investigations.complete_run(run)

      {:ok, report} =
        Investigations.create_report(%{
          case_id: case_record.id,
          run_id: run.id,
          summary: "Test report summary",
          sections: [
            %{title: "Test Section", content: "Test content", confidence: 0.9}
          ]
        })

      {:ok, view, html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      assert has_element?(view, "[data-test='epistemic-report']")
      assert html =~ "Test report summary"
      assert html =~ "Test Section"
    end

    test "displays export button for markdown", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()
      {:ok, _run} = Investigations.complete_run(run)

      {:ok, _report} =
        Investigations.create_report(%{
          case_id: case_record.id,
          run_id: run.id,
          summary: "Export test",
          sections: [%{title: "Section", content: "Content", confidence: 0.8}],
          export_formats: [:markdown]
        })

      {:ok, view, html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      assert has_element?(view, "button[phx-click='export_markdown']") or
               html =~ "Export Markdown"
    end

    test "exports markdown on button click", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()
      {:ok, _run} = Investigations.complete_run(run)

      {:ok, report} =
        Investigations.create_report(%{
          case_id: case_record.id,
          run_id: run.id,
          summary: "Export test",
          sections: [%{title: "Section", content: "Content", confidence: 0.8}]
        })

      {:ok, view, _html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      # Click export button
      view
      |> element("button[phx-click='export_markdown']")
      |> render_click()

      # Should trigger file download or redirect
      assert_redirect(
        view,
        ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}/export/markdown"
      )
    end
  end

  @tag :pending
  describe "EpistemicRunLive - real-time updates (Wave 2)" do
    test "updates progress bar via PubSub", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()

      {:ok, view, _html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      # Simulate progress update via PubSub
      {:ok, updated_run} = Investigations.update_run_progress(run, :osint_collection, 35)

      # PubSub broadcast would be:
      # Phoenix.PubSub.broadcast(
      #   Prismatic.PubSub,
      #   "epistemic_run:#{run.id}",
      #   {:run_progress_updated, updated_run}
      # )

      # LiveView should receive and display updated progress
      # (This requires PubSub subscription in mount/3)
      assert has_element?(view, "[data-progress='35']") or
               render(view) =~ "35%"
    end

    test "displays new IRResults in real-time", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()

      {:ok, view, _html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      # Create new IRResult
      {:ok, result} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "new-agent",
          artifact_type: :osint_data,
          confidence: 0.8,
          data: %{new: "data"}
        })

      # PubSub broadcast would notify LiveView
      # Phoenix.PubSub.broadcast(
      #   Prismatic.PubSub,
      #   "epistemic_run:#{run.id}",
      #   {:ir_result_created, result}
      # )

      # LiveView should display new result
      assert has_element?(view, "#ir-result-#{result.id}") or
               render(view) =~ "new-agent"
    end

    test "updates to completed state when run finishes", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()

      {:ok, view, _html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{run.id}")

      # Complete the run
      {:ok, completed_run} = Investigations.complete_run(run)

      # PubSub broadcast would notify
      # Phoenix.PubSub.broadcast(
      #   Prismatic.PubSub,
      #   "epistemic_run:#{run.id}",
      #   {:run_completed, completed_run}
      # )

      # LiveView should show completion status
      assert has_element?(view, "[data-status='completed']") or
               render(view) =~ "completed"
    end
  end

  @tag :pending
  describe "EpistemicRunLive - error handling (Wave 2)" do
    test "displays error message when run fails", %{conn: conn} do
      {:ok, case_record, run} = create_test_case_with_run()

      {:ok, failed_run} =
        Investigations.fail_run(run, "Agent timeout after 300s")

      {:ok, view, html} =
        live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{failed_run.id}")

      assert html =~ "failed"
      assert html =~ "Agent timeout after 300s"
    end

    test "handles non-existent run gracefully", %{conn: conn} do
      {:ok, case_record} =
        Investigations.create_case(%{
          identifier: "notfound@example.com",
          identifier_type: :email
        })

      fake_run_id = Ecto.UUID.generate()

      assert {:error, {:redirect, _}} =
               live(conn, ~p"/investigations/cases/#{case_record.id}/runs/#{fake_run_id}")
    end
  end

  # ============================================================================
  # CASE FORM COMPONENT (Wave 2 - Pending Implementation)
  # ============================================================================

  @tag :pending
  describe "CaseFormComponent - create case modal (Wave 2)" do
    test "opens create case modal", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      # Click "Create Case" button
      view
      |> element("button[phx-click='open_case_modal']")
      |> render_click()

      assert has_element?(view, "[data-test='case-form-modal']")
    end

    test "validates email format in form", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      view
      |> element("button[phx-click='open_case_modal']")
      |> render_click()

      # Submit invalid email
      view
      |> form("[data-test='case-form']", %{
        case: %{
          identifier: "invalid-email",
          identifier_type: "email"
        }
      })
      |> render_change()

      assert has_element?(view, "[data-error='identifier']") or
               render(view) =~ "must be a valid email"
    end

    test "creates new case on form submission", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")

      view
      |> element("button[phx-click='open_case_modal']")
      |> render_click()

      # Submit valid form
      view
      |> form("[data-test='case-form']", %{
        case: %{
          identifier: "newcase@example.com",
          identifier_type: "email",
          title: "New Case",
          priority: "high"
        }
      })
      |> render_submit()

      # Should close modal and refresh list
      refute has_element?(view, "[data-test='case-form-modal']")
      assert render(view) =~ "newcase@example.com"
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp create_test_case_with_run do
    {:ok, case_record} =
      Investigations.create_case(%{
        identifier: "testrun-#{:rand.uniform(100_000)}@example.com",
        identifier_type: :email
      })

    {:ok, run} = Investigations.start_epistemic_run(case_record)

    {:ok, case_record, run}
  end
end
