defmodule PrismaticWeb.RouteUnifiedP0Test do
  @moduledoc """
  Safety net tests for the 6 P0 routes that completed Iter 6-10 design
  system migration (Refs #1629).

  Each test asserts:
    1. Route mounts successfully (catches routing breakage, on_mount hook
       crashes, template compile errors)
    2. Page emits an `<h1>` (semantic page header present)
    3. Page emits `data-prismatic-container` attribute (V2 inner_container
       wrapper landed and didn't regress)
    4. Page contains route-specific expected title text (catches accidental
       page_title/h1 content regressions — addresses Iter 11 P2 finding
       that bare `<h1` matched any element including hidden/error states)

  These are REGRESSION DETECTION tests — minimal assertions to catch any
  future change that breaks the unified design system on canonical pages.
  Not exhaustive feature coverage.

  All 6 P0 routes live inside `live_session :hub` at `scope "/hub"` (router.ex
  L552-555) and require authenticated user via `:secure_authenticated_browser`
  pipeline. Auth provided by `register_and_log_in_user` setup helper.

  Async: false because DashboardLive + Perimeter.DashboardLive subscribe to
  PubSub topics with race conditions under parallel runs.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  setup [:register_and_log_in_user]

  describe "P0 route mounts (V2 design system safety net)" do
    test "/hub/dashboard mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dashboard")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
      assert html =~ "System Overview", "expected dashboard h1 to contain 'System Overview'"
    end

    test "/hub/agents mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/agents")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
      assert html =~ "Agent Registry", "expected /hub/agents h1 to contain 'Agent Registry'"
    end

    test "/hub/dd/cases mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
      # DD list view header text — case-insensitive match for resilience to
      # capitalization changes ("Cases" / "DD Cases" / "Due Diligence Cases")
      assert html =~ ~r/cases/i, "expected /hub/dd/cases to mention 'cases' in rendered HTML"
    end

    test "/hub/perimeter mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/perimeter")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
      # Perimeter uses hub_layout translucent header — title text comes from
      # SocialMeta entry / page_title rather than a direct h1 element
      assert html =~ ~r/perimeter|attack surface/i,
             "expected /hub/perimeter to mention 'perimeter' or 'attack surface'"
    end

    # /hub/osint maps to OsintInvestigateLive (NOT OsintLive). Wrapped with
    # inner_container variant={:app} in Iter 12 (this commit corrects the
    # Iter 8 dead-code refactor mistake — OsintLive :index has no router entry).
    test "/hub/osint mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/osint")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
      assert html =~ ~r/osint/i, "expected /hub/osint to mention 'osint' (likely in h1)"
    end

    test "/hub/osint/breach mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/osint/breach")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"

      assert html =~ ~r/breach intelligence/i,
             "expected /hub/osint/breach h1 to contain 'Breach Intelligence'"
    end

    test "Density.grid_gap class lands in the 3 routes refactored in Iter 14", %{conn: conn} do
      # Iter 15 P2 follow-up: addresses commit c8fbc4c709 finding that no
      # regression test verifies the gap class lands. @density.grid_gap
      # resolves to "gap-3 sm:gap-4" for :default level.
      for route <- [~p"/hub/osint", ~p"/hub/agents", ~p"/hub/dashboard"] do
        {:ok, _view, html} = live(conn, route)

        assert html =~ "gap-3" or html =~ "gap-4",
               "route #{inspect(route)} missing density gap classes (expected gap-3 or gap-4)"
      end
    end
  end
end
