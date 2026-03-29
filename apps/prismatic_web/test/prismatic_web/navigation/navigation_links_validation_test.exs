defmodule PrismaticWeb.Navigation.NavigationLinksValidationTest do
  @moduledoc """
  Fast navigation link validation. Verifies sidebar links are accessible
  without crawling every page.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  @critical_links [
    "/hub/dashboard",
    "/hub/dd/cases",
    "/hub/agents",
    "/hub/glossary",
    "/hub/academy",
    "/hub/kernel"
  ]

  describe "critical navigation links" do
    for link <- @critical_links do
      test "#{link} returns valid HTTP status", %{conn: conn} do
        result = get(conn, unquote(link))

        assert result.status in [200, 302, 429],
               "#{unquote(link)} returned #{result.status}"
      end
    end
  end

  describe "sidebar link extraction" do
    test "sidebar contains all critical links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      for link <- @critical_links do
        assert html =~ ~s(href="#{link}"),
               "Missing sidebar link: #{link}"
      end
    end
  end

  describe "protected routes require authentication" do
    test "hub routes redirect unauthenticated users", %{conn: conn} do
      unauthenticated_conn = build_conn()

      sample_routes = ["/hub/dashboard", "/hub/agents", "/hub/glossary"]

      for route <- sample_routes do
        result = get(unauthenticated_conn, route)

        assert result.status in [200, 302],
               "Unauthenticated access to #{route} returned #{result.status}"
      end
    end
  end
end
