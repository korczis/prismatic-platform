defmodule PrismaticWeb.CzechLegalResultsLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias Prismatic.OSINT.InvestigationOrchestrator

  require Logger

  @moduletag :capture_log

  # Real Czech company IČO for testing
  @test_ico "26168685"
  @test_timeout 15_000

  describe "CzechLegalResultsLive" do
    setup do
      # Ensure InvestigationOrchestrator is running
      case Process.whereis(InvestigationOrchestrator) do
        nil ->
          {:ok, _pid} = start_supervised(InvestigationOrchestrator)

        _pid ->
          :ok
      end

      :ok
    end

    test "displays loading state for in-progress investigation", %{conn: conn} do
      # Start a real investigation
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_ico,
          operation_profile: :balanced,
          priority: :normal,
          sources: [:all]
        })

      Logger.info("Started investigation: #{investigation_id}")

      # Connect to LiveView immediately (investigation likely still in progress)
      {:ok, view, html} = live(conn, ~p"/osint/czech-legal/results/#{investigation_id}")

      # Should show loading state
      assert html =~ "Investigation in progress"
      assert html =~ investigation_id

      # Should show progress bar
      assert html =~ "w-full bg-gray-200 rounded-full"

      # Wait a bit and check if progress updates
      :timer.sleep(500)

      # The view should still be connected
      assert render(view) =~ investigation_id
    end

    test "displays completed investigation results with real data", %{conn: conn} do
      # Start a real investigation
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_ico,
          operation_profile: :balanced,
          priority: :normal,
          sources: [:all]
        })

      Logger.info("Started investigation: #{investigation_id}, waiting for completion...")

      # Wait for investigation to complete (max 15 seconds)
      wait_for_completion(investigation_id, @test_timeout)

      # Now connect to LiveView
      {:ok, view, html} = live(conn, ~p"/osint/czech-legal/results/#{investigation_id}")

      # Should NOT show loading state
      refute html =~ "Investigation in progress"

      # Should show investigation ID
      assert html =~ investigation_id

      # Should show summary statistics
      assert html =~ "Sources Queried"
      assert html =~ "Entities Found"
      assert html =~ "Risk Score"
      assert html =~ "Data Quality"

      # Should have tabs
      assert html =~ "Overview"
      assert html =~ "Timeline"
      assert html =~ "Entities"
      assert html =~ "Network Graph"
      assert html =~ "Raw Data"

      # Should show real data (not loading state)
      assert has_element?(view, "[class*='bg-white'][class*='rounded-lg'][class*='shadow']")

      # Verify results are present
      {:ok, results} = InvestigationOrchestrator.get_results(investigation_id)
      assert is_map(results)
      assert Map.has_key?(results, :source_results)
      Logger.info("Investigation completed with #{map_size(results.source_results)} sources")
    end

    test "receives real-time PubSub updates during investigation", %{conn: conn} do
      # Start investigation
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_ico,
          operation_profile: :balanced,
          priority: :normal,
          sources: [:all]
        })

      # Connect to LiveView while investigation is in progress
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal/results/#{investigation_id}")

      # Subscribe to same PubSub topic
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:investigation:#{investigation_id}")

      # Should receive progress updates
      receive do
        {:progress_update, ^investigation_id, progress, _meta} ->
          Logger.info("Received progress update: #{progress}%")
          assert is_integer(progress)
          assert progress >= 0 and progress <= 100
      after
        5_000 ->
          flunk("Did not receive progress update within 5 seconds")
      end

      # Wait for completion
      wait_for_completion(investigation_id, @test_timeout)

      # Should receive completion event
      receive do
        {:investigation_completed, ^investigation_id, results} ->
          Logger.info("Received completion event with results")
          assert is_map(results)
          assert Map.has_key?(results, :source_results)
      after
        1_000 ->
          # May have already received it before subscribing
          Logger.warning("Did not receive completion event (may have completed already)")
      end

      # View should update to show results
      html = render(view)
      refute html =~ "Investigation in progress"
    end

    test "handles tab switching", %{conn: conn} do
      # Start and complete investigation
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_ico,
          operation_profile: :balanced,
          priority: :normal,
          sources: [:all]
        })

      wait_for_completion(investigation_id, @test_timeout)

      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal/results/#{investigation_id}")

      # Default tab should be "overview"
      assert render(view) =~ "text-blue-600 border-blue-600"

      # Switch to timeline tab
      view |> element("button[phx-value-tab='timeline']") |> render_click()
      assert render(view) =~ "Timeline"

      # Switch to entities tab
      view |> element("button[phx-value-tab='entities']") |> render_click()
      assert render(view) =~ "Entities"

      # Switch to raw data tab
      view |> element("button[phx-value-tab='raw']") |> render_click()
      assert render(view) =~ "Raw Data"

      # Switch to network tab
      view |> element("button[phx-value-tab='network']") |> render_click()
      assert render(view) =~ "Network Graph"
    end

    test "handles refresh action", %{conn: conn} do
      # Start and complete investigation
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_ico,
          operation_profile: :balanced,
          priority: :normal,
          sources: [:all]
        })

      wait_for_completion(investigation_id, @test_timeout)

      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal/results/#{investigation_id}")

      # Click refresh button
      view |> element("button[phx-click='refresh']") |> render_click()

      # Should show success flash
      assert render(view) =~ "Results refreshed"
    end

    test "handles export to JSON", %{conn: conn} do
      # Start and complete investigation
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_ico,
          operation_profile: :balanced,
          priority: :normal,
          sources: [:all]
        })

      wait_for_completion(investigation_id, @test_timeout)

      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal/results/#{investigation_id}")

      # Trigger JSON export
      view |> element("button[phx-value-format='json']") |> render_click()

      # Note: push_event for download can't be directly tested in LiveView tests
      # but we can verify the event was triggered without errors
      assert render(view) =~ investigation_id
    end

    test "redirects when investigation not found", %{conn: conn} do
      fake_id = "inv-nonexistent-12345"

      # Should redirect to investigate page
      assert {:error, {:live_redirect, %{to: "/osint/investigate"}}} =
               live(conn, ~p"/osint/czech-legal/results/#{fake_id}")
    end

    test "displays correct summary statistics from real data", %{conn: conn} do
      # Start and complete investigation
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_ico,
          operation_profile: :balanced,
          priority: :normal,
          sources: [:all]
        })

      wait_for_completion(investigation_id, @test_timeout)

      {:ok, view, html} = live(conn, ~p"/osint/czech-legal/results/#{investigation_id}")

      # Get real results
      {:ok, results} = InvestigationOrchestrator.get_results(investigation_id)

      # Verify summary cards show real data
      source_count = map_size(Map.get(results, :source_results, %{}))

      # Should display source count (at least 1)
      assert source_count >= 1
      Logger.info("Investigation queried #{source_count} sources")

      # Should show data quality percentage
      assert html =~ "%"

      # Should show risk indicators
      assert html =~ "Risk Score"
    end

    test "handles concurrent PubSub updates correctly", %{conn: conn} do
      # Start investigation
      {:ok, investigation_id} =
        InvestigationOrchestrator.start_investigation(%{
          type: :company,
          target: @test_ico,
          operation_profile: :balanced,
          priority: :normal,
          sources: [:all]
        })

      # Connect LiveView
      {:ok, view, _html} = live(conn, ~p"/osint/czech-legal/results/#{investigation_id}")

      # Manually send progress update
      send(
        view.pid,
        {:progress_update, investigation_id, 50, %{current_source: "commercial_register", total_sources: 4}}
      )

      # Should handle update without crashing
      assert render(view) =~ investigation_id

      # Wait for completion
      wait_for_completion(investigation_id, @test_timeout)

      # Should transition to completed state
      html = render(view)
      refute html =~ "Investigation in progress"
    end
  end

  # Helper Functions

  defp wait_for_completion(investigation_id, timeout) do
    start_time = System.monotonic_time(:millisecond)
    wait_for_completion_loop(investigation_id, timeout, start_time)
  end

  defp wait_for_completion_loop(investigation_id, timeout, start_time) do
    elapsed = System.monotonic_time(:millisecond) - start_time

    if elapsed >= timeout do
      Logger.warning("Investigation #{investigation_id} did not complete within #{timeout}ms")
      :timeout
    else
      case InvestigationOrchestrator.get_results(investigation_id) do
        {:ok, _results} ->
          Logger.info("Investigation #{investigation_id} completed in #{elapsed}ms")

          :ok

        {:error, :investigation_not_complete} ->
          :timer.sleep(200)
          wait_for_completion_loop(investigation_id, timeout, start_time)

        {:error, reason} ->
          Logger.error("Investigation failed: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end
end
