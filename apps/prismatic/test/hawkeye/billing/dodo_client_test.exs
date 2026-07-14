defmodule Hawkeye.Billing.DodoClientTest do
  use ExUnit.Case
  doctest Hawkeye.Billing.DodoClient

  alias Hawkeye.Billing.DodoClient

  describe "configuration" do
    test "uses test environment by default" do
      # Temporarily clear environment
      original_env = Application.get_env(:hawkeye, :dodo_payments_environment)
      Application.put_env(:hawkeye, :dodo_payments_environment, nil)

      # Should default to test mode
      assert DodoClient.get_base_url() == "https://test.dodopayments.com"

      # Restore original environment
      Application.put_env(:hawkeye, :dodo_payments_environment, original_env)
    end

    test "switches to live environment when configured" do
      original_env = Application.get_env(:hawkeye, :dodo_payments_environment)
      Application.put_env(:hawkeye, :dodo_payments_environment, "live_mode")

      assert DodoClient.get_base_url() == "https://live.dodopayments.com"

      # Restore original environment
      Application.put_env(:hawkeye, :dodo_payments_environment, original_env)
    end

    test "includes proper headers with authentication" do
      original_key = Application.get_env(:hawkeye, :dodo_payments_api_key)
      Application.put_env(:hawkeye, :dodo_payments_api_key, "***REMOVED***")

      headers = DodoClient.build_headers()

      assert {"authorization", "Bearer ***REMOVED***"} in headers
      assert {"content-type", "application/json"} in headers
      assert {"accept", "application/json"} in headers

      # Should include user-agent
      user_agent_header = Enum.find(headers, fn {key, _} -> key == "user-agent" end)
      assert user_agent_header != nil
      {_, user_agent} = user_agent_header
      assert String.contains?(user_agent, "Hawkeye-Billing")
      assert String.contains?(user_agent, "Elixir")

      # Restore original key
      Application.put_env(:hawkeye, :dodo_payments_api_key, original_key)
    end
  end

  describe "checkout parameters transformation" do
    test "builds correct request body for checkout" do
      params = %{
        user_id: "usr_123",
        workspace_id: "ws_456",
        price_id: "price_professional_monthly",
        customer_email: "test@example.com",
        success_url: "https://app.example.com/success",
        cancel_url: "https://app.example.com/cancel",
        metadata: %{custom_field: "value"}
      }

      # We can't test the full request without mocking, but we can test body construction
      expected_structure = %{
        product_cart: [%{product_id: "price_professional_monthly", quantity: 1}],
        customer: "test@example.com",
        return_url: "https://app.example.com/success",
        billing_address: nil,
        confirm: false,
        allowed_payment_method_types: nil,
        metadata: %{
          provider: "dodo",
          platform: "hawkeye",
          user_id: "usr_123",
          workspace_id: "ws_456",
          integration_version: "1.0.0",
          custom_field: "value"
        }
      }

      # Test metadata building specifically
      metadata = DodoClient.build_metadata(params)
      assert metadata.provider == "dodo"
      assert metadata.platform == "hawkeye"
      assert metadata.user_id == "usr_123"
      assert metadata.workspace_id == "ws_456"
      assert metadata.custom_field == "value"
      assert metadata.integration_version == "1.0.0"
      assert is_binary(metadata.created_at)
    end
  end

  describe "response parsing" do
    test "parses successful checkout response correctly" do
      response_body = %{
        "session_id" => "cs_test_123",
        "checkout_url" => "https://checkout.dodo.com/session/cs_test_123"
      }

      assert {:ok, result} = DodoClient.extract_checkout_response(response_body)
      assert result.checkout_id == "cs_test_123"
      assert result.checkout_url == "https://checkout.dodo.com/session/cs_test_123"
    end

    test "handles malformed response gracefully" do
      malformed_responses = [
        %{},
        # missing checkout_url
        %{"session_id" => "cs_123"},
        # missing session_id
        %{"checkout_url" => "https://..."},
        %{"session_id" => nil, "checkout_url" => "https://..."},
        "invalid_json_string",
        nil
      ]

      Enum.each(malformed_responses, fn response ->
        assert {:error, _reason} = DodoClient.extract_checkout_response(response)
      end)
    end
  end

  describe "error normalization" do
    test "normalizes API error with structured error format" do
      error_body = %{
        "error" => %{
          "code" => "invalid_request",
          "message" => "The product_id is required"
        }
      }

      normalized = DodoClient.normalize_api_error(400, error_body)

      assert normalized.type == :api_error
      assert normalized.status == 400
      assert normalized.message == "The product_id is required"
      assert normalized.code == "invalid_request"
      assert normalized.raw_response == error_body
    end

    test "normalizes API error with simple message format" do
      error_body = %{
        "message" => "Invalid API key"
      }

      normalized = DodoClient.normalize_api_error(401, error_body)

      assert normalized.type == :api_error
      assert normalized.status == 401
      assert normalized.message == "Invalid API key"
      assert normalized.code == nil
    end

    test "normalizes API error with unknown format" do
      error_body = %{
        "unknown_field" => "unknown_value"
      }

      normalized = DodoClient.normalize_api_error(500, error_body)

      assert normalized.type == :api_error
      assert normalized.status == 500
      assert normalized.message == "Unknown API error"
      assert normalized.code == nil
    end

    test "handles non-map error responses" do
      normalized = DodoClient.normalize_api_error(503, "Service Unavailable")

      assert normalized.type == :api_error
      assert normalized.status == 503
      assert normalized.message == "HTTP 503 error"
      assert normalized.code == nil
      assert normalized.raw_response == "Service Unavailable"
    end
  end

  describe "logging utilities" do
    test "sanitizes authorization headers" do
      headers = [
        {"authorization", "Bearer secret_key_123"},
        {"content-type", "application/json"},
        {"custom-header", "safe_value"}
      ]

      sanitized = DodoClient.sanitize_headers(headers)

      assert {"authorization", "[REDACTED]"} in sanitized
      assert {"content-type", "application/json"} in sanitized
      assert {"custom-header", "safe_value"} in sanitized
    end

    test "masks email addresses in request body" do
      body = %{
        "customer" => "john.doe@example.com",
        "other_field" => "safe_value"
      }

      sanitized = DodoClient.sanitize_body(body)

      assert sanitized["customer"] == "j***e@example.com"
      assert sanitized["other_field"] == "safe_value"
    end

    test "handles edge cases in email masking" do
      test_cases = [
        {"a@example.com", "***@***"},
        {"ab@example.com", "***@***"},
        {"abc@example.com", "a***c@example.com"},
        {"john.doe@example.com", "j***e@example.com"}
      ]

      Enum.each(test_cases, fn {input, expected} ->
        assert DodoClient.mask_email(input) == expected
      end)
    end

    test "calculates body size correctly" do
      map_body = %{"key1" => "value1", "key2" => "value2"}
      string_body = "test string"

      assert DodoClient.body_size(map_body) == "2 keys"
      assert DodoClient.body_size(string_body) == "11 bytes"
      assert DodoClient.body_size(nil) == "unknown"
    end
  end

  # Regression: get_api_key/0 used to `raise "..."` (a bare string raise, banned
  # by the ZERO doctrine) for both the missing-key and invalid-type cases. It must
  # now raise DodoClient.ConfigError with the same actionable message. get_api_key/0
  # is a private helper, so these are exercised through the public create_checkout/1
  # entry point (make_request/3 calls build_headers/0 -> get_api_key/0 *before* any
  # HTTP request is issued, so this does not perform network I/O).
  describe "configuration validation" do
    @checkout_params %{
      user_id: "usr_123",
      workspace_id: "ws_456",
      price_id: "price_professional_monthly",
      customer_email: "customer@example.com",
      success_url: "https://app.example.com/billing/success",
      cancel_url: "https://app.example.com/billing/cancel",
      metadata: %{}
    }

    test "raises DodoClient.ConfigError when API key is missing" do
      original_key = Application.get_env(:hawkeye, :dodo_payments_api_key)
      Application.put_env(:hawkeye, :dodo_payments_api_key, nil)

      assert_raise DodoClient.ConfigError, ~r/Dodo Payments API key not configured/, fn ->
        DodoClient.create_checkout(@checkout_params)
      end

      # Restore original key
      Application.put_env(:hawkeye, :dodo_payments_api_key, original_key)
    end

    test "raises DodoClient.ConfigError when API key is invalid type" do
      original_key = Application.get_env(:hawkeye, :dodo_payments_api_key)
      Application.put_env(:hawkeye, :dodo_payments_api_key, 123)

      assert_raise DodoClient.ConfigError, ~r/Invalid Dodo Payments API key/, fn ->
        DodoClient.create_checkout(@checkout_params)
      end

      # Restore original key
      Application.put_env(:hawkeye, :dodo_payments_api_key, original_key)
    end
  end
end
