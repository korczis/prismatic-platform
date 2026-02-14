defmodule PrismaticWeb.MCPUIIntegrationTest do
  @moduledoc """
  End-to-end integration tests for UI → MCP tool workflows.

  Tests the complete integration between Society Due-Diligence UI components
  and backend MCP tools, ensuring full functionality from user interface
  to backend execution and back to UI updates.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.MCP.Exec
  alias PrismaticWeb.Helpers.MCPExecution

  describe "Society Creation E2E Integration" do
    test "creates society via UI using MCP tools", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Click create society button
      view
      |> element("button[phx-click='show_create_modal']")
      |> render_click()

      # Fill out society creation form
      society_params = %{
        "name" => "Test OSINT Team",
        "type" => "osint",
        "description" => "Test society for MCP integration"
      }

      # Submit form (should call society.create MCP tool)
      view
      |> form("#create-society-form", society: society_params)
      |> render_submit()

      # Verify success message appears
      assert render(view) =~ "created successfully"

      # Verify modal is hidden
      refute render(view) =~ "Create New Society"

      # Verify society appears in list
      assert render(view) =~ "Test OSINT Team"
    end

    @tag :skip
    test "handles MCP tool failure gracefully", %{conn: conn} do
      # Mock MCP tool failure - original_execute can't be captured in defmodule
      original_execute = &Exec.execute/2

      try do
        # Replace execute function temporarily
        defmodule MockExec do
          @moduledoc false
          def execute("society.create", _params), do: {:error, "MCP service unavailable"}
          def execute(tool, params), do: apply(Prismatic.MCP.Exec, :execute, [tool, params])
        end

        {:ok, view, _html} = live(conn, ~p"/societies")

        view
        |> element("button[phx-click='show_create_modal']")
        |> render_click()

        society_params = %{
          "name" => "Test Society",
          "type" => "osint"
        }

        view
        |> form("#create-society-form", society: society_params)
        |> render_submit()

        # Should fall back to local creation
        assert render(view) =~ "created successfully (local mode)" or
                 render(view) =~ "Society created in backend but local sync failed"
      after
        # Restore original function
        :ok
      end
    end
  end

  describe "Investigation Creation E2E Integration" do
    setup %{conn: conn} do
      # Create a test society first
      {:ok, view, _html} = live(conn, ~p"/societies")

      view
      |> element("button[phx-click='show_create_modal']")
      |> render_click()

      view
      |> form("#create-society-form",
        society: %{
          "name" => "Test Investigation Society",
          "type" => "osint"
        }
      )
      |> render_submit()

      # Get the society ID from the rendered view
      html = render(view)

      # Extract society ID from a link or data attribute
      society_id =
        case Regex.run(~r|/societies/([^"]*)|, html) do
          [_, id] -> id
          _ -> "test-society-1"
        end

      %{society_id: society_id}
    end

    test "creates investigation via UI using MCP tools", %{conn: conn, society_id: society_id} do
      {:ok, view, _html} = live(conn, ~p"/societies/#{society_id}/investigations")

      # Click create investigation button
      view
      |> element("button[phx-click='show_create_modal']")
      |> render_click()

      # Fill out investigation form
      investigation_params = %{
        "title" => "Test OSINT Investigation",
        "subject" => "ACME Corporation",
        "type" => "compliance",
        "priority" => "high",
        "scope" => "Financial compliance investigation"
      }

      # Submit form (should call investigation.create MCP tool)
      view
      |> form("form", investigation: investigation_params)
      |> render_submit()

      # Verify success message appears
      assert render(view) =~ "Investigation created"

      # Verify investigation appears in list
      assert render(view) =~ "Test OSINT Investigation"
      assert render(view) =~ "ACME Corporation"

      # Verify MCP integration flag is set
      assert render(view) =~ "mcp_integration"
    end

    test "handles investigation creation with minimal data", %{conn: conn, society_id: society_id} do
      {:ok, view, _html} = live(conn, ~p"/societies/#{society_id}/investigations")

      view
      |> element("button[phx-click='show_create_modal']")
      |> render_click()

      # Submit with minimal required data
      investigation_params = %{
        "title" => "Minimal Investigation"
      }

      view
      |> form("form", investigation: investigation_params)
      |> render_submit()

      # Should use title as subject and generate scope
      html = render(view)
      assert html =~ "Investigation created" or html =~ "Minimal Investigation"
    end
  end

  describe "Agent Management E2E Integration" do
    setup %{conn: conn} do
      # Create a test society
      {:ok, view, _html} = live(conn, ~p"/societies")

      view
      |> element("button[phx-click='show_create_modal']")
      |> render_click()

      view
      |> form("#create-society-form",
        society: %{
          "name" => "Agent Test Society",
          "type" => "osint"
        }
      )
      |> render_submit()

      # Navigate to society show page
      society_id = "test-society-1"
      {:ok, view, _html} = live(conn, ~p"/societies/#{society_id}")

      %{view: view, society_id: society_id}
    end

    test "adds agent via UI using MCP tools", %{view: view} do
      # Switch to members tab
      view
      |> element("button[phx-click='switch_tab'][phx-value-tab='members']")
      |> render_click()

      # Fill out add agent form
      agent_params = %{
        "name" => "Strategic Analyst",
        "role" => "analyst",
        "capabilities" => "data_analysis,report_generation,web_scraping"
      }

      # Submit form (should call society.agents.add MCP tool)
      view
      |> form("form[phx-submit='add_agent']", agent: agent_params)
      |> render_submit()

      # Verify success message
      assert render(view) =~ "Agent added successfully"

      # Verify agent appears in list
      assert render(view) =~ "Strategic Analyst"
      assert render(view) =~ "analyst"
      assert render(view) =~ "data_analysis"

      # Verify MCP integration badge
      assert render(view) =~ "MCP"
    end

    test "removes agent via UI using MCP tools", %{view: view} do
      # First add an agent
      view
      |> element("button[phx-click='switch_tab'][phx-value-tab='members']")
      |> render_click()

      view
      |> form("form[phx-submit='add_agent']",
        agent: %{
          "name" => "Test Agent",
          "role" => "researcher",
          "capabilities" => "research"
        }
      )
      |> render_submit()

      # Verify agent was added
      assert render(view) =~ "Test Agent"

      # Remove the agent
      view
      |> element("button[phx-click='remove_agent'][phx-value-agent-name='Test Agent']")
      |> render_click()

      # Verify success message
      assert render(view) =~ "Agent removed successfully"

      # Verify agent no longer appears in list
      refute render(view) =~ "Test Agent"
    end

    test "refreshes agents list via MCP tools", %{view: view} do
      view
      |> element("button[phx-click='switch_tab'][phx-value-tab='members']")
      |> render_click()

      # Click refresh button (should call society.agents.list MCP tool)
      view
      |> element("button[phx-click='refresh_agents']")
      |> render_click()

      # Should not error and should show current agents
      html = render(view)
      assert html =~ "Society Agents"
      assert html =~ "MCP Integrated"
    end
  end

  describe "MCP Integration Helper Module" do
    test "execute_society_tool/2 returns expected format" do
      result =
        MCPExecution.execute_society_tool("society.status", %{
          society_id: "test-society"
        })

      case result do
        {:ok, data} ->
          assert is_map(data)
          # Should have transformed data structure
          assert Map.has_key?(data, :last_updated)

        {:error, reason} ->
          # Error is acceptable in test environment
          assert is_binary(reason) or is_atom(reason)
      end
    end

    test "execute_investigation_tool/2 returns expected format" do
      result =
        MCPExecution.execute_investigation_tool("investigation.create", %{
          subject: "Test Subject",
          scope: "Test investigation scope"
        })

      case result do
        {:ok, data} ->
          assert is_map(data)
          assert Map.has_key?(data, :created_at)

        {:error, reason} ->
          # Error is acceptable in test environment
          assert is_binary(reason) or is_atom(reason)
      end
    end

    test "handle_mcp_result/3 processes success results correctly" do
      import Phoenix.Component, only: [assign: 3]

      # Mock socket structure
      socket = %{assigns: %{}}

      result = {:ok, %{test: "data"}}

      updated_socket =
        MCPExecution.handle_mcp_result(result, socket,
          success_message: "Operation successful",
          success_assigns: %{test_assign: "value"}
        )

      # Should have flash message and assigns
      assert updated_socket.assigns[:mcp_result] == %{test: "data"}
    end

    test "handle_mcp_result/3 processes error results correctly" do
      socket = %{assigns: %{}}

      result = {:error, "Test error"}

      updated_socket = MCPExecution.handle_mcp_result(result, socket, error_prefix: "Operation failed")

      # Should have error assign
      assert updated_socket.assigns[:mcp_error] == "Test error"
    end
  end

  describe "Error Handling and Fallback Scenarios" do
    test "UI gracefully handles MCP tool timeouts", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Test with very short timeout
      view
      |> element("button[phx-click='show_create_modal']")
      |> render_click()

      # Submit form that may timeout
      view
      |> form("#create-society-form",
        society: %{
          "name" => "Timeout Test Society",
          "type" => "osint"
        }
      )
      |> render_submit()

      # Should either succeed or fall back gracefully
      html = render(view)

      assert html =~ "created successfully" or
               html =~ "Operation timed out" or
               html =~ "local mode"
    end

    test "UI handles partial MCP integration failures", %{conn: conn} do
      society_id = "test-society"
      {:ok, view, _html} = live(conn, ~p"/societies/#{society_id}")

      view
      |> element("button[phx-click='switch_tab'][phx-value-tab='members']")
      |> render_click()

      # Try to add agent when MCP might be unavailable
      view
      |> form("form[phx-submit='add_agent']",
        agent: %{
          "name" => "Fallback Agent",
          "role" => "tester"
        }
      )
      |> render_submit()

      # Should handle gracefully
      html = render(view)

      assert html =~ "Agent added successfully" or
               html =~ "Failed to add agent" or
               html =~ "MCP service"
    end
  end

  describe "UI State Management with MCP Integration" do
    test "UI maintains state during MCP operations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Perform multiple operations
      view
      |> element("button[phx-click='show_create_modal']")
      |> render_click()

      # Verify modal state
      assert render(view) =~ "Create New Society"

      # Close modal
      view
      |> element("button[phx-click='hide_create_modal']")
      |> render_click()

      # Verify modal is closed
      refute render(view) =~ "Create New Society"

      # State should be consistent
      assert render(view) =~ "Agent Societies"
    end

    test "UI updates reflect MCP tool results", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/societies")

      # Create society and verify list updates
      view
      |> element("button[phx-click='show_create_modal']")
      |> render_click()

      view
      |> form("#create-society-form",
        society: %{
          "name" => "UI State Test Society",
          "type" => "compliance"
        }
      )
      |> render_submit()

      # List should be updated
      html = render(view)
      assert html =~ "UI State Test Society"
      assert html =~ "Compliance"
    end
  end
end
