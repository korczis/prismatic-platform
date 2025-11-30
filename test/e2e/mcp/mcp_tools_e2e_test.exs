defmodule PrismaticWeb.E2E.MCPToolsTest do
  @moduledoc """
  Comprehensive E2E tests for MCP Tools interface.

  Tests cover:
  - Tool listing and discovery
  - Tool execution
  - Parameter handling
  - Result display
  - Error handling
  - Real-time output

  ## Test Categories
  - **Discovery**: Tool listing, search
  - **Execution**: Running tools, parameters
  - **Results**: Output display, streaming
  - **Errors**: Error handling, recovery
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :mcp
  @moduletag :tools

  describe "MCP Tools - Discovery" do
    @tag :authenticated
    test "tools page displays available tools", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> assert_has(css(".tools-list"))
      |> assert_has(css(".tool-card", count: :any))
    end

    @tag :authenticated
    test "tools grouped by category", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> assert_has(css(".tool-category"))
      |> assert_has(css(".category-header"))
    end

    @tag :authenticated
    test "tool cards show name and description", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> assert_has(css(".tool-card .tool-name"))
      |> assert_has(css(".tool-card .tool-description"))
    end

    @tag :authenticated
    test "can search tools", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> fill_in(css(".tool-search"), with: "compile")
      |> assert_has(css(".tool-card", text: "compile"))
    end

    @tag :authenticated
    test "can filter by category", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".category-filter"))
      |> click(css(".filter-option[data-category='diagnostic']"))
      |> assert_has(css(".tool-card[data-category='diagnostic']"))
    end

    @tag :authenticated
    test "tool documentation available", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card:first-child .docs-link"))
      |> assert_has(css(".tool-documentation"))
    end
  end

  describe "MCP Tools - Execution" do
    @tag :authenticated
    test "can open tool execution modal", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card:first-child .execute-button"))
      |> assert_has(css(".tool-execution-modal"))
    end

    @tag :authenticated
    test "parameter form displayed", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='check_quality'] .execute-button"))
      |> assert_has(css(".parameter-form"))
    end

    @tag :authenticated
    test "required parameters marked", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='run_tests'] .execute-button"))
      |> assert_has(css(".parameter-field.required"))
    end

    @tag :authenticated
    test "parameter validation", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='run_tests'] .execute-button"))
      |> click(css(".run-tool-button"))
      |> assert_has(css(".field-error"))
    end

    @tag :authenticated
    @tag timeout: 60_000
    test "tool execution shows progress", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='check_compile'] .execute-button"))
      |> click(css(".run-tool-button"))
      |> assert_has(css(".execution-progress"))
    end

    @tag :authenticated
    test "can cancel running tool", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='run_tests'] .execute-button"))
      |> fill_in(css("#app-name"), with: "prismatic")
      |> click(css(".run-tool-button"))
      |> wait_for(css(".cancel-execution-button"), timeout: 5_000)
      |> click(css(".cancel-execution-button"))
      |> assert_has(css(".execution-cancelled"))
    end
  end

  describe "MCP Tools - Results" do
    @tag :authenticated
    @tag timeout: 60_000
    test "results displayed after execution", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='check_compile'] .execute-button"))
      |> click(css(".run-tool-button"))
      |> wait_for(css(".execution-results"), timeout: 30_000)
    end

    @tag :authenticated
    @tag timeout: 60_000
    test "results show success/failure status", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='check_compile'] .execute-button"))
      |> click(css(".run-tool-button"))
      |> wait_for(css(".execution-status"), timeout: 30_000)
    end

    @tag :authenticated
    @tag timeout: 60_000
    test "output can be copied", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='check_compile'] .execute-button"))
      |> click(css(".run-tool-button"))
      |> wait_for(css(".copy-output-button"), timeout: 30_000)
      |> click(css(".copy-output-button"))
      |> assert_has(css(".copied-indicator"))
    end

    @tag :authenticated
    @tag timeout: 60_000
    test "results can be exported", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='check_compile'] .execute-button"))
      |> click(css(".run-tool-button"))
      |> wait_for(css(".export-results-button"), timeout: 30_000)
      |> click(css(".export-results-button"))
      |> assert_has(css(".export-format-select"))
    end

    @tag :authenticated
    test "execution history available", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".execution-history-button"))
      |> assert_has(css(".history-list"))
      |> assert_has(css(".history-item"))
    end
  end

  describe "MCP Tools - Streaming Output" do
    @tag :authenticated
    @tag timeout: 120_000
    test "output streams in real-time", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='run_tests'] .execute-button"))
      |> fill_in(css("#app-name"), with: "prismatic")
      |> click(css(".run-tool-button"))
      |> wait_for(css(".output-stream"), timeout: 10_000)
      |> assert_has(css(".output-line"))
    end

    @tag :authenticated
    test "output auto-scrolls", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='run_tests'] .execute-button"))
      |> fill_in(css("#app-name"), with: "prismatic")
      |> click(css(".run-tool-button"))
      |> wait_for(css(".output-stream"), timeout: 10_000)
      |> execute_script("""
        const output = document.querySelector('.output-stream');
        return output.scrollTop + output.clientHeight >= output.scrollHeight - 100;
      """)
    end

    @tag :authenticated
    test "can pause auto-scroll", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='run_tests'] .execute-button"))
      |> fill_in(css("#app-name"), with: "prismatic")
      |> click(css(".run-tool-button"))
      |> wait_for(css(".pause-scroll-button"), timeout: 10_000)
      |> click(css(".pause-scroll-button"))
      |> assert_has(css(".pause-scroll-button.paused"))
    end
  end

  describe "MCP Tools - Error Handling" do
    @tag :authenticated
    test "tool not found error", %{session: session} do
      session
      |> visit("/mcp/tools/nonexistent")
      |> assert_has(css(".error-message", text: "Tool not found"))
    end

    @tag :authenticated
    test "execution error displayed", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='failing_tool'] .execute-button"))
      |> click(css(".run-tool-button"))
      |> wait_for(css(".execution-error"), timeout: 30_000)
    end

    @tag :authenticated
    test "can retry after error", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card[data-tool='flaky_tool'] .execute-button"))
      |> click(css(".run-tool-button"))
      |> wait_for(css(".retry-button"), timeout: 30_000)
      |> click(css(".retry-button"))
      |> assert_has(css(".execution-progress"))
    end

    @tag :authenticated
    test "timeout error handled", %{session: session} do
      session
      |> visit("/mcp/tools?simulate_timeout=true")
      |> click(css(".tool-card:first-child .execute-button"))
      |> click(css(".run-tool-button"))
      |> wait_for(css(".timeout-error"), timeout: 65_000)
    end
  end

  describe "MCP Tools - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "tool cards are keyboard accessible", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> send_keys([:tab])
      |> assert_has(css(".tool-card:focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "execution modal traps focus", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card:first-child .execute-button"))
      |> assert_has(css(".tool-execution-modal"))
      |> send_keys([:tab, :tab, :tab, :tab])
      |> assert_has(css(".tool-execution-modal :focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "results announced to screen readers", %{session: session} do
      session
      |> visit("/mcp/tools")
      |> click(css(".tool-card:first-child .execute-button"))
      |> click(css(".run-tool-button"))
      |> wait_for(css("[aria-live]"), timeout: 30_000)
    end
  end
end
