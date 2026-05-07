defmodule PrismaticWebWeb.Hawkeye.Settings.BillingLiveTest do
  @moduledoc """
  Tests for BillingLive UI rendering and PubSub integration (TASK E.6).

  These are UI-safe tests that verify LiveView behavior without
  testing billing calculations or provider logic.

  Focus: UI rendering, event handling, PubSub integration.
  """

  use PrismaticWebWeb.ConnCase
  import Phoenix.LiveViewTest

  alias Hawkeye.Billing.{LimitEvents, MonthlyUniqueVisitor}
  alias PrismaticWebWeb.Hawkeye.Settings.BillingLive

  @valid_workspace_id "01234567-89ab-cdef-0123-456789abcdef"
  @demo_workspace_id "demo-workspace-hawkeye-only"

  setup do
    # Create some test visitor data
    year_month = MonthlyUniqueVisitor.current_year_month()

    # Insert visitor for testing
    {:ok, _visitor} = %MonthlyUniqueVisitor{}
    |> MonthlyUniqueVisitor.changeset(%{
      workspace_id: @valid_workspace_id,
      year_month: year_month,
      visitor_hash: MonthlyUniqueVisitor.hash_visitor_id("test-visitor"),
      first_seen_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_seen_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Prismatic.Repo.insert()

    %{year_month: year_month}
  end

  describe "mount and initial rendering" do
    test "mounts successfully with valid session" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, html} = live_isolated(build_conn(), BillingLive, session: session)

      assert has_element?(view, "[data-testid='billing-settings']")
      assert html =~ "Billing Settings"
      assert html =~ "Loading billing information"
    end

    test "mounts successfully with HAWKEYE-only session (no workspace_id)" do
      session = %{}

      {:ok, view, html} = live_isolated(build_conn(), BillingLive, session: session)

      # Should use demo workspace fallback
      assert has_element?(view, "[data-testid='billing-settings']")
      assert html =~ "Billing Settings"
    end

    test "displays loading state initially" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, html} = live_isolated(build_conn(), BillingLive, session: session)

      # Initial state should show loading
      assert html =~ "Loading billing information"
      assert has_element?(view, "[data-testid='loading-spinner']")
    end
  end

  describe "billing summary display" do
    test "displays billing information after data loads" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Wait for data to load (simulate async :load_billing_data message)
      send(view.pid, :load_billing_data)

      # Check that loading state is removed
      refute has_element?(view, "[data-testid='loading-spinner']")

      # Check for billing content sections
      assert has_element?(view, "[data-testid='current-plan-section']")
      assert has_element?(view, "[data-testid='monthly-usage-section']")
    end

    test "displays current plan information" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)
      send(view.pid, :load_billing_data)

      # Should show plan information
      assert has_element?(view, "[data-testid='plan-name']")
      assert has_element?(view, "[data-testid='plan-status-badge']")

      html = render(view)
      assert html =~ "Current Plan"
    end

    test "displays usage progress bar" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)
      send(view.pid, :load_billing_data)

      # Should show usage information
      assert has_element?(view, "[data-testid='usage-stats-grid']")
      assert has_element?(view, "[data-testid='usage-progress-bar']")

      html = render(view)
      assert html =~ "Monthly Usage"
      assert html =~ "Usage Progress"
    end

    test "displays status with appropriate styling" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)
      send(view.pid, :load_billing_data)

      # Status badge should be present
      assert has_element?(view, "[data-testid='plan-status-badge']")

      html = render(view)
      # Should contain status text (either "Within Limit" or similar)
      assert html =~ ~r/(Within Limit|Limit Exceeded|Approaching Limit)/
    end
  end

  describe "upgrade call-to-action" do
    test "shows upgrade CTA when limit exceeded" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Simulate limit exceeded state by sending specific billing summary
      billing_summary = %{
        plan: :starter,
        usage: %{used: 2100, limit: 2000, remaining: -100, percentage: 105.0},
        status: :limit_exceeded,
        warnings: [%{
          type: :soft_limit_exceeded,
          message: "Monthly visitor limit exceeded. Tracking continues uninterrupted.",
          severity: :warning
        }],
        year_month: "2025-12",
        updated_at: DateTime.utc_now()
      }

      send(view.pid, {:billing_summary_loaded, billing_summary})

      # Should show upgrade section
      assert has_element?(view, "[data-testid='upgrade-cta-section']")

      html = render(view)
      assert html =~ "Upgrade Your Plan"
      assert html =~ "View Plans & Upgrade"
      assert html =~ "/settings/billing"
    end

    test "shows approaching limit CTA when at 80%+" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Simulate approaching limit state
      billing_summary = %{
        plan: :starter,
        usage: %{used: 1800, limit: 2000, remaining: 200, percentage: 90.0},
        status: :approaching_limit,
        warnings: [%{
          type: :approaching_limit,
          message: "Approaching monthly visitor limit. Consider upgrading to avoid restrictions.",
          severity: :info
        }],
        year_month: "2025-12",
        updated_at: DateTime.utc_now()
      }

      send(view.pid, {:billing_summary_loaded, billing_summary})

      # Should show upgrade section with different messaging
      assert has_element?(view, "[data-testid='upgrade-cta-section']")

      html = render(view)
      assert html =~ "Consider Upgrading"
      assert html =~ "approaching your monthly visitor limit"
    end

    test "hides upgrade CTA when within safe limits" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Simulate within limits state
      billing_summary = %{
        plan: :starter,
        usage: %{used: 500, limit: 2000, remaining: 1500, percentage: 25.0},
        status: :within_limit,
        warnings: [],
        year_month: "2025-12",
        updated_at: DateTime.utc_now()
      }

      send(view.pid, {:billing_summary_loaded, billing_summary})

      # Should NOT show upgrade section
      refute has_element?(view, "[data-testid='upgrade-cta-section']")
    end
  end

  describe "PubSub event handling" do
    test "handles billing_limit_exceeded event" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Send initial data load
      send(view.pid, :load_billing_data)

      # Simulate limit exceeded PubSub event
      event_metadata = %{
        used: 2100,
        limit: 2000,
        tier: "starter",
        exceeded_by: 100,
        year_month: "2025-12"
      }

      send(view.pid, {:billing_limit_exceeded, :visitors, event_metadata})

      # Should trigger data reload (we can't easily test the actual reload,
      # but we can verify the event is handled without crashing)
      assert Process.alive?(view.pid)
    end

    test "handles billing_limit_approaching event" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Send initial data load
      send(view.pid, :load_billing_data)

      # Simulate approaching limit PubSub event
      event_metadata = %{
        used: 1800,
        limit: 2000,
        percentage_used: 90.0,
        tier: "starter",
        year_month: "2025-12"
      }

      send(view.pid, {:billing_limit_approaching, :visitors, event_metadata})

      # Should handle event gracefully
      assert Process.alive?(view.pid)
    end

    test "handles billing_limit_restored event" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Send initial data load
      send(view.pid, :load_billing_data)

      # Simulate limit restored PubSub event
      event_metadata = %{
        used: 1500,
        limit: 2000,
        tier: "starter",
        year_month: "2025-12"
      }

      send(view.pid, {:billing_limit_restored, :visitors, event_metadata})

      # Should handle event gracefully
      assert Process.alive?(view.pid)
    end
  end

  describe "refresh functionality" do
    test "handles manual refresh" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Send initial data load
      send(view.pid, :load_billing_data)

      # Simulate refresh button click
      view |> element("[data-testid='refresh-button']") |> render_click()

      # Should handle refresh without crashing
      assert Process.alive?(view.pid)
    end
  end

  describe "HAWKEYE-only mode compatibility" do
    test "renders successfully without active billing" do
      session = %{"mode" => "hawkeye_only"}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Should use demo workspace and render fallback data
      send(view.pid, :load_billing_data)

      # Should display without errors
      assert has_element?(view, "[data-testid='billing-settings']")

      html = render(view)
      assert html =~ "Billing Settings"
      # Should not crash even without real billing data
    end

    test "displays fallback data appropriately" do
      session = %{}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)
      send(view.pid, :load_billing_data)

      # Should show some default content
      assert has_element?(view, "[data-testid='current-plan-section']")
      assert has_element?(view, "[data-testid='monthly-usage-section']")

      # Should handle missing billing provider gracefully
      html = render(view)
      refute html =~ "Error"  # Should not show error to user
    end
  end

  describe "error handling" do
    test "handles billing data load errors gracefully" do
      session = %{"workspace_id" => "invalid-workspace-id"}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Send data load which should use fallback
      send(view.pid, :load_billing_data)

      # Should still render without crashing
      assert has_element?(view, "[data-testid='billing-settings']")

      # Should show fallback data instead of error
      html = render(view)
      assert html =~ "Billing Settings"
    end

    test "handles malformed PubSub events" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Send malformed events
      send(view.pid, {:billing_limit_exceeded, :unknown_type, %{}})
      send(view.pid, {:unknown_event, :visitors, %{}})
      send(view.pid, :malformed_message)

      # Should handle gracefully without crashing
      assert Process.alive?(view.pid)
    end
  end

  describe "accessibility and responsive design" do
    test "includes proper accessibility attributes" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, html} = live_isolated(build_conn(), BillingLive, session: session)

      # Check for basic accessibility
      assert html =~ "Billing Settings"  # Page title

      send(view.pid, :load_billing_data)

      html = render(view)

      # Should have proper structure for screen readers
      assert html =~ ~r/class=".*text-.*"/  # Should use proper text styling
      assert html =~ ~r/class=".*bg-.*"/    # Should use proper background styling
    end

    test "uses TailwindCSS classes for responsive design" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)
      send(view.pid, :load_billing_data)

      html = render(view)

      # Check for responsive design patterns
      assert html =~ ~r/class=".*sm:.*"/  # Small screen responsive
      assert html =~ ~r/class=".*md:.*"/  # Medium screen responsive
      assert html =~ ~r/class=".*lg:.*"/  # Large screen responsive

      # Check for dark mode support
      assert html =~ ~r/class=".*dark:.*"/
    end
  end

  describe "data formatting" do
    test "formats numbers with proper separators" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      # Mock billing summary with large numbers
      billing_summary = %{
        plan: :business,
        usage: %{used: 12_345, limit: 80_000, remaining: 67_655, percentage: 15.43},
        status: :within_limit,
        warnings: [],
        year_month: "2025-12",
        updated_at: DateTime.utc_now()
      }

      send(view.pid, {:billing_summary_loaded, billing_summary})

      html = render(view)

      # Should format numbers with commas
      assert html =~ "12,345"
      assert html =~ "80,000"
    end

    test "formats percentages appropriately" do
      session = %{"workspace_id" => @valid_workspace_id}

      {:ok, view, _html} = live_isolated(build_conn(), BillingLive, session: session)

      billing_summary = %{
        plan: :starter,
        usage: %{used: 1234, limit: 2000, remaining: 766, percentage: 61.7},
        status: :within_limit,
        warnings: [],
        year_month: "2025-12",
        updated_at: DateTime.utc_now()
      }

      send(view.pid, {:billing_summary_loaded, billing_summary})

      html = render(view)

      # Should show percentage
      assert html =~ "61.7%"
    end
  end
end
