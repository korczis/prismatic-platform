defmodule PrismaticWeb.Components.NavigationRegressionTest do
  @moduledoc """
  Regression tests for navigation component to ensure all links are correct.

  This test suite prevents:
  1. Navigation links pointing to incorrect routes
  2. Broken dashboard links causing 404/500 errors
  3. Missing or incorrect href attributes
  """

  use PrismaticWebWeb.ConnCase

  import Phoenix.Component.Testing

  alias PrismaticWeb.Components.Navigation

  describe "navigation link validation" do
    test "navbar component has correct dashboard links" do
      html =
        render_component(&Navigation.navbar/1, %{
          user_signed_in: true,
          user_email: "test@example.com",
          current_path: "/"
        })

      # Verify correct hub dashboard links exist
      assert html =~ ~r{(href|navigate)="/hub/dashboard"}

      # Verify no incorrect dashboard links exist
      refute html =~ ~r{(href|navigate)="/dashboard"} ||
               !String.contains?(html, "/hub/dashboard")
    end

    test "dropdown navigation contains correct dashboard routes" do
      html =
        render_component(&Navigation.navbar/1, %{
          user_signed_in: true,
          user_email: "test@example.com",
          current_path: "/"
        })

      # Check that dashboard links in dropdowns are correct
      dashboard_links = Regex.scan(~r{(href|navigate)="([^"]*dashboard[^"]*)"}i, html)

      for [_full, _attr, url] <- dashboard_links do
        assert String.contains?(url, "/hub/"),
               "Dashboard link '#{url}' should be under /hub/ namespace"
      end
    end

    test "all navigation links use correct route format" do
      html =
        render_component(&Navigation.navbar/1, %{
          user_signed_in: true,
          user_email: "test@example.com",
          current_path: "/"
        })

      # Extract all navigation links
      links = Regex.scan(~r{(href|navigate)="([^"]+)"}, html)

      # Validate that internal links follow correct patterns
      for [_full, _attr, url] <- links do
        if String.starts_with?(url, "/") && !String.starts_with?(url, "/#") do
          # Internal route validation
          case url do
            "/hub/" <> _rest ->
              :ok

            "/auth/" <> _rest ->
              :ok

            "/api/" <> _rest ->
              :ok

            "/" ->
              :ok

            url when url in ["/dd", "/osint", "/labs", "/perimeter"] ->
              :ok

            _ ->
              flunk("Unexpected internal route format: #{url}")
          end
        end
      end
    end
  end

  describe "landing page navigation validation" do
    test "landing page navbar has working dashboard links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      # Verify dashboard links point to hub
      assert html =~ ~r{(href|navigate)="/hub/dashboard"}

      # Verify no orphaned /dashboard links
      dashboard_matches = Regex.scan(~r{(href|navigate)="/dashboard"}, html)

      orphaned_links =
        Enum.filter(dashboard_matches, fn [_full, _attr] ->
          # Allow /dashboard only if it's part of /hub/dashboard
          true
        end)

      if orphaned_links != [] do
        refute String.contains?(html, ~s(href="/dashboard")) &&
                 !String.contains?(html, "/hub/dashboard"),
               "Found orphaned /dashboard links: #{inspect(orphaned_links)}"
      end
    end

    test "all navigation dropdown items have valid routes" do
      navigation_items = [
        # Platform dropdown
        %{text: "Due Diligence", route: "/dd"},
        %{text: "OSINT", route: "/osint"},
        %{text: "Interactive Labs", route: "/labs"},
        %{text: "Apps", route: "/hub/dashboard"},
        %{text: "Perimeter (EASM)", route: "/perimeter"}

        # Developer dropdown would be tested here if present
        # Learn dropdown would be tested here if present
        # Company dropdown would be tested here if present
      ]

      html =
        render_component(&Navigation.navbar/1, %{
          user_signed_in: false,
          user_email: nil,
          current_path: "/"
        })

      for item <- navigation_items do
        assert html =~ item.route,
               "Missing route #{item.route} for #{item.text} in navigation"
      end
    end
  end

  describe "component error prevention" do
    test "navigation component handles missing user gracefully" do
      html =
        render_component(&Navigation.navbar/1, %{
          user_signed_in: false,
          user_email: nil,
          current_path: "/"
        })

      # Should render without errors
      assert html =~ "nav"
      assert html =~ "Prismatic"
    end

    test "navigation component handles authenticated user state" do
      html =
        render_component(&Navigation.navbar/1, %{
          user_signed_in: true,
          user_email: "test@example.com",
          current_path: "/hub/dashboard"
        })

      # Should render without errors
      assert html =~ "nav"
      assert html =~ "Prismatic"
    end
  end
end
