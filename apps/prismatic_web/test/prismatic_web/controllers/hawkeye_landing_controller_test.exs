defmodule PrismaticWeb.HawkeyeLandingControllerTest do
  @moduledoc """
  Tests for HawkeyeLandingController - Controller-based landing page.

  Verifies the ARCHER SUPREME mission to eliminate LiveView refresh loops
  by confirming the controller renders properly without LiveView dependencies.
  """
  use PrismaticWeb.ConnCase

  describe "GET /hawkeye" do
    test "renders landing page successfully", %{conn: conn} do
      conn = get(conn, ~p"/hawkeye")
      response = html_response(conn, 200)

      # Core content assertions
      assert response =~ "HAWKEYE"
      assert response =~ "Privacy-First"
    end

    test "uses landing layout", %{conn: conn} do
      conn = get(conn, ~p"/hawkeye")
      response = html_response(conn, 200)

      # Verify HTML structure (controller-rendered)
      assert response =~ "<!DOCTYPE html>"
      assert response =~ "<html"
    end

    test "does NOT include LiveView markers (refresh loop prevention)", %{conn: conn} do
      conn = get(conn, ~p"/hawkeye")
      response = html_response(conn, 200)

      # Critical: No LiveView socket containers
      refute response =~ "data-phx-main"
      refute response =~ "data-phx-session"
      refute response =~ "phx-socket"
    end

    test "includes required CSS and JS assets", %{conn: conn} do
      conn = get(conn, ~p"/hawkeye")
      response = html_response(conn, 200)

      # Verify static assets are loaded
      assert response =~ "app.css"
      assert response =~ "app.js"
    end

    test "includes navigation with login/register links", %{conn: conn} do
      conn = get(conn, ~p"/hawkeye")
      response = html_response(conn, 200)

      # Navigation links (plain href, not LiveView)
      assert response =~ "/users/register"
      assert response =~ "/users/log_in"
    end

    test "includes feature sections", %{conn: conn} do
      conn = get(conn, ~p"/hawkeye")
      response = html_response(conn, 200)

      # Key feature content
      assert response =~ "Visitor Intelligence"
      assert response =~ "GDPR"
    end

    test "sets correct page title", %{conn: conn} do
      conn = get(conn, ~p"/hawkeye")
      response = html_response(conn, 200)

      assert response =~ "HAWKEYE - Privacy-First B2B Visitor Intelligence"
    end

    test "returns 200 status code", %{conn: conn} do
      conn = get(conn, ~p"/hawkeye")
      assert conn.status == 200
    end

    test "content-type is text/html", %{conn: conn} do
      conn = get(conn, ~p"/hawkeye")

      content_type =
        conn
        |> get_resp_header("content-type")
        |> List.first()

      assert content_type =~ "text/html"
    end
  end

  describe "controller architecture verification" do
    test "route exists and is not a LiveView route", %{conn: conn} do
      # This test ensures the route was properly converted from LiveView
      conn = get(conn, ~p"/hawkeye")

      # Controller-rendered pages don't have LiveView assigns
      refute Map.has_key?(conn.private, :live_module)
    end

    test "multiple rapid requests don't trigger refresh loop", %{conn: conn} do
      # Simulate rapid requests that would trigger loop in LiveView
      results =
        for _i <- 1..5 do
          conn = get(conn, ~p"/hawkeye")
          conn.status
        end

      # All requests should succeed independently
      assert Enum.all?(results, &(&1 == 200))
    end
  end
end
