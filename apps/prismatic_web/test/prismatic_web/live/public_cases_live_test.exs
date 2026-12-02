defmodule PrismaticWeb.PublicCasesLiveTest do
  @moduledoc """
  Tests for the data-driven /cases LiveView.

  Verifies:
  - Mount renders hero + stats from the anonymised fixture cases
    (`apps/prismatic_dd/test/fixtures/cases`, the test-env `:dd_cases_root`;
    real cases are never committed)
  - DD manifests are surfaced; PWA manifest.json files are filtered out
  - Refresh event reloads cases without crashing
  - Static asset routing for /cases/<slug>/* (manifest, dashboard, reports)
  """
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "GET /cases (mount + render)" do
    test "renders LiveView with hero and stats", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cases")

      assert html =~ "DD Case Studies"
      assert html =~ "Live Investigations"
      assert html =~ "Live Cases"
    end

    test "discovers both fixture cases from their manifests", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cases")

      assert html =~ "Example Legal - prospective counsel"
      assert html =~ "Example Person"
    end

    test "renders refresh button (phx-click event)", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases")

      assert has_element?(view, "button[phx-click='refresh']")
    end

    test "filters out non-DD manifests (PWA web manifests)", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cases")

      # PWA manifests (start_url, standalone display) MUST be excluded by dd_manifest?/1
      refute html =~ ~r/"start_url"/
      refute html =~ "standalone"
    end
  end

  describe "card rendering (data-driven from manifest.display)" do
    test "renders entity_count, depth, verification badge", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cases")

      assert html =~ "42 entities"
      assert html =~ "depth+3"
      assert html =~ "Fixture triple-check"
    end

    test "renders risk grade badge B (LOW_TO_MEDIUM)", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cases")

      assert html =~ "Risk B"
    end

    test "renders subject sídlo + IČO from manifest.subject", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cases")

      assert html =~ "Brno"
      assert html =~ "IČO 12345678"
    end

    test "renders raw reports + comms templates counts", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cases")

      assert html =~ "2 raw reports"
      assert html =~ "1 comms templates"
    end

    test "renders findings counts (positive / yellow / red)", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/cases")

      assert html =~ "3 positive signals"
      assert html =~ "2 yellow flags"
      assert html =~ "1 red flags"
    end
  end

  describe "phx-click refresh" do
    test "reloads manifests without crash", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases")

      result =
        view
        |> element("button[phx-click='refresh']")
        |> render_click()

      assert result =~ "DD Case Studies"
      assert result =~ "Example Legal"
    end
  end

  describe "static asset routing (Plug.Static at /cases)" do
    test "GET /cases/<slug>/manifest.json returns JSON", %{conn: conn} do
      conn = get(conn, "/cases/DD-EXAMPLE-Advokatni-Brno-2026-01-15/manifest.json")

      assert conn.status == 200
      assert conn.resp_body =~ "case_id"
      assert conn.resp_body =~ "Example Legal"
    end

    test "GET /cases/<slug>/index.html returns the static dashboard", %{conn: conn} do
      conn = get(conn, "/cases/DD-EXAMPLE-Advokatni-Brno-2026-01-15/index.html")

      assert conn.status == 200
      assert conn.resp_body =~ "Example Legal - fixture dashboard"
    end
  end
end
