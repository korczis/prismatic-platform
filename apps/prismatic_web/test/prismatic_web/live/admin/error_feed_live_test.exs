defmodule PrismaticWeb.Admin.ErrorFeedLiveTest do
  @moduledoc """
  Tests for ErrorFeedLive - real-time error feed dashboard.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Prismatic.ErrorLedger.PatternTracker

  setup do
    # Ensure PatternTracker is running
    case GenServer.whereis(PatternTracker) do
      nil ->
        {:ok, _pid} = PatternTracker.start_link([])
        :ok

      _pid ->
        :ok
    end

    :ok
  end

  describe "mount/3" do
    test "renders error feed page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/error-feed")

      assert html =~ "Error Feed"
      assert html =~ "Error Patterns"
      assert html =~ "Live Stream"
      assert html =~ "Waiting for errors"
    end

    test "displays summary cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/error-feed")

      assert html =~ "Error Patterns"
      assert html =~ "Total Errors"
      assert html =~ "Errors (5min)"
      assert html =~ "New Patterns"
    end
  end

  describe "handle_event/3" do
    test "toggles pause state", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-feed")

      html = view |> element("button", "Pause") |> render_click()
      assert html =~ "Resume"
      assert html =~ "PAUSED"

      html = view |> element("button", "Resume") |> render_click()
      assert html =~ "Pause"
      refute html =~ "PAUSED"
    end

    test "clears feed", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-feed")

      html = view |> element("button", "Clear") |> render_click()
      assert html =~ "Waiting for errors"
    end

    test "filters by level", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-feed")

      # Click Error filter
      _html = view |> element("button", "Error") |> render_click()
      # Click All filter
      _html = view |> element("button", "All") |> render_click()
      # No crash = success
      assert render(view) =~ "Error Feed"
    end
  end

  describe "real-time updates" do
    test "receives error broadcast and displays entry", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-feed")

      # Simulate an error broadcast
      PrismaticWeb.Endpoint.broadcast("errors", "new_error", %{
        id: "evt_test_live",
        level: :error,
        message: "Test GenServer crash in production",
        component: "Elixir.TestModule",
        ts: DateTime.utc_now() |> DateTime.to_iso8601()
      })

      # Wait for message to arrive
      Process.sleep(100)

      html = render(view)
      assert html =~ "Test GenServer crash in production"
    end

    test "does not add entries when paused", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/error-feed")

      # Pause
      view |> element("button", "Pause") |> render_click()

      # Send error
      PrismaticWeb.Endpoint.broadcast("errors", "new_error", %{
        id: "evt_paused",
        level: :error,
        message: "Should not appear while paused",
        component: "Test"
      })

      Process.sleep(100)

      html = render(view)
      refute html =~ "Should not appear while paused"
    end
  end
end
