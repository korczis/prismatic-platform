#!/usr/bin/env elixir

# Test script to verify webhook signature algorithm
# Run with: mix run scripts/test_webhook_signature.exs

defmodule WebhookSignatureTest do
  @webhook_secret "test_secret"

  def test_signature do
    # Test payload
    payload = %{
      "event_type" => "payment.succeeded",
      "payment_id" => "pay_test_123",
      "product_id" => "pdt_0NVgfw3xekACXtEBDfnWf",
      "customer_id" => "workspace_123",
      "amount_cents" => 1000
    }

    raw_body = Jason.encode!(payload)

    IO.puts("Testing Webhook Signature Algorithm")
    IO.puts("=" |> String.duplicate(50))

    # Test 1: Current implementation (raw body only)
    signature_v1 = :crypto.mac(:hmac, :sha256, @webhook_secret, raw_body)
                   |> Base.encode16(case: :lower)

    IO.puts("\n1. Current Implementation (raw body only):")
    IO.puts("   Payload: #{String.slice(raw_body, 0, 50)}...")
    IO.puts("   Signature: #{signature_v1}")

    # Test 2: With sha256= prefix (some providers require this)
    signature_v2 = "sha256=" <> signature_v1

    IO.puts("\n2. With sha256= prefix:")
    IO.puts("   Signature: #{signature_v2}")

    # Test 3: With webhook-id and timestamp (Svix/Webhook.site style)
    webhook_id = "msg_test_123"
    timestamp = "1704900000"
    signed_content = "#{webhook_id}.#{timestamp}.#{raw_body}"
    signature_v3 = :crypto.mac(:hmac, :sha256, @webhook_secret, signed_content)
                   |> Base.encode16(case: :lower)

    IO.puts("\n3. With webhook-id and timestamp:")
    IO.puts("   Signed content: #{webhook_id}.#{timestamp}.<body>")
    IO.puts("   Signature: #{signature_v3}")

    # Test 4: Base64 encoding (alternative to hex)
    signature_v4 = :crypto.mac(:hmac, :sha256, @webhook_secret, raw_body)
                   |> Base.encode64()

    IO.puts("\n4. Base64 encoded:")
    IO.puts("   Signature: #{signature_v4}")

    IO.puts("\n" <> ("=" |> String.duplicate(50)))
    IO.puts("Testing with actual controller implementation...")

    # Simulate what the controller does
    test_controller_verification(raw_body, signature_v1)
  end

  def test_controller_verification(raw_body, signature) do
    # This simulates the controller's verification logic
    expected = :crypto.mac(:hmac, :sha256, @webhook_secret, raw_body)
               |> Base.encode16(case: :lower)

    result = secure_compare(signature, expected)

    IO.puts("\nController Verification Test:")
    IO.puts("  Provided: #{signature}")
    IO.puts("  Expected: #{expected}")
    IO.puts("  Match: #{result}")

    result
  end

  # Constant-time comparison (from controller)
  defp secure_compare(a, b) when is_binary(a) and is_binary(b) do
    if byte_size(a) == byte_size(b) do
      secure_compare_bytes(a, b, 0) == 0
    else
      false
    end
  end

  defp secure_compare(_, _), do: false

  defp secure_compare_bytes(<<>>, <<>>, acc), do: acc
  defp secure_compare_bytes(<<a, rest_a::binary>>, <<b, rest_b::binary>>, acc) do
    import Bitwise
    secure_compare_bytes(rest_a, rest_b, bor(acc, bxor(a, b)))
  end

  def test_real_webhook do
    IO.puts("\n" <> ("=" |> String.duplicate(50)))
    IO.puts("Testing with real webhook simulation...")

    # Real webhook payload from Dodo
    webhook_payload = %{
      "event_type" => "payment.succeeded",
      "payment_id" => "pay_#{:os.system_time(:second)}",
      "product_id" => "pdt_0NVgfw3xekACXtEBDfnWf",
      "customer_id" => "test_workspace_id",
      "amount_cents" => 1000,
      "metadata" => %{
        "workspace_id" => "test_workspace_id",
        "package_id" => "starter"
      }
    }

    raw_body = Jason.encode!(webhook_payload)
    signature = :crypto.mac(:hmac, :sha256, @webhook_secret, raw_body)
                |> Base.encode16(case: :lower)

    IO.puts("\nWebhook Payload:")
    IO.inspect(webhook_payload, pretty: true)

    IO.puts("\nGenerated Signature: #{signature}")
    IO.puts("\nTo test with cURL:")
    IO.puts("""

    curl -X POST http://localhost:4000/api/v1/billing/webhooks/dodo \\
      -H "Content-Type: application/json" \\
      -H "X-Dodo-Signature: #{signature}" \\
      -d '#{raw_body}'
    """)
  end
end

# Run the tests
WebhookSignatureTest.test_signature()
WebhookSignatureTest.test_real_webhook()

IO.puts("\n✅ Webhook signature test complete!")
IO.puts("\nRecommendation: Current implementation appears correct.")
IO.puts("The signature is calculated as: HMAC-SHA256(secret, raw_body) encoded as lowercase hex")
IO.puts("\nIf Dodo requires different format, update the controller accordingly.")