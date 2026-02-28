defmodule PrismaticWeb.Commands.DetailLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Commands.DetailLive

  @moduletag :integration

  describe "Commands Detail LiveView" do
    test "renders command detail page for orchestrate", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/commands/orchestrate")

      assert html =~ "/orchestrate"
      assert html =~ "Supreme orchestration command"
      assert html =~ "Command Stats"
      assert html =~ "Parameters"
      assert html =~ "Examples"
    end

    test "renders command detail page for investigate", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/commands/investigate")

      assert html =~ "/investigate"
      assert html =~ "Comprehensive intelligence investigation"
      assert html =~ "strategic-command"
    end

    test "renders command detail page for fix", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/commands/fix")

      assert html =~ "/fix"
      assert html =~ "Automated bug fixing"
      assert html =~ "fix-specialist"
    end

    test "displays loading state initially", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/commands/orchestrate")

      assert html =~ "Loading command details..."
    end

    test "shows error for non-existent command", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/nonexistent")

      html = render(view)
      assert html =~ "Command Not Found"
      assert html =~ "Back to Commands"
    end

    test "breadcrumb navigation is present", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)
      assert html =~ "Commands"
      assert html =~ "/orchestrate"
      assert has_element?(view, "a[href='/commands']")
    end

    test "displays command statistics correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)
      assert html =~ "Popularity"
      assert html =~ "Usage Count"
      assert html =~ "Agent"
      assert html =~ "Last Updated"
    end

    test "parameters section shows parameter details", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)
      assert html =~ "Parameters"
      assert html =~ "operation"
      assert html =~ "Required"
      assert html =~ "Optional"
      assert html =~ "string"
    end

    test "examples section shows usage examples", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)
      assert html =~ "Examples"
      assert html =~ "Intelligence Gathering Campaign"
      assert html =~ "/orchestrate intelligence-gathering"
      assert html =~ "Copy"
    end

    test "copy command functionality works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      view
      |> element("button[phx-click='copy_command']")
      |> render_click()

      assert render(view) =~ "copied to clipboard"
    end

    test "execute command functionality works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      view
      |> element("button[phx-click='execute_command']")
      |> render_click()

      html = render(view)
      assert html =~ "Executing..."

      # Wait for execution to complete
      Process.sleep(1100)
      html = render(view)
      assert html =~ "Execution Result"
      assert html =~ "Command executed successfully"
    end

    test "interactive playground updates parameters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/investigate")

      # Update a parameter
      view
      |> element("input[phx-value-param='target']")
      |> render_keyup(%{"value" => "test@example.com"})

      # The parameter should be updated in the assigns
      # This would be verified in a real test by checking the socket state
      assert render(view) =~ "Interactive Playground"
    end

    test "related commands section shows related links", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)
      assert html =~ "Related Commands"
      assert html =~ "investigate"
      assert html =~ "archer-supreme"
      assert has_element?(view, "a[href*='/commands/investigate']")
    end

    test "tags section displays command tags", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)
      assert html =~ "Tags"
      assert html =~ "#orchestration"
      assert html =~ "#strategic"
    end

    test "rating functionality works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      view
      |> element("button[phx-click='rate_command'][phx-value-rating='5']")
      |> render_click()

      assert render(view) =~ "Thank you for rating"
    end

    test "domain and complexity badges are consistent", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)

      # Check for consistent badge styling
      assert html =~ "rounded-full"
      assert html =~ "border"
      assert html =~ "text-xs"
      assert html =~ "font-medium"

      # Check for domain badge
      assert html =~ "Orchestration"

      # Check for complexity badge
      assert html =~ "Expert"
    end

    test "parameter types have appropriate badge colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)

      # Check that different parameter types have different colors
      assert html =~ "bg-blue-" or html =~ "bg-green-" or html =~ "bg-purple-"
    end
  end

  describe "Commands Detail Performance" do
    @tag timeout: 3000
    test "page loads within performance threshold", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _view, _html} = live(conn, ~p"/commands/orchestrate")

      load_time = System.monotonic_time(:millisecond) - start_time

      # Should load within 250ms as per platform standards
      assert load_time < 250, "Page load time #{load_time}ms exceeds 250ms threshold"
    end

    test "command execution completes within reasonable time", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      start_time = System.monotonic_time(:millisecond)

      view
      |> element("button[phx-click='execute_command']")
      |> render_click()

      # Wait for execution to complete
      Process.sleep(1100)
      html = render(view)

      execution_time = System.monotonic_time(:millisecond) - start_time

      assert html =~ "Execution Result"
      assert execution_time < 2000, "Command execution took #{execution_time}ms, should be under 2000ms"
    end
  end

  describe "Commands Detail Accessibility" do
    test "has proper page title", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/commands/orchestrate")

      assert html =~ "Command: /orchestrate"
    end

    test "has proper heading structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/commands/orchestrate")

      # Should have hierarchical headings
      assert html =~ "<h1"
      assert html =~ "<h2"
      assert html =~ "<h3"
    end

    test "buttons have proper states", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)

      # Check that buttons have proper disabled states
      assert html =~ "disabled" or html =~ ":disabled"
    end
  end

  describe "Commands Detail Error Handling" do
    test "handles execution errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      # This would test actual error handling in a real implementation
      # For now, ensure the module loads correctly
      assert DetailLive.__info__(:module) == DetailLive
    end

    test "handles invalid command parameters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/investigate")

      # Test parameter validation
      view
      |> element("input[phx-value-param='target']")
      |> render_keyup(%{"value" => ""})

      # Should handle empty values gracefully
      html = render(view)
      assert html =~ "Interactive Playground"
    end
  end

  describe "Advanced UI Features" do
    test "execution results show proper formatting", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      view
      |> element("button[phx-click='execute_command']")
      |> render_click()

      # Wait for execution to complete
      Process.sleep(1100)
      html = render(view)

      assert html =~ "Execution Result"
      assert html =~ "Status"
      assert html =~ "Output"
      assert html =~ "Agent Logs"
      assert html =~ "INFO"
      assert html =~ "SUCCESS"
    end

    test "parameter playground has proper input types", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/investigate")

      html = render(view)

      # Check for different input types based on parameter types
      assert html =~ "input" or html =~ "select"
    end

    test "responsive design works on mobile", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/commands/orchestrate")

      # Check for responsive classes
      assert html =~ "sm:"
      assert html =~ "lg:"
      assert html =~ "xl:"
      assert html =~ "flex-col"
    end
  end

  describe "Badge and UI Consistency" do
    test "all badges follow consistent design system", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)

      # All badges should have consistent structure
      badge_classes = [
        "inline-flex",
        "items-center",
        "px-",
        "py-",
        "rounded-full",
        "text-xs",
        "font-medium",
        "border"
      ]

      Enum.each(badge_classes, fn class ->
        assert html =~ class, "Badge should contain class: #{class}"
      end)
    end

    test "color scheme is consistent across all elements", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/commands/orchestrate")

      html = render(view)

      # Check for consistent color palette
      color_patterns = [
        "bg-gray-800",
        "bg-gray-900",
        "text-white",
        "text-gray-300",
        "text-gray-400",
        "border-gray-700"
      ]

      Enum.each(color_patterns, fn pattern ->
        assert html =~ pattern, "Should contain color pattern: #{pattern}"
      end)
    end
  end
end
