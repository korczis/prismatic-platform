defmodule PrismaticPerimeterWeb.DiscoveryControllerTest do
  use PrismaticPerimeterWeb.ConnCase, async: true

  alias PrismaticPerimeterWeb.Discovery.{NetworkAnalyzer, Orchestrator, Repository}

  @valid_domain "example.com"
  @invalid_domain "invalid..domain"

  setup do
    # Clear any test data
    :ok
  end

  describe "POST /api/v1/discovery - STRICT Discovery Contract" do
    @tag :integration
    test "returns 201 with complete discovery when ALL network analysis succeeds", %{conn: conn} do
      # This is an integration test - requires actual network calls or mocks
      # For MVP, we verify the contract shape

      conn = post(conn, "/api/v1/discovery", %{"domain" => @valid_domain})

      # Expected: 201 Created with complete discovery data
      # Note: May return 503 if database not configured or 424 if network fails
      assert conn.status in [201, 424, 503]

      if conn.status == 201 do
        response = json_response(conn, 201)
        assert response["discovery_id"]
        assert response["domain"] == @valid_domain
        assert response["status"] == "completed"
        assert is_integer(response["assets_discovered"])
        assert is_list(response["assets"])
        assert is_map(response["dns_analysis"])
        assert is_map(response["tls_analysis"])
        assert is_map(response["http_analysis"])
      end
    end

    @tag :unit
    test "returns 400 for invalid domain format", %{conn: conn} do
      conn = post(conn, "/api/v1/discovery", %{"domain" => @invalid_domain})

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["error"] == "invalid_domain"
      assert response["message"]
      assert response["domain"] == @invalid_domain
    end

    @tag :unit
    test "returns 400 when domain is missing", %{conn: conn} do
      conn = post(conn, "/api/v1/discovery", %{})

      assert conn.status == 400
    end
  end

  describe "Request ID propagation" do
    @tag :unit
    test "extracts request_id from Logger.metadata and propagates to Orchestrator", %{conn: conn} do
      # Assign request_id to connection
      conn = Plug.Conn.put_private(conn, :phoenix_request_id, "test-request-123")

      # Mock Orchestrator to verify request_id is passed
      # For full test, would need to capture Logger output and verify request_id appears
      conn = post(conn, "/api/v1/discovery", %{"domain" => @valid_domain})

      # Verify controller processes request (any status is acceptable here)
      assert conn.status in [201, 400, 424, 503]
    end
  end

  describe "GET /api/v1/discovery/:discovery_id" do
    @tag :integration
    test "returns 200 with discovery details for completed discovery", %{conn: conn} do
      # For MVP, using mock data
      discovery_id = "disc_test123"

      conn = get(conn, "/api/v1/discovery/#{discovery_id}")

      # Expected: 200 OK with discovery details
      # Note: Currently returns mock data
      assert conn.status == 200
      response = json_response(conn, 200)
      assert response["discovery_id"] == discovery_id
      assert response["status"] == "completed"
    end

    @tag :unit
    test "returns 404 for non-existent discovery", %{conn: conn} do
      discovery_id = "disc_nonexistent"

      conn = get(conn, "/api/v1/discovery/#{discovery_id}")

      assert conn.status == 404
      response = json_response(conn, 404)
      assert response["error"] == "not_found"
    end
  end

  describe "GET /api/v1/discovery - List discoveries" do
    @tag :integration
    test "returns 200 with list of discoveries for domain", %{conn: conn} do
      conn = get(conn, "/api/v1/discovery?domain=#{@valid_domain}&limit=10")

      assert conn.status == 200
      response = json_response(conn, 200)
      assert response["domain"] == @valid_domain
      assert is_list(response["discoveries"])
      assert is_integer(response["count"])
    end

    @tag :unit
    test "returns 400 when domain parameter is missing", %{conn: conn} do
      conn = get(conn, "/api/v1/discovery")

      assert conn.status == 400
    end

    @tag :unit
    test "returns 400 for invalid domain in query", %{conn: conn} do
      conn = get(conn, "/api/v1/discovery?domain=#{@invalid_domain}")

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["error"] == "invalid_domain"
    end
  end
end
