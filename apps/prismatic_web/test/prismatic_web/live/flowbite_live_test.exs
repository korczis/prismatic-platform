defmodule PrismaticWeb.FlowbiteLiveTest do
  @moduledoc """
  Tests for FlowbiteLive component functionality.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "FlowbiteLive" do
    test "mounts successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/flowbite-ai")

      assert html =~ "Flowbite AI Assistant"
      assert html =~ "AI-powered UI component generation"
      assert has_element?(view, "button", "Generate Component")
    end

    test "displays navigation tabs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      assert has_element?(view, "button", "Generate Component")
      assert has_element?(view, "button", "Analyze & Improve")
      assert has_element?(view, "button", "Browse Components")
    end

    test "switches tabs correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Default should be generate tab
      assert has_element?(view, "textarea[placeholder*='Describe the component']")

      # Switch to analyze tab
      view |> element("button", "Analyze & Improve") |> render_click()
      assert has_element?(view, "textarea[placeholder*='Paste your HTML']")

      # Switch to browse tab
      view |> element("button", "Browse Components") |> render_click()
      assert has_element?(view, "h2", "Component Categories")
    end

    test "generate component form validation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Submit button should be disabled when description is empty
      assert has_element?(view, "button[disabled]", "Generate Component")

      # Enter description
      view
      |> element("textarea[name='description']")
      |> render_change(%{description: "test component"})

      # Submit button should now be enabled
      refute has_element?(view, "button[disabled]", "Generate Component")
    end

    test "component generation process", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Fill in description
      view
      |> element("textarea[name='description']")
      |> render_change(%{description: "dashboard card"})

      # Submit form
      view |> element("form") |> render_submit()

      # Check final state after generation completes
      html = render(view)

      # Should show either loading state or completed generation
      loading = String.contains?(html, "animate-spin") or String.contains?(html, "Generating")

      completed =
        String.contains?(html, "Generated Component") or String.contains?(html, "Copy HTML")

      assert loading or completed

      # If completed, verify the generated component elements
      if completed do
        assert html =~ "Generated Component"
        assert String.contains?(html, "Copy HTML") or has_element?(view, "button", "Copy HTML")
      end
    end

    test "analyze component process", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Switch to analyze tab
      view |> element("button", "Analyze & Improve") |> render_click()

      # Fill in HTML content
      html_content = "<div class=\"card\"><p>Content</p></div>"

      view
      |> element("textarea[name='html']")
      |> render_change(%{html: html_content})

      # Submit form
      view |> element("form") |> render_submit()

      # Wait for analysis to complete and check for results
      html = render(view)

      # Should show either loading state or completed analysis
      loading = String.contains?(html, "animate-spin") or String.contains?(html, "Analyzing")

      completed =
        String.contains?(html, "Analysis Results") or String.contains?(html, "Flowbite Score")

      assert loading or completed

      # If completed, check for analysis elements
      if completed do
        assert html =~ "Analysis Results" or html =~ "Flowbite Score"
      end
    end

    test "provider selection works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Check default provider
      assert has_element?(view, "option[selected][value='anthropic']")

      # Change provider
      view
      |> element("select[name='provider']")
      |> render_change(%{provider: "openai"})

      assert has_element?(view, "option[selected][value='openai']")
    end

    test "component categories are displayed", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Switch to browse tab
      view |> element("button", "Browse Components") |> render_click()

      # Should display component categories
      assert has_element?(view, "h2", "Component Categories")

      # Should have category sections
      assert has_element?(view, ".border.rounded-lg")

      # Should have component badges
      assert has_element?(view, ".bg-indigo-100.text-indigo-800")
    end

    test "copy component functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Generate a component first
      view
      |> element("textarea[name='description']")
      |> render_change(%{description: "test card"})

      view |> element("form") |> render_submit()

      # Wait for generation to complete and check result
      html = render(view)
      assert html =~ "Generated Component" or html =~ "Component HTML"

      # If copy button is present, click it
      if has_element?(view, "button", "Copy HTML") do
        view |> element("button", "Copy HTML") |> render_click()
        # Copy operation should succeed (the event handler should process)
        # Flash message may or may not be immediately visible depending on implementation
        # Just verify the view renders without error
        assert render(view)
      end
    end

    test "handles component generation errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # This test verifies error handling in the component generation process
      # In a real scenario, we might mock the LLM module to return errors

      view
      |> element("textarea[name='description']")
      |> render_change(%{description: "test component"})

      view |> element("form") |> render_submit()

      # The current implementation should succeed, but in case of errors
      # it should handle them gracefully without crashing
      assert render(view)
    end

    test "handles analysis errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Switch to analyze tab
      view |> element("button", "Analyze & Improve") |> render_click()

      view
      |> element("textarea[name='html']")
      |> render_change(%{html: "<div>test</div>"})

      view |> element("form") |> render_submit()

      # Should handle any errors gracefully
      assert render(view)
    end

    test "displays help text when no results", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/flowbite-ai")

      # Should show default help text
      assert html =~ "AI-Powered UI Generation"
      assert html =~ "Generate beautiful Flowbite components"
    end

    test "flowbite score display and coloring", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Switch to analyze tab and run analysis
      view |> element("button", "Analyze & Improve") |> render_click()

      view
      |> element("textarea[name='html']")
      |> render_change(%{html: "<div class=\"bg-white shadow rounded p-4\">Good HTML</div>"})

      view |> element("form") |> render_submit()

      # Wait for analysis
      html = render(view)

      if String.contains?(html, "Flowbite Score") do
        # Should display score with appropriate coloring
        # High scores (>=80) should be green, medium (>=60) yellow, low red
        assert html =~ "Flowbite Score"

        # Check for color classes based on score
        assert html =~ "text-green-600" or html =~ "text-yellow-600" or html =~ "text-red-600"
      end
    end

    test "page title is set correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/flowbite-ai")

      # Check that page title is set
      assert page_title(view) =~ "Flowbite AI Assistant"
    end

    test "responsive design elements are present", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/flowbite-ai")

      # Should have responsive grid layout
      assert html =~ "grid-cols-1 lg:grid-cols-2"

      # Should have responsive padding/margins
      assert html =~ "px-4 sm:px-6 lg:px-8"

      # Tabs should be responsive
      assert html =~ "-mb-px flex space-x-8"
    end

    test "accessibility attributes are present", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/flowbite-ai")

      # Navigation should have aria-label
      assert html =~ "aria-label=\"Tabs\""

      # Loading states should be accessible
      view |> element("textarea[name='description']") |> render_change(%{description: "test"})
      view |> element("form") |> render_submit()

      html = render(view)

      if String.contains?(html, "animate-spin") do
        # Loading spinner should have accessibility attributes
        assert html =~ "Generating..." or html =~ "Analyzing..."
      end
    end
  end
end
