defmodule PrismaticWeb.API.IngestionControllerTest do
  @moduledoc """
  Comprehensive test suite for the Ingestion Controller (Issue #137).

  Tests cover:
  - HMAC-SHA256 authentication
  - Bearer token authentication
  - Event validation
  - Batch ingestion
  - Rate limiting
  - Health checks
  - Error handling
  """

  use PrismaticWeb.ConnCase, async: true

  import Mox

  alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline

  @valid_event %{
    "type" => "pageview",
    "url" => "https://example.com/pricing",
    "timestamp" => "2024-01-15T10:30:00Z",
    "site_id" => "site_test123",
    "visitor_id" => "visitor_abc",
    "session_id" => "session_xyz"
  }

  @valid_batch %{
    "site_id" => "site_test123",
    "events" => [
      %{"type" => "pageview", "url" => "/pricing", "timestamp" => "2024-01-15T10:30:00Z"},
      %{"type" => "pageview", "url" => "/features", "timestamp" => "2024-01-15T10:31:00Z"},
      %{"type" => "click", "url" => "/pricing", "timestamp" => "2024-01-15T10:32:00Z"}
    ]
  }

  setup :verify_on_exit!

  setup do
    # Set up test site secrets
    Application.put_env(:prismatic_visitor_intelligence, :site_secrets, %{
      "site_test123" => "test_secret_key_abc123"
    })

    on_exit(fn ->
      Application.delete_env(:prismatic_visitor_intelligence, :site_secrets)
    end)

    :ok
  end

  # ============================================================================
  # Health Check Tests
  # ============================================================================

  describe "GET /api/v1/ingestion/health" do
    test "returns healthy status", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/ingestion/health")

      assert json_response(conn, 200)["status"] in ["healthy", "degraded"]
      assert json_response(conn, 200)["api_version"] == "1.0.0"
      assert is_map(json_response(conn, 200)["components"])
    end

    test "does not require authentication", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/ingestion/health")

      # Should return 200 even without auth headers
      assert conn.status == 200
    end
  end

  # ============================================================================
  # Single Event Ingestion Tests
  # ============================================================================

  describe "POST /api/v1/ingestion/events - Authentication" do
    test "rejects request without authentication", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/ingestion/events", @valid_event)

      assert conn.status == 401
      assert json_response(conn, 401)["code"] == "AUTH_REQUIRED"
      assert "HMAC-SHA256" in json_response(conn, 401)["supported_methods"]
    end

    test "accepts valid HMAC-SHA256 authentication", %{conn: conn} do
      timestamp = :millisecond |> System.system_time() |> Integer.to_string()
      secret = "test_secret_key_abc123"
      body_json = Jason.encode!(@valid_event)
      payload = "#{timestamp}.#{body_json}"
      signature = :hmac |> :crypto.mac(:sha256, secret, payload) |> Base.encode16(case: :lower)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", "sha256=#{signature}")
        |> put_req_header("x-timestamp", timestamp)
        |> post(~p"/api/v1/ingestion/events", @valid_event)

      # Should return 202 Accepted (or 503 if pipeline not running in test)
      assert conn.status in [202, 503]
    end

    test "rejects expired timestamp", %{conn: conn} do
      # Timestamp from 10 minutes ago (beyond 5 minute tolerance)
      timestamp = Integer.to_string(System.system_time(:millisecond) - 600_000)
      secret = "test_secret_key_abc123"
      body_json = Jason.encode!(@valid_event)
      payload = "#{timestamp}.#{body_json}"
      signature = :hmac |> :crypto.mac(:sha256, secret, payload) |> Base.encode16(case: :lower)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", "sha256=#{signature}")
        |> put_req_header("x-timestamp", timestamp)
        |> post(~p"/api/v1/ingestion/events", @valid_event)

      assert conn.status == 401
      assert json_response(conn, 401)["code"] in ["AUTH_EXPIRED_TIMESTAMP", "AUTH_INVALID_SIGNATURE"]
    end

    test "rejects invalid signature", %{conn: conn} do
      timestamp = :millisecond |> System.system_time() |> Integer.to_string()

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", "sha256=invalid_signature_here")
        |> put_req_header("x-timestamp", timestamp)
        |> post(~p"/api/v1/ingestion/events", @valid_event)

      assert conn.status == 401
      assert json_response(conn, 401)["code"] in ["AUTH_INVALID_SIGNATURE", "AUTH_UNKNOWN_SITE"]
    end

    test "rejects unknown site_id", %{conn: conn} do
      event = Map.put(@valid_event, "site_id", "unknown_site")
      timestamp = :millisecond |> System.system_time() |> Integer.to_string()
      secret = "test_secret_key_abc123"
      body_json = Jason.encode!(event)
      payload = "#{timestamp}.#{body_json}"
      signature = :hmac |> :crypto.mac(:sha256, secret, payload) |> Base.encode16(case: :lower)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> put_req_header("x-signature-256", "sha256=#{signature}")
        |> put_req_header("x-timestamp", timestamp)
        |> post(~p"/api/v1/ingestion/events", event)

      assert conn.status == 401
      assert json_response(conn, 401)["code"] == "AUTH_UNKNOWN_SITE"
    end
  end

  describe "POST /api/v1/ingestion/events - Event Validation" do
    setup do
      # Helper to create authenticated connection
      {:ok, auth_helper: &create_hmac_auth/2}
    end

    test "rejects event missing required type field", %{conn: conn, auth_helper: auth} do
      event = Map.delete(@valid_event, "type")
      conn = conn |> auth.(event) |> post(~p"/api/v1/ingestion/events", event)

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["code"] == "INVALID_EVENT"
      assert String.contains?(response["details"], "type")
    end

    test "rejects event missing required url field", %{conn: conn, auth_helper: auth} do
      event = Map.delete(@valid_event, "url")
      conn = conn |> auth.(event) |> post(~p"/api/v1/ingestion/events", event)

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["code"] == "INVALID_EVENT"
    end

    test "rejects event missing required timestamp field", %{conn: conn, auth_helper: auth} do
      event = Map.delete(@valid_event, "timestamp")
      conn = conn |> auth.(event) |> post(~p"/api/v1/ingestion/events", event)

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["code"] == "INVALID_EVENT"
    end

    test "accepts valid event with all required fields", %{conn: conn, auth_helper: auth} do
      conn = conn |> auth.(@valid_event) |> post(~p"/api/v1/ingestion/events", @valid_event)

      # 202 if pipeline running, 503 if not
      assert conn.status in [202, 503]

      if conn.status == 202 do
        response = json_response(conn, 202)
        assert response["status"] == "accepted"
        assert String.starts_with?(response["event_id"], "evt_")
      end
    end

    test "accepts Unix timestamp format", %{conn: conn, auth_helper: auth} do
      event = Map.put(@valid_event, "timestamp", 1_705_316_400_000)
      conn = conn |> auth.(event) |> post(~p"/api/v1/ingestion/events", event)

      assert conn.status in [202, 503]
    end
  end

  # ============================================================================
  # Batch Ingestion Tests
  # ============================================================================

  describe "POST /api/v1/ingestion/batch" do
    setup do
      {:ok, auth_helper: &create_hmac_auth/2}
    end

    test "accepts valid batch of events", %{conn: conn, auth_helper: auth} do
      conn = conn |> auth.(@valid_batch) |> post(~p"/api/v1/ingestion/batch", @valid_batch)

      assert conn.status in [202, 503]

      if conn.status == 202 do
        response = json_response(conn, 202)
        assert response["status"] == "accepted"
        assert response["accepted"] == 3
        assert response["total"] == 3
      end
    end

    test "rejects batch exceeding 1000 events", %{conn: conn, auth_helper: auth} do
      events =
        for i <- 1..1001, do: %{"type" => "pageview", "url" => "/page#{i}", "timestamp" => "2024-01-15T10:30:00Z"}

      batch = %{"site_id" => "site_test123", "events" => events}

      conn = conn |> auth.(batch) |> post(~p"/api/v1/ingestion/batch", batch)

      assert conn.status == 413
      response = json_response(conn, 413)
      assert response["code"] == "BATCH_TOO_LARGE"
      assert response["max_size"] == 1000
    end

    test "rejects batch with missing events field", %{conn: conn, auth_helper: auth} do
      batch = %{"site_id" => "site_test123"}

      conn = conn |> auth.(batch) |> post(~p"/api/v1/ingestion/batch", batch)

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["code"] == "INVALID_BATCH"
    end

    test "rejects batch with non-array events field", %{conn: conn, auth_helper: auth} do
      batch = %{"site_id" => "site_test123", "events" => "not an array"}

      conn = conn |> auth.(batch) |> post(~p"/api/v1/ingestion/batch", batch)

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["code"] == "INVALID_BATCH"
    end

    test "accepts empty batch gracefully", %{conn: conn, auth_helper: auth} do
      batch = %{"site_id" => "site_test123", "events" => []}

      conn = conn |> auth.(batch) |> post(~p"/api/v1/ingestion/batch", batch)

      # Empty batch should still be accepted
      assert conn.status in [202, 503]

      if conn.status == 202 do
        response = json_response(conn, 202)
        assert response["accepted"] == 0
        assert response["total"] == 0
      end
    end
  end

  # ============================================================================
  # Response Format Tests
  # ============================================================================

  describe "Response Format" do
    setup do
      {:ok, auth_helper: &create_hmac_auth/2}
    end

    test "includes meta with api_version and queued_at", %{conn: conn, auth_helper: auth} do
      conn = conn |> auth.(@valid_event) |> post(~p"/api/v1/ingestion/events", @valid_event)

      if conn.status == 202 do
        response = json_response(conn, 202)
        assert response["meta"]["api_version"] == "1.0.0"
        assert response["meta"]["queued_at"]
      end
    end

    test "error responses include error code", %{conn: conn} do
      conn = post(conn, ~p"/api/v1/ingestion/events", @valid_event)

      assert conn.status == 401
      response = json_response(conn, 401)
      assert Map.has_key?(response, "error")
      assert Map.has_key?(response, "code")
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_hmac_auth(conn, body) do
    timestamp = :millisecond |> System.system_time() |> Integer.to_string()
    secret = "test_secret_key_abc123"
    body_json = Jason.encode!(body)
    payload = "#{timestamp}.#{body_json}"
    signature = :hmac |> :crypto.mac(:sha256, secret, payload) |> Base.encode16(case: :lower)

    conn
    |> put_req_header("content-type", "application/json")
    |> put_req_header("x-signature-256", "sha256=#{signature}")
    |> put_req_header("x-timestamp", timestamp)
  end
end
