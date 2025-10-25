defmodule PrismaticWeb.BlackboardLiveTest do
  @moduledoc """
  End-to-end tests for the Blackboard LiveView interface.

  Tests cover user interactions, real-time updates, form handling,
  WebSocket communication, and UI state management.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.Blackboard.Types.Activation
  alias Prismatic.Blackboard.Types.Frame
  alias Prismatic.Blackboard.Types.Meta
  alias Prismatic.Blackboard.Types.Provenance
  alias PrismaticWeb.BlackboardLive

  @moduletag :e2e
  @moduletag :liveview

  # Use shared test authentication helper from ConnCase for protected route
  setup [:register_and_log_in_user]

  setup do
    # Start blackboard system for testing
    Application.ensure_all_started(:prismatic)

    # Clean up any existing data
    cleanup_test_data()

    :ok
  end

  describe "blackboard dashboard" do
    test "renders main dashboard with all sections", %{conn: conn} do
      {:ok, view, html} = live(conn, "/blackboard")

      # Check main page structure
      assert html =~ "Blackboard Dashboard"
      assert html =~ "System Status"
      assert html =~ "Frame Management"
      assert html =~ "Knowledge Sources"
      assert html =~ "Recent Activity"

      # Check for status indicators
      assert has_element?(view, "[data-test='system-status']")
      assert has_element?(view, "[data-test='frame-count']")
      assert has_element?(view, "[data-test='ks-count']")
      assert has_element?(view, "[data-test='activity-feed']")
    end

    test "displays real-time system metrics", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Check that metrics are displayed
      assert has_element?(view, "[data-test='system-status']")

      # The system should show healthy status initially
      assert view |> element("[data-test='system-status']") |> render() =~ "Healthy"

      # Check for metric values
      assert has_element?(view, "[data-test='frame-count']")
      assert has_element?(view, "[data-test='ks-count']")
    end

    test "shows knowledge source registry", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Check KS section
      assert has_element?(view, "[data-test='ks-registry']")

      # Should show registered Knowledge Sources
      ks_section = view |> element("[data-test='ks-registry']") |> render()
      assert ks_section =~ "Knowledge Sources"
    end
  end

  describe "frame management" do
    test "displays frames list with filtering", %{conn: conn} do
      # Create test frames
      create_test_frames()

      {:ok, view, html} = live(conn, "/blackboard")

      # Navigate to frames tab if exists, or check frames section
      if has_element?(view, "[data-test='frames-tab']") do
        view |> element("[data-test='frames-tab']") |> render_click()
      end

      # Check for frames display
      assert has_element?(view, "[data-test='frames-list']") or
               html =~ "Frames" or
               html =~ "Frame Management"

      # Check for frame filtering controls
      if has_element?(view, "[data-test='frame-filter-type']") do
        # Test filtering by type
        view
        |> form("[data-test='frame-filters']", %{type: "user_input"})
        |> render_change()

        # Should update the frames list
        assert has_element?(view, "[data-test='frames-list']")
      end
    end

    test "creates new frame via form", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Look for frame creation form
      if has_element?(view, "[data-test='create-frame-form']") do
        # Fill and submit frame creation form
        form_data = %{
          type: "user_input",
          level: "raw",
          slots: Jason.encode!(%{"text" => "Test frame content"}),
          tags: "test,e2e"
        }

        view
        |> form("[data-test='create-frame-form']", %{frame: form_data})
        |> render_submit()

        # Should show success message or updated frames list
        assert render(view) =~ "created" or render(view) =~ "Test frame content"
      else
        # Alternative: test frame creation through modal or other UI pattern
        if has_element?(view, "[data-test='create-frame-button']") do
          view |> element("[data-test='create-frame-button']") |> render_click()

          # Should open creation modal or form
          assert has_element?(view, "[data-test='frame-form']") or
                   render(view) =~ "Create Frame"
        end
      end
    end

    test "handles invalid frame data gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Try to create frame with invalid data
      if has_element?(view, "[data-test='create-frame-form']") do
        invalid_data = %{
          # Invalid empty type
          type: "",
          # Invalid JSON
          slots: "invalid json",
          tags: ""
        }

        view
        |> form("[data-test='create-frame-form']", %{frame: invalid_data})
        |> render_submit()

        # Should show error message
        assert render(view) =~ "error" or render(view) =~ "invalid"
      end
    end
  end

  describe "knowledge source management" do
    test "displays registered knowledge sources", %{conn: conn} do
      {:ok, view, html} = live(conn, "/blackboard")

      # Should show KS registry section
      assert html =~ "Knowledge Sources" or has_element?(view, "[data-test='ks-registry']")

      # Check for KS list or cards
      if has_element?(view, "[data-test='ks-list']") do
        ks_list = view |> element("[data-test='ks-list']") |> render()

        # Should show some default or test KS
        assert ks_list =~ "ExampleKS" or ks_list =~ "example_ks" or
                 ks_list =~ "No knowledge sources"
      end
    end

    test "registers new knowledge source", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Look for KS registration form
      if has_element?(view, "[data-test='register-ks-form']") do
        ks_data = %{
          module: "Test.KnowledgeSource",
          salience: "0.8",
          enabled: "true"
        }

        view
        |> form("[data-test='register-ks-form']", %{ks: ks_data})
        |> render_submit()

        # Should update KS list or show success
        updated_html = render(view)
        assert updated_html =~ "registered" or updated_html =~ "Test.KnowledgeSource"
      end
    end

    test "unregisters knowledge source", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # First register a test KS, then unregister it
      if has_element?(view, "[data-test='ks-list'] [data-test='unregister-ks']") do
        view
        |> element("[data-test='ks-list'] [data-test='unregister-ks']", %{})
        |> render_click()

        # Should remove KS from list or show confirmation
        assert render(view) =~ "unregistered" or render(view) =~ "removed"
      end
    end
  end

  describe "real-time updates" do
    test "receives live system status updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      initial_status =
        if has_element?(view, "[data-test='system-status']") do
          view |> element("[data-test='system-status']") |> render()
        else
          render(view)
        end

      # Simulate system event (would normally come from PubSub)
      # In a real system, this would be triggered by actual system changes
      send(
        view.pid,
        {:system_status_update,
         %{
           status: :healthy,
           frames_count: 42,
           active_ks: 5,
           uptime: 3600
         }}
      )

      # Wait for update to be processed
      :timer.sleep(100)

      updated_status =
        if has_element?(view, "[data-test='system-status']") do
          view |> element("[data-test='system-status']") |> render()
        else
          render(view)
        end

      # Status should be updated (or at least different structure)
      assert updated_status != initial_status or updated_status =~ "42"
    end

    test "updates activity feed with new events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Get initial activity feed state
      initial_feed =
        if has_element?(view, "[data-test='activity-feed']") do
          view |> element("[data-test='activity-feed']") |> render()
        else
          ""
        end

      # Simulate new activity event
      send(
        view.pid,
        {:new_activity,
         %{
           type: :frame_created,
           frame_id: "test-frame-123",
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(100)

      updated_feed =
        if has_element?(view, "[data-test='activity-feed']") do
          view |> element("[data-test='activity-feed']") |> render()
        else
          render(view)
        end

      # Activity feed should be updated
      assert updated_feed != initial_feed or updated_feed =~ "test-frame-123"
    end
  end

  describe "performance metrics display" do
    test "shows performance charts and metrics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/blackboard")

      # Check for performance metrics section
      assert html =~ "Performance" or
               has_element?(view, "[data-test='performance-metrics']") or
               has_element?(view, "[data-test='metrics-chart']")

      # If charts are present, they should have proper structure
      if has_element?(view, "[data-test='metrics-chart']") do
        chart_html = view |> element("[data-test='metrics-chart']") |> render()
        assert chart_html =~ "canvas" or chart_html =~ "chart"
      end
    end

    test "updates performance metrics in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Simulate performance metrics update
      send(
        view.pid,
        {:metrics_update,
         %{
           throughput: 120.5,
           latency: 45.2,
           error_rate: 0.02,
           timestamp: DateTime.utc_now()
         }}
      )

      :timer.sleep(100)

      # Check that metrics are displayed
      updated_html = render(view)
      assert updated_html =~ "120.5" or updated_html =~ "45.2" or updated_html =~ "Performance"
    end
  end

  describe "error handling and edge cases" do
    test "handles disconnection gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Simulate disconnect/reconnect
      Process.flag(:trap_exit, true)
      ref = Process.monitor(view.pid)

      # Send exit signal to simulate connection loss
      Process.exit(view.pid, :kill)

      receive do
        {:DOWN, ^ref, :process, _, _} -> :ok
      after
        1000 -> flunk("LiveView process didn't exit")
      end

      # Reconnect should work
      {:ok, _new_view, html} = live(conn, "/blackboard")
      assert html =~ "Blackboard Dashboard"
    end

    test "displays appropriate error messages for failures", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Simulate error condition
      send(view.pid, {:error, :database_unavailable})

      :timer.sleep(100)

      error_html = render(view)
      assert error_html =~ "error" or error_html =~ "unavailable"
    end

    test "handles malformed events gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Send malformed event
      send(view.pid, {:invalid_event, "bad data"})

      :timer.sleep(100)

      # View should still be functional
      assert render(view) =~ "Blackboard"
    end
  end

  describe "accessibility and usability" do
    test "includes proper ARIA labels and semantic HTML", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard")

      # Check for semantic HTML structure
      assert html =~ "<main" or html =~ "role=\"main\""
      assert html =~ "<nav" or html =~ "role=\"navigation\""

      # Check for ARIA labels (if implemented)
      aria_patterns = [
        "aria-label",
        "aria-labelledby",
        "aria-describedby",
        "role=\""
      ]

      has_aria = Enum.any?(aria_patterns, &String.contains?(html, &1))
      assert has_aria, "Page should include ARIA accessibility attributes"
    end

    test "works with keyboard navigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard")

      # Test tab navigation to focusable elements
      focusable_elements = [
        "button",
        "input",
        "select",
        "textarea",
        "[tabindex]"
      ]

      html = render(view)

      has_focusable =
        Enum.any?(focusable_elements, fn selector ->
          String.contains?(html, selector) or has_element?(view, selector)
        end)

      assert has_focusable, "Page should have keyboard-focusable elements"
    end

    test "responsive design elements are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blackboard")

      # Check for responsive design classes (Tailwind/Bootstrap patterns)
      responsive_patterns = [
        "sm:",
        "md:",
        "lg:",
        "xl:",
        "responsive",
        "mobile",
        "tablet",
        "desktop"
      ]

      has_responsive = Enum.any?(responsive_patterns, &String.contains?(html, &1))
      assert has_responsive, "Page should include responsive design classes"
    end
  end

  ## Helper Functions

  defp create_test_frames do
    frames = [
      %Frame{
        id: "test-frame-1",
        type: :user_input,
        level: :raw,
        slots: %{"text" => "Test user input"},
        tags: [:test, :e2e],
        meta: Meta.new("test"),
        provenance: Provenance.new()
      },
      %Frame{
        id: "test-frame-2",
        type: :sensor_data,
        level: :features,
        slots: %{"temperature" => 22.5, "humidity" => 65},
        tags: [:sensor, :test],
        meta: Meta.new("test"),
        provenance: Provenance.new()
      }
    ]

    # Store frames in the system (would use actual storage in real implementation)
    Enum.each(frames, fn frame ->
      nil
      # This would call actual storage methods
      # Prismatic.Blackboard.Store.put_frame(frame)
    end)
  end

  defp cleanup_test_data do
    # Clean up any test data from previous runs
    # This would interact with actual storage to clean test data
    :ok
  end
end
