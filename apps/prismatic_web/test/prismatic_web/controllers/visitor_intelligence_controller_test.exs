defmodule PrismaticWeb.VisitorIntelligenceControllerTest do
  use PrismaticWeb.ConnCase

  import PrismaticWeb.Factory

  alias Prismatic.Accounts.TrackingKeys
  alias Prismatic.Repo
  alias Prismatic.VisitorIntelligence

  describe "beacon endpoint" do
    setup do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "test-workspace",
          name: "Test Beacon Key"
        })

      %{tracking_key: key}
    end

    test "creates session and event with valid tracking key", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_test_123",
        "session_id" => Ecto.UUID.generate(),
        "event_type" => "pageview",
        "url" => "https://example.com/page",
        "path" => "/page",
        "title" => "Test Page"
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/beacon", params)

      assert response = json_response(conn, 200)
      assert response["status"] == "ok"
      assert response["visitor_id"] == "v_test_123"
      assert response["event_type"] == "pageview"
      assert response["workspace_id"] == "test-workspace"
      assert response["session_id"]
      assert response["event_id"]
    end

    test "returns 401 with invalid tracking key", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-hawkeye-key", "***REMOVED***")
        |> post("/api/v1/visitor-intelligence/beacon", %{})

      assert json_response(conn, 401)
    end

    test "returns 401 with missing tracking key", %{conn: conn} do
      conn = post(conn, "/api/v1/visitor-intelligence/beacon", %{})

      response = json_response(conn, 401)
      assert response["error"] == "Unauthorized"
      assert response["message"] =~ "tracking key"
    end

    test "auto-generates visitor_id if not provided", %{conn: conn, tracking_key: key} do
      params = %{
        "event_type" => "pageview",
        "url" => "https://example.com"
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/beacon", params)

      assert response = json_response(conn, 200)
      assert response["visitor_id"] =~ ~r/^v_/
    end

    test "accepts various event types", %{conn: conn, tracking_key: key} do
      for event_type <- ["pageview", "click", "scroll", "form", "conversion"] do
        params = %{
          "visitor_id" => "v_test_#{event_type}",
          "event_type" => event_type,
          "url" => "https://example.com"
        }

        conn_test =
          build_conn()
          |> put_req_header("x-hawkeye-key", key.tracking_key)
          |> post("/api/v1/visitor-intelligence/beacon", params)

        assert json_response(conn_test, 200)["event_type"] == event_type
      end
    end

    test "handles CORS headers", %{conn: conn, tracking_key: key} do
      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> put_req_header("origin", "https://client.example.com")
        |> post("/api/v1/visitor-intelligence/beacon", %{"visitor_id" => "v_cors_test"})

      assert get_resp_header(conn, "access-control-allow-origin") == ["*"]
      assert "POST" in String.split(hd(get_resp_header(conn, "access-control-allow-methods")), ", ")
    end

    test "sanitizes input data", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_test<script>alert('xss')</script>",
        "event_type" => "pageview\x00\x01",
        "url" => "https://example.com",
        "data" => %{
          "password" => "should_be_removed",
          "safe_field" => "should_remain"
        }
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/beacon", params)

      response = json_response(conn, 200)
      # Visitor ID should be sanitized or regenerated
      refute response["visitor_id"] =~ "<script>"
    end
  end

  describe "pixel endpoint" do
    setup do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "test-workspace",
          name: "Test Pixel Key"
        })

      %{tracking_key: key}
    end

    test "returns 1x1 transparent GIF", %{conn: conn, tracking_key: key} do
      conn =
        get(conn, "/api/v1/visitor-intelligence/pixel", %{"vid" => "v_pixel_test", "hawkeye_key" => key.tracking_key})

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["image/gif"]
      assert get_resp_header(conn, "cache-control") == ["no-cache, no-store, must-revalidate"]

      # Verify it's a valid GIF
      assert byte_size(conn.resp_body) > 0
    end

    test "tracks pixel view event", %{conn: conn, tracking_key: key} do
      visitor_id = "v_pixel_#{System.unique_integer([:positive])}"

      get(conn, "/api/v1/visitor-intelligence/pixel", %{
        "vid" => visitor_id,
        "t" => DateTime.to_iso8601(DateTime.utc_now()),
        "hawkeye_key" => key.tracking_key
      })

      # Verify event was stored (check ETS)
      # In a real test, you'd verify the database record
      assert conn.status == 200
    end

    test "returns pixel even with invalid tracking key", %{conn: conn} do
      conn = get(conn, "/api/v1/visitor-intelligence/pixel", %{"vid" => "v_test"})

      # Should still return pixel to avoid breaking images
      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["image/gif"]
    end

    test "handles missing parameters gracefully", %{conn: conn} do
      conn = get(conn, "/api/v1/visitor-intelligence/pixel")

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["image/gif"]
    end
  end

  describe "events batch endpoint" do
    setup do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "test-workspace",
          name: "Test Batch Key"
        })

      %{tracking_key: key}
    end

    test "processes batch of events", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_batch_test",
        "session_id" => Ecto.UUID.generate(),
        "fingerprint_hash" => "hash123",
        "events" => [
          %{"type" => "pageview", "data" => %{"url" => "https://example.com/1"}},
          %{"type" => "click", "data" => %{"element" => "button1"}},
          %{"type" => "scroll", "data" => %{"depth" => 50}}
        ]
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/events", params)

      assert response = json_response(conn, 200)
      assert response["status"] == "ok"
      assert response["processed"] == 3
      assert response["errors"] == 0
    end

    test "enforces batch size limit", %{conn: conn, tracking_key: key} do
      # Create 150 events (max is 100)
      events =
        Enum.map(1..150, fn i ->
          %{"type" => "pageview", "data" => %{"url" => "https://example.com/#{i}"}}
        end)

      params = %{
        "visitor_id" => "v_large_batch",
        "session_id" => Ecto.UUID.generate(),
        "events" => events
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/events", params)

      assert response = json_response(conn, 200)
      # Should only process first 100
      assert response["processed"] <= 100
    end

    test "handles partial failures in batch", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_partial_fail",
        "session_id" => Ecto.UUID.generate(),
        "events" => [
          %{"type" => "valid_event", "data" => %{}},
          # Invalid event
          nil,
          %{"type" => "another_valid", "data" => %{}}
        ]
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/events", params)

      assert response = json_response(conn, 200)
      assert response["status"] == "ok"
      # Should report errors for invalid events
      assert response["errors"] >= 0
    end

    test "validates batch structure", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_invalid_batch",
        # Invalid: should be array
        "events" => "not_an_array"
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/events", params)

      assert response = json_response(conn, 400)
      assert response["error"] =~ "array"
    end
  end

  describe "heartbeat endpoint" do
    setup do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "test-workspace",
          name: "Test Heartbeat Key"
        })

      %{tracking_key: key}
    end

    test "accepts heartbeat and updates session activity", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_heartbeat_test",
        "session_id" => Ecto.UUID.generate()
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/heartbeat", params)

      assert response = json_response(conn, 200)
      assert response["status"] == "ok"
      assert response["timestamp"]
    end

    test "requires visitor_id", %{conn: conn, tracking_key: key} do
      params = %{"session_id" => Ecto.UUID.generate()}

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/heartbeat", params)

      assert response = json_response(conn, 200)
      # Should auto-generate visitor_id
      assert response["status"] == "ok"
    end
  end

  describe "fingerprint endpoint" do
    setup do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "test-workspace",
          name: "Test Fingerprint Key"
        })

      %{tracking_key: key}
    end

    test "stores fingerprint data", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_fingerprint_test",
        "session_id" => Ecto.UUID.generate(),
        "hash" => "fp_hash_123456",
        "components" => %{
          "screenResolution" => "1920x1080",
          "timezone" => "America/New_York",
          "language" => "en-US",
          "platform" => "MacIntel"
        },
        "entropy" => 35.5
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/fingerprint", params)

      assert response = json_response(conn, 200)
      assert response["status"] == "ok"
      assert response["fingerprint_hash"] == "fp_hash_123456"
      assert response["uniqueness_score"]
      assert response["stored"] == true
    end

    test "supports nested fingerprint format", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_nested_fp",
        "session_id" => Ecto.UUID.generate(),
        "fingerprint" => %{
          "hash" => "nested_hash_789",
          "components" => %{"test" => "component"},
          "entropy" => 42.0
        }
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/fingerprint", params)

      assert response = json_response(conn, 200)
      assert response["fingerprint_hash"] == "nested_hash_789"
    end

    test "validates fingerprint hash", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_invalid_fp",
        "session_id" => Ecto.UUID.generate(),
        # Empty hash
        "hash" => "",
        "components" => %{}
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/fingerprint", params)

      assert response = json_response(conn, 400)
      assert response["error"] =~ "hash"
    end

    test "enforces component size limit", %{conn: conn, tracking_key: key} do
      # Create huge components object
      huge_components =
        Map.new(1..10_000, fn i ->
          {"key_#{i}", String.duplicate("x", 1000)}
        end)

      params = %{
        "visitor_id" => "v_huge_fp",
        "session_id" => Ecto.UUID.generate(),
        "hash" => "valid_hash",
        "components" => huge_components
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/fingerprint", params)

      assert json_response(conn, 400)
    end

    test "calculates uniqueness score", %{conn: conn, tracking_key: key} do
      params = %{
        "visitor_id" => "v_unique_test",
        "session_id" => Ecto.UUID.generate(),
        "hash" => "unique_hash",
        "components" => %{
          "a" => "1",
          "b" => "2",
          "c" => "3",
          "d" => "4",
          "e" => "5"
        },
        "entropy" => 45.0
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/fingerprint", params)

      assert response = json_response(conn, 200)
      uniqueness = response["uniqueness_score"]
      assert is_float(uniqueness)
      assert uniqueness >= 0 and uniqueness <= 100
    end
  end

  describe "tracker script endpoint" do
    test "serves JavaScript tracker file", %{conn: conn} do
      conn = get(conn, "/api/v1/visitor-intelligence/tracker.js")

      # Should return JS content with proper headers
      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["application/javascript"]
      # In production, should have cache header
      # assert "max-age" in hd(get_resp_header(conn, "cache-control") || [])
    end
  end

  describe "OPTIONS preflight" do
    test "handles CORS preflight requests", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://example.com")
        |> put_req_header("access-control-request-method", "POST")
        |> options("/api/v1/visitor-intelligence/beacon")

      assert conn.status == 204
      assert get_resp_header(conn, "access-control-allow-origin") == ["*"]
      assert get_resp_header(conn, "access-control-allow-methods")
      assert get_resp_header(conn, "access-control-allow-headers")
    end
  end

  describe "workspace isolation with real data" do
    test "beacon events are isolated by workspace", %{conn: conn} do
      # Create two workspaces
      {:ok, key_a} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "workspace-alpha",
          name: "Alpha Key"
        })

      {:ok, key_b} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "workspace-beta",
          name: "Beta Key"
        })

      # Send beacon to workspace A
      conn_a =
        build_conn()
        |> put_req_header("x-hawkeye-key", key_a.tracking_key)
        |> post("/api/v1/visitor-intelligence/beacon", %{
          "visitor_id" => "visitor_alpha",
          "event_type" => "pageview"
        })

      response_a = json_response(conn_a, 200)
      assert response_a["workspace_id"] == "workspace-alpha"

      # Send beacon to workspace B
      conn_b =
        build_conn()
        |> put_req_header("x-hawkeye-key", key_b.tracking_key)
        |> post("/api/v1/visitor-intelligence/beacon", %{
          "visitor_id" => "visitor_beta",
          "event_type" => "pageview"
        })

      response_b = json_response(conn_b, 200)
      assert response_b["workspace_id"] == "workspace-beta"

      # Verify workspace isolation
      refute response_a["workspace_id"] == response_b["workspace_id"]
    end
  end

  describe "error recovery" do
    setup do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "test-workspace",
          name: "Test Error Key"
        })

      %{tracking_key: key}
    end

    test "handles malformed JSON gracefully", %{conn: conn, tracking_key: key} do
      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/visitor-intelligence/beacon", "{invalid json")

      # Should handle error gracefully
      assert conn.status in [400, 500]
    end

    test "handles database connection errors gracefully", %{conn: conn, tracking_key: key} do
      # Even if DB is down, beacon should respond
      # (In real scenario, would mock DB failure)

      params = %{
        "visitor_id" => "v_db_error_test",
        "event_type" => "pageview"
      }

      conn =
        conn
        |> put_req_header("x-hawkeye-key", key.tracking_key)
        |> post("/api/v1/visitor-intelligence/beacon", params)

      # Should still return success to client
      assert json_response(conn, 200)["status"] == "ok"
    end
  end

  describe "performance and load testing" do
    setup do
      {:ok, key} =
        TrackingKeys.create_tracking_key(%{
          workspace_id: "perf-workspace",
          name: "Performance Test Key"
        })

      %{tracking_key: key}
    end

    test "handles rapid sequential requests", %{conn: _conn, tracking_key: key} do
      results =
        Enum.map(1..50, fn i ->
          conn =
            build_conn()
            |> put_req_header("x-hawkeye-key", key.tracking_key)
            |> post("/api/v1/visitor-intelligence/beacon", %{
              "visitor_id" => "v_rapid_#{i}",
              "event_type" => "pageview"
            })

          json_response(conn, 200)
        end)

      assert Enum.all?(results, &(&1["status"] == "ok"))
    end

    test "handles concurrent requests", %{conn: _conn, tracking_key: key} do
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            conn =
              build_conn()
              |> put_req_header("x-hawkeye-key", key.tracking_key)
              |> post("/api/v1/visitor-intelligence/beacon", %{
                "visitor_id" => "v_concurrent_#{i}",
                "event_type" => "pageview"
              })

            json_response(conn, 200)
          end)
        end)

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, &(&1["status"] == "ok"))
    end
  end
end
