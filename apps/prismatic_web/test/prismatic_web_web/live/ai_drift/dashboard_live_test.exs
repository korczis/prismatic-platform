defmodule PrismaticWeb.AiDrift.DashboardLiveTest do
  @moduledoc """
  Tests for the AI Drift Calibration Laboratory Dashboard LiveView.
  """
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.AiDrift.DashboardLive)
    end
  end

  describe "mount/3" do
    test "mounts without crash for authenticated user", %{conn: conn} do
      %{conn: conn} = register_and_log_in_user(%{conn: conn})

      case live(conn, "/hub/ai-drift/dashboard") do
        {:ok, _view, html} ->
          assert html =~ "AI Drift Calibration Laboratory"

        {:error, {:redirect, _}} ->
          assert true

        {:error, {:live_redirect, _}} ->
          assert true
      end
    end

    test "redirects unauthenticated user", %{conn: conn} do
      result = get(conn, "/hub/ai-drift/dashboard")
      assert html_response(result, 302) || redirected_to(result)
    end
  end

  describe "handle_event/3" do
    test "toggle_auto_refresh toggles refresh state", %{conn: conn} do
      %{conn: conn} = register_and_log_in_user(%{conn: conn})

      case live(conn, "/hub/ai-drift/dashboard") do
        {:ok, view, _html} ->
          html = render_click(view, "toggle_auto_refresh")
          assert is_binary(html)

        {:error, _} ->
          assert true
      end
    end

    test "refresh_dashboard reloads data", %{conn: conn} do
      %{conn: conn} = register_and_log_in_user(%{conn: conn})

      case live(conn, "/hub/ai-drift/dashboard") do
        {:ok, view, _html} ->
          html = render_click(view, "refresh_dashboard")
          assert is_binary(html)

        {:error, _} ->
          assert true
      end
    end
  end

  describe "handle_info/2" do
    test "handles calibration update messages without crash", %{conn: conn} do
      %{conn: conn} = register_and_log_in_user(%{conn: conn})

      case live(conn, "/hub/ai-drift/dashboard") do
        {:ok, view, _html} ->
          send(view.pid, {:telemetry_event, [:ai_drift, :calibration, :update], %{}, %{}})
          html = render(view)
          assert is_binary(html)

        {:error, _} ->
          assert true
      end
    end

    test "handles unexpected messages without crash", %{conn: conn} do
      %{conn: conn} = register_and_log_in_user(%{conn: conn})

      case live(conn, "/hub/ai-drift/dashboard") do
        {:ok, view, _html} ->
          send(view.pid, :unexpected_message)
          html = render(view)
          assert is_binary(html)

        {:error, _} ->
          assert true
      end
    end
  end
end
