defmodule SparklineWeb.App.UsageLiveTest do
  use SparklineWeb.ConnCase, async: false
  import Phoenix.LiveViewTest
  alias Sparkline.Auth
  alias Sparkline.Workspace
  alias Sparkline.Billing.CreditLedgerRepository

  setup do
    # Create a test user with guaranteed unique email using timestamp + random
    unique_id = "#{System.system_time(:microsecond)}_#{:rand.uniform(999_999)}"

    {:ok, user} =
      Auth.register_user(%{
        email: "usage_test_#{unique_id}@example.com",
        password: "TestPassword123!@#"
      })

    # Create a workspace for the user
    {:ok, workspace} =
      Workspace.create_workspace(user, %{
        name: "Test Workspace",
        slug: "test-workspace-#{unique_id}"
      })

    %{user: user, workspace: workspace}
  end

  describe "authentication" do
    test "redirects to login when not authenticated", %{conn: conn} do
      {:error, {:redirect, %{to: "/auth/log-in"}}} = live(conn, "/app/usage")
    end

    test "shows usage page when authenticated", %{conn: conn, user: user} do
      conn = log_in_user(conn, user)
      {:ok, _view, html} = live(conn, "/app/usage")

      assert html =~ "Usage Overview"
      assert html =~ "Credit Balance"
      assert html =~ "Transaction History"
    end
  end

  describe "usage data display" do
    setup %{conn: conn, user: user, workspace: workspace} do
      # Add some test credits and transactions
      {:ok, _} =
        CreditLedgerRepository.add_credit(
          workspace.id,
          Decimal.new(25),
          "Initial credits purchase",
          %{
            reference_type: "purchase",
            reference_id: "test_purchase_1"
          }
        )

      {:ok, _} =
        CreditLedgerRepository.deduct_credit(
          workspace.id,
          Decimal.new(1),
          "Analysis performed",
          %{
            reference_type: "invoice",
            reference_id: "test_analysis_1"
          }
        )

      conn = log_in_user(conn, user)
      {:ok, view, _html} = live(conn, "/app/usage")
      %{view: view}
    end

    test "displays current credit balance", %{view: view} do
      html = render(view)

      # Should show remaining credits (25 - 1 = 24)
      assert html =~ "Remaining Credits"
      assert html =~ "24"
      assert html =~ "Available for analysis"
    end

    test "displays recent consumption stats", %{view: view} do
      html = render(view)

      # Should show recent consumption
      assert html =~ "Recent Usage"
      # 1 credit consumed
      assert html =~ "1"
      assert html =~ "Credits consumed"
    end

    test "displays recent purchases", %{view: view} do
      html = render(view)

      # Should show recent purchases
      assert html =~ "Recent Purchases"
      # 25 credits purchased
      assert html =~ "25"
      assert html =~ "Credits added"
    end

    test "displays transaction history table", %{view: view} do
      html = render(view)

      # Should have table headers
      assert html =~ "Date"
      assert html =~ "Type"
      assert html =~ "Description"
      assert html =~ "Amount"
      assert html =~ "Balance"

      # Should show transactions
      assert html =~ "Initial credits purchase"
      assert html =~ "Analysis performed"

      # Should show transaction types
      assert html =~ "Credit"
      assert html =~ "Debit"

      # Should show amounts with proper formatting
      assert html =~ "+25"
      assert html =~ "-1"
    end
  end

  describe "empty state" do
    setup %{conn: conn, user: user} do
      conn = log_in_user(conn, user)
      {:ok, view, _html} = live(conn, "/app/usage")
      %{view: view}
    end

    test "shows empty state message when no transactions", %{view: view} do
      html = render(view)

      # Should show empty state message
      assert html =~ "No transactions yet"
      assert html =~ "Purchase credits to get started"

      # Should still show credit balance (even if 0)
      assert html =~ "Remaining Credits"
      assert html =~ "0"
    end
  end

  describe "error handling" do
    setup %{conn: conn} do
      # Create a user without workspace
      unique_id = "#{System.system_time(:microsecond)}_#{:rand.uniform(999_999)}"

      {:ok, user} =
        Auth.register_user(%{
          email: "no_workspace_user_#{unique_id}@example.com",
          password: "TestPassword123!@#"
        })

      # Don't create a workspace for this user
      conn = log_in_user(conn, user)
      %{conn: conn}
    end

    test "shows error when no workspace found", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/app/usage")

      # Should show warning message
      assert html =~ "No workspace found"

      # Should still render page structure
      assert html =~ "Usage Overview"
      assert html =~ "Credit Balance"
    end
  end

  describe "data formatting" do
    setup %{conn: conn, user: user, workspace: workspace} do
      # Add various transactions to test formatting
      {:ok, _} =
        CreditLedgerRepository.add_credit(
          workspace.id,
          Decimal.new("10.50"),
          "Fractional credit test",
          %{reference_type: "purchase", reference_id: "test_1"}
        )

      {:ok, _} =
        CreditLedgerRepository.deduct_credit(
          workspace.id,
          Decimal.new("2.25"),
          "Partial credit usage",
          %{reference_type: "invoice", reference_id: "test_2"}
        )

      conn = log_in_user(conn, user)
      {:ok, view, _html} = live(conn, "/app/usage")
      %{view: view}
    end

    test "formats decimal credits correctly", %{view: view} do
      html = render(view)

      # Should handle decimals properly
      # Removes trailing zeros
      assert html =~ "10.5"
      # Keeps significant decimals
      assert html =~ "2.25"
    end

    test "formats dates in readable format", %{view: view} do
      html = render(view)

      # Should show dates in YYYY-MM-DD HH:MM format
      # Check for date pattern (can't test exact date as it's dynamic)
      assert Regex.match?(~r/\d{4}-\d{2}-\d{2} \d{2}:\d{2}/, html)
    end

    test "shows proper badge colors for transaction types", %{view: view} do
      html = render(view)

      # Credit transactions should use success badge
      assert html =~ "badge badge-success"

      # Debit transactions should use error badge
      assert html =~ "badge badge-error"
    end
  end

  # Helper function to log in user
  defp log_in_user(conn, user) do
    token = Auth.generate_user_session_token(user)

    conn
    |> Phoenix.ConnTest.init_test_session(%{})
    |> Plug.Conn.put_session(:user_token, token)
  end
end
