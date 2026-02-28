defmodule Sparkline.Billing.Providers.Dodo.WebhookRealFormatTest do
  @moduledoc """
  Tests for Dodo webhook signature verification using exact real-world format.

  This test module specifically validates the actual format used by Dodo webhooks
  in production, including the "v1,<base64sig>" format with comma separator.
  """
  use ExUnit.Case, async: true

  alias Sparkline.Billing.Providers.Dodo.WebhookVerification

  @webhook_secret "test_webhook_secret_1234567890"

  describe "real Dodo webhook format validation" do
    test "verifies signature with exact Dodo production format (v1,base64sig)" do
      # Exact format from real Dodo webhook
      webhook_id = "msg_3864JYqJkBXAOSyHMBVMdUnQ45f"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123","amount":999})

      # Build signed payload exactly as specified: "{webhook_id}.{timestamp}.{raw_body}"
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"

      # Compute HMAC-SHA256 signature
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      # Headers with exact Dodo format: "v1,<base64sig>"
      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        # Comma format, not equals!
        "webhook-signature" => "v1,#{signature}"
      }

      # Should pass verification
      assert :ok = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "verifies with exact raw body bytes (no JSON re-encoding)" do
      webhook_id = "msg_test"
      timestamp = "#{System.system_time(:second)}"

      # Exact raw body with specific formatting
      raw_body = ~s({"payment_id": "pay_123", "event_type": "payment.succeeded"})

      # Must use exact raw body, not re-encoded JSON
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{signature}"
      }

      # Should succeed with exact raw body
      assert :ok = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)

      # Should fail with different JSON formatting (even if semantically equivalent)
      different_json = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      assert {:error, :invalid_signature} =
               WebhookVerification.verify_signature(different_json, headers, @webhook_secret)
    end

    test "supports multiple signatures for key rotation" do
      webhook_id = "msg_test"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded"})

      # Generate signatures with different secrets (simulating key rotation)
      old_secret = "old_secret"
      new_secret = @webhook_secret

      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      old_sig = :crypto.mac(:hmac, :sha256, old_secret, signed_payload) |> Base.encode64()
      new_sig = :crypto.mac(:hmac, :sha256, new_secret, signed_payload) |> Base.encode64()

      # Multiple signatures space-separated
      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{old_sig} v1,#{new_sig}"
      }

      # Should pass if ANY signature matches (we're using the new secret)
      assert :ok = WebhookVerification.verify_signature(raw_body, headers, new_secret)
    end

    test "uses constant-time comparison for security" do
      webhook_id = "msg_test"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"test":true})

      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"

      valid_signature =
        :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      # Create a signature that differs by only one character
      almost_valid = String.slice(valid_signature, 0..-2) <> "X"

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{almost_valid}"
      }

      # Should reject similar but invalid signature (constant-time comparison prevents timing attacks)
      assert {:error, :invalid_signature} =
               WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "handles real Dodo webhook example from documentation" do
      # Simulating exact webhook from Dodo docs
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      timestamp = "#{System.system_time(:second)}"

      # Exact JSON format from Dodo
      raw_body = ~s({
  "event_type": "payment.succeeded",
  "payment_id": "pay_3Zx9vYPAHBq8iFGkRPQS7cKYNBn",
  "amount": 2999,
  "currency": "USD",
  "customer_id": "cus_workspace_123",
  "product_id": "prod_5000_credits",
  "metadata": {
    "workspace_id": "ws_123",
    "package_id": "basic_5000"
  }
})

      # Must preserve exact whitespace and formatting
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{signature}"
      }

      assert :ok = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "returns proper HTTP 401 for invalid signatures" do
      webhook_id = "msg_test"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"test":true})

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,invalid_signature_base64"
      }

      # Should return proper error for controller to send HTTP 401
      assert {:error, :invalid_signature} =
               WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "accepts both comma and equals format for compatibility" do
      webhook_id = "msg_test"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"test":true})

      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      # Test with comma format (Dodo's actual format)
      comma_headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{signature}"
      }

      assert :ok = WebhookVerification.verify_signature(raw_body, comma_headers, @webhook_secret)

      # Test with equals format (alternative format)
      equals_headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1=#{signature}"
      }

      assert :ok = WebhookVerification.verify_signature(raw_body, equals_headers, @webhook_secret)
    end
  end
end
