defmodule PrismaticWeb.ArcherSupreme.OsintDashboardLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.ArcherSupreme.OsintDashboardLive LiveView.

  Tests mount, rendering, confidence metrics, intelligence reports table,
  and actual rendered content based on the real LiveView implementation.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders OSINT Intelligence Dashboard title", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "OSINT Intelligence Dashboard"
    end

    test "sets page title to OSINT Dashboard", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert page_title(view) =~ "OSINT Dashboard"
    end
  end

  describe "confidence distribution metrics" do
    test "displays all 5 confidence level labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "Confirmed"
      assert html =~ "Probable"
      assert html =~ "Possible"
      assert html =~ "Unlikely"
      assert html =~ "Unconfirmed"
    end

    test "displays correct confidence counts", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      # Confirmed: 45, Probable: 30, Possible: 20, Unlikely: 3, Unconfirmed: 2
      assert html =~ ">45<"
      assert html =~ ">30<"
      assert html =~ ">20<"
      assert html =~ ">3<"
      assert html =~ ">2<"
    end

    test "uses 5-column grid for confidence cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "md:grid-cols-5"
    end

    test "uses color-coded backgrounds for confidence levels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "bg-green-500/10"
      assert html =~ "bg-blue-500/10"
      assert html =~ "bg-yellow-500/10"
      assert html =~ "bg-orange-500/10"
    end
  end

  describe "intelligence reports table" do
    test "renders table headers", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "Target"
      assert html =~ "Sources"
      assert html =~ "Confidence"
      assert html =~ "Level"
    end

    test "displays all 3 intelligence report targets", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "Company XYZ"
      assert html =~ "Person ABC"
      assert html =~ "Network DEF"
    end

    test "displays source counts for each report", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      # Sources: 5, 3, 2
      assert html =~ ">5<"
      assert html =~ ">3<"
      assert html =~ ">2<"
    end

    test "displays confidence percentages", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      # trunc(0.95 * 100) = 95, trunc(0.82 * 100) = 82, trunc(0.65 * 100) = 65
      assert html =~ "95%"
      assert html =~ "82%"
      assert html =~ "65%"
    end

    test "displays uppercase confidence levels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "CONFIRMED"
      assert html =~ "PROBABLE"
      assert html =~ "POSSIBLE"
    end
  end

  describe "rendering structure" do
    test "uses dark theme with bg-gray-950", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "bg-gray-950"
    end

    test "renders table with min-w-full class", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "min-w-full"
    end

    test "uses uppercase text for table headers", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/osint")

      assert html =~ "uppercase"
    end
  end
end
