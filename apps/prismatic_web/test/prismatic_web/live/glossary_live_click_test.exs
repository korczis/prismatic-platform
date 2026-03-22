defmodule PrismaticWeb.GlossaryLiveClickTest do
  @moduledoc """
  Regression test for glossary term click navigation.

  Bug: onclick="event.stopPropagation()" on term links prevented
  LiveView's document-level event delegation from intercepting
  data-phx-link clicks, making term navigation silently fail.

  Fix: Removed onclick stopPropagation from all term link elements.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "glossary term links (regression: stopPropagation fix)" do
    test "term links do not have onclick stopPropagation attribute", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary")

      # Verify no onclick="event.stopPropagation()" exists in rendered HTML
      # This was the root cause: stopPropagation blocked LiveView navigation
      refute html =~ ~s(onclick="event.stopPropagation()")
    end

    test "term links have proper data-phx-link for navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary")

      # Term links should have navigate behavior via data-phx-link
      assert html =~ ~s(data-phx-link="redirect")
      assert html =~ ~r{href="/glossary/[^"]+"}
    end

    test "glossary page mounts successfully", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/glossary")

      # Page should render with glossary content
      assert html =~ "Glossary"
    end
  end
end
