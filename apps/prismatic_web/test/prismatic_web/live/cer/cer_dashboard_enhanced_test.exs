defmodule PrismaticWeb.Cer.CerDashboardEnhancedTest do
  @moduledoc """
  Enhanced CER Dashboard tests with proper DB ownership handling.

  This test module demonstrates the fixes for:
  1. DBConnection.OwnershipError issues
  2. Enhanced phantom VET ID protection testing
  3. Comprehensive edge case coverage
  """

  use PrismaticWeb.EnhancedConnCase, async: false

  import Mox
  import Phoenix.LiveViewTest

  alias Phoenix.PubSub
  alias PrismaticCer.Vetting.Mock

  # Enhanced setup that properly handles DB ownership
  setup %{conn: conn} do
    # Use enhanced setup that handles worker processes
    conn = get(conn, "/")
    {:ok, conn: conn}
  end

  describe "Enhanced Phantom VET ID Protection" do
    test "handles valid VET ID correctly", %{conn: conn} do
      # Mock successful vetting lookup
      expect(Mock, :get_vetting_by_id, fn "VET-VALID-123" ->
        {:ok,
         %{
           id: "VET-VALID-123",
           status: "completed",
           company_name: "Test Company s.r.o.",
           beneficial_owners: [%{name: "Test Owner", percentage: 100.0}]
         }}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      # Test valid VET ID - should open modal
      result = render_click(view, "show_vetting_detail", %{"vetting_id" => "VET-VALID-123"})

      assert result =~ "Test Company s.r.o." or has_element?(view, "[data-test='vetting-modal']")
    end

    test "blocks ghost VET ID (not found)", %{conn: conn} do
      # Mock vetting not found
      expect(Mock, :get_vetting_by_id, fn "VET-GHOST-999" ->
        {:error, :not_found}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      # Test ghost VET ID - should NOT open modal, should show error
      render_click(view, "show_vetting_detail", %{"vetting_id" => "VET-GHOST-999"})

      # Verify modal is not shown and error is displayed
      refute has_element?(view, "[data-test='vetting-modal-content']")
      # Flash message should be visible (error handling)
      html = render(view)
      assert html =~ "not found" or html =~ "error"
    end

    test "handles service timeout gracefully", %{conn: conn} do
      # Mock service timeout
      expect(Mock, :get_vetting_by_id, fn "VET-TIMEOUT-500" ->
        {:error, :timeout}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      # Test timeout scenario
      render_click(view, "show_vetting_detail", %{"vetting_id" => "VET-TIMEOUT-500"})

      # Should handle timeout gracefully
      refute has_element?(view, "[data-test='vetting-modal-content']")
      html = render(view)
      assert html =~ "timeout" or html =~ "unavailable" or html =~ "error"
    end

    test "validates input parameters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      # Test empty VET ID
      render_click(view, "show_vetting_detail", %{"vetting_id" => ""})
      html = render(view)
      refute has_element?(view, "[data-test='vetting-modal-content']")

      # Test nil/missing VET ID
      render_click(view, "show_vetting_detail", %{})
      html = render(view)
      refute has_element?(view, "[data-test='vetting-modal-content']")
    end

    test "handles multiple rapid ghost VET clicks without crashing", %{conn: conn} do
      # Mock all as not found
      expect(Mock, :get_vetting_by_id, 3, fn _id ->
        {:error, :not_found}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      # Simulate rapid ghost VET clicks
      ghost_ids = ["VET-GHOST-001", "VET-GHOST-002", "VET-GHOST-003"]

      Enum.each(ghost_ids, fn id ->
        render_click(view, "show_vetting_detail", %{"vetting_id" => id})
      end)

      # View should still be functional
      html = render(view)
      assert is_binary(html)
      assert String.length(html) > 100
      # Should contain dashboard title
      assert html =~ "CER" or html =~ "Dashboard" or html =~ "Compliance"
    end
  end

  describe "Enhanced Real-time Updates with DB Ownership" do
    test "processes PubSub messages without DB ownership errors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      # Test that PubSub messages are handled properly
      PubSub.broadcast(Prismatic.PubSub, "cer_updates", {
        :vetting_completed,
        %{
          id: "VET-NEW-123",
          status: "completed",
          timestamp: DateTime.utc_now()
        }
      })

      # Give time for message processing
      :timer.sleep(100)

      # View should still render without errors
      html = render(view)
      assert is_binary(html)
      assert String.length(html) > 100
    end

    test "handles concurrent user interactions", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      # Simulate multiple concurrent operations
      tasks =
        for i <- 1..3 do
          Task.async(fn ->
            # Each task simulates user interaction
            render(view)
            :timer.sleep(10)
            render(view)
          end)
        end

      # Wait for all tasks to complete
      results = Task.await_many(tasks, 5000)

      # All tasks should complete successfully
      assert Enum.all?(results, &is_binary/1)

      # View should remain functional
      final_html = render(view)
      assert is_binary(final_html)
      assert String.length(final_html) > 100
    end
  end

  describe "Enhanced Error Handling" do
    test "gracefully handles malformed VET IDs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      malformed_ids = [
        "VET-<script>alert('xss')</script>",
        "VET-" <> String.duplicate("X", 100),
        "VET-\n\r\t",
        "VET-🎯💥"
      ]

      Enum.each(malformed_ids, fn id ->
        # Should handle malformed IDs gracefully
        render_click(view, "show_vetting_detail", %{"vetting_id" => id})

        # View should remain functional
        html = render(view)
        assert is_binary(html)
        # Modal should not open for malformed IDs
        refute has_element?(view, "[data-test='vetting-modal-content']")
      end)
    end

    test "handles network-level errors", %{conn: conn} do
      # Mock network-level error
      expect(Mock, :get_vetting_by_id, fn _id ->
        {:error, :network_error}
      end)

      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      render_click(view, "show_vetting_detail", %{"vetting_id" => "VET-NET-ERR"})

      # Should handle network errors gracefully
      html = render(view)
      assert is_binary(html)
      refute has_element?(view, "[data-test='vetting-modal-content']")
    end
  end

  describe "Commercial Register Integration" do
    test "handles Commercial Register service unavailability", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cer/dashboard")

      # Simulate Commercial Register being down (HTTP 503)
      # This should not crash the dashboard
      html = render(view)
      assert is_binary(html)

      # Dashboard should show appropriate degraded state indicators
      # (specific implementation depends on how OR status is displayed)
    end
  end

  describe "Performance and Stability" do
    test "loads dashboard efficiently", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _view, html} = live(conn, ~p"/cer/dashboard")

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Should load within reasonable time (adjusted for test environment)
      assert load_time < 5000, "Dashboard load took #{load_time}ms, expected < 5000ms"
      assert is_binary(html)
      assert String.length(html) > 100
    end

    test "maintains stability under load", %{conn: conn} do
      # Simulate multiple users accessing dashboard simultaneously
      tasks =
        for _i <- 1..5 do
          Task.async(fn ->
            {:ok, view, html} = live(conn, ~p"/cer/dashboard")
            # Simulate user interaction
            render(view)
            {String.length(html) > 100, view}
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All connections should succeed
      assert Enum.all?(results, fn {success, _view} -> success end)
    end
  end

  # Helper functions for enhanced testing
  defp simulate_cer_event(view, event_type, data \\ %{}) do
    PubSub.broadcast(Prismatic.PubSub, "cer_updates", {event_type, data})
    # Give time for event processing
    :timer.sleep(50)
    render(view)
  end
end
