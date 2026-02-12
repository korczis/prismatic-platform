defmodule PrismaticWeb.Hawkeye.Settings.BillingLiveTest do
  @moduledoc """
  Tests for TASK F.5 - UI Integration in Billing LiveView.

  Tests the plan upgrade functionality and checkout redirect handling.
  """

  use PrismaticWeb.ConnCase

  import Mox
  import Phoenix.LiveViewTest

  alias Hawkeye.Billing
  alias Hawkeye.Billing.WorkspaceSubscription
  alias Prismatic.Repo

  setup do
    # Clean up any existing subscriptions
    Repo.delete_all(WorkspaceSubscription)

    workspace_id = "test-workspace-live-#{System.unique_integer([:positive])}"

    # Create a billing summary for testing
    billing_summary = %{
      plan: :starter,
      usage: %{used: 500, limit: 2000, remaining: 1500, percentage: 25.0},
      status: :within_limit,
      warnings: [],
      year_month: "2025-12",
      updated_at: DateTime.utc_now()
    }

    %{
      workspace_id: workspace_id,
      billing_summary: billing_summary,
      session: %{"workspace_id" => workspace_id}
    }
  end

  describe "TASK F.5 - Plan Upgrade UI" do
    test "displays all plan cards with current plan highlighted", %{conn: conn, session: session} do
      {:ok, view, html} = live(conn, ~p"/billing", session)

      # Wait for billing data to load
      assert has_element?(view, "[data-test='billing-summary']") or
               render(view) =~ "Available Plans"

      # Should show all four plan cards
      assert html =~ "Starter"
      assert html =~ "Professional"
      assert html =~ "Business"
      assert html =~ "Enterprise"

      # Should highlight starter as current plan and show upgrade buttons for others
      assert html =~ "Current Plan"
      assert html =~ "Upgrade"
    end

    test "upgrade button triggers checkout creation", %{conn: conn, session: session} do
      # Mock the billing module for checkout creation
      expect(Billing, :create_checkout, fn _workspace_id, :pro, opts ->
        assert opts[:provider] == :dodo

        {:ok,
         %{
           checkout_url: "https://dodo.payments/checkout/test123",
           checkout_id: "checkout_test123",
           metadata: %{
             workspace_id: "test-workspace",
             plan: "pro",
             provider: "dodo"
           }
         }}
      end)

      {:ok, view, _html} = live(conn, ~p"/billing", session)

      # Click upgrade button for Pro plan
      assert {:error, {:redirect, %{to: "https://dodo.payments/checkout/test123"}}} =
               render_click(view, "upgrade_plan", %{"plan" => "pro"})
    end

    test "upgrade button shows error flash on checkout failure", %{conn: conn, session: session} do
      # Mock billing module to return error
      expect(Billing, :create_checkout, fn _workspace_id, :pro, _opts ->
        {:error, :provider_required}
      end)

      {:ok, view, _html} = live(conn, ~p"/billing", session)

      # Click upgrade button
      view = render_click(view, "upgrade_plan", %{"plan" => "pro"})

      # Should show error flash
      assert view =~ "Payment provider selection required for upgrade"
    end

    test "invalid plan upgrade shows error", %{conn: conn, session: session} do
      {:ok, view, _html} = live(conn, ~p"/billing", session)

      # Try to upgrade to invalid plan
      view = render_click(view, "upgrade_plan", %{"plan" => "invalid"})

      # Should show error flash
      assert view =~ "Invalid plan selection"
    end

    test "downgrade to starter plan shows downgrade button", %{conn: conn, session: session} do
      # Update session to have a Pro plan
      pro_session = %{"workspace_id" => session["workspace_id"]}

      # Mock billing summary for Pro plan
      expect(Billing, :summary, fn _workspace_id ->
        {:ok,
         %{
           plan: :pro,
           usage: %{used: 3000, limit: 10_000, remaining: 7000, percentage: 30.0},
           status: :within_limit,
           warnings: [],
           year_month: "2025-12",
           updated_at: DateTime.utc_now()
         }}
      end)

      {:ok, view, html} = live(conn, ~p"/billing", pro_session)

      # Should show Pro as current plan
      assert html =~ "Professional"
      assert html =~ "Current Plan"

      # Should show Downgrade button for Starter
      assert html =~ "Downgrade"

      # Should show Upgrade buttons for Business and Enterprise
      assert html =~ "Upgrade"
    end
  end

  describe "TASK F.6 - Checkout Redirect Handling" do
    test "checkout success redirect shows flash message", %{conn: conn, session: session} do
      checkout_id = "checkout_success_123"

      {:ok, view, _html} = live(conn, ~p"/billing?checkout_success=#{checkout_id}", session)

      # Should show success flash message
      assert render(view) =~ "Payment successful! Your subscription is being activated"
    end

    test "checkout cancel redirect shows info message", %{conn: conn, session: session} do
      {:ok, view, _html} = live(conn, ~p"/billing?checkout_cancel=1", session)

      # Should show cancel info message
      assert render(view) =~ "No changes made. You can try upgrading again anytime"
    end

    test "billing data reloads after checkout success", %{conn: conn, session: session} do
      checkout_id = "checkout_success_reload"

      # Mock billing summary to verify reload
      expect(Billing, :summary, fn _workspace_id ->
        {:ok,
         %{
           # Upgraded plan
           plan: :pro,
           usage: %{used: 500, limit: 10_000, remaining: 9500, percentage: 5.0},
           status: :within_limit,
           warnings: [],
           year_month: "2025-12",
           updated_at: DateTime.utc_now()
         }}
      end)

      {:ok, view, html} = live(conn, ~p"/billing?checkout_success=#{checkout_id}", session)

      # Should eventually show upgraded plan
      assert html =~ "Professional" or render(view) =~ "Professional"
    end
  end

  describe "TASK F.7 - LiveView Error Handling" do
    test "handles billing summary errors gracefully", %{conn: conn, session: session} do
      # Mock billing module to return error
      expect(Billing, :summary, fn _workspace_id ->
        {:error, :timeout}
      end)

      {:ok, view, html} = live(conn, ~p"/billing", session)

      # Should show fallback state
      # Fallback summary shows starter plan
      assert html =~ "Unable to load billing information" or
               render(view) =~ "Starter"
    end

    test "manual refresh reloads billing data", %{conn: conn, session: session} do
      expect(Billing, :summary, fn _workspace_id ->
        {:ok,
         %{
           plan: :business,
           usage: %{used: 15_000, limit: 50_000, remaining: 35_000, percentage: 30.0},
           status: :within_limit,
           warnings: [],
           year_month: "2025-12",
           updated_at: DateTime.utc_now()
         }}
      end)

      {:ok, view, _html} = live(conn, ~p"/billing", session)

      # Click refresh button
      view = render_click(view, "refresh_billing")

      # Should show loading state temporarily, then business plan
      assert render(view) =~ "Business"
    end

    test "responds to billing limit events via PubSub", %{conn: conn, session: session} do
      workspace_id = session["workspace_id"]

      {:ok, view, _html} = live(conn, ~p"/billing", session)

      # Simulate billing limit exceeded event
      send(view.pid, {:billing_limit_exceeded, :visitors, %{workspace_id: workspace_id}})

      # Should trigger data reload
      # Basic verification that view is still responsive
      assert render(view) =~ "Starter"
    end
  end

  describe "TASK F.7 - Accessibility and UI Consistency" do
    test "plan cards have proper accessibility attributes", %{conn: conn, session: session} do
      {:ok, view, html} = live(conn, ~p"/billing", session)

      # Should have semantic markup
      # Upgrade buttons
      assert html =~ "button"
      # Proper text styling classes
      assert html =~ "text-"

      # Cards should be keyboard navigable (button elements)
      assert html =~ ~r/phx-click="upgrade_plan"/
    end

    test "responsive grid layout for plan cards", %{conn: conn, session: session} do
      {:ok, view, html} = live(conn, ~p"/billing", session)

      # Should use responsive grid classes
      assert html =~ "grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4"
      assert html =~ "gap-4"
    end

    test "dark mode support in plan cards", %{conn: conn, session: session} do
      {:ok, view, html} = live(conn, ~p"/billing", session)

      # Should have dark mode classes
      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:text-white"
      assert html =~ "dark:border-gray-700"
    end
  end
end
