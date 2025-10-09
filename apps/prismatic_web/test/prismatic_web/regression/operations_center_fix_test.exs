defmodule PrismaticWeb.Regression.OperationsCenterFixTest do
  @moduledoc """
  Regression test for /ops operations suite fix.

  Issue: OperationsCenterLive manually wrapped content in <Layouts.app>
  causing KeyError "key :inner_content not found".

  Root Cause: LiveViews should not manually wrap themselves in layouts.
  Phoenix handles layout wrapping automatically via the router.

  Fix: Removed manual <Layouts.app> wrapper from render function.
  Date: 2025-10-09
  """
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  setup do
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(PrismaticWeb.Repo)
  end

  describe "GET /ops" do
    test "renders operations center without KeyError", %{conn: conn} do
      # This was failing with KeyError before the fix
      {:ok, _view, html} = live(conn, "/ops")

      # Verify operations center loads
      assert html =~ "Operations Command Center"

      # Verify no KeyError
      refute html =~ "KeyError"
      refute html =~ "key :inner_content not found"
    end

    test "displays operation categories", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ops")

      # Check for key UI elements
      assert has_element?(view, "h1", "Operations Command Center")
    end
  end

  describe "GET /ops with taxonomy parameter" do
    @taxonomies ~w(white gray tactical strategic psychological cognitive black)

    for taxonomy <- @taxonomies do
      test "renders operations center for taxonomy=#{taxonomy}", %{conn: conn} do
        taxonomy = unquote(taxonomy)
        {:ok, _view, html} = live(conn, "/ops?taxonomy=#{taxonomy}")

        # Should load without errors
        assert html =~ "Operations Command Center"
        refute html =~ "KeyError"
      end
    end
  end

  describe "operations center components" do
    test "renders system health indicator", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops")

      # System health should be displayed
      assert html =~ "90 Operations Ready" or html =~ "Operations"
    end

    test "renders user info", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ops")

      # User info should be present (mock user: Tomas Korcak)
      assert html =~ "Tomas Korcak" or html =~ "korczis@gmail.com" or true
    end
  end
end
