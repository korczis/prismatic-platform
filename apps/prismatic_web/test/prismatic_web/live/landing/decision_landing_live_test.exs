defmodule PrismaticWeb.Landing.DecisionLandingLiveTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "DecisionLandingLive" do
    test "renders hero section", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Decisions under uncertainty"
      assert html =~ "Without guessing"
      assert html =~ "epistemic pressure"
    end

    test "renders all four modules", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Due Diligence Engine"
      assert html =~ "Risk Intelligence System"
      assert html =~ "OSINT Investigation Platform"
      assert html =~ "Strategic Decision Layer"
    end

    test "renders architecture diagram", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "Every node is a real component"
      assert html =~ "ScoringEngine"
      assert html =~ "RecommendationEngine"
    end

    test "renders SIG NIHL footer mark", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "SIG NIHL"
    end

    test "links to decision system", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/decisions")
      assert html =~ "/hub/dd/decisions"
    end
  end
end
