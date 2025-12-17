defmodule PrismaticWeb.VisitorsDashboardPanelsTest do
  @moduledoc """
  Comprehensive unit tests for Visitors Dashboard Panel 2 (Company Intelligence)
  and Panel 3 (Role Inference) functionality.

  Tests cover:
  - Panel rendering and visibility
  - Toggle interactions
  - PII redaction based on confidence thresholds
  - Confidence visualization
  - Real-time updates via PubSub
  - Error states and edge cases
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @customer_id "test_customer_panels"
  @high_confidence 0.89
  @medium_confidence 0.65
  @low_confidence 0.45

  # Use the standard authentication helper from ConnCase
  setup :register_and_log_in_user

  describe "Panel 2: Company Intelligence" do
    test "renders company details panel on initial load", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard/visitors")

      # Verify panel structure exists
      assert html =~ "Company Intelligence"
      assert html =~ "data-panel=\"company-intelligence\""
      assert has_element?(view, "[data-panel='company-intelligence']")
    end

    test "displays company information when visitor has company data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Simulate company identification event
      send(
        view.pid,
        {:company_identified,
         %{
           session_id: "test_company_123",
           company_name: "Acme Corp",
           domain: "acme-corp.com",
           company_type: "Technology",
           network: "Corporate Network",
           timestamp: DateTime.utc_now()
         }}
      )

      html = render(view)
      assert html =~ "Acme Corp"
      assert html =~ "acme-corp.com"
      assert html =~ "Technology"
    end

    test "toggles company panel expansion on click", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Initial state should be expanded
      assert view.assigns.show_company_panel == true

      # Toggle to collapsed
      view |> element("[phx-click='toggle_company_panel']") |> render_click()
      assert has_element?(view, "[data-panel='company-intelligence']")
      # Content hidden
      refute render(view) =~ "Company details content"

      # Toggle back to expanded
      view |> element("[phx-click='toggle_company_panel']") |> render_click()
      assert render(view) =~ "Company Intelligence"
    end

    test "displays PII redaction notice when confidence < 70%", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send low-confidence visitor data
      send(view.pid, {:session_created,
       %{
         session_id: "low_conf_visitor",
         # 65% < 70%
         confidence: @medium_confidence,
         company: "Example Corp",
         timestamp: DateTime.utc_now()
       }})

      send(
        view.pid,
        {:role_inferred,
         %{
           session_id: "low_conf_visitor",
           role: "Sales Director",
           confidence: @medium_confidence,
           timestamp: DateTime.utc_now()
         }}
      )

      # Select the visitor
      view |> element("[phx-click='select_visitor'][phx-value-session-id='low_conf_visitor']") |> render_click()

      html = render(view)
      # When confidence < 70%, PII should be redacted
      assert html =~ "PII Redacted"
      assert html =~ "Confidence below threshold"
    end

    test "does not show PII redaction when confidence >= 70%", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send high-confidence visitor data
      send(view.pid, {:role_inferred,
       %{
         session_id: "high_conf_visitor",
         role: "VP Engineering",
         # 89% >= 70%
         confidence: @high_confidence,
         company: "Tech Corp",
         timestamp: DateTime.utc_now()
       }})

      html = render(view)
      refute html =~ "PII Redacted"
      assert html =~ "VP Engineering"
    end

    test "handles missing company data gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send visitor without company data
      send(
        view.pid,
        {:session_created,
         %{
           session_id: "no_company_visitor",
           timestamp: DateTime.utc_now()
         }}
      )

      html = render(view)
      assert html =~ "Detecting..."
      refute html =~ "Error"
    end

    test "updates company panel when visitor selection changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Add first visitor
      send(
        view.pid,
        {:company_identified,
         %{
           session_id: "visitor_1",
           company_name: "Company One",
           timestamp: DateTime.utc_now()
         }}
      )

      # Add second visitor
      send(
        view.pid,
        {:company_identified,
         %{
           session_id: "visitor_2",
           company_name: "Company Two",
           timestamp: DateTime.utc_now()
         }}
      )

      # Select first visitor
      view |> element("[phx-click='select_visitor'][phx-value-session-id='visitor_1']") |> render_click()
      assert render(view) =~ "Company One"

      # Select second visitor
      view |> element("[phx-click='select_visitor'][phx-value-session-id='visitor_2']") |> render_click()
      assert render(view) =~ "Company Two"
    end

    test "maintains panel state across visitor selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Toggle panel closed
      view |> element("[phx-click='toggle_company_panel']") |> render_click()

      # Add and select visitor
      send(
        view.pid,
        {:company_identified,
         %{
           session_id: "state_test_visitor",
           company_name: "State Test Corp",
           timestamp: DateTime.utc_now()
         }}
      )

      view |> element("[phx-click='select_visitor'][phx-value-session-id='state_test_visitor']") |> render_click()

      # Panel should remain closed
      refute view.assigns.show_company_panel
    end

    test "displays company enrichment progress indicators", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send enrichment progress event
      send(
        view.pid,
        {:candidates_enriched,
         %{
           session_id: "enriching_visitor",
           candidates_count: 5,
           timestamp: DateTime.utc_now()
         }}
      )

      html = render(view)
      assert html =~ "5"
      assert html =~ "candidates"
    end

    test "shows company network information when available", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      send(
        view.pid,
        {:company_identified,
         %{
           session_id: "network_visitor",
           company_name: "Network Corp",
           network: "Corporate VPN",
           domain: "network-corp.com",
           timestamp: DateTime.utc_now()
         }}
      )

      html = render(view)
      assert html =~ "Corporate VPN"
      assert html =~ "network-corp.com"
    end

    test "handles rapid company update events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Rapid fire multiple updates
      for i <- 1..10 do
        send(
          view.pid,
          {:company_identified,
           %{
             session_id: "rapid_visitor",
             company_name: "Company #{i}",
             timestamp: DateTime.utc_now()
           }}
        )
      end

      # Should show latest update
      html = render(view)
      assert html =~ "Company 10"
    end
  end

  describe "Panel 3: Role Inference" do
    test "renders role inference panel with confidence visualization", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard/visitors")

      assert html =~ "Role Inference"
      assert html =~ "data-panel=\"role-inference\""
      assert has_element?(view, "[data-panel='role-inference']")
      assert has_element?(view, "[data-testid='confidence-bar']")
    end

    test "shows green confidence bar for high confidence (>= 80%)", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      send(view.pid, {:role_inferred,
       %{
         session_id: "high_conf_role",
         role: "Enterprise Sales Director",
         # 89% >= 80%
         confidence: @high_confidence,
         reasoning: "High-intent behavior detected",
         timestamp: DateTime.utc_now()
       }})

      html = render(view)
      assert html =~ "bg-green-500"
      assert html =~ "89%"
      assert html =~ "Enterprise Sales Director"
    end

    test "shows yellow confidence bar for medium confidence (60-79%)", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      send(view.pid, {:role_inferred,
       %{
         session_id: "medium_conf_role",
         role: "Product Manager",
         # 65%
         confidence: @medium_confidence,
         timestamp: DateTime.utc_now()
       }})

      html = render(view)
      assert html =~ "bg-yellow-500"
      assert html =~ "65%"
    end

    test "shows red confidence bar for low confidence (< 60%)", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      send(view.pid, {:role_inferred,
       %{
         session_id: "low_conf_role",
         role: "Unknown Role",
         # 45%
         confidence: @low_confidence,
         timestamp: DateTime.utc_now()
       }})

      html = render(view)
      assert html =~ "bg-red-500"
      assert html =~ "45%"
    end

    test "toggles role panel expansion", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Initial state should be expanded
      assert view.assigns.show_role_panel == true

      # Toggle to collapsed
      view |> element("[phx-click='toggle_role_panel']") |> render_click()
      refute render(view) =~ "Role details content"

      # Toggle back to expanded
      view |> element("[phx-click='toggle_role_panel']") |> render_click()
      assert render(view) =~ "Role Inference"
    end

    test "displays decision maker indicator when applicable", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      send(
        view.pid,
        {:role_inferred,
         %{
           session_id: "decision_maker",
           role: "Chief Technology Officer",
           confidence: @high_confidence,
           is_decision_maker: true,
           timestamp: DateTime.utc_now()
         }}
      )

      html = render(view)
      assert html =~ "Decision Maker"
      assert html =~ "Chief Technology Officer"
    end

    test "handles epistemic status indicators", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      send(
        view.pid,
        {:role_inferred,
         %{
           session_id: "epistemic_visitor",
           role: "Senior Developer",
           confidence: @high_confidence,
           epistemic_status: :high_confidence,
           timestamp: DateTime.utc_now()
         }}
      )

      html = render(view)
      assert html =~ "high_confidence"
    end

    test "shows abstention state when inference fails", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      send(
        view.pid,
        {:role_inferred,
         %{
           session_id: "abstained_visitor",
           role: nil,
           confidence: 0.0,
           epistemic_status: :abstained,
           timestamp: DateTime.utc_now()
         }}
      )

      html = render(view)
      assert html =~ "Inference Abstained"
    end

    test "updates confidence bar dynamically on role changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Start with low confidence
      send(
        view.pid,
        {:role_inferred,
         %{
           session_id: "dynamic_visitor",
           role: "Unknown",
           confidence: 0.3,
           timestamp: DateTime.utc_now()
         }}
      )

      assert render(view) =~ "bg-red-500"

      # Update to high confidence
      send(
        view.pid,
        {:role_inferred,
         %{
           session_id: "dynamic_visitor",
           role: "VP Sales",
           confidence: 0.85,
           timestamp: DateTime.utc_now()
         }}
      )

      assert render(view) =~ "bg-green-500"
    end

    test "displays inference reasoning when available", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      send(
        view.pid,
        {:inference_completed,
         %{
           session_id: "reasoned_visitor",
           data: %{
             primary_role: "Marketing Director",
             confidence: @high_confidence,
             reasoning: "Multiple visits to marketing resources, engagement with pricing calculator",
             timestamp: DateTime.utc_now()
           }
         }}
      )

      html = render(view)
      assert html =~ "marketing resources"
      assert html =~ "pricing calculator"
    end

    test "maintains separate panel states for company and role", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Close company panel
      view |> element("[phx-click='toggle_company_panel']") |> render_click()
      refute view.assigns.show_company_panel
      assert view.assigns.show_role_panel

      # Close role panel
      view |> element("[phx-click='toggle_role_panel']") |> render_click()
      refute view.assigns.show_company_panel
      refute view.assigns.show_role_panel

      # Open company panel only
      view |> element("[phx-click='toggle_company_panel']") |> render_click()
      assert view.assigns.show_company_panel
      refute view.assigns.show_role_panel
    end

    test "handles concurrent panel toggle events", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Simulate rapid concurrent toggles
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            view |> element("[phx-click='toggle_company_panel']") |> render_click()
            view |> element("[phx-click='toggle_role_panel']") |> render_click()
          end)
        end

      Task.await_many(tasks, 5000)

      # View should still be in a valid state
      assert is_boolean(view.assigns.show_company_panel)
      assert is_boolean(view.assigns.show_role_panel)
    end

    test "correctly formats confidence percentage display", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      test_cases = [
        {0.999, "99%"},
        {0.891, "89%"},
        {0.505, "50%"},
        {0.123, "12%"},
        {0.001, "0%"}
      ]

      for {confidence, expected} <- test_cases do
        send(
          view.pid,
          {:role_inferred,
           %{
             session_id: "format_test_#{confidence}",
             role: "Test Role",
             confidence: confidence,
             timestamp: DateTime.utc_now()
           }}
        )

        html = render(view)
        assert html =~ expected
      end
    end

    test "handles null role gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      send(
        view.pid,
        {:role_inferred,
         %{
           session_id: "null_role_visitor",
           role: nil,
           confidence: 0.0,
           timestamp: DateTime.utc_now()
         }}
      )

      html = render(view)
      assert html =~ "Role not identified"
      refute html =~ "Error"
    end
  end

  describe "Panel Integration" do
    test "both panels respond to same visitor selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Send complete visitor data
      send(
        view.pid,
        {:company_identified,
         %{
           session_id: "integrated_visitor",
           company_name: "Integration Corp",
           domain: "integration.com",
           timestamp: DateTime.utc_now()
         }}
      )

      send(
        view.pid,
        {:role_inferred,
         %{
           session_id: "integrated_visitor",
           role: "Integration Manager",
           confidence: 0.75,
           timestamp: DateTime.utc_now()
         }}
      )

      # Select visitor
      view |> element("[phx-click='select_visitor'][phx-value-session-id='integrated_visitor']") |> render_click()

      html = render(view)
      # Both panels should show relevant data
      assert html =~ "Integration Corp"
      assert html =~ "Integration Manager"
      assert html =~ "75%"
    end

    test "panels maintain independent toggle states", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Toggle company panel multiple times
      for _ <- 1..3 do
        view |> element("[phx-click='toggle_company_panel']") |> render_click()
      end

      # Toggle role panel different number of times
      for _ <- 1..2 do
        view |> element("[phx-click='toggle_role_panel']") |> render_click()
      end

      # States should be independent
      # Toggled 3 times (odd = closed)
      refute view.assigns.show_company_panel
      # Toggled 2 times (even = open)
      assert view.assigns.show_role_panel
    end
  end
end
