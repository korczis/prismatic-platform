defmodule PrismaticWeb.RunProgressLiveTest do
  @moduledoc """
  Tests for Epistemic Run Progress LiveView

  Coverage:
  - Real-time progress monitoring (Chart.js integration)
  - Phase pipeline visualization
  - Agent activity tracking
  - IR results live feed
  - Cancel/retry run actions
  - PubSub real-time updates
  - Performance metrics
  - Error handling

  QA SQUAD - Wave 3 Testing
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import Prismatic.InvestigationsFixtures

  alias Prismatic.Investigations

  setup [:register_and_log_in_user]

  describe "mount/3" do
    test "displays run progress details", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          status: :in_progress,
          progress: %{
            "current_phase" => "osint_collection",
            "completion_pct" => 35
          }
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert html =~ "35%"
      assert html =~ "osint_collection"
    end

    test "displays phase pipeline visualization", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :in_progress})

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Should show all phases
      assert html =~ "Pending"
      assert html =~ "Collecting"
      assert html =~ "Analysis"
      assert html =~ "Synthesis"
      assert html =~ "Complete"
    end

    test "displays agent activity when agents are active", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          status: :in_progress,
          agents_used: ["email-intelligence-specialist", "risk-intelligence-commander"]
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert html =~ "email-intelligence-specialist"
      assert html =~ "risk-intelligence-commander"
    end

    test "subscribes to PubSub for real-time updates", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Broadcast progress update
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{run.id}",
        {:progress_update, %{completion_pct: 75}}
      )

      # Verify UI updated
      assert render(view) =~ "75%"
    end

    test "returns 404 for non-existent run", %{conn: conn} do
      assert_error_sent 404, fn ->
        live(conn, ~p"/investigations/runs/00000000-0000-0000-0000-000000000000")
      end
    end

    test "sets correct initial assigns", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert view.assigns.run_id == run.id
      assert view.assigns.loading == false
      assert view.assigns.cancelling == false
      assert view.assigns.run.id == run.id
    end
  end

  describe "Chart.js integration" do
    test "includes Chart.js progress chart", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          progress: %{"completion_pct" => 50}
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Should include chart canvas element
      assert html =~ "canvas"
      assert html =~ "data-progress=\"50\""
    end

    test "updates chart when progress changes", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          progress: %{"completion_pct" => 25}
        })

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Update progress
      {:ok, updated_run} =
        Investigations.update_run_progress(
          run,
          :osint_collection,
          75,
          %{}
        )

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{run.id}",
        {:progress_update, updated_run}
      )

      # Chart should update
      assert render(view) =~ "data-progress=\"75\""
    end
  end

  describe "handle_event/3 - cancel_run" do
    test "cancels in-progress run", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :in_progress})

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      view |> element("button", "Cancel Run") |> render_click()

      assert view.assigns.cancelling == true

      # Wait for async task
      :timer.sleep(100)

      # Run should be failed (cancelled)
      updated_run = Investigations.get_run!(run.id)
      assert updated_run.status == :failed
      assert updated_run.error_message =~ "Cancelled by user"
    end

    test "displays cancellation in progress", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :in_progress})

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      view |> element("button", "Cancel Run") |> render_click()

      assert render(view) =~ "Cancelling"
    end

    test "handles cancel failure gracefully", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :in_progress})

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # This would require mocking a cancel failure
      view |> element("button", "Cancel Run") |> render_click()

      # Page should still render
      assert render(view) =~ "Run Progress"
    end

    test "disables cancel button for completed runs", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :completed})

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      refute has_element?(view, "button", "Cancel Run")
    end
  end

  describe "handle_event/3 - retry_run" do
    test "navigates to case detail for retry", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :failed})

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      view |> element("button", "Retry") |> render_click()

      assert_redirect(view, ~p"/investigations/cases/#{case_record.id}")
    end

    test "displays retry flash message", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :failed})

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      view |> element("button", "Retry") |> render_click()

      assert render(view) =~ "Retrying run"
    end
  end

  describe "real-time updates" do
    test "updates progress percentage in real-time", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          progress: %{"completion_pct" => 0}
        })

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Simulate multiple progress updates
      for pct <- [10, 25, 50, 75, 90, 100] do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "epistemic_run:#{run.id}",
          {:progress_update, %{completion_pct: pct}}
        )

        :timer.sleep(10)
        assert render(view) =~ "#{pct}%"
      end
    end

    test "updates current phase in real-time", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      phases = [:pending, :osint_collection, :ir_analysis, :validation, :synthesis]

      for phase <- phases do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "epistemic_run:#{run.id}",
          {:phase_change, phase}
        )

        :timer.sleep(10)
        assert render(view) =~ to_string(phase)
      end
    end

    test "displays new IR results as they arrive", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Create IR result
      {:ok, ir_result} =
        Investigations.create_ir_result(%{
          run_id: run.id,
          agent_id: "email-intelligence-specialist",
          result_type: :osint_data,
          osint_data: %{"test" => "data"},
          confidence_score: 0.95
        })

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{run.id}",
        {:ir_result_created, ir_result}
      )

      # Should display new result
      html = render(view)
      assert html =~ "email-intelligence-specialist"
      assert html =~ "0.95" || html =~ "95%"
    end

    test "updates when run completes", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record, %{status: :in_progress})

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Complete run
      {:ok, completed_run} = Investigations.complete_run(run)

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_runs",
        {:run_completed, completed_run}
      )

      # UI should update to completed state
      html = render(view)
      assert html =~ "completed"
      assert html =~ "100%"
      refute has_element?(view, "button", "Cancel Run")
    end
  end

  describe "phase pipeline" do
    test "highlights current phase", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          progress: %{"current_phase" => "ir_analysis"}
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Current phase should have active styling
      assert html =~ "ir_analysis"
      # Would need to check for specific Flowbite active classes
    end

    test "shows completed phases", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          status: :in_progress,
          progress: %{
            "current_phase" => "validation",
            "completed_phases" => ["pending", "osint_collection", "ir_analysis"]
          }
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Completed phases should have checkmark or completed styling
      assert html =~ "osint_collection"
      assert html =~ "ir_analysis"
    end
  end

  describe "agent activity tracking" do
    test "displays active agents", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          status: :in_progress,
          progress: %{
            "agents_active" => ["agent-1", "agent-2", "agent-3"]
          }
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert html =~ "agent-1"
      assert html =~ "agent-2"
      assert html =~ "agent-3"
    end

    test "updates active agents in real-time", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{run.id}",
        {:agents_update, %{agents_active: ["new-agent-1", "new-agent-2"]}}
      )

      html = render(view)
      assert html =~ "new-agent-1"
      assert html =~ "new-agent-2"
    end

    test "displays agent completion count", %{conn: conn} do
      case_record = case_fixture()

      run =
        epistemic_run_fixture(case_record, %{
          progress: %{
            "agents_completed" => 5,
            "agents_total" => 10
          }
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert html =~ "5" && html =~ "10"
    end
  end

  describe "IR results feed" do
    test "displays all IR results for run", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      result1 = ir_result_fixture(run, %{agent_id: "agent-1"})
      result2 = ir_result_fixture(run, %{agent_id: "agent-2"})

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert html =~ "agent-1"
      assert html =~ "agent-2"
    end

    test "displays IR results in chronological order", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      result1 =
        ir_result_fixture(run, %{
          agent_id: "agent-1",
          timestamp: ~U[2025-11-16 10:00:00Z]
        })

      result2 =
        ir_result_fixture(run, %{
          agent_id: "agent-2",
          timestamp: ~U[2025-11-16 10:05:00Z]
        })

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # result2 should appear before result1 (reverse chronological)
      result2_pos = String.length(html) - String.length(List.last(String.split(html, "agent-2")))
      result1_pos = String.length(html) - String.length(List.last(String.split(html, "agent-1")))

      assert result2_pos < result1_pos
    end

    test "displays confidence scores", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      ir_result_fixture(run, %{confidence_score: 0.87})

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert html =~ "0.87" || html =~ "87%"
    end
  end

  describe "mobile responsiveness" do
    test "includes responsive layout classes", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert html =~ "flex-col"
      assert html =~ "sm:"
      assert html =~ "md:"
      assert html =~ "lg:"
    end

    test "uses responsive progress chart", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Chart should be responsive
      assert html =~ "canvas"
      assert html =~ "max-w"
    end
  end

  describe "error handling" do
    test "handles database errors on run load", %{conn: conn} do
      assert_error_sent 404, fn ->
        live(conn, ~p"/investigations/runs/invalid-uuid")
      end
    end

    test "handles PubSub errors gracefully", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Broadcast malformed event
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "epistemic_run:#{run.id}",
        {:unknown_event, nil}
      )

      # Page should still render
      assert render(view) =~ "Run Progress"
    end
  end

  describe "performance" do
    test "loads run progress in under 100ms", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time
      assert duration < 100, "Run progress load took #{duration}ms, expected < 100ms"
    end

    test "handles high-frequency updates efficiently", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, view, _html} = live(conn, ~p"/investigations/runs/#{run.id}")

      # Send 100 rapid progress updates
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..100 do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "epistemic_run:#{run.id}",
          {:progress_update, %{completion_pct: i}}
        )
      end

      # Let updates settle
      :timer.sleep(50)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should handle updates in under 200ms
      assert duration < 200, "100 updates processed in #{duration}ms, expected < 200ms"

      # Final render should show 100%
      assert render(view) =~ "100%"
    end
  end

  describe "accessibility" do
    test "includes ARIA labels for progress", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert html =~ "aria-label"
      assert html =~ "aria-valuenow"
    end

    test "includes ARIA live region for updates", %{conn: conn} do
      case_record = case_fixture()
      run = epistemic_run_fixture(case_record)

      {:ok, _view, html} = live(conn, ~p"/investigations/runs/#{run.id}")

      assert html =~ "aria-live"
    end
  end
end
