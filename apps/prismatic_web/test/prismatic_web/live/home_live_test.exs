defmodule PrismaticWeb.HomeLiveTest do
  @moduledoc """
  Tests for the HomeLive landing page.

  Covers:
  - Hero section rendering
  - Feature cards display
  - Stats section
  - CTA links
  - Responsive design classes
  - Accessibility (heading hierarchy)
  - Performance (page load time)
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "Home Page rendering" do
    test "renders hero section with title", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "PRISMATIC"
      assert html =~ "AI-Powered OSINT Intelligence Platform"
    end

    test "renders hero subtitle in Czech", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Due diligence"
      assert html =~ "233 AI"
    end

    test "renders feature cards", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "[data-test='feature-osint']")
      assert has_element?(view, "[data-test='feature-compliance']")
      assert has_element?(view, "[data-test='feature-diligence']")
    end

    test "feature cards have correct content", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "OSINT Intelligence"
      assert html =~ "Compliance"
      assert html =~ "AML"
      assert html =~ "Registry"
    end
  end

  describe "Stats section" do
    test "displays agent count", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "233"
      assert html =~ "AI Agentu"
    end

    test "displays command count", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "70+"
      assert html =~ "Slash Commands"
    end

    test "displays app count", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "43"
      assert html =~ "Umbrella Apps"
    end

    test "displays file count", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "6K+"
      assert html =~ "Elixir Files"
    end
  end

  describe "CTA buttons and links" do
    test "hero has start investigation CTA", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "[data-test='cta-start']")
      assert has_element?(view, "a[href='/investigations']")
    end

    test "hero has demo CTA", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "[data-test='cta-demo']")
      assert has_element?(view, "a[href='/contact']")
    end

    test "footer has contact link", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/")

      assert has_element?(view, "footer a[href='/contact']")
    end

    test "final CTA section has links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Zacit Zdarma"
      assert html =~ "Kontaktovat Sales"
    end
  end

  describe "Responsive design" do
    test "has responsive grid classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "md:grid-cols"
      assert html =~ "lg:text-"
    end

    test "has responsive padding classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "md:py-"
      assert html =~ "sm:px-"
    end

    test "hero section is full height", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "min-h-screen"
    end
  end

  describe "Accessibility" do
    test "has h1 heading", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "<h1"
    end

    test "has h2 headings for sections", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "<h2"
    end

    test "has h3 headings for feature cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "<h3"
    end

    test "CTAs have descriptive text", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Zacit Investigate"
      assert html =~ "Sjednat Demo"
    end
  end

  describe "Use cases section" do
    test "displays target audiences", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Advokati"
      assert html =~ "Compliance"
      assert html =~ "Investigatori"
      assert html =~ "Korporaty"
    end

    test "displays use case descriptions", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "due diligence"
      assert html =~ "AML"
      assert html =~ "OSINT"
      assert html =~ "Vendor screening"
    end
  end

  describe "Performance" do
    test "page loads within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time()
      {:ok, _view, _html} = live(conn, "/")
      elapsed = System.convert_time_unit(System.monotonic_time() - start_time, :native, :millisecond)

      # Should load in under 500ms
      assert elapsed < 500
    end
  end

  describe "Page title" do
    test "sets correct page title", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/")

      assert html =~ "Prismatic"
      assert html =~ "OSINT"
    end
  end
end
