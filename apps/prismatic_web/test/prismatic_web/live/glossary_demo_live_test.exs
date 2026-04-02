defmodule PrismaticWeb.GlossaryDemoLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  setup :register_and_log_in_user

  describe "mount/3" do
    test "renders glossary demo page", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary/demo")

      assert html =~ "Glossary Hover System Demo"
    end

    test "redirects unauthenticated users", %{conn: conn} do
      assert {:error, {:redirect, %{to: to}}} = live(conn, "/hub/glossary/demo")
      assert to =~ "/users/log_in"
    end
  end
end
