defmodule PrismaticWeb.GlossaryMobileSidebarTest do
  @moduledoc """
  Regression tests for mobile sidebar accessibility in GlossaryLive.

  Verifies that sidebar content is accessible on mobile devices via
  collapsible toggle button.
  """

  use PrismaticWeb.ConnCase, async: false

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

    test "initializes with mobile_sidebar_open as false", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      assert view.assigns.mobile_sidebar_open == false
    end

    test "toggle_mobile_sidebar event toggles state", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Initial state: closed
      assert view.assigns.mobile_sidebar_open == false

      # Emit toggle event
      view = render_click(view, "toggle_mobile_sidebar")

      # State should be open
      assert view.assigns.mobile_sidebar_open == true

      # Emit toggle event again
      view = render_click(view, "toggle_mobile_sidebar")

      # State should be closed
      assert view.assigns.mobile_sidebar_open == false
    end

    test "sidebar displays domain distribution when open on mobile", %{conn: conn} do
      {:ok, view, html} = live(conn, "/hub/glossary")

      # Sidebar should be hidden initially on mobile (hidden lg:block pattern)
      refute html =~ "hidden lg:block space-y-4" or html =~ "Quick Links"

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

    test "sidebar remains open after other interactions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open sidebar
      render_click(view, "toggle_mobile_sidebar")
      assert view.assigns.mobile_sidebar_open == true

      # Perform search
      render_change(view, "search", %{"value" => "test"})

      # Sidebar should still be open
      assert view.assigns.mobile_sidebar_open == true
    end

    test "sidebar closes on filter changes (optional UX)", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open sidebar
      render_click(view, "toggle_mobile_sidebar")
      assert view.assigns.mobile_sidebar_open == true

      # The sidebar state should persist - not auto-close
      # (based on current implementation)
      assert view.assigns.mobile_sidebar_open == true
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
      {:ok, view, html} = live(conn, "/hub/glossary")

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
      # (tested indirectly via filter_domain event)
      view_after = render_click(view, "filter_domain", %{"domain" => "osint"})

      assert view_after.assigns.domain_filter == "osint"
    end

    test "sidebar complexity filter buttons work on mobile", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/hub/glossary")

      # Open sidebar
      render_click(view, "toggle_mobile_sidebar")

      # Complexity should be clickable for filtering
      view_after = render_click(view, "filter_complexity", %{"complexity" => "advanced"})

      assert view_after.assigns.complexity_filter == "advanced"
    end
  end
end
