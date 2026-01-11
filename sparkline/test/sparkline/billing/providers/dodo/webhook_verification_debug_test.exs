defmodule Sparkline.Billing.Providers.Dodo.WebhookVerificationDebugTest do
  @moduledoc """
  DEBUG_TEMP: Test file for debugging webhook signature verification.
  This file should be REMOVED after the issue is resolved.
  """
  use ExUnit.Case

  alias Sparkline.Billing.Providers.Dodo.WebhookVerification

  describe "debug signature generation" do
    test "generate test signature matching Dodo spec" do
      # Test data
      webhook_id = "msg_2h8hFGNbQlTyNkmQMCkBUUCDmMO"
      timestamp = "#{System.system_time(:second)}"  # Use current timestamp
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_test_123","product_id":"prod_123","amount":1000,"currency":"usd","customer_id":"workspace_123","metadata":{"workspace_id":"workspace_123"}})
      secret = "whsec_test123"

      # Expected signature according to Dodo spec
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"

      # Compute HMAC-SHA256
      hmac = :crypto.mac(:hmac, :sha256, secret, signed_payload)
      expected_sig = Base.encode64(hmac)

      IO.puts("\n=== DEBUG SIGNATURE TEST ===")
      IO.puts("Webhook ID: #{webhook_id}")
      IO.puts("Timestamp: #{timestamp}")
      IO.puts("Raw body: #{String.slice(raw_body, 0, 50)}...")
      IO.puts("Raw body length: #{byte_size(raw_body)}")
      IO.puts("Signed payload length: #{byte_size(signed_payload)}")
      IO.puts("Expected signature: #{expected_sig}")
      IO.puts("First 10 chars: #{String.slice(expected_sig, 0, 10)}")

      # Test with our verification function
      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{expected_sig}"
      }

      result = WebhookVerification.verify_signature(raw_body, headers, secret)

      # This should pass if our implementation is correct
      assert result == :ok
    end

    test "test with different raw body formats" do
      webhook_id = "msg_test"
      timestamp = "#{System.system_time(:second)}"
      secret = "whsec_test"

      # Test different body formats
      test_bodies = [
        # Compact JSON
        ~s({"key":"value"}),
        # Pretty-printed JSON
        ~s({
  "key": "value"
}),
        # JSON with special characters
        ~s({"key":"value with spaces","emoji":"🎯"}),
      ]

      Enum.each(test_bodies, fn raw_body ->
        signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
        hmac = :crypto.mac(:hmac, :sha256, secret, signed_payload)
        expected_sig = Base.encode64(hmac)

        IO.puts("\nTesting body: #{String.slice(raw_body, 0, 30)}...")
        IO.puts("Body byte size: #{byte_size(raw_body)}")
        IO.puts("Expected sig: #{String.slice(expected_sig, 0, 10)}...")

        headers = %{
          "webhook-id" => webhook_id,
          "webhook-timestamp" => timestamp,
          "webhook-signature" => "v1,#{expected_sig}"
        }

        result = WebhookVerification.verify_signature(raw_body, headers, secret)
        assert result == :ok, "Failed for body: #{inspect(raw_body)}"
      end)
    end
  end
end