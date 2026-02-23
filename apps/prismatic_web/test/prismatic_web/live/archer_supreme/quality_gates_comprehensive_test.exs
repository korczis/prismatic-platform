[38;2;248;248;242mdefmodule PrismaticWeb.ArcherSupreme.QualityGatesComprehensiveTest do[0m
[38;2;248;248;242m  @moduledoc """[0m
[38;2;248;248;242m  Comprehensive cross-cutting tests for all Archer Supreme LiveViews.[0m

[38;2;248;248;242m  Verifies all 10 routes mount successfully, use consistent dark theming,[0m
[38;2;248;248;242m  have responsive CSS classes, and respond within performance limits.[0m
[38;2;248;248;242m  Verified against actual router.ex routes under /hub scope.[0m
[38;2;248;248;242m  """[0m

[38;2;248;248;242m  use PrismaticWeb.ConnCase, async: false[0m

[38;2;248;248;242m  setup :register_and_log_in_user[0m

[38;2;248;248;242m  import Phoenix.LiveViewTest[0m

[38;2;248;248;242m  @archer_supreme_routes [[0m
[38;2;248;248;242m    {"/hub/archer-supreme", "Mission Orchestration"},[0m
[38;2;248;248;242m    {"/hub/archer-supreme/mission-orchestration", "Mission Orchestration"},[0m
[38;2;248;248;242m    {"/hub/archer-supreme/multi-agent-coordination", "Multi-Agent Coordination"},[0m
[38;2;248;248;242m    {"/hub/archer-supreme/crisis-management", "Crisis Management"},[0m
[38;2;248;248;242m    {"/hub/archer-supreme/risk-matrix", "Risk Matrix"},[0m
[38;2;248;248;242m    {"/hub/archer-supreme/quality-gates", "Quality Gates"},[0m
[38;2;248;248;242m    {"/hub/archer-supreme/optimization", "Optimization"},[0m
[38;2;248;248;242m    {"/hub/archer-supreme/osint", "OSINT"},[0m
[38;2;248;248;242m    {"/hub/archer-supreme/storage", "Storage"},[0m
[38;2;248;248;242m    {"/hub/archer-supreme/strategic-planning", "Strategic Planning"}[0m
[38;2;248;248;242m  ][0m

[38;2;248;248;242m  describe "all Archer Supreme pages mount successfully" do[0m
[38;2;248;248;242m    for {route, name} <- @archer_supreme_routes do[0m
[38;2;248;248;242m      test "#{name} at #{route} mounts and renders content", %{conn: conn} do[0m
[38;2;248;248;242m        {:ok, _view, html} = live(conn, unquote(route))[0m

[38;2;248;248;242m        # Every page should render some content without crashing[0m
[38;2;248;248;242m        assert is_binary(html)[0m
[38;2;248;248;242m        assert String.length(html) > 100[0m
[38;2;248;248;242m      end[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "consistent dark theme across all pages" do[0m
[38;2;248;248;242m    for {route, name} <- @archer_supreme_routes do[0m
[38;2;248;248;242m      test "#{name} uses bg-gray-950 dark theme", %{conn: conn} do[0m
[38;2;248;248;242m        {:ok, _view, html} = live(conn, unquote(route))[0m

[38;2;248;248;242m        assert html =~ "bg-gray-950",[0m
[38;2;248;248;242m               "#{unquote(name)} at #{unquote(route)} should use bg-gray-950 dark theme"[0m
[38;2;248;248;242m      end[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "responsive design across all pages" do[0m
[38;2;248;248;242m    for {route, name} <- @archer_supreme_routes do[0m
[38;2;248;248;242m      test "#{name} has responsive CSS breakpoint classes", %{conn: conn} do[0m
[38;2;248;248;242m        {:ok, _view, html} = live(conn, unquote(route))[0m

[38;2;248;248;242m        has_responsive = html =~ "sm:" or html =~ "md:" or html =~ "lg:" or html =~ "xl:"[0m

[38;2;248;248;242m        assert has_responsive,[0m
[38;2;248;248;242m               "#{unquote(name)} at #{unquote(route)} should have responsive CSS breakpoint classes"[0m
[38;2;248;248;242m      end[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "breadcrumb navigation across all pages" do[0m
[38;2;248;248;242m    for {route, name} <- @archer_supreme_routes do[0m
[38;2;248;248;242m      test "#{name} has breadcrumb with ARCHER SUPREME", %{conn: conn} do[0m
[38;2;248;248;242m        {:ok, _view, html} = live(conn, unquote(route))[0m

[38;2;248;248;242m        assert html =~ "ARCHER SUPREME",[0m
[38;2;248;248;242m               "#{unquote(name)} should include ARCHER SUPREME in breadcrumbs"[0m
[38;2;248;248;242m      end[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "accessibility across all pages" do[0m
[38;2;248;248;242m    for {route, name} <- @archer_supreme_routes do[0m
[38;2;248;248;242m      test "#{name} has aria attributes", %{conn: conn} do[0m
[38;2;248;248;242m        {:ok, _view, html} = live(conn, unquote(route))[0m

[38;2;248;248;242m        assert html =~ "aria-",[0m
[38;2;248;248;242m               "#{unquote(name)} should have aria attributes for accessibility"[0m
[38;2;248;248;242m      end[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "page load performance" do[0m
[38;2;248;248;242m    for {route, name} <- @archer_supreme_routes do[0m
[38;2;248;248;242m      test "#{name} loads within 500ms", %{conn: conn} do[0m
[38;2;248;248;242m        start_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m        {:ok, _view, _html} = live(conn, unquote(route))[0m
[38;2;248;248;242m        load_time = System.monotonic_time(:millisecond) - start_time[0m

[38;2;248;248;242m        assert load_time < 500,[0m
[38;2;248;248;242m               "#{unquote(name)} at #{unquote(route)} took #{load_time}ms, expected < 500ms"[0m
[38;2;248;248;242m      end[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "consistent container layout" do[0m
[38;2;248;248;242m    for {route, name} <- @archer_supreme_routes do[0m
[38;2;248;248;242m      test "#{name} uses max-w-7xl container", %{conn: conn} do[0m
[38;2;248;248;242m        {:ok, _view, html} = live(conn, unquote(route))[0m

[38;2;248;248;242m        assert html =~ "max-w-7xl",[0m
[38;2;248;248;242m               "#{unquote(name)} should use max-w-7xl container width"[0m
[38;2;248;248;242m      end[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m
[38;2;248;248;242mend[0m
