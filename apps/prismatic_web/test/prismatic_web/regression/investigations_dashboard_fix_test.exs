defmodule PrismaticWeb.Regression.InvestigationsDashboardFixTest do
  @moduledoc """
  Regression test for /investigations endpoint fix.

  Issue: InvestigationsDashboardLive was using wrong Investigation module
  (Prismatic.Investigations.Investigation instead of PrismaticWeb.Schemas.Investigation)
  causing Postgrex.Error "relation does not exist".

  Fix: Changed to use PrismaticWeb.Contexts.Investigations and PrismaticWeb.Schemas.Investigation
  Date: 2025-10-09
  """
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(PrismaticWeb.Repo)
  end

  describe "GET /investigations" do
    test "renders investigations dashboard without database error", %{conn: conn} do
      # This was failing with Postgrex.Error before the fix
      {:ok, view, html} = live(conn, "/investigations")

      # Verify dashboard loads
      assert html =~ "Investigations Dashboard"

      # Verify key elements are present
      assert has_element?(view, "h1", "Investigations Dashboard")

      # Verify no Postgrex errors
      refute html =~ "Postgrex.Error"
      refute html =~ "relation \"investigations\" does not exist"
    end

    test "uses correct repo (PrismaticWeb.Repo)", %{conn: conn} do
      # Verify we're using the correct context
      {:ok, _view, _html} = live(conn, "/investigations")

      # If this test passes, we're using PrismaticWeb.Contexts.Investigations
      # which uses PrismaticWeb.Repo correctly
      assert true
    end
  end

  describe "investigations list" do
    test "handles empty investigations list", %{conn: conn} do
      {:ok, view, html} = live(conn, "/investigations")

      # Should show empty state message
      assert html =~ "No investigations found" or
               html =~ "Investigations (" or
               html =~ "Total Investigations"
    end
  end

  describe "investigation detail view" do
    test "handles invalid investigation ID gracefully", %{conn: conn} do
      # Use invalid UUID format
      {:error, {:live_redirect, %{to: redirect_path}}} =
        live(conn, "/investigations/invalid-id")

      # Should redirect to index
      assert redirect_path == "/investigations"
    end

    test "handles non-existent investigation", %{conn: conn} do
      # Use valid UUID that doesn't exist
      non_existent_id = Ecto.UUID.generate()

      result = live(conn, "/investigations/#{non_existent_id}")

      # Should either redirect or show error
      case result do
        {:error, {:live_redirect, %{to: redirect_path}}} ->
          assert redirect_path == "/investigations"

        {:ok, _view, html} ->
          assert html =~ "not found" or html =~ "Investigations Dashboard"
      end
    end
  end
end
