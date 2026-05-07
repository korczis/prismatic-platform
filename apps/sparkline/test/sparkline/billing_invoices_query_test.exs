defmodule Sparkline.BillingInvoicesQueryTest do
  @moduledoc """
  Direct test of the Billing.list_invoices/3 function to verify the created_at field fix.

  This test directly calls the Billing module function to ensure it works correctly
  after fixing the non-existent created_at field issue.
  """

  use Sparkline.DataCase, async: true

  alias Sparkline.Billing
  alias Sparkline.Billing.Invoice
  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace

  describe "list_invoices/3" do
    setup do
      # First create a user to be the owner
      user =
        %Sparkline.Auth.User{
          id: Ecto.UUID.generate(),
          email: "test_#{:rand.uniform(999_999)}@example.com",
          hashed_password: "hashed_password_test",
          confirmed_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
        }
        |> Repo.insert!()

      # Create a test workspace with the user as owner
      workspace =
        %Workspace{
          id: Ecto.UUID.generate(),
          name: "Test Workspace",
          slug: "test-workspace-#{:rand.uniform(999_999)}",
          owner_id: user.id,
          max_api_calls_per_month: 10_000,
          max_analyses_per_month: 1_000
        }
        |> Repo.insert!()

      {:ok, workspace: workspace}
    end

    test "CRITICAL: queries invoices without crashing (created_at field fix)", %{
      workspace: workspace
    } do
      # Create test invoices with different timestamps
      now = DateTime.utc_now()

      # Invoice from 5 days ago (should be included in default 30-day range)
      invoice1 =
        %Invoice{
          id: Ecto.UUID.generate(),
          workspace_id: workspace.id,
          external_id: "inv_test_1",
          invoice_number: "INV-TEST-#{:rand.uniform(999_999)}",
          status: "paid",
          amount_due: Decimal.new("29.99"),
          amount_paid: Decimal.new("29.99"),
          amount_remaining: Decimal.new("0.00"),
          currency: "USD",
          inserted_at: DateTime.add(now, -5, :day),
          updated_at: DateTime.add(now, -5, :day)
        }
        |> Repo.insert!()

      # Invoice from 15 days ago (should be included)
      invoice2 =
        %Invoice{
          id: Ecto.UUID.generate(),
          workspace_id: workspace.id,
          external_id: "inv_test_2",
          invoice_number: "INV-TEST-#{:rand.uniform(999_999)}",
          status: "open",
          amount_due: Decimal.new("49.99"),
          amount_paid: Decimal.new("0.00"),
          amount_remaining: Decimal.new("49.99"),
          currency: "USD",
          inserted_at: DateTime.add(now, -15, :day),
          updated_at: DateTime.add(now, -15, :day)
        }
        |> Repo.insert!()

      # Invoice from 45 days ago (should NOT be included in 30-day range)
      invoice3 =
        %Invoice{
          id: Ecto.UUID.generate(),
          workspace_id: workspace.id,
          external_id: "inv_test_3",
          invoice_number: "INV-TEST-#{:rand.uniform(999_999)}",
          status: "paid",
          amount_due: Decimal.new("29.99"),
          amount_paid: Decimal.new("29.99"),
          amount_remaining: Decimal.new("0.00"),
          currency: "USD",
          inserted_at: DateTime.add(now, -45, :day),
          updated_at: DateTime.add(now, -45, :day)
        }
        |> Repo.insert!()

      # Test the query with default 30-day range
      start_date = DateTime.add(now, -30, :day)
      end_date = now

      # THIS IS THE CRITICAL TEST - Previously crashed with:
      # (Ecto.QueryError) field `created_at` in `where` does not exist
      invoices = Billing.list_invoices(workspace, start_date, end_date)

      # Verify results
      assert is_list(invoices)
      # Only invoice1 and invoice2
      assert length(invoices) == 2

      # Verify ordering by inserted_at DESC
      invoice_ids = Enum.map(invoices, & &1.id)
      assert invoice_ids == [invoice1.id, invoice2.id]

      # Verify invoice3 (45 days old) is not included
      refute invoice3.id in invoice_ids
    end

    test "filters invoices by date range correctly", %{workspace: workspace} do
      now = DateTime.utc_now()

      # Create invoices at different time points
      recent =
        %Invoice{
          id: Ecto.UUID.generate(),
          workspace_id: workspace.id,
          external_id: "inv_recent",
          invoice_number: "INV-R-#{:rand.uniform(999_999)}",
          status: "paid",
          amount_due: Decimal.new("29.99"),
          currency: "USD",
          inserted_at: DateTime.add(now, -2, :day),
          updated_at: DateTime.add(now, -2, :day)
        }
        |> Repo.insert!()

      old =
        %Invoice{
          id: Ecto.UUID.generate(),
          workspace_id: workspace.id,
          external_id: "inv_old",
          invoice_number: "INV-O-#{:rand.uniform(999_999)}",
          status: "paid",
          amount_due: Decimal.new("29.99"),
          currency: "USD",
          inserted_at: DateTime.add(now, -10, :day),
          updated_at: DateTime.add(now, -10, :day)
        }
        |> Repo.insert!()

      # Query for last 5 days only
      start_date = DateTime.add(now, -5, :day)
      end_date = now

      invoices = Billing.list_invoices(workspace, start_date, end_date)

      # Should only get the recent invoice
      assert length(invoices) == 1
      assert hd(invoices).id == recent.id
    end

    test "returns empty list when no invoices in range", %{workspace: workspace} do
      # Query for future date range
      start_date = DateTime.utc_now() |> DateTime.add(1, :day)
      end_date = DateTime.utc_now() |> DateTime.add(7, :day)

      invoices = Billing.list_invoices(workspace, start_date, end_date)

      assert invoices == []
    end

    test "orders invoices by inserted_at descending", %{workspace: workspace} do
      now = DateTime.utc_now()

      # Create 3 invoices with specific order
      invoices_data =
        for i <- 1..3 do
          %Invoice{
            id: Ecto.UUID.generate(),
            workspace_id: workspace.id,
            external_id: "inv_#{i}",
            invoice_number: "INV-#{i}-#{:rand.uniform(999_999)}",
            status: "paid",
            amount_due: Decimal.new("29.99"),
            currency: "USD",
            inserted_at: DateTime.add(now, -i, :day),
            updated_at: DateTime.add(now, -i, :day)
          }
          |> Repo.insert!()
        end

      start_date = DateTime.add(now, -10, :day)
      end_date = now

      result = Billing.list_invoices(workspace, start_date, end_date)

      # Should be ordered by inserted_at DESC (most recent first)
      assert length(result) == 3
      # Most recent
      assert Enum.at(result, 0).external_id == "inv_1"
      assert Enum.at(result, 1).external_id == "inv_2"
      # Oldest
      assert Enum.at(result, 2).external_id == "inv_3"
    end
  end
end
