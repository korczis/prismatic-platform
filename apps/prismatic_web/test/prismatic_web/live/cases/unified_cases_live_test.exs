defmodule PrismaticWeb.Cases.UnifiedCasesLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "mount /hub/cases" do
    test "renders cases page for authenticated user", %{conn: conn} do
      conn = log_in_user(conn)
      {:ok, _view, html} = live(conn, "/hub/cases")

      assert html =~ "cases" or html =~ "Cases" or html =~ "Investigation"
    end

    test "redirects unauthenticated user", %{conn: conn} do
      assert {:error, {:redirect, %{to: to}}} = live(conn, "/hub/cases")
      assert to =~ "/users/log_in"
    end
  end
end
