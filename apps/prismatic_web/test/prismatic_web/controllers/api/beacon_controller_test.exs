defmodule PrismaticWeb.Api.BeaconControllerTest do
  @moduledoc """
  Comprehensive unit tests for BeaconController.
  Tests event ingestion endpoint, validation, and error handling.
  """

  use PrismaticWeb.ConnCase, async: true

  import Mox
  import Phoenix.ConnTest

  alias PrismaticVisitorIntelligence.Pipeline.Broadway

  setup :verify_on_exit!

  describe "POST /api/beacon/track" do
    test "successfully ingests valid event data", %{conn: conn} do
      event_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_123",
        "event_type" => "page_view",
        "page_url" => "/products/feature",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
        "metadata" => %{
          "referrer" => "https://google.com",
          "user_agent" => "Mozilla/5.0",
          "viewport" => %{"width" => 1920, "height" => 1080}
        }
      }

      expect(BroadwayMock, :process_event, fn event ->
        assert event["session_id"] == event_data["session_id"]
        assert event["event_type"] == "page_view"
        {:ok, :processed}
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/track", event_data)

      assert response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["event_id"]
    end

    test "accepts batch events", %{conn: conn} do
      session_id = Ecto.UUID.generate()

      events =
        for i <- 1..5 do
          %{
            "session_id" => session_id,
            "visitor_id" => "visitor_batch",
            "event_type" => "click",
            "page_url" => "/page-#{i}",
            "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
            "element" => "button-#{i}"
          }
        end

      expect(BroadwayMock, :process_batch, fn batch ->
        assert length(batch) == 5
        {:ok, :batch_processed}
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/batch", %{"events" => events})

      assert response = json_response(conn, 200)
      assert response["status"] == "success"
      assert response["processed_count"] == 5
    end

    test "validates required fields", %{conn: conn} do
      invalid_event = %{
        "event_type" => "page_view"
        # Missing session_id and visitor_id
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/track", invalid_event)

      assert response = json_response(conn, 422)
      assert response["error"] == "validation_error"
      assert "session_id" in Map.keys(response["errors"])
      assert "visitor_id" in Map.keys(response["errors"])
    end

    test "validates event_type values", %{conn: conn} do
      event_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_123",
        "event_type" => "invalid_type",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/track", event_data)

      assert response = json_response(conn, 422)
      assert response["errors"]["event_type"]
      assert response["errors"]["event_type"] =~ "invalid" || response["errors"]["event_type"] =~ "not allowed"
    end

    test "handles CORS preflight requests", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://example.com")
        |> put_req_header("access-control-request-method", "POST")
        |> options("/api/beacon/track")

      assert conn.status == 200
      assert get_resp_header(conn, "access-control-allow-origin") == ["*"]
      assert "POST" in String.split(hd(get_resp_header(conn, "access-control-allow-methods")), ", ")
    end

    test "respects rate limiting", %{conn: conn} do
      visitor_id = "rate_limited_visitor"

      # Send multiple requests rapidly
      for _ <- 1..10 do
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/track", %{
          "session_id" => Ecto.UUID.generate(),
          "visitor_id" => visitor_id,
          "event_type" => "click",
          "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
        })
      end

      # 11th request should be rate limited
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/track", %{
          "session_id" => Ecto.UUID.generate(),
          "visitor_id" => visitor_id,
          "event_type" => "click",
          "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
        })

      assert response = json_response(conn, 429)
      assert response["error"] == "rate_limit_exceeded"
      assert response["retry_after"]
    end

    test "handles malformed JSON", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/track", "not valid json {")

      assert response = json_response(conn, 400)
      assert response["error"] == "invalid_json"
    end

    test "accepts events via GET with query params", %{conn: conn} do
      params = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_get",
        "event_type" => "page_view",
        "page_url" => "/test",
        "timestamp" => DateTime.to_unix(DateTime.utc_now())
      }

      expect(BroadwayMock, :process_event, fn _event ->
        {:ok, :processed}
      end)

      conn = get(conn, "/api/beacon/pixel.gif", params)

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["image/gif"]

      # Should return 1x1 transparent GIF
      assert byte_size(conn.resp_body) > 0
    end

    test "sanitizes potentially dangerous input", %{conn: conn} do
      event_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor<script>alert('xss')</script>",
        "event_type" => "page_view",
        "page_url" => "javascript:alert('xss')",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
        "metadata" => %{
          "custom" => "<img src=x onerror=alert('xss')>"
        }
      }

      expect(BroadwayMock, :process_event, fn event ->
        # Verify sanitization
        refute event["visitor_id"] =~ "<script>"
        refute event["page_url"] =~ "javascript:"
        refute event["metadata"]["custom"] =~ "onerror"
        {:ok, :processed}
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/track", event_data)

      assert json_response(conn, 200)
    end
  end

  describe "POST /api/beacon/identify" do
    test "processes visitor identification", %{conn: conn} do
      identify_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_123",
        "traits" => %{
          "email" => "user@example.com",
          "name" => "Test User",
          "company" => "Test Corp"
        }
      }

      expect(BroadwayMock, :process_identification, fn data ->
        assert data["traits"]["email"] == "user@example.com"
        {:ok, :identified}
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/identify", identify_data)

      assert response = json_response(conn, 200)
      assert response["status"] == "identified"
    end

    test "validates email format in identification", %{conn: conn} do
      identify_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_123",
        "traits" => %{
          "email" => "not-an-email"
        }
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/identify", identify_data)

      assert response = json_response(conn, 422)
      assert response["errors"]["traits"]["email"]
    end
  end

  describe "performance and reliability" do
    test "handles high-volume burst traffic", %{conn: conn} do
      events =
        for i <- 1..100 do
          %{
            "session_id" => Ecto.UUID.generate(),
            "visitor_id" => "visitor_#{i}",
            "event_type" => "page_view",
            "page_url" => "/page-#{i}",
            "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
          }
        end

      expect(BroadwayMock, :process_batch, fn batch ->
        assert length(batch) == 100
        {:ok, :batch_processed}
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/batch", %{"events" => events})

      assert response = json_response(conn, 200)
      assert response["processed_count"] == 100
    end

    test "implements exponential backoff on failures", %{conn: conn} do
      event_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "retry_visitor",
        "event_type" => "page_view",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
      }

      attempt = :counters.new(1, [])

      expect(BroadwayMock, :process_event, 3, fn _event ->
        count = :counters.add(attempt, 1, 1)

        if count < 3 do
          {:error, "Temporary failure"}
        else
          {:ok, :processed}
        end
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-retry-enabled", "true")
        |> post("/api/beacon/track", event_data)

      assert json_response(conn, 200)
    end

    test "gracefully degrades under load", %{conn: conn} do
      # Simulate system under load
      expect(BroadwayMock, :check_system_load, fn ->
        # 95% capacity
        {:high_load, 0.95}
      end)

      event_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_load",
        "event_type" => "page_view",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/track", event_data)

      # Should accept but potentially with degraded processing
      # Accepted
      assert response = json_response(conn, 202)
      assert response["status"] == "queued"
      assert response["degraded_mode"] == true
    end
  end

  describe "authentication and authorization" do
    test "validates API key when required", %{conn: conn} do
      event_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_auth",
        "event_type" => "page_view",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
      }

      # Without API key
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        # v2 requires auth
        |> post("/api/v2/beacon/track", event_data)

      assert json_response(conn, 401)["error"] == "unauthorized"

      # With valid API key
      expect(AuthMock, :validate_api_key, fn "***REMOVED***" ->
        {:ok, %{account_id: "acc_123"}}
      end)

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-api-key", "***REMOVED***")
        |> post("/api/v2/beacon/track", event_data)

      assert json_response(conn, 200)["status"] == "success"
    end

    test "enforces account-level quotas", %{conn: conn} do
      expect(AuthMock, :validate_api_key, fn "quota-exceeded-key" ->
        {:ok, %{account_id: "acc_over_quota"}}
      end)

      expect(QuotaMock, :check_quota, fn "acc_over_quota" ->
        {:error, :quota_exceeded,
         %{
           limit: 10_000,
           used: 10_500,
           reset_at: DateTime.add(DateTime.utc_now(), 3600, :second)
         }}
      end)

      event_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_quota",
        "event_type" => "page_view",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-api-key", "quota-exceeded-key")
        |> post("/api/v2/beacon/track", event_data)

      assert response = json_response(conn, 429)
      assert response["error"] == "quota_exceeded"
      assert response["quota"]["limit"] == 10_000
      assert response["quota"]["used"] == 10_500
    end
  end
end
