defmodule SparklineWeb.Api.V1.BillingInvoicesRegressionTest do
  @moduledoc """
  Regression test for invoices endpoint crash when no date params provided.

  Bug fix: The invoices query was using non-existent `created_at` field
  instead of the actual `inserted_at` field from Ecto timestamps.

  This test ensures the endpoint works with:
  1. No date parameters (defaults to last 30 days)
  2. Invalid date parameters (falls back to defaults)
  3. Valid date parameters
  """

  use SparklineWeb.ConnCase, async: true
  import Sparkline.Factory

  setup %{conn: conn} do
    # Create test workspace and user
    user = insert(:user)
    workspace = insert(:workspace, owner: user)

    # Create some test invoices with different date ranges
    # Note: We'll insert them via repo with specific timestamps
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    invoice1_attrs = %{
      id: Ecto.UUID.generate(),
      workspace_id: workspace.id,
      external_id: "inv_recent",
      invoice_number: "INV-#{:rand.uniform(999_999)}",
      status: "paid",
      amount_due: Decimal.new("29.99"),
      amount_paid: Decimal.new("29.99"),
      amount_remaining: Decimal.new("0.00"),
      currency: "USD",
      period_start: DateTime.add(now, -35, :day),
      period_end: DateTime.add(now, -5, :day),
      inserted_at: DateTime.add(now, -5, :day),
      updated_at: DateTime.add(now, -5, :day)
    }

    invoice2_attrs = %{
      id: Ecto.UUID.generate(),
      workspace_id: workspace.id,
      external_id: "inv_mid",
      invoice_number: "INV-#{:rand.uniform(999_999)}",
      status: "open",
      amount_due: Decimal.new("49.99"),
      amount_paid: Decimal.new("0.00"),
      amount_remaining: Decimal.new("49.99"),
      currency: "USD",
      period_start: DateTime.add(now, -45, :day),
      period_end: DateTime.add(now, -15, :day),
      inserted_at: DateTime.add(now, -15, :day),
      updated_at: DateTime.add(now, -15, :day)
    }

    invoice3_attrs = %{
      id: Ecto.UUID.generate(),
      workspace_id: workspace.id,
      external_id: "inv_old",
      invoice_number: "INV-#{:rand.uniform(999_999)}",
      status: "paid",
      amount_due: Decimal.new("29.99"),
      amount_paid: Decimal.new("29.99"),
      amount_remaining: Decimal.new("0.00"),
      currency: "USD",
      period_start: DateTime.add(now, -75, :day),
      period_end: DateTime.add(now, -45, :day),
      inserted_at: DateTime.add(now, -45, :day),
      updated_at: DateTime.add(now, -45, :day)
    }

    {:ok, invoice1} =
      %Sparkline.Billing.Invoice{}
      |> Sparkline.Billing.Invoice.changeset(invoice1_attrs)
      |> Sparkline.Repo.insert()

    {:ok, invoice2} =
      %Sparkline.Billing.Invoice{}
      |> Sparkline.Billing.Invoice.changeset(invoice2_attrs)
      |> Sparkline.Repo.insert()

    {:ok, invoice3} =
      %Sparkline.Billing.Invoice{}
      |> Sparkline.Billing.Invoice.changeset(invoice3_attrs)
      |> Sparkline.Repo.insert()

    # Create authenticated connection
    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("content-type", "application/json")
      |> assign(:current_user, user)
      |> assign(:current_workspace, workspace)

    %{
      conn: conn,
      user: user,
      workspace: workspace,
      invoices: [invoice1, invoice2, invoice3]
    }
  end

  describe "GET /api/v1/billing/invoices regression tests" do
    test "CRITICAL: returns 200 with no date parameters (used to crash with created_at field error)",
         %{conn: conn, invoices: [invoice1, invoice2, _invoice3]} do
      # THIS TEST VERIFIES THE PRODUCTION CRASH FIX
      # Previously crashed with: field `created_at` in `where` does not exist
      conn = get(conn, "/api/v1/billing/invoices")

      assert response = json_response(conn, 200)
      assert Map.has_key?(response, "invoices")
      assert is_list(response["invoices"])

      # Should return invoices from last 30 days (invoice1 and invoice2, not invoice3)
      assert length(response["invoices"]) == 2

      # Verify invoices are ordered by inserted_at desc
      invoice_ids = Enum.map(response["invoices"], & &1["id"])
      assert invoice_ids == [invoice1.id, invoice2.id]
    end

    test "returns 200 with invalid date parameters (falls back to defaults)",
         %{conn: conn} do
      conn = get(conn, "/api/v1/billing/invoices?start_date=not-a-date&end_date=also-not-a-date")

      assert response = json_response(conn, 200)
      assert Map.has_key?(response, "invoices")
      assert is_list(response["invoices"])
    end

    test "returns filtered invoices with valid date range",
         %{conn: conn, invoices: [invoice1, _invoice2, _invoice3]} do
      # Only get invoices from last 7 days
      start_date = DateTime.utc_now() |> DateTime.add(-7, :day) |> DateTime.to_iso8601()
      end_date = DateTime.utc_now() |> DateTime.to_iso8601()

      conn = get(conn, "/api/v1/billing/invoices?start_date=#{start_date}&end_date=#{end_date}")

      assert response = json_response(conn, 200)
      assert Map.has_key?(response, "invoices")
      assert is_list(response["invoices"])

      # Should only return invoice1 (5 days old)
      assert length(response["invoices"]) == 1
      assert hd(response["invoices"])["id"] == invoice1.id
    end

    test "returns empty list when no invoices in date range",
         %{conn: conn} do
      # Future date range
      start_date = DateTime.utc_now() |> DateTime.add(1, :day) |> DateTime.to_iso8601()
      end_date = DateTime.utc_now() |> DateTime.add(7, :day) |> DateTime.to_iso8601()

      conn = get(conn, "/api/v1/billing/invoices?start_date=#{start_date}&end_date=#{end_date}")

      assert response = json_response(conn, 200)
      assert Map.has_key?(response, "invoices")
      assert response["invoices"] == []
    end

    test "handles edge case: exactly 30 days ago",
         %{conn: conn, workspace: workspace} do
      # Create invoice exactly 30 days ago
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      boundary_attrs = %{
        id: Ecto.UUID.generate(),
        workspace_id: workspace.id,
        external_id: "inv_boundary",
        invoice_number: "INV-BOUNDARY-#{:rand.uniform(999_999)}",
        status: "paid",
        amount_due: Decimal.new("29.99"),
        amount_paid: Decimal.new("29.99"),
        amount_remaining: Decimal.new("0.00"),
        currency: "USD",
        period_start: DateTime.add(now, -60, :day),
        period_end: DateTime.add(now, -30, :day),
        inserted_at: DateTime.add(now, -30, :day),
        updated_at: DateTime.add(now, -30, :day)
      }

      {:ok, boundary_invoice} =
        %Sparkline.Billing.Invoice{}
        |> Sparkline.Billing.Invoice.changeset(boundary_attrs)
        |> Sparkline.Repo.insert()

      conn = get(conn, "/api/v1/billing/invoices")

      assert response = json_response(conn, 200)
      invoice_ids = response["invoices"] |> Enum.map(& &1["id"])

      # Should include the boundary invoice
      assert boundary_invoice.id in invoice_ids
    end
  end

  describe "invoices query performance" do
    test "handles large result sets efficiently", %{conn: conn, workspace: workspace} do
      # Create 50 invoices
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      invoices =
        for i <- 1..50 do
          attrs = %{
            id: Ecto.UUID.generate(),
            workspace_id: workspace.id,
            external_id: "inv_perf_#{i}",
            invoice_number: "INV-PERF-#{i}",
            status: Enum.random(["paid", "open", "void"]),
            amount_due: Decimal.new("29.99"),
            amount_paid: Decimal.new("29.99"),
            amount_remaining: Decimal.new("0.00"),
            currency: "USD",
            period_start: DateTime.add(now, -(i + 30), :hour),
            period_end: DateTime.add(now, -i, :hour),
            inserted_at: DateTime.add(now, -i, :hour),
            updated_at: DateTime.add(now, -i, :hour)
          }

          {:ok, invoice} =
            %Sparkline.Billing.Invoice{}
            |> Sparkline.Billing.Invoice.changeset(attrs)
            |> Sparkline.Repo.insert()

          invoice
        end

      # Measure query time
      start_time = System.monotonic_time(:millisecond)
      conn = get(conn, "/api/v1/billing/invoices")
      end_time = System.monotonic_time(:millisecond)

      assert response = json_response(conn, 200)
      assert is_list(response["invoices"])

      # Should complete within reasonable time
      query_time = end_time - start_time
      assert query_time < 500, "Query took #{query_time}ms, expected < 500ms"

      # Verify ordering is maintained
      returned_times =
        response["invoices"]
        |> Enum.map(& &1["inserted_at"])
        |> Enum.map(&DateTime.from_iso8601/1)
        |> Enum.map(fn {:ok, dt, _} -> dt end)

      assert returned_times == Enum.sort(returned_times, {:desc, DateTime})
    end
  end
end
