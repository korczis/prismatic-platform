defmodule PrismaticWeb.Intelligence.FusionLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  @moduletag :integration

  describe "Intelligence Fusion LiveView" do
    test "mounts successfully", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/fusion")

      assert html =~ "Intelligence Fusion"
      assert html =~ "Unified OSINT → DD → Academy workflow orchestration"
    end

    test "displays entity type selection", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/intelligence/fusion")

      assert html =~ "Entity Type"
      assert html =~ "Company"
      assert html =~ "Person"
      assert html =~ "Domain"
      assert html =~ "IP Address"
      assert html =~ "Email"
    end

    test "allows entity type selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Select person entity type
      view |> element("button[phx-value-type='person']") |> render_click()

      html = render(view)
      assert html =~ "Person"
    end

    test "displays workflow stages", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/fusion")

      assert html =~ "Entity Input"
      assert html =~ "OSINT Execution"
      assert html =~ "DD Enrichment"
      assert html =~ "Academy Analysis"
      assert html =~ "Evidence Synthesis"
    end

    test "shows workflow progress indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/fusion")

      assert html =~ "Workflow Progress"
      assert html =~ "Session:"
    end

    test "displays session state panel", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/fusion")

      assert html =~ "Session State"
      assert html =~ "DD Pipeline"
      assert html =~ "Academy Cases"
    end

    test "shows reset workflow button", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      assert has_element?(view, "button[phx-click='reset_workflow']")
    end

    test "validates entity form submission", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Try to submit empty form
      view |> element("form") |> render_submit(%{"entity" => %{}})

      assert_receive {:flash, :error, _message}
    end

    test "handles workflow start with valid entity data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Submit valid company entity
      view
      |> element("form")
      |> render_submit(%{
        "entity" => %{
          "name" => "Test Company",
          "domain" => "test.com",
          "registration_id" => "12345"
        }
      })

      html = render(view)
      # Should show OSINT execution in progress
      assert html =~ "OSINT Execution"
    end

    test "displays empty states correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/fusion")

      assert html =~ "OSINT tools will appear here when workflow starts"
    end

    test "renders error display when needed", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Simulate error state by trying invalid form submission
      view |> element("form") |> render_submit(%{"entity" => %{"invalid" => "data"}})

      html = render(view)
      # Should show form validation error
      assert html =~ "Please fill in all required fields"
    end
  end

  describe "workflow coordination" do
    test "handles pause and resume workflow", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Start workflow
      view
      |> element("form")
      |> render_submit(%{
        "entity" => %{
          "name" => "Test Company",
          "domain" => "test.com",
          "registration_id" => "12345"
        }
      })

      html = render(view)
      # Should show pause button when workflow is active
      assert has_element?(view, "button[phx-click='pause_workflow']")

      # Pause workflow
      view |> element("button[phx-click='pause_workflow']") |> render_click()

      html = render(view)
      # Should show resume button when paused
      assert has_element?(view, "button[phx-click='resume_workflow']")
    end

    test "handles workflow reset", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Start workflow
      view
      |> element("form")
      |> render_submit(%{
        "entity" => %{
          "name" => "Test Company",
          "domain" => "test.com",
          "registration_id" => "12345"
        }
      })

      # Reset workflow
      view |> element("button[phx-click='reset_workflow']") |> render_click()

      html = render(view)
      # Should be back to input stage
      assert html =~ "Entity Type"
      assert html =~ "Start Intelligence Fusion"
    end

    test "handles export results", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Start workflow
      view
      |> element("form")
      |> render_submit(%{
        "entity" => %{
          "name" => "Test Company",
          "domain" => "test.com",
          "registration_id" => "12345"
        }
      })

      # Export results
      view |> element("button[phx-click='export_results']") |> render_click()

      assert_receive {:flash, :info, message}
      assert message =~ "exported successfully"
    end
  end

  describe "entity type handling" do
    test "shows correct form fields for company", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      view |> element("button[phx-value-type='company']") |> render_click()

      html = render(view)
      assert html =~ "Name"
      assert html =~ "Domain"
      assert html =~ "Registration Id"
    end

    test "shows correct form fields for person", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      view |> element("button[phx-value-type='person']") |> render_click()

      html = render(view)
      assert html =~ "Name"
      assert html =~ "Email"
      assert html =~ "Phone"
    end

    test "shows correct form fields for domain", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      view |> element("button[phx-value-type='domain']") |> render_click()

      html = render(view)
      assert html =~ "Domain"
      assert html =~ "Subdomain"
    end

    test "shows correct form fields for ip", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      view |> element("button[phx-value-type='ip']") |> render_click()

      html = render(view)
      assert html =~ "Ip Address"
      assert html =~ "Cidr"
    end

    test "shows correct form fields for email", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      view |> element("button[phx-value-type='email']") |> render_click()

      html = render(view)
      assert html =~ "Email Address"
      assert html =~ "Domain"
    end
  end

  describe "real-time updates" do
    test "handles PubSub messages during workflow", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Start workflow to get session_id
      view
      |> element("form")
      |> render_submit(%{
        "entity" => %{
          "name" => "Test Company",
          "domain" => "test.com",
          "registration_id" => "12345"
        }
      })

      # Simulate OSINT execution started message
      send(view.pid, {:osint_execution_started, "test-tool", "run_123"})

      html = render(view)
      assert html =~ "test-tool"
    end

    test "updates progress when receiving PubSub events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Start workflow
      view
      |> element("form")
      |> render_submit(%{
        "entity" => %{
          "name" => "Test Company",
          "domain" => "test.com",
          "registration_id" => "12345"
        }
      })

      # Simulate progress update
      send(view.pid, {:osint_execution_progress, "test-tool", 50})

      html = render(view)
      # Should show progress update in UI
      assert html =~ "50"
    end

    test "handles workflow completion events", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/fusion")

      # Start workflow
      view
      |> element("form")
      |> render_submit(%{
        "entity" => %{
          "name" => "Test Company",
          "domain" => "test.com",
          "registration_id" => "12345"
        }
      })

      # Simulate completion
      results = %{
        tool: "test-tool",
        status: "success",
        findings: []
      }

      send(view.pid, {:osint_execution_complete, "test-tool", results})

      # Should advance workflow stage
      html = render(view)
      assert html =~ "COMPLETED"
    end
  end
end
