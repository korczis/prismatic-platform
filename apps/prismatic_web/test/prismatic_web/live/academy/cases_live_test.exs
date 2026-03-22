defmodule PrismaticWeb.Academy.CasesLiveTest do
  @moduledoc """
  Integration tests for Academy Cases listing page.

  Validates:
  - Page renders with Flowbite card components
  - Case cards are clickable links to case detail pages
  - Difficulty badges use correct FLLM badge classes
  - Tags render with Flowbite badge pattern
  - Grid layout is responsive (mobile-first)
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "GET /hub/academy/cases" do
    test "renders the cases listing page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "Academy Cases"
      assert html =~ "Browse and start interactive learning cases"
    end

    test "renders cases as Flowbite card links", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      # Cards should use Flowbite dark card pattern
      assert html =~ "dark:bg-gray-800"
      assert html =~ "dark:border-gray-700"
      assert html =~ "dark:hover:bg-gray-700"
    end

    test "case cards link to case detail pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      # Cards should contain navigate links to /hub/academy/cases/:slug
      assert html =~ "/hub/academy/cases/"
      # Should have at least one case card
      assert html =~ "Start Case"
    end

    test "renders difficulty badges with Flowbite classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      # Flowbite badge pattern for dark mode
      assert html =~ "dark:bg-green-900" or html =~ "dark:bg-yellow-900" or
               html =~ "dark:bg-red-900"
    end

    test "renders tags with Flowbite badge pattern", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      # Flowbite badge classes
      assert html =~ "dark:bg-blue-900"
      assert html =~ "dark:text-blue-300"
    end

    test "uses responsive grid layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      # Mobile-first responsive grid
      assert html =~ "grid-cols-1"
      assert html =~ "md:grid-cols-2"
      assert html =~ "xl:grid-cols-3"
    end

    test "displays case metadata (duration and lab type)", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      # Duration display
      assert html =~ "min"
    end

    test "breadcrumb navigates to Academy hub", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/academy/cases")

      assert html =~ "/hub/academy"
      assert html =~ "Academy"
    end
  end
end
