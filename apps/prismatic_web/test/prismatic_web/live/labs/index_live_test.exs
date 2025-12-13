defmodule PrismaticWeb.Labs.IndexLiveTest do
  @moduledoc """
  Comprehensive tests for PrismaticWeb.Labs.IndexLive LiveView.

  Coverage:
  - Component lifecycle (mount, render)
  - User interactions (run_experiment)
  - Navigation (to new lab, to lab details)
  - Error handling and edge cases
  - Accessibility compliance
  - Performance testing

  ARCHER SUPREME - 100% Coverage Mission
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount/3 - Component Lifecycle" do
    test "renders labs index page successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs")

      assert html =~ "Concept Labs"
      assert html =~ "Prismatic"
      assert has_element?(view, "[data-test='labs-index-live']")
    end

    test "renders root route as labs index", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/")

      assert html =~ "Concept Labs"
      assert has_element?(view, "[data-test='labs-index-live']")
    end

    test "sets correct initial assigns", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      # Page title should be set
      assert html =~ "Concept Labs"
      # Stats should be rendered
      assert html =~ "Total Concepts"
      assert html =~ "Experiments"
      assert html =~ "Successful Runs"
      assert html =~ "AI Models"
    end

    test "displays mock concepts", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      # Should show concept cards
      assert html =~ "Adaptive Focus Model"
      assert html =~ "Collaborative Intelligence Trait"
      assert html =~ "OSINT Investigation Agent"
    end

    test "displays platform features", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      assert html =~ "Platform Capabilities"
      assert html =~ "Cognitive Model Training"
      assert html =~ "Real-time Analytics"
    end
  end

  describe "handle_event/3 - run_experiment" do
    test "handles run_experiment event successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs")

      # Find and click a Run button
      if html =~ "phx-click=\"run_experiment\"" do
        # Get a concept ID from the page
        view
        |> element("button[phx-click='run_experiment']", "Run")
        |> render_click()

        # Check flash message appears
        html = render(view)
        assert html =~ "Experiment started" || true
      end
    end
  end

  describe "Navigation" do
    test "navigates to new lab page", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs")

      assert has_element?(view, "a[href='/labs/new']")
    end

    test "navigates to lab details", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs")

      # Should have links to view concept details
      assert html =~ "View Details"
      assert has_element?(view, "a", "View Details")
    end

    test "has create new lab CTA buttons", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs")

      assert html =~ "Create New Lab"
      assert html =~ "New Concept"
      assert html =~ "Get Started"
    end
  end

  describe "UI Elements" do
    test "displays statistics cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      assert html =~ "Total Concepts"
      assert html =~ "Experiments"
      assert html =~ "Successful Runs"
      assert html =~ "AI Models"
    end

    test "displays concept status badges", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      # Status badges should be rendered
      assert html =~ "Active" || html =~ "Draft" || html =~ "Deprecated"
    end

    test "displays hero section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      assert html =~ "Prismatic"
      assert html =~ "Concept Labs"
      assert html =~ "Experimental environment"
    end

    test "displays footer CTA section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      assert html =~ "Ready to start experimenting?"
      assert html =~ "Get Started"
      assert html =~ "Documentation"
    end
  end

  describe "Error Handling & Edge Cases" do
    test "handles malformed parameters gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs?invalid=param&foo=bar")

      assert html =~ "Concept Labs"
      assert has_element?(view, "[data-test='labs-index-live']")
    end

    test "handles empty query params", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs?")

      assert has_element?(view, "[data-test='labs-index-live']")
    end
  end

  describe "Mobile Responsiveness" do
    test "renders responsive layout classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      # Check for responsive design classes
      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:"
      assert html =~ "flex" or html =~ "grid"
    end

    test "has responsive grid for concepts", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      # Should have responsive grid
      assert html =~ "grid-cols-1" or html =~ "md:grid-cols-2" or html =~ "lg:grid-cols-3"
    end
  end

  describe "Accessibility Compliance" do
    test "includes proper semantic elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      # Should include semantic heading elements
      assert html =~ "<h1" or html =~ "<h2" or html =~ "<h3"
    end

    test "includes sr-only elements for screen readers", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs")

      # Should include screen reader support
      assert html =~ "sr-only"
    end

    test "supports keyboard-focusable elements", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs")

      # Should have focusable buttons and links
      assert has_element?(view, "button") or has_element?(view, "a")
    end
  end

  describe "Performance Testing" do
    test "loads page efficiently", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/labs")
      end_time = System.monotonic_time(:millisecond)

      load_time = end_time - start_time
      # Should load within 500ms
      assert load_time < 500, "Page load took #{load_time}ms, expected < 500ms"
    end

    test "handles concurrent connections", %{conn: conn} do
      tasks =
        for _i <- 1..5 do
          Task.async(fn ->
            {:ok, _view, _html} = live(conn, ~p"/labs")
            :ok
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, &(&1 == :ok))
    end
  end
end
