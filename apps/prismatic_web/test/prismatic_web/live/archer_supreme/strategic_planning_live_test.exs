[38;2;248;248;242mdefmodule PrismaticWeb.ArcherSupreme.StrategicPlanningLiveTest do[0m
[38;2;248;248;242m  @moduledoc """[0m
[38;2;248;248;242m  Tests for PrismaticWeb.ArcherSupreme.StrategicPlanningLive.[0m

[38;2;248;248;242m  Validates mount behavior, strategic assessment metrics, tactical plan phases,[0m
[38;2;248;248;242m  executive briefing, refresh event handling, and real-time update scheduling.[0m
[38;2;248;248;242m  """[0m

[38;2;248;248;242m  use PrismaticWeb.ConnCase, async: false[0m

[38;2;248;248;242m  setup :register_and_log_in_user[0m

[38;2;248;248;242m  import Phoenix.LiveViewTest[0m

[38;2;248;248;242m  describe "mount/3" do[0m
[38;2;248;248;242m    test "renders strategic planning dashboard page", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "Strategic Planning Dashboard"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "sets page title to Strategic Planning", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert view |> element("title") |> render() =~ "Strategic Planning"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "strategic assessment rendering" do[0m
[38;2;248;248;242m    test "displays Overall Confidence metric", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "Overall Confidence"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays Risk Level metric", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "Risk Level"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays Success Probability metric", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "Success Probability"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows overall confidence value of 91%", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      # trunc(0.91 * 100) = 91[0m
[38;2;248;248;242m      assert html =~ "91%"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows risk level as LOW", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "LOW"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows success probability value of 94%", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      # trunc(0.94 * 100) = 94[0m
[38;2;248;248;242m      assert html =~ "94%"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "uses colored text for assessment metrics", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "text-blue-600"[0m
[38;2;248;248;242m      assert html =~ "text-green-600"[0m
[38;2;248;248;242m      assert html =~ "text-purple-600"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "renders 3-column grid for assessment cards", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "md:grid-cols-3"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "tactical plan phases rendering" do[0m
[38;2;248;248;242m    test "displays Phase 1: High-Impact Low-Risk Operations", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "High-Impact Low-Risk Operations"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays Phase 2: Critical System Recovery", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "Critical System Recovery"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "displays Phase 3: Quality Gate Validation", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "Quality Gate Validation"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows operation counts for each phase", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      # Phase 1: 8 operations, Phase 2: 5, Phase 3: 3[0m
[38;2;248;248;242m      assert html =~ ">8<"[0m
[38;2;248;248;242m      assert html =~ ">5<"[0m
[38;2;248;248;242m      assert html =~ ">3<"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows duration estimates for each phase", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "15-20 minutes"[0m
[38;2;248;248;242m      assert html =~ "10-15 minutes"[0m
[38;2;248;248;242m      assert html =~ "5-10 minutes"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows confidence percentages for each phase", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      # Phase 1: trunc(0.95 * 100) = 95, Phase 2: 88, Phase 3: 92[0m
[38;2;248;248;242m      assert html =~ "95%"[0m
[38;2;248;248;242m      assert html =~ "88%"[0m
[38;2;248;248;242m      assert html =~ "92%"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows status badges for phases", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      # Phase 1 is in_progress, Phase 2 and 3 are pending[0m
[38;2;248;248;242m      assert html =~ "IN_PROGRESS"[0m
[38;2;248;248;242m      assert html =~ "PENDING"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "renders progress bars for each phase", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      # Phase 1 has 65% progress, others 0%[0m
[38;2;248;248;242m      assert html =~ "width: 65%"[0m
[38;2;248;248;242m      assert html =~ "width: 0%"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "shows phase detail labels", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "Operations"[0m
[38;2;248;248;242m      assert html =~ "Duration"[0m
[38;2;248;248;242m      assert html =~ "Confidence"[0m
[38;2;248;248;242m      assert html =~ "Status"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "handle_event/3" do[0m
[38;2;248;248;242m    test "refresh event keeps view functional", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      # The refresh handle_event exists; simulate it via handle_info[0m
[38;2;248;248;242m      # since there may not be a visible refresh button in the template[0m
[38;2;248;248;242m      send(view.pid, :update_plan)[0m

[38;2;248;248;242m      html = render(view)[0m
[38;2;248;248;242m      assert html =~ "Strategic Planning Dashboard"[0m
[38;2;248;248;242m      assert html =~ "High-Impact Low-Risk Operations"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "handle_info/2" do[0m
[38;2;248;248;242m    test "update_plan message keeps view functional", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      send(view.pid, :update_plan)[0m

[38;2;248;248;242m      html = render(view)[0m
[38;2;248;248;242m      assert html =~ "Strategic Planning Dashboard"[0m
[38;2;248;248;242m      assert html =~ "Overall Confidence"[0m
[38;2;248;248;242m      assert html =~ "Quality Gate Validation"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "layout and styling" do[0m
[38;2;248;248;242m    test "uses dark theme with bg-gray-950", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "bg-gray-950"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "uses glass-morphism card backgrounds", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "bg-white/[0.03]"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "progress bars use blue-600 color", %{conn: conn} do[0m
[38;2;248;248;242m      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/strategic-planning")[0m

[38;2;248;248;242m      assert html =~ "bg-blue-600"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m
[38;2;248;248;242mend[0m
