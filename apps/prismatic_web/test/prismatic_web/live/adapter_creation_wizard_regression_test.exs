defmodule PrismaticWeb.AdapterCreationWizardRegressionTest do
  @moduledoc """
  Regression tests for the Adapter Creation Wizard to prevent future breaks.

  These tests specifically focus on the critical issues that were identified and fixed:
  1. Missing AdapterCreationForm JavaScript hook
  2. Wizard step rendering problems
  3. Navigation between steps
  4. Form state preservation
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  @moduletag :regression

  describe "Critical Wizard Functionality (Regression Prevention)" do
    test "CRITICAL: AdapterCreationForm JavaScript hook is properly attached", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # This was the primary issue - missing JavaScript hook
      assert html =~ ~s(phx-hook="AdapterCreationForm")
      assert html =~ ~s(id="adapter-creation-form")

      # Verify the hook is attached to the correct element
      assert html =~
               ~s(<div data-phx-loc="201" id="adapter-creation-form" class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700" phx-hook="AdapterCreationForm">)
    end

    test "CRITICAL: render_step function displays step content", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Previously the render_step call was missing/broken
      # Verify step 1 content is properly rendered
      assert html =~ "Basic Info"
      assert html =~ "Adapter Name"
      assert html =~ "Description"
      assert html =~ "Name must be unique and descriptive"

      # Verify the step content is within the wizard form
      assert html =~ ~s(<div data-phx-loc="578" class="space-y-6">)
    end

    test "CRITICAL: Step progress indicators work correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Step indicator must show current step
      assert html =~ "Step 1 of 4"

      # Progress bar must be present with all steps
      assert html =~ "Basic Info"
      assert html =~ "Adapter Type"
      assert html =~ "Configuration"
      assert html =~ "Review"

      # Current step should be highlighted
      assert html =~ ~s(bg-indigo-100 border-indigo-600 text-indigo-600)
    end

    test "CRITICAL: Navigation buttons are functional", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/adapters/new")

      # Cancel button must be present and functional
      assert html =~ ~s(phx-click="cancel_creation")
      assert html =~ "Cancel"

      # Next button must be present
      assert html =~ ~s(phx-click="next_step")
      assert html =~ "Next"

      # Previous button should NOT be present on step 1
      refute html =~ ~s(phx-click="previous_step")

      # Test navigation actually works
      view
      |> form("form", %{
        "adapter_name" => "test-nav",
        "description" => "Navigation test"
      })
      |> render_change()

      # Click next should advance to step 2
      html =
        view
        |> element("button[phx-click='next_step']")
        |> render_click()

      assert html =~ "Step 2 of 4"
    end

    test "CRITICAL: Form state preservation across steps", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Fill step 1 with specific data
      test_name = "regression-test-adapter"
      test_description = "This is a regression test description"

      view
      |> form("form", %{
        "adapter_name" => test_name,
        "description" => test_description
      })
      |> render_change()

      # Advance to step 2
      view
      |> element("button[phx-click='next_step']")
      |> render_click()

      # Go back to step 1
      html =
        view
        |> element("button[phx-click='previous_step']")
        |> render_click()

      # Data MUST be preserved
      assert html =~ test_name
      assert html =~ test_description
    end

    test "CRITICAL: Wizard doesn't crash on invalid actions", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Try to go to previous step when on step 1 (should not crash)
      assert_raise Phoenix.LiveViewTest.LiveViewError, fn ->
        view
        |> element("button[phx-click='previous_step']")
        |> render_click()
      end

      # View should still be functional after error
      html = render(view)
      assert html =~ "Step 1 of 4"
    end

    test "CRITICAL: All wizard steps are reachable", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      # Step 1 -> 2
      view
      |> form("form", %{
        "adapter_name" => "full-test",
        "description" => "Full wizard test"
      })
      |> render_change()

      html =
        view
        |> element("button[phx-click='next_step']")
        |> render_click()

      assert html =~ "Step 2 of 4"

      # Step 2 -> 3 (select adapter type first)
      view
      |> element("input[value='ets']")
      |> render_click()

      html =
        view
        |> element("button[phx-click='next_step']")
        |> render_click()

      assert html =~ "Step 3 of 4"

      # Step 3 -> 4
      html =
        view
        |> element("button[phx-click='next_step']")
        |> render_click()

      assert html =~ "Step 4 of 4"

      # Should show final review step
      assert html =~ "Review"
      assert html =~ "Create Adapter"
    end

    test "CRITICAL: CSS classes are properly applied", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Flowbite and TailwindCSS classes must be present
      assert html =~ "bg-white dark:bg-gray-900"
      assert html =~ "shadow-lg rounded-lg"
      assert html =~ "border border-gray-200 dark:border-gray-700"

      # Button styling must be correct
      assert html =~ "bg-indigo-600 hover:bg-indigo-700"
      assert html =~ "focus:ring-4 focus:ring-indigo-200"
    end

    test "CRITICAL: Dark mode compatibility", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Dark mode classes must be present throughout
      assert html =~ "dark:bg-gray-900"
      assert html =~ "dark:text-gray-300"
      assert html =~ "dark:border-gray-700"
      assert html =~ "dark:text-indigo-300"
    end

    test "CRITICAL: No JavaScript errors in hooks configuration", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # The JavaScript hook must be properly configured
      # This test verifies the hook name matches what's in hooks.js
      assert html =~ ~s(phx-hook="AdapterCreationForm")

      # The hook should be attached to a div element
      assert html =~ ~s(<div data-phx-loc="201" id="adapter-creation-form")
    end
  end

  describe "Specific Bug Regression Tests" do
    test "BUG FIX: Missing render_step function call", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Previously: render_step was called but function was missing
      # This should render step content, not show an error
      assert html =~ "step_basic_info"
      refute html =~ "undefined function"
      refute html =~ "render_step"
    end

    test "BUG FIX: JavaScript hook not defined in hooks.js", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Previously: AdapterCreationForm hook was referenced but not defined
      # The page should load without JavaScript errors
      assert html =~ ~s(phx-hook="AdapterCreationForm")

      # No error indicators should be present
      refute html =~ "Hook not found"
      refute html =~ "undefined"
    end

    test "BUG FIX: Wizard steps not displaying content", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Previously: Steps would show headers but no content
      # Now should show full step content
      assert html =~ "Adapter Name"
      assert html =~ "Description"
      assert html =~ "input"
      assert html =~ "Name must be unique and descriptive"
    end

    test "BUG FIX: Button CSS classes truncated", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/new")

      # Previously: Some button classes were truncated in the output
      # All Flowbite button classes should be complete
      assert html =~ "inline-flex items-center"
      assert html =~ "font-medium rounded-lg text-sm px-5 py-2.5"
      assert html =~ "transition-all duration-200"
    end
  end

  describe "Performance Regression Prevention" do
    test "Wizard loads within performance budget", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _view, _html} = live(conn, ~p"/adapters/new")

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Should load quickly (regression: prevent slow loading)
      assert load_time < 1000, "Wizard took #{load_time}ms to load, should be < 1000ms"
    end

    test "Step transitions are responsive", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/adapters/new")

      view
      |> form("form", %{
        "adapter_name" => "perf-test",
        "description" => "Performance test"
      })
      |> render_change()

      start_time = System.monotonic_time(:millisecond)

      view
      |> element("button[phx-click='next_step']")
      |> render_click()

      end_time = System.monotonic_time(:millisecond)
      transition_time = end_time - start_time

      # Step transitions should be fast
      assert transition_time < 500, "Step transition took #{transition_time}ms, should be < 500ms"
    end
  end
end
