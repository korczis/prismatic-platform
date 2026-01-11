defmodule Sparkline.Billing.Providers.Dodo.WebhookVerificationTest do
  use ExUnit.Case, async: true

  alias Sparkline.Billing.Providers.Dodo.WebhookVerification

  @webhook_secret "test_webhook_secret_1234567890"

  describe "verify_signature/3" do
    test "accepts valid signature with proper Dodo format (v1,signature)" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      # Generate proper signature using Dodo format
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{signature}"
      }

      assert :ok = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "accepts real Dodo webhook format from production" do
      # Use real example from Dodo webhook with current timestamp
      webhook_id = "msg_3864JYqJkBXAOSyHMBVMdUnQ45f"
      timestamp = "#{System.system_time(:second)}"  # Use current time for test
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      # Generate signature matching real Dodo format
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{signature}"  # Comma format like real Dodo
      }

      assert :ok = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "accepts legacy v1=signature format for backward compatibility" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      # Generate proper signature using legacy format
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1=#{signature}"  # Legacy equals format
      }

      assert :ok = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "accepts multiple signatures if any one matches" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      # Generate valid signature
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      valid_signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      # Include invalid signatures alongside the valid one (using both comma and equals formats)
      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,invalid_sig_1 v1,#{valid_signature} v1,invalid_sig_2"
      }

      assert :ok = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "rejects signature with wrong webhook_id" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      wrong_id = "msg_wrong_id"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      # Generate signature with wrong webhook_id
      signed_payload = "#{wrong_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{signature}"
      }

      assert {:error, :invalid_signature} = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "rejects signature with wrong timestamp" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      timestamp = "#{System.system_time(:second)}"
      wrong_timestamp = "#{System.system_time(:second) - 1000}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      # Generate signature with wrong timestamp
      signed_payload = "#{webhook_id}.#{wrong_timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{signature}"
      }

      assert {:error, :invalid_signature} = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "rejects signature with modified body" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})
      modified_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_456"})

      # Generate signature with original body
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{signature}"
      }

      # Verify with modified body
      assert {:error, :invalid_signature} = WebhookVerification.verify_signature(modified_body, headers, @webhook_secret)
    end

    test "rejects signature with wrong secret" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})
      wrong_secret = "wrong_secret"

      # Generate signature with wrong secret
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, wrong_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,#{signature}"
      }

      assert {:error, :invalid_signature} = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "rejects old timestamp (older than 5 minutes)" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      # Timestamp from 6 minutes ago
      old_timestamp = "#{System.system_time(:second) - 360}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      # Generate valid signature with old timestamp
      signed_payload = "#{webhook_id}.#{old_timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => old_timestamp,
        "webhook-signature" => "v1=#{signature}"
      }

      assert {:error, :timestamp_too_old} = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "rejects future timestamp (more than 30 seconds)" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      # Timestamp from 60 seconds in the future
      future_timestamp = "#{System.system_time(:second) + 60}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      # Generate valid signature with future timestamp
      signed_payload = "#{webhook_id}.#{future_timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => future_timestamp,
        "webhook-signature" => "v1=#{signature}"
      }

      assert {:error, :timestamp_from_future} = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "rejects when webhook-id header is missing" do
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      headers = %{
        "webhook-timestamp" => timestamp,
        "webhook-signature" => "v1,some_signature"
      }

      assert {:error, "missing_header_webhook-id"} = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "rejects when webhook-timestamp header is missing" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-signature" => "v1,some_signature"
      }

      assert {:error, "missing_header_webhook-timestamp"} = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "rejects when webhook-signature header is missing" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp
      }

      assert {:error, "missing_header_webhook-signature"} = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

    test "handles headers with different cases" do
      webhook_id = "msg_2Yx5vYPAHBq8iFGkRPQS7cJYNBm"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"event_type":"payment.succeeded","payment_id":"pay_123"})

      # Generate proper signature
      signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
      signature = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_payload) |> Base.encode64()

      # Use mixed case headers
      headers = %{
        "Webhook-Id" => webhook_id,
        "WEBHOOK-TIMESTAMP" => timestamp,
        "webhook-SIGNATURE" => "v1,#{signature}"
      }

      assert :ok = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end

  end

  describe "generate_test_signature/4" do
    test "generates valid test signature" do
      webhook_id = "msg_test"
      timestamp = "#{System.system_time(:second)}"
      raw_body = ~s({"test": true})

      signature = WebhookVerification.generate_test_signature(webhook_id, timestamp, raw_body, @webhook_secret)

      # Verify the generated signature works
      headers = %{
        "webhook-id" => webhook_id,
        "webhook-timestamp" => timestamp,
        "webhook-signature" => signature
      }

      assert :ok = WebhookVerification.verify_signature(raw_body, headers, @webhook_secret)
    end
  end
end