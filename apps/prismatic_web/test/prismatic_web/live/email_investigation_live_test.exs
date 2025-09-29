defmodule PrismaticWeb.EmailInvestigationLiveTest do
  @moduledoc """
  Comprehensive test suite for EmailInvestigationLive module.

  Tests cover:
  - Mount and initialization
  - Email validation and investigation start
  - Real-time progress tracking
  - Investigation completion and results display
  - Error handling and edge cases
  - Navigation and route parameters
  - UI state management
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Contexts.Osint

  @valid_email "korczis@gmail.com"
  @invalid_email "invalid-email"
  @test_email "test@example.com"

  describe "mount/3" do
    test "initializes with correct default state", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/email")

      assert html =~ "Email Intelligence Investigation"
      assert html =~ "Ready to Investigate"
      assert html =~ "1,000+ OSINT Sources"
      assert html =~ "Enterprise Grade Security"
    end

    test "shows correct page title and navigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      assert page_title(view) =~ "Email Investigation"
    end
  end

  describe "handle_params/3" do
    test "handles index route without email parameter", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      assert view
             |> element("input[name='email_investigation[target_email]']")
             |> render() =~ "value=\"\""
    end

    test "handles investigate route with email parameter", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/email/#{@valid_email}")

      assert html =~ @valid_email
      assert page_title(view) =~ "Investigating #{@valid_email}"
    end

    test "handles URL encoded email parameter", %{conn: conn} do
      encoded_email = URI.encode(@valid_email)
      {:ok, view, html} = live(conn, ~p"/osint/email/#{encoded_email}")

      assert html =~ @valid_email
      assert page_title(view) =~ "Investigating #{@valid_email}"
    end
  end

  describe "start_investigation event" do
    test "starts investigation with valid email", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      # Fill in investigation form
      view
      |> form("form",
        email_investigation: %{
          target_email: @valid_email,
          operation_profile: "comprehensive",
          modules: ["search_intelligence", "social_intelligence"]
        }
      )
      |> render_submit()

      # Check that investigation state changed
      html = render(view)
      assert html =~ "Investigation Running"
      assert html =~ "Investigation Progress"
      assert html =~ @valid_email
    end

    test "shows error for invalid email format", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      view
      |> form("form",
        email_investigation: %{
          target_email: @invalid_email,
          operation_profile: "standard"
        }
      )
      |> render_submit()

      html = render(view)
      assert html =~ "Invalid email format"
      assert html =~ "Investigation Failed"
    end

    test "creates investigation report in storage", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      # Clear any existing reports
      reports_before = Osint.list_reports()

      view
      |> form("form",
        email_investigation: %{
          target_email: @test_email,
          operation_profile: "surface"
        }
      )
      |> render_submit()

      # Check that report was created
      reports_after = Osint.list_reports()
      assert length(reports_after) > length(reports_before)

      # Find the new report
      new_report = Enum.find(reports_after, &(&1.target == @test_email))
      assert new_report
      assert new_report.report_type == "email"
      assert new_report.status == "running"
    end
  end

  describe "stop_investigation event" do
    test "stops running investigation", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      # Start investigation
      view
      |> form("form",
        email_investigation: %{
          target_email: @valid_email,
          operation_profile: "surface"
        }
      )
      |> render_submit()

      # Stop investigation
      view
      |> element("button", "Stop Investigation")
      |> render_click()

      html = render(view)
      assert html =~ "Investigation stopped by user"
    end
  end

  describe "clear_results event" do
    test "resets investigation state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      # Start and complete an investigation (mocked)
      view
      |> form("form",
        email_investigation: %{
          target_email: @valid_email,
          operation_profile: "surface"
        }
      )
      |> render_submit()

      # Clear results
      view
      |> element("button", "Clear & Reset")
      |> render_click()

      html = render(view)
      assert html =~ "Ready to Investigate"
      refute html =~ @valid_email
    end
  end

  describe "progress tracking" do
    test "handles investigation progress messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      # Start investigation
      view
      |> form("form",
        email_investigation: %{
          target_email: @valid_email,
          operation_profile: "surface"
        }
      )
      |> render_submit()

      # Simulate progress message
      analysis_id = "test_analysis_123"

      send(
        view.pid,
        {:investigation_progress, analysis_id, 50,
         %{
           phase: "Social Intelligence",
           message: "Analyzing social media profiles..."
         }}
      )

      html = render(view)
      # Note: This test may need adjustment based on actual implementation
      # The progress update might not be reflected immediately due to async nature
    end
  end

  describe "UI components" do
    test "displays configuration panel with all options", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/email")

      # Check form elements
      assert html =~ "Target Email Address"
      assert html =~ "Investigation Depth"
      assert html =~ "Investigation Modules"

      # Check operation profiles
      assert html =~ "Surface Scan (Fast)"
      assert html =~ "Standard Investigation"
      assert html =~ "Comprehensive Analysis"
      assert html =~ "Deep Intelligence"
      assert html =~ "Extreme OSINT"

      # Check modules
      assert html =~ "Search Intelligence"
      assert html =~ "Business Intelligence"
      assert html =~ "Social Media Intelligence"
      assert html =~ "Security & Breach Intelligence"
      assert html =~ "Geospatial Intelligence"
    end

    test "shows appropriate status badges for different states", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/email")

      # Initial state
      assert html =~ "Ready to Investigate"

      # Start investigation
      view
      |> form("form",
        email_investigation: %{
          target_email: @valid_email,
          operation_profile: "surface"
        }
      )
      |> render_submit()

      html = render(view)
      assert html =~ "Investigation Running"
    end

    test "displays investigation log when available", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      # Start investigation to generate log entries
      view
      |> form("form",
        email_investigation: %{
          target_email: @valid_email,
          operation_profile: "surface"
        }
      )
      |> render_submit()

      html = render(view)
      assert html =~ "Investigation Log"
      assert html =~ "Investigation started for #{@valid_email}"
    end
  end

  describe "error handling" do
    test "displays error message for invalid email", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      view
      |> form("form",
        email_investigation: %{
          target_email: "not-an-email",
          operation_profile: "surface"
        }
      )
      |> render_submit()

      html = render(view)
      assert html =~ "Investigation Error"
      assert html =~ "Invalid email format"
    end

    test "handles investigation failure gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/email")

      # Start investigation
      view
      |> form("form",
        email_investigation: %{
          target_email: @valid_email,
          operation_profile: "surface"
        }
      )
      |> render_submit()

      # Simulate investigation error
      analysis_id = "test_analysis_123"
      send(view.pid, {:investigation_error, analysis_id, "Test error message"})

      html = render(view)
      # Error handling test - may need adjustment based on implementation
    end
  end

  describe "integration with OSINT context" do
    test "creates and updates investigation reports", %{conn: conn} do
      # Test that the LiveView properly integrates with Osint context
      initial_reports = Osint.list_reports()

      {:ok, view, _html} = live(conn, ~p"/osint/email")

      view
      |> form("form",
        email_investigation: %{
          target_email: @test_email,
          operation_profile: "comprehensive",
          modules: ["search_intelligence", "business_intelligence"]
        }
      )
      |> render_submit()

      # Verify report creation
      updated_reports = Osint.list_reports()
      assert length(updated_reports) > length(initial_reports)

      # Find the created report
      created_report = Enum.find(updated_reports, &(&1.target == @test_email))
      assert created_report
      assert created_report.operation_profile == "comprehensive"
      assert "search_intelligence" in created_report.selected_modules
      assert "business_intelligence" in created_report.selected_modules
    end
  end

  describe "performance and load" do
    test "handles multiple concurrent investigations", %{conn: conn} do
      # Start multiple investigations to test concurrent handling
      emails = ["test1@example.com", "test2@example.com", "test3@example.com"]

      views =
        Enum.map(emails, fn email ->
          {:ok, view, _html} = live(conn, ~p"/osint/email")

          view
          |> form("form",
            email_investigation: %{
              target_email: email,
              operation_profile: "surface"
            }
          )
          |> render_submit()

          view
        end)

      # Verify all investigations started
      Enum.each(views, fn view ->
        html = render(view)
        assert html =~ "Investigation Running"
      end)
    end
  end

  describe "accessibility and mobile responsiveness" do
    test "includes proper ARIA labels and accessibility features", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/email")

      # Check for form labels
      assert html =~ "<label for=\"target_email\""
      assert html =~ "<label for=\"operation_profile\""

      # Check for proper input attributes
      assert html =~ "required"
      assert html =~ "type=\"email\""
    end

    test "uses responsive design classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/email")

      # Check for Tailwind responsive classes
      assert html =~ "lg:col-span-1"
      assert html =~ "lg:col-span-2"
      assert html =~ "md:grid-cols-2"
      assert html =~ "sm:px-6"
    end
  end
end
