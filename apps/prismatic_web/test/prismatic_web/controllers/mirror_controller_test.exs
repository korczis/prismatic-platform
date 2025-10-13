defmodule PrismaticWeb.MirrorControllerTest do
  use PrismaticWeb.ConnCase, async: true

  alias Phoenix.PubSub

  describe "POST /api/mirror/echo" do
    test "mirrors request data with all fields", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-custom-header", "test-value")
        |> post("/api/mirror/echo", %{"test" => "data", "nested" => %{"key" => "value"}})

      assert json = json_response(conn, 200)
      assert json["method"] == "POST"
      assert json["path"] == "/api/mirror/echo"
      assert json["body"]["test"] == "data"
      assert json["body"]["nested"]["key"] == "value"
      assert json["headers"]["x-custom-header"] == "test-value"
      assert json["timestamp"]
      assert json["processing_time_ms"] >= 0
    end

    test "applies chaos delay", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/mirror/echo?chaos_delay_ms=100", %{"test" => "delay"})

      end_time = System.monotonic_time(:millisecond)
      elapsed = end_time - start_time

      assert json_response(conn, 200)
      assert elapsed >= 100, "Expected delay >= 100ms, got #{elapsed}ms"
    end

    test "applies chaos drop rate", %{conn: conn} do
      # With 100% drop rate, should always return 503
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/mirror/echo?chaos_drop_rate=1.0", %{"test" => "drop"})

      assert json = json_response(conn, 503)
      assert json["error"] == "Request dropped by chaos engineering"
      assert json["chaos_config"]["drop_rate"] == 1.0
    end

    test "applies status override", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/mirror/echo?chaos_status=418", %{"test" => "teapot"})

      assert json_response(conn, 418)
    end

    test "redacts PII in Authorization header", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("authorization", "Bearer secret-token-12345")
        |> post("/api/mirror/echo", %{"test" => "auth"})

      assert json = json_response(conn, 200)
      assert json["headers"]["authorization"] == "[REDACTED]"
    end

    test "redacts PII in Cookie header", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("cookie", "session=abc123; user=john")
        |> post("/api/mirror/echo", %{"test" => "cookie"})

      assert json = json_response(conn, 200)
      assert json["headers"]["cookie"] == "[REDACTED]"
    end

    test "broadcasts event to PubSub", %{conn: conn} do
      # Subscribe to mirror events
      PubSub.subscribe(Prismatic.PubSub, "mirror:events")

      conn
      |> put_req_header("content-type", "application/json")
      |> post("/api/mirror/echo", %{"test" => "broadcast"})

      # Assert broadcast received
      assert_receive {:mirror_event, event}, 1000
      assert event.protocol == "http"
      assert event.type == "echo"
      assert event.data["body"]["test"] == "broadcast"
    end

    test "stores session history when session_id provided", %{conn: conn} do
      session_id = "test-session-#{System.unique_integer()}"

      conn
      |> put_req_header("content-type", "application/json")
      |> post("/api/mirror/echo?session_id=#{session_id}", %{"test" => "history"})

      # Verify stored in ETS
      case :ets.lookup(:mirror_history, session_id) do
        [{^session_id, entry}] ->
          assert entry.response["body"]["test"] == "history"
          assert entry.ttl_seconds == 300

        [] ->
          flunk("Session not stored in ETS")
      end
    end

    test "respects custom TTL for session history", %{conn: conn} do
      session_id = "test-session-#{System.unique_integer()}"

      conn
      |> put_req_header("content-type", "application/json")
      |> post("/api/mirror/echo?session_id=#{session_id}&ttl_seconds=600", %{"test" => "ttl"})

      case :ets.lookup(:mirror_history, session_id) do
        [{^session_id, entry}] ->
          assert entry.ttl_seconds == 600

        [] ->
          flunk("Session not stored in ETS")
      end
    end

    test "handles empty body", %{conn: conn} do
      conn = post(conn, "/api/mirror/echo")

      assert json = json_response(conn, 200)
      assert json["method"] == "POST"
      assert json["body"] == %{}
    end

    test "handles query parameters", %{conn: conn} do
      conn = post(conn, "/api/mirror/echo?foo=bar&baz=qux")

      assert json = json_response(conn, 200)
      assert json["query_params"]["foo"] == "bar"
      assert json["query_params"]["baz"] == "qux"
    end

    test "clamps chaos parameters to valid ranges", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(
          "/api/mirror/echo?chaos_delay_ms=9999&chaos_jitter_ms=9999&chaos_drop_rate=2.0",
          %{}
        )

      assert json = json_response(conn, 200)
      assert json["chaos_config"]["delay_ms"] <= 5000
      assert json["chaos_config"]["jitter_ms"] <= 2000
      assert json["chaos_config"]["drop_rate"] <= 1.0
    end
  end

  describe "GET /api/mirror/stream" do
    @tag :sse
    test "streams mirror events with SSE format", %{conn: conn} do
      conn = get(conn, "/api/mirror/stream?interval_ms=100&count=3")

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["text/event-stream; charset=utf-8"]
      assert get_resp_header(conn, "cache-control") == ["no-cache"]
      assert get_resp_header(conn, "connection") == ["keep-alive"]

      # Response should contain SSE events
      assert conn.resp_body =~ "event: mirror"
      assert conn.resp_body =~ "data: {"
      assert conn.resp_body =~ "event: complete"
    end

    @tag :sse
    test "respects count parameter", %{conn: conn} do
      conn = get(conn, "/api/mirror/stream?interval_ms=50&count=2")

      # Count occurrences of "event: mirror"
      mirror_events = conn.resp_body |> String.split("event: mirror") |> length() |> Kernel.-(1)
      assert mirror_events == 2
    end

    @tag :sse
    test "includes heartbeat events", %{conn: conn} do
      conn = get(conn, "/api/mirror/stream?interval_ms=100&count=5")

      assert conn.resp_body =~ "event: heartbeat"
    end

    @tag :sse
    test "applies chaos engineering to events", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      get(conn, "/api/mirror/stream?interval_ms=100&count=2&chaos_delay_ms=50")

      end_time = System.monotonic_time(:millisecond)
      elapsed = end_time - start_time

      # Should have delay from chaos + intervals
      # 2 events × (100ms interval + 50ms chaos) = ~300ms minimum
      assert elapsed >= 250
    end
  end
end
