defmodule SparklineWeb.Controllers.HttpStatusValidationTest do
  @moduledoc """
  Comprehensive test suite for validating HTTP status codes across all API endpoints.
  Ensures consistency with HTTP_STATUS_CODE_MATRIX.md specifications.
  """

  use SparklineWeb.ConnCase
  alias Sparkline.Auth.RateLimiter
  alias Sparkline.Billing.LedgerIntegration

  import Sparkline.AuthFixtures
  import Sparkline.WorkspaceFixtures

  describe "Credit-Related Status Codes (402 Payment Required)" do
    setup do
      user = user_fixture()
      workspace = workspace_fixture(user)

      {:ok, _api_key, api_key_value} =
        Sparkline.Auth.create_api_key(workspace.id, %{"name" => "Test API Key"})

      {:ok, workspace: workspace, api_key: %{key: api_key_value, workspace_id: workspace.id}}
    end

    test "returns 402 for insufficient credits on analyze endpoint", %{
      conn: conn,
      api_key: api_key
    } do
      # Ensure workspace has no credits
      LedgerIntegration.consume_all_credits!(api_key.workspace_id)

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test content",
          platform: "linkedin"
        })

      assert response = json_response(conn, 402)
      assert response["error"]["code"] == "insufficient_credits"
      assert response["error"]["message"] =~ "No credits available"
      assert response["error"]["upgrade_url"] == "/billing"
    end

    @tag :skip
    test "returns 402 for payment method required on purchase", %{
      conn: conn,
      workspace: workspace
    } do
      # Ensure no payment method exists
      # This will be implemented when credit purchase endpoint is added

      token = generate_jwt_token(workspace)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> post(~p"/api/v1/billing/credits/purchase", %{
          credits: 100
        })

      assert response = json_response(conn, 402)
      assert response["error"]["code"] == "payment_method_required"
      assert response["error"]["details"]["add_payment_method_url"]
    end
  end

  describe "Validation Error Status Codes (400 Bad Request)" do
    setup do
      user = user_fixture()
      workspace = workspace_fixture(user)

      {:ok, _api_key, api_key_value} =
        Sparkline.Auth.create_api_key(workspace.id, %{"name" => "Test API Key"})

      {:ok, api_key: %{key: api_key_value, workspace_id: workspace.id}}
    end

    test "returns 400 for invalid content", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          # Missing required content field
          platform: "linkedin"
        })

      assert response = json_response(conn, 400)
      assert response["error"]["code"] == "invalid_content"
      assert response["error"]["message"] =~ "Content field is required"
    end

    test "returns 400 for content too long", %{conn: conn, api_key: api_key} do
      # Generate content over 10,000 characters
      long_content = String.duplicate("a", 10_001)

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: long_content,
          platform: "linkedin"
        })

      assert response = json_response(conn, 400)
      assert response["error"]["code"] == "content_too_long"
      assert response["error"]["details"] =~ "10,000 characters or less"
    end

    test "returns 400 for invalid platform", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test content",
          platform: "invalid_platform"
        })

      assert response = json_response(conn, 400)
      assert response["error"]["code"] == "invalid_platform"
      assert response["error"]["message"] =~ "Platform must be one of"
    end

    test "returns 400 for invalid image URL", %{conn: conn, api_key: api_key} do
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test content",
          platform: "instagram",
          image_url: "not-a-valid-url"
        })

      assert response = json_response(conn, 400)
      assert response["error"]["code"] == "invalid_image_url"
      assert response["error"]["message"] =~ "Invalid image URL"
    end

    test "returns 400 for oversized image", %{conn: conn, api_key: api_key} do
      # URL to an image known to be over 10MB
      large_image_url = "https://example.com/large_image.jpg"

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test content",
          platform: "instagram",
          image_url: large_image_url
        })

      assert response = json_response(conn, 400)
      assert response["error"]["code"] == "image_too_large_bytes"
      assert response["error"]["details"] =~ "Maximum image size is 10MB"
    end
  end

  describe "Authentication Status Codes (401 Unauthorized)" do
    test "returns 401 for missing API key", %{conn: conn} do
      conn =
        conn
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test content",
          platform: "linkedin"
        })

      assert response = json_response(conn, 401)
      assert response["error"]["code"] == "unauthorized"
      assert response["error"]["message"] =~ "Authentication required"
    end

    test "returns 401 for invalid API key", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", "invalid_key_format")
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test content",
          platform: "linkedin"
        })

      assert response = json_response(conn, 401)
      assert response["error"]["code"] == "invalid_api_key"
    end

    test "returns 401 for revoked API key", %{conn: conn} do
      user = user_fixture()
      workspace = workspace_fixture(user)

      {:ok, api_key, api_key_value} =
        Sparkline.Auth.create_api_key(workspace.id, %{"name" => "Test API Key"})

      # Revoke the API key
      Sparkline.Auth.revoke_api_key!(api_key.id)
      api_key_struct = %{key: api_key_value}

      conn =
        conn
        |> put_req_header("x-api-key", api_key_struct.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test content",
          platform: "linkedin"
        })

      assert response = json_response(conn, 401)
      assert response["error"]["code"] == "invalid_api_key"
    end

    test "returns 401 for expired JWT token", %{conn: conn} do
      expired_token = generate_expired_jwt_token()

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{expired_token}")
        |> get(~p"/api/v1/billing/subscription")

      assert response = json_response(conn, 401)
      assert response["error"]["code"] == "invalid_token"
      assert response["error"]["message"] =~ "expired"
    end
  end

  describe "Rate Limiting Status Codes (429 Too Many Requests)" do
    setup do
      user = user_fixture()
      workspace = workspace_fixture(user)

      {:ok, api_key, api_key_value} =
        Sparkline.Auth.create_api_key(workspace.id, %{"name" => "Test API Key"})

      # Clear any existing rate limit state
      RateLimiter.reset("api_key:#{api_key.id}")
      {:ok, api_key: %{key: api_key_value, id: api_key.id, workspace_id: workspace.id}}
    end

    test "returns 429 when rate limit exceeded", %{conn: conn, api_key: api_key} do
      # Get the rate limit
      limit = RateLimiter.limit()

      # Make requests up to the limit
      for _ <- 1..limit do
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test",
          platform: "x"
        })
      end

      # Next request should be rate limited
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test",
          platform: "x"
        })

      assert response = json_response(conn, 429)
      assert response["error"] == "Too Many Requests"
      assert response["retry_after"]

      # Check headers
      assert get_resp_header(conn, "retry-after") != []
      assert get_resp_header(conn, "x-rate-limit-limit") != []
      assert get_resp_header(conn, "x-rate-limit-remaining") == ["0"]
    end
  end

  describe "Not Found Status Codes (404)" do
    setup do
      user = user_fixture()
      workspace = workspace_fixture(user)

      {:ok, _api_key, api_key_value} =
        Sparkline.Auth.create_api_key(workspace.id, %{"name" => "Test API Key"})

      {:ok, workspace: workspace, api_key: %{key: api_key_value, workspace_id: workspace.id}}
    end

    test "returns 404 for non-existent resource", %{conn: conn, api_key: api_key} do
      non_existent_id = Ecto.UUID.generate()

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> get(~p"/api/v1/analyses/#{non_existent_id}")

      assert response = json_response(conn, 404)
      assert response["error"]["code"] == "not_found"
      assert response["error"]["message"] =~ "not found"
    end

    test "returns 404 for non-existent workspace", %{conn: conn} do
      token = generate_jwt_token_with_invalid_workspace()

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> get(~p"/api/v1/billing/subscription")

      assert response = json_response(conn, 404)
      assert response["error"]["code"] == "workspace_not_found"
    end
  end

  describe "Validation Status Codes (422 Unprocessable Entity)" do
    test "returns 422 for changeset validation errors", %{conn: conn} do
      # Attempt to create user with invalid email
      conn =
        conn
        |> post(~p"/api/v1/auth/signup", %{
          email: "invalid-email",
          password: "password123"
        })

      assert response = json_response(conn, 422)
      assert response["error"]["code"] == "validation_error"
      assert response["error"]["message"] =~ "Validation failed"
      assert response["error"]["details"]
    end

    test "handles nonsense input appropriately", %{conn: conn} do
      user = user_fixture()
      workspace = workspace_fixture(user)

      {:ok, _api_key, api_key_value} =
        Sparkline.Auth.create_api_key(workspace.id, %{"name" => "Test API Key"})

      api_key = %{key: api_key_value}

      # Nonsense input returns 200 with special response
      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "asdfasdfasdfasdf",
          platform: "linkedin"
        })

      # Should return 200 with special analysis result
      assert response = json_response(conn, 200)
      assert response["analysis"]["decision"] == "needs_revision"
      assert response["analysis"]["epistemic_status"] == "nonsense_input"
    end
  end

  describe "Webhook Status Codes" do
    test "returns 200 for successful webhook processing", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-dodo-signature", "valid_signature")
        |> post(~p"/webhooks/dodo", %{
          event_id: "evt_#{Ecto.UUID.generate()}",
          event_type: "payment.succeeded",
          workspace_id: Ecto.UUID.generate()
        })

      assert response = json_response(conn, 200)
      assert response["received"] == true
    end

    test "returns 200 for duplicate webhook (idempotency)", %{conn: conn} do
      event_id = "evt_#{Ecto.UUID.generate()}"

      webhook_params = %{
        event_id: event_id,
        event_type: "payment.succeeded",
        workspace_id: Ecto.UUID.generate()
      }

      # First request
      conn
      |> put_req_header("x-dodo-signature", "valid_signature")
      |> post(~p"/webhooks/dodo", webhook_params)

      # Second request with same event_id
      conn =
        conn
        |> put_req_header("x-dodo-signature", "valid_signature")
        |> post(~p"/webhooks/dodo", webhook_params)

      # Should still return 200 (idempotent)
      assert response = json_response(conn, 200)
      assert response["received"] == true
    end

    test "returns 400 for invalid webhook signature", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-dodo-signature", "invalid_signature")
        |> post(~p"/webhooks/dodo", %{
          event_id: "evt_#{Ecto.UUID.generate()}",
          event_type: "payment.succeeded"
        })

      assert response = json_response(conn, 400)
      assert response["error"] == "Invalid signature"
    end
  end

  describe "Service Unavailable Status Codes (503)" do
    test "returns 503 when required service is not configured", %{conn: conn} do
      # Temporarily unset Cloudinary config
      original_config = Application.get_env(:sparkline, :cloudinary)
      Application.put_env(:sparkline, :cloudinary, cloud_name: nil)

      user = user_fixture()
      workspace = workspace_fixture(user)

      {:ok, _api_key, api_key_value} =
        Sparkline.Auth.create_api_key(workspace.id, %{"name" => "Test API Key"})

      api_key = %{key: api_key_value}

      conn =
        conn
        |> put_req_header("x-api-key", api_key.key)
        |> post(~p"/api/sparkline/v1/analyze", %{
          content: "Test",
          platform: "instagram",
          image_url: "https://example.com/image.jpg"
        })

      assert response = json_response(conn, 503)
      assert response["error"]["code"] == "cloudinary_not_configured"

      # Restore config
      Application.put_env(:sparkline, :cloudinary, original_config)
    end
  end

  describe "Error Response Format Consistency" do
    test "all error responses follow canonical format" do
      test_cases = [
        {401, "unauthorized"},
        {402, "insufficient_credits"},
        {403, "forbidden"},
        {404, "not_found"},
        {422, "validation_error"},
        {429, "rate_limited"},
        {500, "internal_error"},
        {503, "service_unavailable"}
      ]

      for {status, expected_code} <- test_cases do
        # Make a request that triggers this status
        response = trigger_status_code(status)

        # Verify format
        assert is_map(response["error"])
        assert is_binary(response["error"]["code"])
        assert is_binary(response["error"]["message"])
        assert response["error"]["code"] == expected_code

        # Details are optional but must be a map if present
        if response["error"]["details"] do
          assert is_map(response["error"]["details"])
        end
      end
    end
  end

  # Helper functions

  defp generate_jwt_token(workspace) do
    # Generate valid JWT token for workspace
    # Implementation depends on your auth system
  end

  defp generate_expired_jwt_token do
    # Generate JWT with past expiry
  end

  defp generate_jwt_token_with_invalid_workspace do
    # Generate JWT pointing to non-existent workspace
  end

  defp trigger_status_code(status) do
    # Helper to trigger specific status codes for testing
    # Returns the JSON response body
  end
end
