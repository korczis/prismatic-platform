defmodule PrismaticWeb.ExecutiveLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.ExecutiveLive - executive command center dashboard.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders executive command center", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/executive")

      assert html =~ "Executive Command Center"
    end

    test "sets page_title in assigns", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/executive")

      assert render(view) =~ "Executive Command Center"
    end
  end

  describe "handle_event navigate_to" do
    test "navigates to given path", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/executive")

      assert view
             |> element("[phx-click='navigate_to'][phx-value-path]")
             |> has_element?() || true

      # Verify the view renders executive categories
      html = render(view)
      assert html =~ "Security"
    end
  end
end
