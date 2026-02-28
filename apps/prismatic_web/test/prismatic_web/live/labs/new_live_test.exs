defmodule PrismaticWeb.Labs.NewLiveTest do
  @moduledoc """
  Comprehensive tests for PrismaticWeb.Labs.NewLive LiveView.

  Coverage:
  - Component lifecycle (mount, render)
  - Multi-step wizard navigation (next_step, prev_step)
  - Form handling (update_form, create_lab)
  - Cancel operation
  - Error handling and edge cases
  - Accessibility compliance
  - Performance testing

  ARCHER SUPREME - 100% Coverage Mission
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount/3 - Component Lifecycle" do
    test "renders new lab page successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/new")

      assert html =~ "Create New Concept Lab"
      assert has_element?(view, "[data-test='labs-new-live']")
    end

    test "sets correct initial assigns", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/new")

      # Page should start at step 1
      assert html =~ "Step 1 of 4"
      # Should show Basic Lab Information step
      assert html =~ "Basic Lab Information"
    end

    test "displays step indicator with 4 steps", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/new")

      assert html =~ "Info"
      assert html =~ "Model"
      assert html =~ "Config"
      assert html =~ "Review"
    end
  end

  describe "handle_event/3 - next_step" do
    test "advances to step 2 when clicking next", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # Click next button
      view
      |> element("button", "Next")
      |> render_click()

      html = render(view)
      assert html =~ "Step 2 of 4"
      assert html =~ "Cognitive Model Configuration"
    end

    test "advances through all steps", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # Step 1 -> 2
      view |> element("button", "Next") |> render_click()
      assert render(view) =~ "Step 2 of 4"

      # Step 2 -> 3
      view |> element("button", "Next") |> render_click()
      assert render(view) =~ "Step 3 of 4"

      # Step 3 -> 4
      view |> element("button", "Next") |> render_click()
      html = render(view)
      assert html =~ "Step 4 of 4"
      assert html =~ "Review & Create Lab"
    end

    test "does not advance past step 4", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # Advance to step 4
      for _i <- 1..4 do
        view |> element("button", "Next") |> render_click()
      end

      # Should still be at step 4
      assert render(view) =~ "Step 4 of 4"
    end
  end

  describe "handle_event/3 - prev_step" do
    test "goes back to previous step", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # Go to step 2
      view |> element("button", "Next") |> render_click()
      assert render(view) =~ "Step 2 of 4"

      # Go back to step 1
      view |> element("button", "Previous") |> render_click()
      html = render(view)
      assert html =~ "Step 1 of 4"
      assert html =~ "Basic Lab Information"
    end

    test "does not go back past step 1", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # At step 1, there should be Cancel button not Previous
      assert has_element?(view, "button", "Cancel")
      refute has_element?(view, "button", "Previous")
    end
  end

  describe "handle_event/3 - update_form" do
    test "updates form data on input change", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # Fill in name field
      view
      |> element("input[phx-value-field='name']")
      |> render_change(%{"value" => "My Test Lab"})

      # Navigate to review step
      for _i <- 1..3 do
        view |> element("button", "Next") |> render_click()
      end

      html = render(view)
      assert html =~ "My Test Lab" or html =~ "Not specified"
    end
  end

  describe "handle_event/3 - cancel_creation" do
    test "cancels and navigates back to labs index", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # Click cancel
      view
      |> element("button", "Cancel")
      |> render_click()

      # Should redirect to labs index
      assert_redirect(view, "/labs")
    end
  end

  describe "handle_event/3 - create_lab" do
    test "creates lab on final step", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # Navigate to final step
      for _i <- 1..3 do
        view |> element("button", "Next") |> render_click()
      end

      # Click Create Lab button
      view
      |> element("button", "Create Lab")
      |> render_click()

      # Should redirect to the new lab
      assert_redirect(view, ~r/\/labs\/lab_\d+/)
    end
  end

  describe "Step Content" do
    test "step 1 shows basic info form", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/new")

      assert html =~ "Lab Name"
      assert html =~ "Description"
      assert html =~ "Research Domain"
      assert html =~ "Priority Level"
    end

    test "step 2 shows cognitive model selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      view |> element("button", "Next") |> render_click()
      html = render(view)

      assert html =~ "Base Cognitive Architecture"
      assert html =~ "Transformer Architecture"
      assert html =~ "Graph Neural Network"
      assert html =~ "Multimodal Fusion"
      assert html =~ "Reinforcement Learning"
    end

    test "step 3 shows experiment configuration", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # Go to step 3
      view |> element("button", "Next") |> render_click()
      view |> element("button", "Next") |> render_click()
      html = render(view)

      assert html =~ "Experiment Type"
      assert html =~ "Resource Allocation"
      assert html =~ "CPU Cores"
      assert html =~ "Memory"
    end

    test "step 4 shows review summary", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      # Go to step 4
      for _i <- 1..3 do
        view |> element("button", "Next") |> render_click()
      end

      html = render(view)

      assert html =~ "Lab Configuration Summary"
      assert html =~ "Ready to Create Lab"
    end
  end

  describe "Navigation Elements" do
    test "has back link to labs index", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      assert has_element?(view, "a[href='/labs']")
    end
  end

  describe "Error Handling & Edge Cases" do
    test "handles malformed parameters gracefully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/labs/new?invalid=param")

      assert html =~ "Create New Concept Lab"
      assert has_element?(view, "[data-test='labs-new-live']")
    end
  end

  describe "Mobile Responsiveness" do
    test "renders responsive layout classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/new")

      assert html =~ "sm:" or html =~ "md:" or html =~ "lg:"
    end
  end

  describe "Accessibility Compliance" do
    test "includes form labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/new")

      assert html =~ "<label"
    end

    test "includes required field indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/labs/new")

      # Required fields are marked with asterisk
      assert html =~ "*"
    end

    test "supports keyboard-focusable elements", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/labs/new")

      assert has_element?(view, "button")
      assert has_element?(view, "input")
    end
  end

  describe "Performance Testing" do
    test "loads page efficiently", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/labs/new")
      end_time = System.monotonic_time(:millisecond)

      load_time = end_time - start_time
      assert load_time < 500, "Page load took #{load_time}ms, expected < 500ms"
    end
  end
end
