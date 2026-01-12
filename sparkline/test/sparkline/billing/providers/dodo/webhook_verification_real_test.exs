defmodule Sparkline.Billing.Providers.Dodo.WebhookVerificationRealTest do
  use ExUnit.Case, async: true
  alias Sparkline.Billing.Providers.Dodo.WebhookVerification

  @moduledoc """
  Test webhook verification with REAL Dodo production webhook data.
  This test validates the fix for the base64 secret decoding issue.
  """

  describe "verify_signature/3 with REAL Dodo webhook data" do
    test "verifies signature with real production webhook data" do
      # EXACT data from Dodo production webhook
      headers = %{
        "webhook-id" => "msg_387DKGNZiq77Xv9J8USSB0TCPxX",
        "webhook-timestamp" => "1768141649",
        "webhook-signature" => "v1,ZfispCYrs8w2xku+LMRIWBo+qjf98xVfm17Xjv4/STg="
      }

      # Raw body EXACTLY as sent by Dodo (no modifications)
      raw_body =
        ~s({"business_id":"bus_P3SXLcppjXgagmHS","data":{"billing":{"city":"New York","country":"US","state":"New York","street":"New York, New York","zipcode":"0"},"brand_id":"bus_P3SXLcppjXgagmHS","business_id":"bus_P3SXLcppjXgagmHS","card_issuing_country":"GB","card_last_four":"4242","card_network":"VISA","card_type":"CREDIT","checkout_session_id":"cks_stst1231","created_at":"2025-08-04T05:30:31.152232Z","currency":"USD","customer":{"customer_id":"cus_8VbC6JDZzPEqfB","email":"test@acme.com","metadata":{},"name":"Test user","phone_number":"+15555550100"},"digital_products_delivered":false,"discount_id":null,"disputes":[],"error_code":null,"error_message":null,"invoice_id":"inv_2IsUnWGtRKFLxk7xAQeyt","metadata":{},"payload_type":"Payment","payment_id":"pay_2IjeQm4hqU6RA4Z4kwDee","payment_link":"https://test.checkout.dodopayments.com/cbq","payment_method":"card","payment_method_type":null,"product_cart":[{"product_id":"pdt_e9mUw084cWnu0tz","quantity":1}],"refunds":[],"settlement_amount":400,"settlement_currency":"USD","settlement_tax":null,"status":"succeeded","subscription_id":null,"tax":null,"total_amount":400,"updated_at":null},"timestamp":"2025-08-04T05:30:45.182629Z","type":"payment.succeeded"})

      # Webhook secret from Dodo
      secret = "whsec_kb15vuOvPQRj9WB/uEadJsQdJNcUZXwU"

      # Mock the current time to be within the 5-minute window
      # The webhook timestamp is 1768141649 (some future timestamp from 2025-08-04)
      # Note: In production, we may want to make timestamp validation configurable
      # For now, let's test with a timestamp that's recent
      current_timestamp = System.system_time(:second)
      # 30 seconds ago
      recent_timestamp = Integer.to_string(current_timestamp - 30)

      # Update headers with recent timestamp for testing
      test_headers = Map.put(headers, "webhook-timestamp", recent_timestamp)

      # Generate new signature for the recent timestamp
      new_signature =
        WebhookVerification.generate_test_signature(
          headers["webhook-id"],
          recent_timestamp,
          raw_body,
          secret
        )

      test_headers = Map.put(test_headers, "webhook-signature", new_signature)

      # Test with recent timestamp (should pass)
      result = WebhookVerification.verify_signature(raw_body, test_headers, secret)

      assert result == :ok,
             "Expected signature verification to succeed with fixed secret processing"

      # Also test signature generation for completeness
      generated_signature =
        WebhookVerification.generate_test_signature(
          headers["webhook-id"],
          headers["webhook-timestamp"],
          raw_body,
          secret
        )

      assert generated_signature == headers["webhook-signature"],
             "Generated signature should match Dodo's expected format"
    end

    test "generate_test_signature produces correct format" do
      # Test data
      webhook_id = "msg_test123"
      timestamp = "1234567890"
      raw_body = ~s({"test":"data"})
      secret = "whsec_kb15vuOvPQRj9WB/uEadJsQdJNcUZXwU"

      # Generate signature
      signature =
        WebhookVerification.generate_test_signature(webhook_id, timestamp, raw_body, secret)

      # Should have v1, prefix
      assert String.starts_with?(signature, "v1,")

      # Extract the actual signature
      [_version, sig_value] = String.split(signature, ",", parts: 2)

      # Should be valid base64
      assert match?({:ok, _}, Base.decode64(sig_value))
    end
  end
end
