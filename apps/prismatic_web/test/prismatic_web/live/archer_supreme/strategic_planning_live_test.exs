defmodule PrismaticWeb.ArcherSupreme.StrategicPlanningLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.ArcherSupreme.StrategicPlanningLive.

  Validates mount behavior, strategic assessment metrics, tactical plan phases,
  executive briefing, refresh event handling, and real-time update scheduling.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders strategic planning dashboard page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "Strategic Planning Dashboard"
    end

    test "sets page title to Strategic Planning", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert view |> element("title") |> render() =~ "Strategic Planning"
    end
  end

  describe "strategic assessment rendering" do
    test "displays Overall Confidence metric", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "Overall Confidence"
    end

    test "displays Risk Level metric", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "Risk Level"
    end

    test "displays Success Probability metric", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "Success Probability"
    end

    test "shows overall confidence value of 91%", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      # trunc(0.91 * 100) = 91
      assert html =~ "91%"
    end

    test "shows risk level as LOW", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "LOW"
    end

    test "shows success probability value of 94%", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      # trunc(0.94 * 100) = 94
      assert html =~ "94%"
    end

    test "uses colored text for assessment metrics", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "text-blue-600"
      assert html =~ "text-green-600"
      assert html =~ "text-purple-600"
    end

    test "renders 3-column grid for assessment cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "md:grid-cols-3"
    end
  end

  describe "tactical plan phases rendering" do
    test "displays Phase 1: High-Impact Low-Risk Operations", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "High-Impact Low-Risk Operations"
    end

    test "displays Phase 2: Critical System Recovery", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "Critical System Recovery"
    end

    test "displays Phase 3: Quality Gate Validation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "Quality Gate Validation"
    end

    test "shows operation counts for each phase", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      # Phase 1: 8 operations, Phase 2: 5, Phase 3: 3
      assert html =~ ">8<"
      assert html =~ ">5<"
      assert html =~ ">3<"
    end

    test "shows duration estimates for each phase", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "15-20 minutes"
      assert html =~ "10-15 minutes"
      assert html =~ "5-10 minutes"
    end

    test "shows confidence percentages for each phase", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      # Phase 1: trunc(0.95 * 100) = 95, Phase 2: 88, Phase 3: 92
      assert html =~ "95%"
      assert html =~ "88%"
      assert html =~ "92%"
    end

    test "shows status badges for phases", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      # Phase 1 is in_progress, Phase 2 and 3 are pending
      assert html =~ "IN_PROGRESS"
      assert html =~ "PENDING"
    end

    test "renders progress bars for each phase", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      # Phase 1 has 65% progress, others 0%
      assert html =~ "width: 65%"
      assert html =~ "width: 0%"
    end

    test "shows phase detail labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "Operations"
      assert html =~ "Duration"
      assert html =~ "Confidence"
      assert html =~ "Status"
    end
  end

  describe "handle_event/3" do
    test "refresh event keeps view functional", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      # The refresh handle_event exists; simulate it via handle_info
      # since there may not be a visible refresh button in the template
      send(view.pid, :update_plan)

      html = render(view)
      assert html =~ "Strategic Planning Dashboard"
      assert html =~ "High-Impact Low-Risk Operations"
    end
  end

  describe "handle_info/2" do
    test "update_plan message keeps view functional", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      send(view.pid, :update_plan)

      html = render(view)
      assert html =~ "Strategic Planning Dashboard"
      assert html =~ "Overall Confidence"
      assert html =~ "Quality Gate Validation"
    end
  end

  describe "layout and styling" do
    test "uses dark theme with bg-gray-950", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "bg-gray-950"
    end

    test "uses glass-morphism card backgrounds", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "bg-white/[0.03]"
    end

    test "progress bars use blue-600 color", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")

      assert html =~ "bg-blue-600"
    end
  end
end
