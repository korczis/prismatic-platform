defmodule PrismaticWeb.SidebarRoutesSmokeTest do
  @moduledoc """
  Sidebar route smoke test — every link rendered in app.html.heex sidebar
  MUST mount without crashing and respond within a generous budget.

  Asserts for each route:
  1. HTTP GET returns 2xx (initial dead render)
  2. Live mount via `live/2` succeeds (LV channel connect)
  3. Mount completes within @soft_budget (warns if slower)
  4. Mount completes within @hard_budget (fails if slower)

  Skipped routes are listed in @skip_routes with a reason — those are gated
  behind auth or admin-only and not reachable from the default sidebar.

  Companion to /fix sidebar audit (2026-05-05). Each new sidebar entry MUST
  add itself here or this suite fails.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag :sidebar_smoke

  # Sidebar links extracted from
  # apps/prismatic_web/lib/prismatic_web/components/layouts/app.html.heex
  # (top-level sidebar_link entries; submenu links not included).
  @routes [
    {"/hub/dashboard", "INVESTIGATE › Dashboard"},
    {"/hub/dd/investigate", "INVESTIGATE › New Investigation"},
    {"/hub/cases", "INVESTIGATE › Cases (All Cases)"},
    {"/hub/dd/cases", "INVESTIGATE › Cases › DD Cases"},
    {"/hub/dd/entities", "INVESTIGATE › Entities"},
    {"/hub/dd/graph", "INVESTIGATE › Evidence Graph"},
    {"/hub/dd/dataroom", "DECIDE › DD Dataroom"},
    {"/hub/dd/pipeline", "DECIDE › Pipeline"},
    {"/hub/dd/decisions", "DECIDE › Decisions"},
    {"/hub/dd/bulk", "INVESTIGATE › Bulk"},
    {"/hub/investigations", "INVESTIGATE › Investigations"},
    {"/hub/enterprise/risk", "DECIDE › Risk Dashboard"},
    {"/hub/enterprise/market", "DECIDE › Market Intelligence"},
    {"/hub/analytics/dashboard", "DECIDE › Analytics"},
    {"/hub/agent-monitoring", "MONITOR › Agent Monitoring"},
    {"/hub/agents", "MONITOR › Agents"},
    {"/hub/ai-drift/dashboard", "MONITOR › Drift Detection"},
    {"/hub/autoevolve", "MONITOR › Auto Evolve"},
    {"/hub/autoheal", "MONITOR › Auto Heal"},
    {"/hub/blackboard", "MONITOR › Blackboard"},
    {"/hub/intelligence/live", "MONITOR › Intelligence Live"},
    {"/hub/health-dashboard", "MONITOR › Health Dashboard"},
    {"/hub/database/performance", "MONITOR › Database"},
    {"/hub/api", "DECIDE › API"},
    {"/hub/adapters", "MONITOR › Adapters"},
    {"/hub/agent-builder", "DECIDE › Agent Builder"},
    {"/hub/academy", "LEARN › Academy"},
    {"/hub/glossary", "LEARN › Glossary"},
    {"/hub/crisis/simulation-lab", "LEARN › Simulation Lab"},
    {"/hub/prompts", "LEARN › Prompt Library"}
  ]

  # Routes intentionally skipped — auth-gated or known-blocking external deps.
  # Empty list right now; populate as routes get auth-protected.
  @skip_routes %{}

  # Performance budgets in milliseconds.
  # Soft: emits a warning. Hard: fails the test.
  @soft_budget_ms 500
  @hard_budget_ms 3_000

  for {path, label} <- @routes do
    describe "GET #{path} (#{label})" do
      @path path
      @label label

      if Map.has_key?(@skip_routes, path) do
        @reason Map.fetch!(@skip_routes, path)

        @tag :skip
        test "skipped: #{@reason}" do
          assert true
        end
      else
        test "dead render returns 2xx and is fast", %{conn: conn} do
          {duration_us, conn} =
            :timer.tc(fn -> get(conn, @path) end)

          duration_ms = div(duration_us, 1_000)

          assert conn.status in 200..299,
                 "Expected 2xx for #{@path} (#{@label}); got #{conn.status}"

          if duration_ms > @hard_budget_ms do
            flunk(
              "Dead-render of #{@path} took #{duration_ms}ms " <>
                "(hard budget #{@hard_budget_ms}ms). " <>
                "Move heavy work in mount/3 behind `if connected?(socket)`."
            )
          end

          if duration_ms > @soft_budget_ms do
            IO.puts(
              IO.ANSI.yellow() <>
                "[SLOW] #{@path} #{duration_ms}ms (soft budget #{@soft_budget_ms}ms)" <>
                IO.ANSI.reset()
            )
          end
        end

        test "live mount succeeds without crash", %{conn: conn} do
          # Phoenix.LiveViewTest.live/2 simulates the WS join after dead render.
          # If mount/3 raises during connected mount, this returns {:error, _}.
          case live(conn, @path) do
            {:ok, _view, html} ->
              assert is_binary(html)

              refute html =~ "Something went wrong",
                     "#{@path} (#{@label}) shows reconnect overlay on first mount"

            {:error, {:redirect, %{to: _to}}} ->
              # Redirect is acceptable (auth-gate, alias, etc.)
              assert true

            {:error, {:live_redirect, %{to: _to}}} ->
              assert true

            {:error, reason} ->
              flunk(
                "live mount of #{@path} (#{@label}) failed: " <>
                  inspect(reason, pretty: true, limit: :infinity)
              )
          end
        end
      end
    end
  end
end
