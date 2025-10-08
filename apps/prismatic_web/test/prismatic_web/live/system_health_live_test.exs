defmodule PrismaticWeb.SystemHealthLiveTest do
  @moduledoc """
  Basic LiveViewTest for /system/health — covers UI render, self-test trigger,
  and health evidence presence in Prismatic System Health Dashboard.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "/system/health LiveView" do
    test "mounts and displays health dashboard", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/health")
      assert html =~ "System Health Monitor"
      assert html =~ "Self-Aware"
      assert html =~ "Health Checks"
      assert html =~ "Recent Self-Tests"
    end

    test "displays Run Self-Test Now button and triggers test", %{conn: conn} do
      {:ok, view, html} = live(conn, "/system/health")

      # Button should exist and not be disabled
      assert html =~ "Run Self-Test Now"
      refute html =~ "disabled"

      # Trigger self-test
      render_click(view, "run_self_test")
      # UI should show running state
      assert has_element?(view, "button[disabled]")
      assert render(view) =~ "Running..."
    end

    test "shows self-test results and verdict in UI after running", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/system/health")
      # Run a self-test to populate state
      render_click(view, "run_self_test")

      # Wait up to 2s for async to finish
      assert eventually(fn ->
               html = render(view)

               html =~ "Overall Status" and
                 (html =~ "GREEN" or html =~ "YELLOW" or html =~ "RED")
             end)
    end

    test "shows at least a minimal test history table or empty state", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/system/health")
      assert html =~ "Recent Self-Tests"

      # Accepts either populated or empty table
      assert html =~ "No test history available" or html =~ "Verdict"
    end
  end

  # Helper to retry assertion with a small backoff (for async UI state)
  defp eventually(fun, retries \\ 20)
  defp eventually(_fun, 0), do: flunk("expected condition not met in time")

  defp eventually(fun, retries) do
    if fun.() do
      true
    else
      Process.sleep(100)
      eventually(fun, retries - 1)
    end
  end
end
