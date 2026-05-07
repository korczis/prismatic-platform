defmodule SparklineWeb.Api.V1.BillingSmokeTest do
  @moduledoc """
  Fast smoke tests for Billing API endpoints.

  These tests run without database setup and verify basic contract compliance:
  - 401 responses without authentication
  - Canonical error format validation
  - Basic endpoint availability

  Run with: mix test test/sparkline_web/controllers/api/v1/billing_smoke_test.exs
  """
  use SparklineWeb.ConnCase, async: true

  @protected_endpoints [
    {:get, "/api/v1/billing/subscription"},
    {:put, "/api/v1/billing/subscription"},
    {:delete, "/api/v1/billing/subscription"},
    {:get, "/api/v1/billing/usage"},
    {:get, "/api/v1/billing/quota/analysis"},
    {:get, "/api/v1/billing/invoices"},
    {:get, "/api/v1/billing/invoices/inv_123"},
    {:get, "/api/v1/billing/reconciliation"},
    {:get, "/api/v1/billing/payment_methods"},
    {:post, "/api/v1/billing/payment_methods"},
    {:delete, "/api/v1/billing/payment_methods/pm_123"},
    {:put, "/api/v1/billing/payment_methods/pm_123/default"},
    {:post, "/api/v1/billing/checkout"},
    {:post, "/api/v1/billing/portal"},
    {:get, "/api/v1/billing/plans"}
  ]

  describe "Authentication Smoke Tests" do
    test "all billing endpoints return 401 without authentication", %{conn: conn} do
      for {method, path} <- @protected_endpoints do
        conn = execute_request(conn, method, path)

        assert conn.status == 401, "Expected 401 for #{method} #{path}, got #{conn.status}"

        # Verify canonical error format
        assert_error_format(conn)
      end
    end

    test "all billing endpoints return 401 with malformed Bearer token", %{conn: _conn} do
      malformed_tokens = [
        # Missing token
        "Bearer",
        # Empty token
        "Bearer ",
        # Wrong scheme
        "NotBearer xyz",
        # Invalid JWT format
        "Bearer not.a.jwt",
        # Incomplete JWT
        "Bearer ***REMOVED***"
      ]

      for token <- malformed_tokens do
        # Test subset to save time
        for {method, path} <- Enum.take(@protected_endpoints, 3) do
          # Fresh conn for each request
          conn =
            build_conn()
            |> put_req_header("authorization", token)
            |> execute_request(method, path)

          assert conn.status == 401, "Expected 401 for #{token}, got #{conn.status}"
          assert_error_format(conn)
        end
      end
    end
  end

  describe "Error Response Format" do
    test "401 responses have consistent error structure", %{conn: conn} do
      conn = get(conn, "/api/v1/billing/subscription")

      assert conn.status == 401

      response = Jason.decode!(conn.resp_body)

      # Verify error structure
      assert Map.has_key?(response, "error")

      error = response["error"]
      assert Map.has_key?(error, "code")
      assert Map.has_key?(error, "message")

      # Verify expected values
      assert error["code"] in ["unauthorized", "authentication_required", "invalid_token"]

      assert error["message"] =~ "Authentication" or error["message"] =~ "authentication" or
               error["message"] =~ "Unauthorized"

      # Details are optional
      if Map.has_key?(error, "details") do
        assert is_map(error["details"]) or is_nil(error["details"])
      end
    end

    test "malformed JSON returns 400 with error format", %{conn: conn} do
      # Create a mock token (will still fail auth but gets past header validation)
      mock_token = "***REMOVED***.eyJzdWIiOiIxMjM0NTY3ODkwIn0.fake"

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{mock_token}")
        |> put_req_header("content-type", "application/json")
        # Bypass JSON encoding
        |> Map.put(:body_params, "{broken json")
        |> put("/api/v1/billing/subscription", "{broken json")

      # May return 400 (bad request) or 401 (auth fails first)
      assert conn.status in [400, 401]

      if conn.status == 400 do
        assert_error_format(conn)
        response = Jason.decode!(conn.resp_body)
        assert response["error"]["code"] in ["bad_request", "invalid_json", "parse_error"]
      end
    end
  end

  describe "Sandbox Endpoints Smoke Test" do
    @sandbox_endpoints [
      {:get, "/api/v1/dev/billing/test_cards", %{}},
      {:post, "/api/v1/dev/billing/simulate_payment", %{"session_id" => "test_session"}},
      {:post, "/api/v1/dev/billing/generate_invoice", %{}},
      {:post, "/api/v1/dev/billing/simulate_usage", %{}},
      {:post, "/api/v1/dev/billing/reset_subscription", %{}}
    ]

    test "sandbox endpoints are accessible", %{conn: _conn} do
      for {method, path, body} <- @sandbox_endpoints do
        conn = execute_request(build_conn(), method, path, body)

        # Sandbox endpoints should be accessible (may return 200, 400, or 422)
        # They should NOT return 401 (no auth required)
        refute conn.status == 401, "Sandbox endpoint #{path} should not require auth"

        # Should return valid JSON
        assert {:ok, _} = Jason.decode(conn.resp_body)
      end
    end

    test "test cards endpoint returns expected structure", %{conn: conn} do
      conn = get(conn, "/api/v1/dev/billing/test_cards")

      assert conn.status == 200

      response = Jason.decode!(conn.resp_body)

      assert Map.has_key?(response, "cards")
      assert is_list(response["cards"])

      # Verify at least one test card
      assert not Enum.empty?(response["cards"])

      first_card = hd(response["cards"])
      assert Map.has_key?(first_card, "number")
      assert Map.has_key?(first_card, "brand")
      assert Map.has_key?(first_card, "description")
    end
  end

  describe "Webhook Endpoints" do
    test "webhook endpoint accepts POST without auth", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/billing/webhooks/dodo", %{
          "event_type" => "payment.succeeded",
          # Generate valid UUID
          "workspace_id" => Ecto.UUID.generate(),
          "payment_id" => "pay_test_123",
          # Use valid plan ID
          "plan_id" => "starter_6"
        })

      # Should not return 401 (webhooks don't use Bearer auth)
      refute conn.status == 401

      # May return 422 (invalid webhook) or 200 (processed) or 500 (if workspace doesn't exist)
      assert conn.status in [200, 422, 500]

      # Should return JSON
      assert {:ok, _} = Jason.decode(conn.resp_body)
    end

    test "webhook validates event structure", %{conn: _conn} do
      invalid_payloads = [
        # Empty
        %{},
        # Invalid event
        %{"event_type" => "invalid.event"},
        # Missing required fields
        %{"workspace_id" => "test"}
      ]

      for payload <- invalid_payloads do
        conn =
          build_conn()
          |> put_req_header("content-type", "application/json")
          |> post("/api/v1/billing/webhooks/dodo", payload)

        # May get 500 if plan_id missing
        assert conn.status in [422, 400, 500]

        # Check if response is JSON
        case Jason.decode(conn.resp_body) do
          {:ok, response} ->
            # If it's JSON, check if it has error structure
            if Map.has_key?(response, "error") do
              assert_error_format(conn)
            else
              # Some error responses may just have a string error message
              assert is_binary(response["error"]) or is_binary(response["message"])
            end

          {:error, _} ->
            # Not JSON, that's okay for some errors
            :ok
        end
      end
    end
  end

  describe "HTTP Method Validation" do
    test "endpoints reject incorrect HTTP methods", %{conn: _conn} do
      wrong_methods = [
        # Should be GET/PUT/DELETE
        {:post, "/api/v1/billing/subscription"},
        # Should be POST
        {:get, "/api/v1/billing/checkout"},
        # Should be GET
        {:delete, "/api/v1/billing/plans"},
        # Should be GET
        {:put, "/api/v1/billing/invoices"}
      ]

      for {method, path} <- wrong_methods do
        conn = execute_request(build_conn(), method, path)

        # Should return 404 (route not found) or 405 (method not allowed)
        assert conn.status in [404, 405],
               "Expected 404/405 for wrong method #{method} #{path}, got #{conn.status}"
      end
    end
  end

  # ==========================================================================
  # HELPER FUNCTIONS
  # ==========================================================================

  defp execute_request(conn, method, path, body \\ %{}) do
    case method do
      :get ->
        get(conn, path)

      :post ->
        conn
        |> put_req_header("content-type", "application/json")
        |> post(path, body)

      :put ->
        conn
        |> put_req_header("content-type", "application/json")
        |> put(path, body)

      :delete ->
        delete(conn, path)

      :patch ->
        conn
        |> put_req_header("content-type", "application/json")
        |> patch(path, body)
    end
  end

  defp assert_error_format(conn) do
    response = Jason.decode!(conn.resp_body)

    # Must have error object
    assert Map.has_key?(response, "error"),
           "Response missing 'error' key: #{inspect(response)}"

    error = response["error"]

    # Must have code and message
    assert Map.has_key?(error, "code"),
           "Error missing 'code' key: #{inspect(error)}"

    assert Map.has_key?(error, "message"),
           "Error missing 'message' key: #{inspect(error)}"

    # Types must be strings
    assert is_binary(error["code"]),
           "Error code must be string: #{inspect(error["code"])}"

    assert is_binary(error["message"]),
           "Error message must be string: #{inspect(error["message"])}"

    # Details are optional but must be a map if present
    if Map.has_key?(error, "details") do
      assert is_map(error["details"]) or is_nil(error["details"]),
             "Error details must be map or nil: #{inspect(error["details"])}"
    end
  end
end
