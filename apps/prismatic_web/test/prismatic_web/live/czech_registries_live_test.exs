defmodule PrismaticWeb.CzechRegistriesLiveTest do
  @moduledoc """
  Integration tests for Czech Registry Direct Access UI.

  Tests REAL registry searches with NO MOCKS to verify production functionality.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  @moduletag :integration

  setup %{conn: conn} do
    # Skip authentication for these tests
    conn = Phoenix.ConnTest.bypass_through(conn, PrismaticWeb.Router, [:browser])
    %{conn: conn}
  end

  describe "Czech Registry Search Interface" do
    test "renders default ARES tab", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/czech-registries")

      assert html =~ "Czech Registry Search"
      assert html =~ "ARES"
      assert html =~ "Justice.cz"
      assert html =~ "ČÚZK"
      assert html =~ "Unified Search"

      # Verify ARES tab is active
      assert has_element?(view, "button.border-blue-500", "ARES")
    end

    test "switches tabs correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/czech-registries")

      # Switch to Justice.cz tab
      view
      |> element("button", "Justice.cz")
      |> render_click()

      assert has_element?(view, "button.border-blue-500", "Justice.cz")
      assert_patched(view, ~p"/czech-registries/justice")

      # Switch to ČÚZK tab
      view
      |> element("button", "ČÚZK")
      |> render_click()

      assert has_element?(view, "button.border-blue-500", "ČÚZK")
      assert_patched(view, ~p"/czech-registries/cuzk")

      # Switch to Unified Search tab
      view
      |> element("button", "Unified Search")
      |> render_click()

      assert has_element?(view, "button.border-blue-500", "Unified Search")
      assert_patched(view, ~p"/czech-registries/unified")
    end

    test "handles direct navigation to specific registry", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/czech-registries/justice")

      assert html =~ "Justice.cz"
      assert html =~ "Search Commercial Register by Name or IČO"
    end

    test "displays error for empty search", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/czech-registries")

      # Submit empty search
      view
      |> form("form", %{query: ""})
      |> render_submit()

      assert render(view) =~ "Please enter a search query"
    end
  end

  describe "ARES Registry Search (REAL DATA)" do
    @tag timeout: 30_000
    test "searches ARES by real company IČO 26168685", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/czech-registries")

      # Search for real Czech company
      view
      |> form("form", %{query: "26168685"})
      |> render_submit()

      # Wait for async search to complete
      :timer.sleep(3_000)

      html = render(view)

      # Verify results displayed (company data may vary, but should have basic structure)
      assert html =~ "ARES Results"

      # Should have company information fields
      assert html =~ "IČO" or html =~ "ico"

      # Should NOT show error
      refute html =~ "No results found"
    end

    @tag timeout: 30_000
    test "searches ARES by company name", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/czech-registries")

      # Search for a common company type
      view
      |> form("form", %{query: "s.r.o."})
      |> render_submit()

      # Wait for async search
      :timer.sleep(3_000)

      html = render(view)

      # Should have results
      assert html =~ "ARES Results"
    end
  end

  describe "Justice.cz Registry Search (REAL DATA)" do
    @tag timeout: 30_000
    test "searches Justice.cz commercial register", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/czech-registries/justice")

      # Search commercial register
      view
      |> form("form", %{query: "26168685"})
      |> render_submit()

      # Wait for async search
      :timer.sleep(5_000)

      html = render(view)

      # Verify results structure
      assert html =~ "Justice.cz Results" or html =~ "No results found"
    end
  end

  describe "ČÚZK Property Registry Search (REAL DATA)" do
    @tag timeout: 30_000
    test "searches ČÚZK by owner name", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/czech-registries/cuzk")

      # Search for a common name
      view
      |> form("form", %{query: "Novák"})
      |> render_submit()

      # Wait for async search
      :timer.sleep(5_000)

      html = render(view)

      # Verify results structure
      assert html =~ "ČÚZK Property Results" or html =~ "No results found"
    end
  end

  describe "Unified Registry Search (REAL DATA)" do
    @tag timeout: 60_000
    test "performs comprehensive search across all registries", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/czech-registries/unified")

      # Search across all registries
      view
      |> form("form", %{query: "26168685"})
      |> render_submit()

      # Wait for all parallel searches to complete
      :timer.sleep(15_000)

      html = render(view)

      # Verify unified results structure
      assert html =~ "Unified Search Results"
      assert html =~ "Summary"
      assert html =~ "Registries Searched"
    end
  end

  describe "Loading and Error States" do
    test "shows loading spinner during search", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/czech-registries")

      # Start search
      view
      |> form("form", %{query: "test"})
      |> render_submit()

      # Immediately check for loading state
      html = render(view)
      assert html =~ "Searching..." or html =~ "animate-spin"
    end

    @tag timeout: 30_000
    test "handles network errors gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/czech-registries")

      # Search for invalid data that might cause API errors
      view
      |> form("form", %{query: "INVALID_ICO_12345"})
      |> render_submit()

      # Wait for search
      :timer.sleep(3_000)

      html = render(view)

      # Should either show no results or error message
      assert html =~ "No results found" or
               html =~ "error" or
               html =~ "ARES Results (0 found)"
    end
  end

  describe "Navigation Integration" do
    test "link accessible from navigation menu", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")

      # Check if navigation contains Czech Registry link
      html = render(view)
      assert html =~ "Czech Registry Search" or html =~ "/czech-registries"
    end
  end
end
