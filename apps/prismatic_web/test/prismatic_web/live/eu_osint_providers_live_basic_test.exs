defmodule PrismaticWeb.EuOsintProvidersLiveBasicTest do
  @moduledoc """
  Basic test suite for EU OSINT Providers Live View

  Tests fundamental functionality and ensures the page loads correctly
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  @moduletag :live_view

  describe "basic functionality" do
    test "page loads successfully", %{conn: conn} do
      assert {:ok, _view, html} = live(conn, ~p"/osint/eu/providers")
      assert html =~ "European OSINT Providers"
    end

    test "displays page title and navigation", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      assert html =~ "EU OSINT Providers"
      assert html =~ "Breadcrumb"
      assert has_element?(view, "nav[aria-label='Breadcrumb']")
    end

    test "has proper accessibility structure", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/eu/providers")

      # Check for main content area
      assert has_element?(view, "[role='main']")

      # Check for headings
      assert has_element?(view, "h1")

      # Check for navigation
      assert has_element?(view, "nav")

      # Check for search functionality
      assert has_element?(view, "input[type='text']")
    end

    test "search input has proper attributes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      assert has_element?(view, "input[id='search-providers']")
      assert has_element?(view, "label[for='search-providers']")
    end

    test "view toggle buttons are present", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      assert has_element?(view, "[phx-click='change_view']")
      assert has_element?(view, "[aria-label='Grid view']")
      assert has_element?(view, "[aria-label='List view']")
    end

    test "filter dropdowns are present", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      assert has_element?(view, "select[name='country']")
      assert has_element?(view, "select[name='tier']")
      assert has_element?(view, "select[name='category']")
      assert has_element?(view, "select[name='health_status']")
    end

    test "keyboard shortcuts modal exists", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/eu/providers")

      assert has_element?(view, "#keyboard-shortcuts-modal")
    end
  end

  describe "helper functions" do
    test "get_country_name works correctly" do
      countries = [
        %{code: "DE", name: "Germany", flag: "🇩🇪"},
        %{code: "FR", name: "France", flag: "🇫🇷"}
      ]

      assert PrismaticWeb.EuOsintProvidersLive.get_country_name("DE", countries) == "Germany"
      assert PrismaticWeb.EuOsintProvidersLive.get_country_name("INVALID", countries) == "INVALID"
    end

    test "format_number works correctly" do
      assert PrismaticWeb.EuOsintProvidersLive.format_number(1000) == "1.0K"
      assert PrismaticWeb.EuOsintProvidersLive.format_number(1500) == "1.5K"
      assert PrismaticWeb.EuOsintProvidersLive.format_number(1_000_000) == "1.0M"
      assert PrismaticWeb.EuOsintProvidersLive.format_number(27_543) == "27.5K"
      assert PrismaticWeb.EuOsintProvidersLive.format_number(500) == "500"
    end

    test "get_country_flag_and_name works correctly" do
      countries = [
        %{code: "DE", name: "Germany", flag: "🇩🇪"},
        %{code: "FR", name: "France", flag: "🇫🇷"}
      ]

      assert PrismaticWeb.EuOsintProvidersLive.get_country_flag_and_name("DE", countries) ==
               "🇩🇪 Germany"

      assert PrismaticWeb.EuOsintProvidersLive.get_country_flag_and_name("INVALID", countries) ==
               "INVALID"
    end
  end

  describe "component rendering" do
    test "health badge component renders correctly" do
      html =
        render_component(&PrismaticWeb.EuOsintProvidersLive.flowbite_health_badge/1,
          health_status: "healthy"
        )

      assert html =~ "bg-emerald-100"
      assert html =~ "text-emerald-800"
      assert html =~ "Healthy"
    end

    test "tier badge component renders correctly" do
      tiers = [%{id: "tier_1", name: "Tier 1", color: "emerald"}]

      html =
        render_component(&PrismaticWeb.EuOsintProvidersLive.flowbite_tier_badge/1,
          tier: "tier_1",
          tiers: tiers
        )

      assert html =~ "bg-emerald-100"
      assert html =~ "Tier 1"
    end
  end
end
