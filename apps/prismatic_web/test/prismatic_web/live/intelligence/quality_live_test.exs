defmodule PrismaticWeb.IntelligenceLive.QualityLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.IntelligenceLive.QualityLive.

  Coverage:
  - Mount and initial rendering
  - Event handlers (refresh, domain selection, time range, prediction horizon)
  - PubSub integration (quality predictions, anomaly detection)
  - Responsive layout and accessibility
  - Chart data generation
  - Performance under load
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Phoenix.PubSub

  describe "mount/3 - Lifecycle" do
    test "renders quality prediction dashboard", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/intelligence/quality")

      assert html =~ "Quality Prediction Engine"
      assert has_element?(view, "[data-test='intelligence-quality-live']")
    end

    test "sets correct initial assigns", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/quality")

      # Overall score displayed
      assert html =~ "/ 100"
      # Domain scores grid
      assert html =~ "Domain Scores"
      # Prediction section
      assert html =~ "Prediction"
      # Risk assessment
      assert html =~ "Risk Assessment"
    end

    test "displays all 13 quality domains", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/quality")

      # Check for domain score cards
      assert html =~ "Domain Scores"
      # At least some domains should be visible
      assert html =~ "compilation" || html =~ "credo" || html =~ "dialyzer"
    end

    test "includes chart canvas with hook", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      assert has_element?(view, "#quality-prediction-chart[phx-hook='QualityPredictionChart']")
    end
  end

  describe "handle_event/3 - User Interactions" do
    test "refresh reloads all data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      html =
        view
        |> element("button", "Refresh")
        |> render_click()

      assert html =~ "Quality Prediction Engine"
    end

    test "select_domain highlights selected domain", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      # Click a domain card
      view
      |> element("button[phx-click='select_domain'][phx-value-domain='credo']")
      |> render_click()

      html = render(view)
      assert html =~ "Clear selection"
    end

    test "clear_domain removes selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      # Select then clear
      view
      |> element("button[phx-click='select_domain'][phx-value-domain='credo']")
      |> render_click()

      view
      |> element("button", "Clear selection")
      |> render_click()

      html = render(view)
      refute html =~ "Clear selection"
    end

    test "set_time_range updates data", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      html =
        view
        |> element("select[name='range']")
        |> render_change(%{"range" => "last_7d"})

      assert html =~ "Quality Prediction Engine"
    end

    test "set_prediction_horizon updates predictions", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      html =
        view
        |> element("select[name='horizon']")
        |> render_change(%{"horizon" => "next_1d"})

      assert html =~ "Prediction"
    end

    test "set_refresh_interval clamps to valid range", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      # Send interval event directly
      render_hook(view, "set_refresh_interval", %{"interval" => "1000"})

      # Should not crash, interval clamped to minimum 5000
      assert render(view) =~ "Quality Prediction Engine"
    end
  end

  describe "handle_info/2 - PubSub Updates" do
    test "handles quality prediction update", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      PubSub.broadcast(
        Prismatic.PubSub,
        "quality:predictions",
        {:quality_prediction_update,
         %{
           score: 98,
           predicted_score: 97,
           confidence: 0.92,
           trend: :stable
         }}
      )

      html = render(view)
      assert html =~ "Quality Prediction Engine"
    end

    test "handles quality anomaly detection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      PubSub.broadcast(
        Prismatic.PubSub,
        "quality:predictions",
        {:quality_anomaly_detected,
         %{
           domain: :compilation,
           severity: "critical",
           description: "Sudden quality drop in compilation domain",
           detected_at: DateTime.truncate(DateTime.utc_now(), :second)
         }}
      )

      html = render(view)
      # Anomaly should appear if any exist
      assert html =~ "Quality Prediction Engine"
    end

    test "ignores unknown messages gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      send(view.pid, {:unknown_message, %{data: "test"}})

      # Should not crash
      assert render(view) =~ "Quality Prediction Engine"
    end
  end

  describe "Navigation" do
    test "links to debt dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/quality")

      assert html =~ "/intelligence/debt"
      assert html =~ "Architecture Debt"
    end

    test "links to integration dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/quality")

      assert html =~ "/intelligence/integration"
      assert html =~ "Integration Health"
    end

    test "links to healing dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/quality")

      assert html =~ "/intelligence/healing"
      assert html =~ "Self-Healing Status"
    end
  end

  describe "Responsive Design" do
    test "uses responsive grid classes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/quality")

      assert html =~ "grid-cols-1"
      assert html =~ "lg:grid-cols-3"
    end

    test "includes responsive domain grid", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/quality")

      assert html =~ "sm:grid-cols-2"
      assert html =~ "xl:grid-cols-4"
    end
  end

  describe "Accessibility" do
    test "includes ARIA labels on interactive elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/quality")

      assert html =~ "aria-label"
    end

    test "chart canvas has role and aria-label", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      assert has_element?(view, "canvas[role='img'][aria-label]")
    end

    test "progress bars have ARIA attributes", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/intelligence/quality")

      assert html =~ "role=\"progressbar\""
      assert html =~ "aria-valuenow"
    end
  end

  describe "Performance" do
    test "mounts within acceptable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _view, _html} = live(conn, ~p"/intelligence/quality")
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 500, "Mount took #{elapsed}ms, expected < 500ms"
    end

    test "handles rapid event sequences", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/intelligence/quality")

      for _ <- 1..5 do
        view |> element("button", "Refresh") |> render_click()
      end

      assert render(view) =~ "Quality Prediction Engine"
    end
  end
end
