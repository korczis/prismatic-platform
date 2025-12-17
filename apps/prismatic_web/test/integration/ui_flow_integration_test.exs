defmodule PrismaticWeb.Integration.UIFlowIntegrationTest do
  @moduledoc """
  Integration tests for complete user journey flows in the UI.

  Tests end-to-end workflows from login through various dashboard
  interactions, ensuring the entire user experience works correctly.
  """

  use PrismaticWeb.ConnCase, async: false
  use Phoenix.LiveViewTest

  import ExUnit.CaptureLog
  import Phoenix.LiveViewTest

  alias Prismatic.Accounts
  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Auth.APIKey
  alias PrismaticVisitorIntelligence.Clients.MultiProviderEnrichment
  alias PrismaticVisitorIntelligence.Schemas.Customer
  alias PrismaticVisitorIntelligence.Schemas.Event
  alias PrismaticVisitorIntelligence.Schemas.Session
  alias PrismaticVisitorIntelligence.Schemas.Visitor

  setup do
    # Clean database
    Repo.delete_all(Event)
    Repo.delete_all(Session)
    Repo.delete_all(Visitor)
    Repo.delete_all(APIKey)
    Repo.delete_all(Customer)

    # Create test customer with user account
    {:ok, customer} = create_test_customer()
    {:ok, user} = create_test_user(customer)
    {:ok, visitors} = create_test_visitors(customer, 15)

    on_exit(fn ->
      # Cleanup
      Repo.delete_all(Event)
      Repo.delete_all(Session)
      Repo.delete_all(Visitor)
      Repo.delete_all(APIKey)
      Repo.delete_all(Customer)
    end)

    %{
      customer: customer,
      user: user,
      visitors: visitors
    }
  end

  describe "Complete User Login Flow" do
    test "user logs in and navigates to dashboard", %{user: user} do
      conn = build_conn()

      # Visit login page
      {:ok, view, html} = live(conn, "/login")
      assert html =~ "Sign In"
      assert html =~ "Email"
      assert html =~ "Password"

      # Fill login form
      view
      |> element("form#login-form")
      |> render_submit(%{
        email: user.email,
        password: "password123"
      })

      # Should redirect to dashboard
      assert_redirect(view, "/dashboard")

      # Follow redirect
      conn =
        conn
        |> recycle()
        |> Map.put(:assigns, %{current_user: user})

      {:ok, dashboard_view, dashboard_html} = live(conn, "/dashboard")
      assert dashboard_html =~ "Welcome back"
      assert dashboard_html =~ user.email
    end

    test "invalid login shows error and stays on page", %{} do
      conn = build_conn()

      {:ok, view, _html} = live(conn, "/login")

      # Submit invalid credentials
      view
      |> element("form#login-form")
      |> render_submit(%{
        email: "wrong@example.com",
        password: "wrongpass"
      })

      # Should show error
      assert render(view) =~ "Invalid email or password"
      # Should stay on login page
      assert render(view) =~ "Sign In"
    end

    test "logout flow works correctly", %{user: user} do
      conn =
        build_conn()
        |> Plug.Test.init_test_session(user_id: user.id)
        |> Map.put(:assigns, %{current_user: user})

      {:ok, view, html} = live(conn, "/dashboard")
      assert html =~ "Dashboard"

      # Click logout
      view
      |> element("a[phx-click='logout']")
      |> render_click()

      # Should redirect to login
      assert_redirect(view, "/login")

      # Session should be cleared
      conn = recycle(conn)
      assert get_session(conn, :user_id) == nil
    end
  end

  describe "Dashboard Navigation Flow" do
    test "navigates between dashboard sections", %{user: user, customer: customer} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard")

      # Navigate to Visitors section
      view
      |> element("a[href='/dashboard/visitors']")
      |> render_click()

      assert_patch(view, "/dashboard/visitors")
      assert render(view) =~ "Visitor Intelligence"

      # Navigate to Analytics
      view
      |> element("a[href='/dashboard/analytics']")
      |> render_click()

      assert_patch(view, "/dashboard/analytics")
      assert render(view) =~ "Analytics"

      # Navigate to Settings
      view
      |> element("a[href='/dashboard/settings']")
      |> render_click()

      assert_patch(view, "/dashboard/settings")
      assert render(view) =~ "Settings"
    end

    test "breadcrumb navigation maintains context", %{user: user, visitors: visitors} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Click on visitor to view details
      view
      |> element("#visitor-#{visitor.visitor_id}")
      |> render_click()

      # Breadcrumbs should update
      assert render(view) =~ "Dashboard"
      assert render(view) =~ "Visitors"
      assert render(view) =~ visitor.visitor_id

      # Click breadcrumb to go back
      view
      |> element("a.breadcrumb[href='/dashboard/visitors']")
      |> render_click()

      # Should be back at visitors list
      assert_patch(view, "/dashboard/visitors")
      refute render(view) =~ "Visitor Details"
    end
  end

  describe "Visitor Investigation Flow" do
    test "complete flow from visitor list to enrichment", %{user: user, visitors: visitors} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      visitor = List.first(visitors)

      # Step 1: Search for visitor
      view
      |> element("input[name='search']")
      |> render_change(%{search: visitor.visitor_id})

      assert render(view) =~ visitor.visitor_id

      # Step 2: Click to view details
      view
      |> element("#visitor-#{visitor.visitor_id}")
      |> render_click()

      assert render(view) =~ "Visitor Details"
      assert render(view) =~ "Timeline"

      # Step 3: Trigger enrichment
      # Mock enrichment service
      :meck.new(MultiProviderEnrichment, [:passthrough])

      :meck.expect(MultiProviderEnrichment, :enrich, fn _ ->
        {:ok,
         %{
           company: %{name: "Investigation Corp", domain: "investigation.com"},
           person: %{name: "Jane Investigator", email: "jane@investigation.com"}
         }}
      end)

      view
      |> element("button[phx-click='enrich-visitor']")
      |> render_click()

      # Should show enrichment progress
      assert render(view) =~ "Enriching"

      Process.sleep(300)

      # Should show enrichment results
      assert render(view) =~ "Investigation Corp"
      assert render(view) =~ "jane@investigation.com"

      # Step 4: Add notes
      view
      |> element("form#visitor-notes")
      |> render_submit(%{
        notes: "High-value prospect from investigation flow"
      })

      assert render(view) =~ "Notes saved"
      assert render(view) =~ "High-value prospect"

      :meck.unload()
    end

    test "bulk visitor investigation workflow", %{user: user} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Step 1: Filter to specific criteria
      view
      |> element("form#filters")
      |> render_submit(%{
        date_range: "last_7_days",
        min_page_views: 5
      })

      # Step 2: Select all filtered visitors
      view
      |> element("input[name='select_all']")
      |> render_click()

      # Should show bulk actions
      assert render(view) =~ "selected"
      assert has_element?(view, ".bulk-actions")

      # Step 3: Bulk tag as investigated
      view
      |> element("form#bulk-tag")
      |> render_submit(%{
        tag: "investigated",
        tag_color: "blue"
      })

      assert render(view) =~ "Tagged"
      assert render(view) =~ "investigated"

      # Step 4: Export investigated visitors
      view
      |> element("button[phx-click='export-selected']")
      |> render_click()

      # Should trigger download
      assert_push_event(view, "download", %{filename: filename})
      assert filename =~ "visitors_export"
    end
  end

  describe "Real-time Monitoring Flow" do
    test "monitors visitor activity in real-time", %{user: user, customer: customer} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/visitors/realtime")

      # Initial state shows empty or low activity
      assert render(view) =~ "Real-time Activity"
      initial_active = extract_metric(view, "active-now")

      # Simulate visitor becoming active
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitors:#{customer.id}",
        {:visitor_active,
         %{
           visitor_id: "realtime_visitor",
           page_url: "https://example.com/pricing",
           timestamp: DateTime.utc_now()
         }}
      )

      Process.sleep(100)

      # Should show active visitor
      assert render(view) =~ "realtime_visitor"
      assert render(view) =~ "/pricing"

      new_active = extract_metric(view, "active-now")
      assert new_active == initial_active + 1

      # Activity feed should update
      assert has_element?(view, ".activity-feed-item")
    end

    test "alerts on high-value visitor activity", %{user: user, customer: customer} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/visitors/realtime")

      # Enable alerts
      view
      |> element("input[name='enable_alerts']")
      |> render_click()

      # Simulate high-value visitor
      Phoenix.PubSub.broadcast(
        PrismaticWeb.PubSub,
        "visitors:#{customer.id}",
        {:high_value_visitor,
         %{
           visitor_id: "high_value_alert",
           company_name: "Enterprise Corp",
           company_size: "5000+",
           person_title: "VP of Technology",
           current_page: "/pricing"
         }}
      )

      Process.sleep(100)

      # Should show alert notification
      assert has_element?(view, ".alert.high-value")
      assert render(view) =~ "High-value visitor alert"
      assert render(view) =~ "Enterprise Corp"
      assert render(view) =~ "VP of Technology"

      # Can click to investigate
      view
      |> element(".alert.high-value a[phx-click='view-visitor']")
      |> render_click()

      # Should navigate to visitor details
      assert render(view) =~ "Visitor Details"
      assert render(view) =~ "high_value_alert"
    end
  end

  describe "Settings and Configuration Flow" do
    test "configures enrichment providers", %{user: user, customer: customer} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/settings/enrichment")

      # View current providers
      assert render(view) =~ "Enrichment Providers"

      # Add new provider
      view
      |> element("button[phx-click='add-provider']")
      |> render_click()

      # Fill provider form
      view
      |> element("form#provider-form")
      |> render_submit(%{
        provider: "hunter",
        api_key: "test_hunter_key",
        enabled: true
      })

      assert render(view) =~ "Provider added successfully"
      assert render(view) =~ "Hunter"
      assert render(view) =~ "Enabled"

      # Test provider
      view
      |> element("button[phx-click='test-provider'][phx-value-provider='hunter']")
      |> render_click()

      Process.sleep(200)

      # Should show test results
      assert render(view) =~ "Connection successful" or render(view) =~ "Connection failed"
    end

    test "manages API keys", %{user: user} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/settings/api-keys")

      # Create new API key
      view
      |> element("button[phx-click='new-api-key']")
      |> render_click()

      view
      |> element("form#api-key-form")
      |> render_submit(%{
        name: "Integration Test Key",
        scopes: ["read", "write"],
        expires_in: "30"
      })

      # Should show new key (once)
      assert render(view) =~ "API key created"
      assert render(view) =~ "Integration Test Key"

      # Should show copy button for new key
      assert has_element?(view, "button[phx-click='copy-key']")

      # Revoke key
      view
      |> element("button[phx-click='revoke-key']")
      |> render_click()

      # Confirm revocation
      view
      |> element("button[phx-click='confirm-revoke']")
      |> render_click()

      assert render(view) =~ "Key revoked"
    end

    test "configures notification preferences", %{user: user} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/settings/notifications")

      # Configure email notifications
      view
      |> element("form#notification-settings")
      |> render_submit(%{
        email_high_value_visitors: true,
        email_weekly_report: true,
        email_threshold: "50",
        slack_enabled: false
      })

      assert render(view) =~ "Settings saved"

      # Verify settings applied
      assert has_element?(view, "input[name='email_high_value_visitors'][checked]")
      assert has_element?(view, "input[name='email_weekly_report'][checked]")
    end
  end

  describe "Data Export Flow" do
    test "exports visitor data in multiple formats", %{user: user} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Open export dialog
      view
      |> element("button[phx-click='open-export']")
      |> render_click()

      assert has_element?(view, ".export-dialog")

      # Export as CSV
      view
      |> element("button[phx-click='export'][phx-value-format='csv']")
      |> render_click()

      assert_push_event(view, "download", %{
        filename: csv_file,
        content_type: "text/csv"
      })

      assert csv_file =~ ".csv"

      # Export as JSON
      view
      |> element("button[phx-click='export'][phx-value-format='json']")
      |> render_click()

      assert_push_event(view, "download", %{
        filename: json_file,
        content_type: "application/json"
      })

      assert json_file =~ ".json"

      # Export as Excel
      view
      |> element("button[phx-click='export'][phx-value-format='xlsx']")
      |> render_click()

      assert_push_event(view, "download", %{
        filename: excel_file,
        content_type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
      })

      assert excel_file =~ ".xlsx"
    end

    test "schedules recurring exports", %{user: user} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/settings/exports")

      # Create scheduled export
      view
      |> element("button[phx-click='new-scheduled-export']")
      |> render_click()

      view
      |> element("form#scheduled-export-form")
      |> render_submit(%{
        name: "Weekly Visitor Report",
        frequency: "weekly",
        day: "monday",
        time: "09:00",
        format: "csv",
        email_to: user.email,
        filters: %{identified_only: true}
      })

      assert render(view) =~ "Scheduled export created"
      assert render(view) =~ "Weekly Visitor Report"
      assert render(view) =~ "Every Monday at 09:00"
    end
  end

  describe "Error Recovery Flow" do
    test "handles network interruption gracefully", %{user: user} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Simulate network interruption
      send(view.pid, {:EXIT, self(), :killed})

      # Should show reconnecting state
      Process.sleep(50)
      assert render(view) =~ "connection-lost" or render(view) =~ "reconnecting"

      # Reconnect
      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Should recover state
      assert render(view) =~ "Visitor Intelligence"
      refute render(view) =~ "connection-lost"
    end

    test "handles API errors with retry", %{user: user} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Mock API error
      :meck.new(PrismaticVisitorIntelligence.API, [:passthrough])

      :meck.expect(PrismaticVisitorIntelligence.API, :get_visitors, fn _ ->
        {:error, :service_unavailable}
      end)

      # Trigger refresh
      view
      |> element("button[phx-click='refresh']")
      |> render_click()

      # Should show error with retry option
      assert render(view) =~ "Unable to load data"
      assert has_element?(view, "button[phx-click='retry']")

      # Fix the mock
      :meck.expect(PrismaticVisitorIntelligence.API, :get_visitors, fn _ ->
        {:ok, []}
      end)

      # Click retry
      view
      |> element("button[phx-click='retry']")
      |> render_click()

      # Should recover
      refute render(view) =~ "Unable to load data"

      :meck.unload()
    end

    test "preserves form data on validation errors", %{user: user} do
      conn = authenticated_conn(user)

      {:ok, view, _html} = live(conn, "/dashboard/settings/profile")

      # Fill form with invalid data
      view
      |> element("form#profile-form")
      |> render_change(%{
        name: "Test User",
        # Invalid
        email: "invalid-email",
        company: "Test Corp"
      })

      # Submit form
      view
      |> element("form#profile-form")
      |> render_submit()

      # Should show validation error
      assert render(view) =~ "Invalid email format"

      # Form data should be preserved
      assert has_element?(view, "input[name='name'][value='Test User']")
      assert has_element?(view, "input[name='company'][value='Test Corp']")
    end
  end

  describe "Mobile Responsive Flow" do
    test "adapts UI for mobile viewport", %{user: user} do
      conn =
        user
        |> authenticated_conn()
        |> put_req_header("user-agent", "Mobile Safari")

      {:ok, view, html} = live(conn, "/dashboard/visitors")

      # Should have mobile-optimized classes
      assert html =~ "mobile:" or html =~ "sm:" or html =~ "md:"

      # Mobile menu should be available
      assert has_element?(view, ".mobile-menu-toggle")

      # Toggle mobile menu
      view
      |> element(".mobile-menu-toggle")
      |> render_click()

      # Menu should open
      assert has_element?(view, ".mobile-menu.open")
    end

    test "swipe gestures on mobile", %{user: user} do
      conn =
        user
        |> authenticated_conn()
        |> put_req_header("user-agent", "Mobile Safari")

      {:ok, view, _html} = live(conn, "/dashboard/visitors")

      # Simulate swipe left (next page)
      view
      |> element("#visitor-list")
      |> render_hook("swipe", %{direction: "left"})

      # Should go to next page
      assert render(view) =~ "Page 2"

      # Simulate swipe right (previous page)
      view
      |> element("#visitor-list")
      |> render_hook("swipe", %{direction: "right"})

      # Should go back to page 1
      assert render(view) =~ "Page 1"
    end
  end

  # Helper Functions

  defp create_test_customer do
    %Customer{}
    |> Customer.changeset(%{
      name: "Test Customer",
      domain: "test.com",
      settings: %{},
      created_at: DateTime.truncate(DateTime.utc_now(), :second),
      updated_at: DateTime.truncate(DateTime.utc_now(), :second)
    })
    |> Repo.insert()
  end

  defp create_test_user(customer) do
    %Accounts.User{}
    |> Accounts.User.changeset(%{
      email: "test@example.com",
      password: "password123",
      customer_id: customer.id,
      role: "admin",
      confirmed_at: DateTime.truncate(DateTime.utc_now(), :second)
    })
    |> Repo.insert()
  end

  defp create_test_visitors(customer, count) do
    visitors =
      for i <- 1..count do
        Repo.insert!(%Visitor{
          customer_id: customer.id,
          visitor_id: "visitor_#{i}",
          first_seen: DateTime.truncate(DateTime.utc_now(), :second),
          last_seen: DateTime.truncate(DateTime.utc_now(), :second),
          page_views: :rand.uniform(20)
        })
      end

    {:ok, visitors}
  end

  defp authenticated_conn(user) do
    build_conn()
    |> Plug.Test.init_test_session(user_id: user.id)
    |> Map.put(:assigns, %{current_user: user})
  end

  defp extract_metric(view, metric_name) do
    view
    |> element("[data-metric='#{metric_name}']")
    |> render()
    |> extract_number()
  end

  defp extract_number(html) do
    case Regex.run(~r/\d+/, html) do
      [num_str] -> String.to_integer(num_str)
      _ -> 0
    end
  end
end
