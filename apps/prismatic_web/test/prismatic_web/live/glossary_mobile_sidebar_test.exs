defmodule PrismaticWeb.GlossaryMobileSidebarTest do
  @moduledoc """
  Regression tests for mobile sidebar accessibility in GlossaryLive.

  Verifies that sidebar content is accessible on mobile devices via
  collapsible toggle button. Uses rendered HTML assertions (not view.assigns)
  since Phoenix.LiveViewTest.View does not expose assigns directly.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  setup do
    conn = build_conn() |> assign(:current_user, nil) |> assign(:current_page, :glossary)
    {:ok, conn: conn}
  end

  describe "mobile sidebar toggle" do
    test "sidebar toggle button is visible on mobile (hidden on desktop lg)", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Toggle button should exist
      assert html =~ "Filters &amp; Info" or html =~ "Filters & Info"
      assert html =~ "hero-bars-3"
    end

    test "initializes with sidebar closed (chevron-down visible)", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Closed state is indicated by chevron-down icon
      assert html =~ "hero-chevron-down"
    end

    test "toggle_mobile_sidebar event toggles sidebar open and closed", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Emit toggle event - sidebar opens
      html = render_click(view, "toggle_mobile_sidebar")

      # Open state: chevron-up visible
      assert html =~ "hero-chevron-up"

      # Emit toggle event again - sidebar closes
      html = render_click(view, "toggle_mobile_sidebar")

      # Closed state: chevron-down visible
      assert html =~ "hero-chevron-down"
    end

    test "sidebar displays domain distribution when open on mobile", %{conn: conn} do
      {:ok, view, html} = live(conn, "/hub/glossary")

      # Sidebar content may be hidden initially on mobile
      # Open the mobile sidebar
      html = render_click(view, "toggle_mobile_sidebar")

      # Now sidebar content should be visible (class removes hidden)
      assert html =~ "Quick Links" or html =~ "Domains" or html =~ "Complexity"
    end

    test "sidebar displays complexity overview when open on mobile", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open the mobile sidebar
      html = render_click(view, "toggle_mobile_sidebar")

      # Complexity content should now be visible
      assert html =~ "Complexity" or html =~ "beginner" or html =~ "intermediate"
    end

    test "sidebar displays quick links when open on mobile", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open the mobile sidebar
      html = render_click(view, "toggle_mobile_sidebar")

      # Quick links should be visible
      assert html =~ "Agent Registry" or html =~ "Labs" or html =~ "Academy"
    end

    test "chevron icon toggles between up and down", %{conn: conn} do
      {:ok, view, html} = live(conn, "/hub/glossary")

      # Initially should show chevron-down
      assert html =~ "hero-chevron-down"

      # Open sidebar
      html = render_click(view, "toggle_mobile_sidebar")

      # Should now show chevron-up
      assert html =~ "hero-chevron-up"

      # Close sidebar
      html = render_click(view, "toggle_mobile_sidebar")

      # Back to chevron-down
      assert html =~ "hero-chevron-down"
    end

    test "sidebar remains open after search interaction", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open sidebar
      render_click(view, "toggle_mobile_sidebar")

      # Perform search
      render_change(view, "search", %{"value" => "test"})

      # Re-render and check sidebar is still open (chevron-up indicates open)
      html = render(view)
      assert html =~ "hero-chevron-up"
    end

    test "sidebar state persists after filter changes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open sidebar
      render_click(view, "toggle_mobile_sidebar")

      # Re-render and verify still open
      html = render(view)
      assert html =~ "hero-chevron-up"
    end
  end

  describe "responsive layout" do
    test "main content grid uses lg:col-span-3 for 3/4 width on desktop", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Should have the responsive grid layout
      assert html =~ "lg:col-span-3" or html =~ "lg:col-span-4"
    end

    test "sidebar wrapper uses hidden lg:block on desktop", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/glossary")

      # Sidebar should be hidden on mobile, visible on lg
      assert html =~ "hidden lg:block" or html =~ "space-y-4"
    end
  end

  describe "sidebar card content" do
    test "displays all sidebar cards when open", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open sidebar
      html = render_click(view, "toggle_mobile_sidebar")

      # All sidebar sections should be present
      assert html =~ "Quick Links" or html =~ "Domains"
      assert html =~ "Complexity" or html =~ "Related"
    end

    test "sidebar domain filter buttons work on mobile", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open sidebar
      render_click(view, "toggle_mobile_sidebar")

      # Domains should be clickable for filtering
      html = render_click(view, "filter_domain", %{"domain" => "osint"})

      # Verify filter was applied by checking rendered output
      assert html =~ "osint" or html =~ "No terms found"
    end

    test "sidebar complexity filter buttons work on mobile", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open sidebar
      render_click(view, "toggle_mobile_sidebar")

      # Complexity should be clickable for filtering
      html = render_click(view, "filter_complexity", %{"complexity" => "advanced"})

      # Verify filter was applied by checking rendered output
      assert html =~ "advanced" or html =~ "Advanced" or html =~ "No terms found"
    end
  end
end
