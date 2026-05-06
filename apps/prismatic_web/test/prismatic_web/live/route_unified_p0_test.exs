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
    end

    test "/hub/agents mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/agents")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
    end

    test "/hub/dd/cases mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
    end

    test "/hub/perimeter mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/perimeter")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
    end

    # /hub/osint maps to OsintInvestigateLive (NOT OsintLive). Wrapped with
    # inner_container variant={:app} in Iter 12 (this commit corrects the
    # Iter 8 dead-code refactor mistake — OsintLive :index has no router entry).
    test "/hub/osint mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/osint")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
    end

    test "/hub/osint/breach mounts with h1 + inner_container", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/osint/breach")
      assert html =~ "<h1"
      assert html =~ "data-prismatic-container"
    end
  end
end
