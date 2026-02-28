defmodule SparklineWeb.FallbackControllerErrorTest do
  @moduledoc """
  Regression tests for FallbackController error handling.

  CRITICAL: These tests ensure that DodoClient error maps are handled properly
  without causing 500 errors. Tests the error patterns that occurred in production.
  """
  use SparklineWeb.ConnCase, async: true
  alias SparklineWeb.FallbackController

  describe "DodoClient error map handling" do
    test "handles DodoClient error map with code and message" do
      error = {:error, %{code: "api_error", message: "validation failed"}}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      # Should return 422 for api_error (validation)
      assert result.status == 422

      # Verify JSON response structure
      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "api_error"
      assert response_body["error"]["message"] == "validation failed"
    end

    test "handles DodoClient error map with code, message, and details" do
      error =
        {:error,
         %{
           code: "validation_error",
           message: "Invalid metadata format",
           details: %{
             "field" => "metadata.credits",
             "expected" => "string",
             "received" => "integer"
           }
         }}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      # Should return 422 for validation_error
      assert result.status == 422

      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "validation_error"
      assert response_body["error"]["message"] == "Invalid metadata format"
      assert response_body["error"]["details"]["field"] == "metadata.credits"
    end

    test "handles misconfigured_dodo_api_key error" do
      error =
        {:error,
         %{
           code: "misconfigured_dodo_api_key",
           message:
             "Dodo API key is not configured. Please set DODO_API_KEY environment variable."
         }}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      # Should return 500 for configuration errors
      assert result.status == 500

      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "misconfigured_dodo_api_key"
      assert response_body["error"]["message"] =~ "API key is not configured"
    end

    test "handles parse_error from Dodo API" do
      error =
        {:error,
         %{
           code: "parse_error",
           message: "Failed to parse error response",
           raw: "{invalid json}"
         }}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      # Should return 502 for upstream parse errors
      assert result.status == 502

      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "parse_error"
      assert response_body["error"]["message"] == "Failed to parse error response"
    end

    test "handles upstream_error from Dodo" do
      error =
        {:error,
         %{
           code: "upstream_error",
           message: "Dodo service temporarily unavailable"
         }}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      assert result.status == 502
      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "upstream_error"
    end
  end

  describe "specific Dodo error atoms" do
    test "handles :missing_checkout_url error" do
      error = {:error, :missing_checkout_url}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      assert result.status == 502
      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "upstream_error"
      assert response_body["error"]["message"] =~ "missing checkout URL"
    end

    test "handles :payment_not_found error" do
      error = {:error, :payment_not_found}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      assert result.status == 404
      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "payment_not_found"
      assert response_body["error"]["message"] == "Payment not found"
    end

    test "handles :webhook_secret_missing error" do
      error = {:error, :webhook_secret_missing}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      assert result.status == 500
      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "configuration_error"
      assert response_body["error"]["message"] =~ "Webhook secret not configured"
    end
  end

  describe "Req library errors" do
    test "handles Req.TransportError with timeout" do
      error = {:error, %Req.TransportError{reason: :timeout}}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      assert result.status == 502
      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "upstream_network_error"
      assert response_body["error"]["message"] =~ "timed out"
    end

    test "handles Req.TransportError with connection refused" do
      error = {:error, %Req.TransportError{reason: :econnrefused}}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      assert result.status == 502
      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "upstream_network_error"
      assert response_body["error"]["message"] =~ "Could not connect"
    end

    test "handles Req.Response with 5xx status" do
      error =
        {:error,
         %Req.Response{
           status: 503,
           body: %{"message" => "Service temporarily unavailable"}
         }}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      # 5xx upstream errors should map to 502 Bad Gateway
      assert result.status == 502
      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "upstream_http_error"
      assert response_body["error"]["message"] == "Service temporarily unavailable"
    end

    test "handles Req.Response with rate limit" do
      error =
        {:error,
         %Req.Response{
           status: 429,
           body: "Rate limit exceeded"
         }}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      # Rate limits should pass through as 429
      assert result.status == 429
      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == "upstream_http_error"
      assert response_body["error"]["message"] == "Rate limit exceeded"
    end
  end

  describe "error code to status mapping" do
    test "maps validation errors to 422" do
      test_cases = [
        %{code: "validation_error", message: "Invalid input"},
        %{code: "invalid_metadata", message: "Metadata format error"},
        %{code: "api_error", message: "Dodo validation failed"}
      ]

      for error_data <- test_cases do
        conn = build_conn()
        result = FallbackController.call(conn, {:error, error_data})
        assert result.status == 422, "Expected 422 for code: #{error_data.code}"
      end
    end

    test "maps configuration errors to 500" do
      test_cases = [
        %{code: "misconfigured_dodo_api_key", message: "Missing key"},
        %{code: "configuration_error", message: "Bad config"}
      ]

      for error_data <- test_cases do
        conn = build_conn()
        result = FallbackController.call(conn, {:error, error_data})
        assert result.status == 500, "Expected 500 for code: #{error_data.code}"
      end
    end

    test "maps upstream errors to 502" do
      test_cases = [
        %{code: "upstream_error", message: "Service unavailable"},
        %{code: "parse_error", message: "Failed to parse"},
        # Unknown codes default to 502
        %{code: "unknown_api_error", message: "Unknown error"}
      ]

      for error_data <- test_cases do
        conn = build_conn()
        result = FallbackController.call(conn, {:error, error_data})
        assert result.status == 502, "Expected 502 for code: #{error_data.code}"
      end
    end

    test "maps auth errors to appropriate status" do
      test_cases = [
        {%{code: "unauthorized", message: "Not authenticated"}, 401},
        {%{code: "forbidden", message: "Not allowed"}, 403},
        {%{code: "invalid_token", message: "Bad token"}, 401}
      ]

      for {error_data, expected_status} <- test_cases do
        conn = build_conn()
        result = FallbackController.call(conn, {:error, error_data})

        assert result.status == expected_status,
               "Expected #{expected_status} for code: #{error_data.code}"
      end
    end
  end

  describe "response format consistency" do
    test "always returns proper JSON error structure" do
      errors = [
        {:error, %{code: "test_error", message: "Test message"}},
        {:error, %{code: "test_error", message: "Test", details: %{foo: "bar"}}},
        {:error, :missing_checkout_url},
        {:error, %Req.TransportError{reason: :timeout}},
        {:error, :not_found}
      ]

      for error <- errors do
        conn = build_conn()
        result = FallbackController.call(conn, error)

        # Parse response to ensure valid JSON
        assert response_body = Jason.decode!(result.resp_body)

        # Verify structure
        assert is_map(response_body["error"])
        assert is_binary(response_body["error"]["code"])
        assert is_binary(response_body["error"]["message"])

        # Details are optional but should be present if provided
        if Map.has_key?(response_body["error"], "details") do
          assert not is_nil(response_body["error"]["details"])
        end
      end
    end

    test "never returns nil or empty responses" do
      # Edge case: error with minimal info
      error = {:error, %{code: "", message: ""}}

      conn = build_conn()
      result = FallbackController.call(conn, error)

      response_body = Jason.decode!(result.resp_body)
      assert response_body["error"]["code"] == ""
      assert response_body["error"]["message"] == ""
      # Even with empty strings, structure is maintained
      assert is_map(response_body["error"])
    end
  end

  describe "integration with billing controller" do
    test "checkout endpoint handles Dodo errors gracefully", %{conn: conn} do
      # Mock DodoClient to return various error patterns
      # This would be a full integration test with the billing controller
      # For now, we test that FallbackController handles all patterns correctly

      # These patterns should NOT cause unhandled 500 errors
      # Note: misconfigured_dodo_api_key correctly returns 500 as it's a configuration error
      error_patterns_non_500 = [
        {:error, %{code: "api_error", message: "Invalid metadata: expected string for credits"}},
        {:error, %{code: "validation_error", message: "Product not found"}},
        {:error, :missing_checkout_url},
        {:error, %Req.TransportError{reason: :econnrefused}}
      ]

      # Configuration errors correctly return 500
      error_patterns_500 = [
        {:error, %{code: "misconfigured_dodo_api_key", message: "Missing API key"}},
        {:error, %{code: "configuration_error", message: "Bad config"}}
      ]

      # Test non-500 patterns
      for error_pattern <- error_patterns_non_500 do
        result = FallbackController.call(conn, error_pattern)
        # These should return 4xx or 502, not 500
        assert result.status != 500,
               "Pattern #{inspect(error_pattern)} should not cause 500 error, got #{result.status}"

        # All should return valid JSON
        response = Jason.decode!(result.resp_body)
        assert is_map(response["error"])
      end

      # Test 500 patterns (configuration errors)
      for error_pattern <- error_patterns_500 do
        result = FallbackController.call(conn, error_pattern)
        # Configuration errors correctly return 500
        assert result.status == 500,
               "Configuration error #{inspect(error_pattern)} should return 500"

        # All should return valid JSON
        response = Jason.decode!(result.resp_body)
        assert is_map(response["error"])
      end
    end
  end
end
