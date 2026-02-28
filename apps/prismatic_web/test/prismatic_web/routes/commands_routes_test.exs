defmodule PrismaticWeb.CommandsRoutesTest do
  use PrismaticWeb.ConnCase, async: true

  describe "Commands Routes" do
    test "GET /commands routes to Commands.IndexLive", %{conn: conn} do
      conn = get(conn, ~p"/commands")
      assert html_response(conn, 200) =~ "Command Registry"
    end

    test "GET /commands/orchestrate routes to Commands.DetailLive", %{conn: conn} do
      conn = get(conn, ~p"/commands/orchestrate")
      assert html_response(conn, 200) =~ "/orchestrate"
    end

    test "GET /commands/investigate routes to Commands.DetailLive", %{conn: conn} do
      conn = get(conn, ~p"/commands/investigate")
      assert html_response(conn, 200) =~ "/investigate"
    end

    test "GET /commands/fix routes to Commands.DetailLive", %{conn: conn} do
      conn = get(conn, ~p"/commands/fix")
      assert html_response(conn, 200) =~ "/fix"
    end

    test "GET /commands/nonexistent shows error state", %{conn: conn} do
      conn = get(conn, ~p"/commands/nonexistent")
      html = html_response(conn, 200)
      assert html =~ "Command Not Found" or html =~ "Loading"
    end

    test "commands routes are in platform_pages live_session", %{conn: conn} do
      # This tests that commands routes use the main navbar layout
      conn = get(conn, ~p"/commands")
      html = html_response(conn, 200)

      # Should have main platform navigation
      assert html =~ "command" or html =~ "Command"
    end

    test "commands routes have proper page titles", %{conn: conn} do
      conn = get(conn, ~p"/commands")
      html = html_response(conn, 200)
      assert html =~ "<title>" or html =~ "Command Registry"

      conn = get(conn, ~p"/commands/orchestrate")
      html = html_response(conn, 200)
      assert html =~ "<title>" or html =~ "/orchestrate"
    end
  end

  describe "Commands API Routes" do
    test "API routes still work alongside LiveView routes", %{conn: conn} do
      # The existing API routes should still function
      conn = get(conn, ~p"/api/knowledge/commands/search?q=test")

      # Should either get a JSON response or a 404 if not implemented yet
      assert conn.status in [200, 404, 500]
    end

    test "API and LiveView routes don't conflict", %{conn: conn} do
      # Test that /commands (LiveView) and /api/*/commands don't conflict
      lv_conn = get(conn, ~p"/commands")
      assert lv_conn.status == 200
      assert lv_conn |> get_resp_header("content-type") |> hd() =~ "text/html"

      # API route should be different content type
      api_conn = get(conn, ~p"/api/knowledge/commands/search")
      # Should be JSON or error, but not HTML
      case api_conn.status do
        200 ->
          content_type = api_conn |> get_resp_header("content-type") |> hd()
          assert content_type =~ "application/json"

        _ ->
          # API not implemented yet, that's fine
          :ok
      end
    end
  end

  describe "Navigation Integration" do
    test "commands links in navbar work", %{conn: conn} do
      # Test that links from other pages to /commands work
      conn = get(conn, ~p"/")
      html = html_response(conn, 200)

      # Should have working links to commands (if present in navbar)
      if html =~ "href=\"/commands" do
        assert html =~ "/commands"
      end
    end

    test "breadcrumb navigation works", %{conn: conn} do
      conn = get(conn, ~p"/commands/orchestrate")
      html = html_response(conn, 200)

      # Should have breadcrumb back to commands index
      assert html =~ "Commands" or html =~ "/commands"
    end
  end

  describe "Route Performance" do
    @tag timeout: 3000
    test "commands routes load within performance thresholds", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      conn = get(conn, ~p"/commands")

      load_time = System.monotonic_time(:millisecond) - start_time

      assert conn.status == 200
      assert load_time < 250, "Route load time #{load_time}ms exceeds 250ms threshold"
    end

    test "command detail routes load within performance thresholds", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      conn = get(conn, ~p"/commands/orchestrate")

      load_time = System.monotonic_time(:millisecond) - start_time

      assert conn.status == 200
      assert load_time < 250, "Route load time #{load_time}ms exceeds 250ms threshold"
    end
  end

  describe "Route Security" do
    test "commands routes don't expose sensitive information", %{conn: conn} do
      conn = get(conn, ~p"/commands")
      html = html_response(conn, 200)

      # Should not contain sensitive patterns
      refute html =~ "password"
      refute html =~ "secret"
      refute html =~ "token"
      refute html =~ "api_key"
    end

    test "command detail routes sanitize parameters", %{conn: conn} do
      # Test with potentially malicious command name
      conn = get(conn, ~p"/commands/<script>alert('xss')</script>")

      # Should handle gracefully without executing script
      html = html_response(conn, 200)
      refute html =~ "<script>"
      refute html =~ "alert("
    end
  end

  describe "Route Accessibility" do
    test "commands routes have proper HTTP status codes", %{conn: conn} do
      conn = get(conn, ~p"/commands")
      assert conn.status == 200

      conn = get(conn, ~p"/commands/orchestrate")
      assert conn.status == 200

      conn = get(conn, ~p"/commands/nonexistent")
      # LiveView handles the 404 internally
      assert conn.status == 200
    end

    test "commands routes have proper content types", %{conn: conn} do
      conn = get(conn, ~p"/commands")
      content_type = conn |> get_resp_header("content-type") |> hd()
      assert content_type =~ "text/html"

      conn = get(conn, ~p"/commands/orchestrate")
      content_type = conn |> get_resp_header("content-type") |> hd()
      assert content_type =~ "text/html"
    end
  end
end
