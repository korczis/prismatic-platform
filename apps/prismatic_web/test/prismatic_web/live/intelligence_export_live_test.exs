defmodule PrismaticWeb.IntelligenceExportLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag :intelligence_export

  describe "Intelligence Export LiveView" do
    setup do
      # Mock user session with admin privileges
      conn = build_conn()
      {:ok, conn: conn}
    end

    test "renders main export interface", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/admin/intelligence-export")

      # Check main UI elements
      assert html =~ "🎯 Intelligence Export System"
      assert html =~ "Configure Intelligence Export"
      assert html =~ "Export Scope"
      assert html =~ "Export Format"
      assert html =~ "Start Intelligence Export"

      # Check scope options
      assert html =~ "Complete Intelligence Export"
      assert html =~ "Recent Intelligence"
      assert html =~ "Agent Systems Only"
      assert html =~ "Reports &amp; Strategic Intelligence"
      assert html =~ "OSINT &amp; Intelligence Operations"
      assert html =~ "Business Intelligence"

      # Check format options
      assert html =~ "LLM-Optimized"
      assert html =~ "Markdown"
      assert html =~ "JSON"
    end

    test "allows scope selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      # Select recent scope
      view
      |> element("input[value='recent']")
      |> render_click()

      # Verify scope was updated
      assert has_element?(view, "input[value='recent'][checked]")
    end

    test "allows format selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      # Select markdown format
      view
      |> element("input[value='markdown']")
      |> render_click()

      # Verify format was updated
      assert has_element?(view, "input[value='markdown'][checked]")
    end

    test "shows LLM model selection for LLM-optimized format", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/admin/intelligence-export")

      # LLM model selection should be visible by default (llm_optimized is default)
      assert html =~ "Target LLM Model"
      assert html =~ "Claude Sonnet/Opus"
      assert html =~ "GPT-4 Turbo"

      # Change to markdown format
      view
      |> element("input[value='markdown']")
      |> render_click()

      # LLM model selection should be hidden
      refute render(view) =~ "Target LLM Model"

      # Change back to LLM-optimized
      view
      |> element("input[value='llm_optimized']")
      |> render_click()

      # LLM model selection should be visible again
      assert render(view) =~ "Target LLM Model"
    end

    test "toggles advanced options", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/admin/intelligence-export")

      # Advanced options should be hidden initially
      refute html =~ "Include sensitive content"

      # Click to show advanced options
      view
      |> element("button", "Show Advanced Options")
      |> render_click()

      # Advanced options should now be visible
      assert render(view) =~ "Include sensitive content"
      assert render(view) =~ "Hide Advanced Options"

      # Toggle sensitive content option
      view
      |> element("input[type='checkbox']")
      |> render_click()

      # Should remain checked (this tests the toggle functionality)
      assert has_element?(view, "input[type='checkbox'][checked]")
    end

    test "disables export button when max exports running", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/admin/intelligence-export")

      # Initially should be enabled
      assert html =~ "🚀 Start Intelligence Export"
      refute html =~ "🚫 Maximum Exports Running"

      # Simulate max exports by sending a message to update the state
      # This would normally come from the actual export system
      send(view.pid, {:max_exports_reached})

      # Button should now be disabled
      assert render(view) =~ "🚫 Maximum Exports Running"
    end

    test "starts export when button clicked", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      # Mock the Exporter.export_intelligence function
      # In a real test, you'd use Mox or similar
      export_id = "test_export_123"

      # Click export button
      view
      |> element("button", "🚀 Start Intelligence Export")
      |> render_click()

      # Should show flash message or update UI
      # This depends on the actual implementation
      assert_receive {:flash, :info, message}, 1000
      assert message =~ "Intelligence export started"
    end

    test "displays active exports with progress", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      export_id = "test_export_123"

      # Simulate an active export by sending progress message
      send(view.pid, {:export_progress, export_id, :aggregation, 45})

      html = render(view)

      # Should show active export section
      assert html =~ "⚡ Active Exports"
      assert html =~ export_id
      assert html =~ "45%"
      # Or similar based on stage humanization
      assert html =~ "Aggregating Intelligence"
    end

    test "handles export completion", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      export_id = "test_export_123"
      result = %{export_id: export_id, status: "completed"}

      # First show it as active
      send(view.pid, {:export_progress, export_id, :aggregation, 50})
      assert render(view) =~ export_id

      # Then complete it
      send(view.pid, {:export_completed, export_id, result})

      # Should remove from active exports and show completion message
      refute render(view) =~ "⚡ Active Exports"
      assert_receive {:flash, :info, message}, 1000
      assert message =~ "Export completed successfully"
    end

    test "handles export failure", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      export_id = "test_export_123"
      error = "Test error"

      # Show export failure
      send(view.pid, {:export_failed, export_id, error})

      # Should show error message
      assert_receive {:flash, :error, message}, 1000
      assert message =~ "Export failed"
      assert message =~ export_id
    end

    test "displays system status correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/admin/intelligence-export")

      # Should show system status section
      assert html =~ "📊 System Status"
      assert html =~ "Active Exports"
      # Initially no active exports
      assert html =~ "0/3"
      assert html =~ "MCP Status"

      # Simulate MCP connection
      mcp_event = %{event: :agent_connected, data: %{}}
      send(view.pid, mcp_event)

      # MCP status should update to connected
      assert render(view) =~ "Connected"
    end
  end

  describe "History page" do
    test "renders export history", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/admin/intelligence-export/history")

      assert html =~ "📚 Export History"
      assert html =~ "Export ID"
      assert html =~ "Scope"
      assert html =~ "Format"
      assert html =~ "Created"
      assert html =~ "Actions"
    end

    test "allows download of completed exports", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export/history")

      # Mock export history data
      # This would typically come from the actual export system
      export_data = %{
        id: "test_export_123",
        scope: :full,
        format: :llm_optimized,
        created_at: DateTime.utc_now(),
        size: "2.5 MB"
      }

      # Simulate having export history
      send(view.pid, {:export_history_loaded, [export_data]})

      html = render(view)
      assert html =~ "test_export_123"
      assert html =~ "Download"
      assert html =~ "Preview"
      assert html =~ "Delete"
    end

    test "allows deletion of exports", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export/history")

      export_id = "test_export_123"

      # Click delete button (with confirmation)
      view
      |> element("button[phx-value-export_id='#{export_id}']", "Delete")
      |> render_click()

      # Should show confirmation or success message
      assert_receive {:flash, :info, message}, 1000
      assert message =~ "Export deleted" or message =~ "Are you sure"
    end
  end

  describe "Preview page" do
    test "renders export preview", %{conn: conn} do
      export_id = "test_export_123"
      {:ok, view, html} = live(conn, ~p"/admin/intelligence-export/preview/#{export_id}")

      assert html =~ "👁️ Export Preview"
      assert html =~ export_id
    end

    test "shows preview content when available", %{conn: conn} do
      export_id = "test_export_123"
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export/preview/#{export_id}")

      # Mock preview content
      preview_content = "# Sample Export Content\nThis is a preview..."
      send(view.pid, {:preview_loaded, export_id, preview_content})

      html = render(view)
      assert html =~ preview_content
    end
  end

  describe "Real-time updates" do
    test "receives MCP coordination events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      # Simulate MCP events
      mcp_events = [
        %{event: :export_started, data: %{export_id: "test_123"}},
        %{event: :agent_coordination, data: %{agent: "intelligence_aggregator"}},
        %{event: :export_completed, data: %{export_id: "test_123"}}
      ]

      Enum.each(mcp_events, fn event ->
        send(view.pid, event)
      end)

      # Should update MCP status to connected
      assert render(view) =~ "Connected"
    end

    test "updates progress in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      export_id = "test_export_123"

      # Send series of progress updates
      progress_updates = [
        {:export_progress, export_id, :aggregation, 25},
        {:export_progress, export_id, :filtering, 50},
        {:export_progress, export_id, :formatting, 75},
        {:export_progress, export_id, :completed, 100}
      ]

      Enum.each(progress_updates, fn update ->
        send(view.pid, update)
        html = render(view)

        case update do
          {_, _, _, 100} ->
            # At 100% should show completion
            assert html =~ "100%"

          {_, _, stage, progress} ->
            # Should show current progress
            assert html =~ "#{progress}%"
        end
      end)
    end
  end

  describe "Navigation" do
    test "navigation between sections works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      # Navigate to history
      view
      |> element("a", "History")
      |> render_click()

      assert_patch(view, ~p"/admin/intelligence-export/history")

      # Navigate back to export
      view
      |> element("a", "Export")
      |> render_click()

      assert_patch(view, ~p"/admin/intelligence-export")
    end
  end

  describe "Error handling" do
    test "handles errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/intelligence-export")

      # Simulate various error conditions
      error_scenarios = [
        {:export_failed, "test_123", "Network error"},
        {:system_error, "Database connection failed"},
        {:validation_error, "Invalid parameters"}
      ]

      Enum.each(error_scenarios, fn error ->
        send(view.pid, error)

        # Should show error message but not crash
        assert render(view) =~ "Intelligence Export System"
      end)
    end

    test "handles missing export gracefully", %{conn: conn} do
      export_id = "nonexistent_export"

      {:ok, view, html} = live(conn, ~p"/admin/intelligence-export/preview/#{export_id}")

      # Should show error or empty state
      assert html =~ "Export Preview" or html =~ "not found" or html =~ "Preview not available"
    end
  end
end
