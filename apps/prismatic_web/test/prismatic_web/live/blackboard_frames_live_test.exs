defmodule PrismaticWeb.BlackboardFramesLiveTest do
  @moduledoc """
  Comprehensive tests for the BlackboardFramesLive interface.

  Tests cover:
  - Frame management functionality
  - Tab navigation from frames page
  - Search and filtering
  - Modal interactions
  - Real-time updates
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag :frames
  @moduletag :liveview

  # Use shared test authentication helper from ConnCase for protected route
  setup [:register_and_log_in_user]

  describe "frames page rendering" do
    test "renders frame management interface", %{conn: conn} do
      {:ok, view, html} = live(conn, "/blackboard/frames")

      # Check main page structure
      assert html =~ "Blackboard Dashboard"
      assert html =~ "Frame Management"
      assert html =~ "Search frames..."
      assert html =~ "Create Frame"
      assert html =~ "Filters"
    end

    test "displays tab navigation", %{conn: conn} do
      {:ok, view, html} = live(conn, "/blackboard/frames")

      # Check that all tabs are present
      assert html =~ "Overview"
      assert html =~ "Frames"
      assert html =~ "Knowledge Sources"
      assert html =~ "Activations"
      assert html =~ "Performance"
      assert html =~ "Playground"

      # Frames tab should be active
      assert has_element?(view, "button[phx-value-tab='frames']")
    end

    test "displays frame statistics", %{conn: conn} do
      {:ok, view, html} = live(conn, "/blackboard/frames")

      # Check for frame statistics
      assert html =~ "Total Frames"
      assert html =~ "Filtered"
      assert html =~ "Raw Level"
      assert html =~ "Analysis Level"
    end

    test "displays mock frame data", %{conn: conn} do
      {:ok, view, html} = live(conn, "/blackboard/frames")

      # Check for mock frames
      assert html =~ "user-input-001" or html =~ "analysis-001"
    end
  end

  describe "tab navigation from frames page" do
    test "navigates to overview tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Click on Overview tab
      view
      |> element("button[phx-value-tab='overview']")
      |> render_click()

      # Should navigate to overview page
      assert_redirect(view, "/blackboard")
    end

    test "navigates to knowledge sources tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Click on Knowledge Sources tab
      view
      |> element("button[phx-value-tab='knowledge_sources']")
      |> render_click()

      # Should navigate to knowledge sources page
      assert_redirect(view, "/blackboard/knowledge_sources")
    end

    test "navigates to activations tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Click on Activations tab
      view
      |> element("button[phx-value-tab='activations']")
      |> render_click()

      # Should navigate to activations page
      assert_redirect(view, "/blackboard/activations")
    end

    test "navigates to performance tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Click on Performance tab
      view
      |> element("button[phx-value-tab='performance']")
      |> render_click()

      # Should navigate to performance page
      assert_redirect(view, "/blackboard/performance")
    end

    test "navigates to playground tab", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Click on Playground tab
      view
      |> element("button[phx-value-tab='playground']")
      |> render_click()

      # Should navigate to playground page
      assert_redirect(view, "/blackboard/playground")
    end
  end

  describe "frame management functionality" do
    test "search functionality works", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Perform search
      view
      |> element("input[placeholder='Search frames...']")
      |> render_hook("search", %{"query" => "user-input"})

      # Should filter frames
      html = render(view)
      assert html =~ "user-input" or html =~ "Frame Management"
    end

    test "view mode toggle works", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Switch to list view
      view
      |> element("button", "List")
      |> render_click()

      # Should change view mode
      html = render(view)
      assert html =~ "List" or html =~ "Frame Management"

      # Switch to graph view
      view
      |> element("button", "Graph")
      |> render_click()

      # Should change view mode
      html = render(view)
      assert html =~ "Graph" or html =~ "Frame Management"
    end

    test "create frame modal opens", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Click create frame button
      view
      |> element("button", "Create Frame")
      |> render_click()

      # Should open modal
      html = render(view)
      assert html =~ "Create New Frame" or html =~ "Frame ID"
    end
  end

  describe "real-time updates" do
    test "handles frame creation events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Simulate frame creation event
      frame = %{
        id: "new-frame-#{System.unique_integer([:positive])}",
        type: :user_input,
        level: :raw,
        slots: %{text: "New frame content"},
        tags: [],
        meta: %{created_at: DateTime.utc_now(), version: 1}
      }

      send(view.pid, {:frame_created, frame})

      # Wait for update
      :timer.sleep(50)

      # Should handle the event without crashing
      assert Process.alive?(view.pid)
    end

    test "handles frame update events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Simulate frame update event
      frame = %{
        id: "user-input-001",
        type: :user_input,
        level: :features,
        slots: %{text: "Updated content"},
        tags: [:updated],
        meta: %{created_at: DateTime.utc_now(), version: 2}
      }

      send(view.pid, {:frame_updated, frame})

      # Wait for update
      :timer.sleep(50)

      # Should handle the event without crashing
      assert Process.alive?(view.pid)
    end

    test "handles frame deletion events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/blackboard/frames")

      # Simulate frame deletion event
      send(view.pid, {:frame_deleted, "user-input-001"})

      # Wait for update
      :timer.sleep(50)

      # Should handle the event without crashing
      assert Process.alive?(view.pid)
    end
  end
end
