defmodule PrismaticVisitorIntelligence.Security.HmacValidationTest do
  @moduledoc """
  Security tests for HMAC signature validation.

  Tests cover:
  - Valid signature verification
  - Replay attack prevention (timestamp validation)
  - Timing-safe comparison
  - Edge cases and attack vectors
  """
  use ExUnit.Case, async: true

  @secret "test_secret_key_for_hmac_validation_12345678"
  @max_age_seconds 300

  describe "HMAC signature generation" do
    test "generates valid HMAC-SHA256 signature" do
      payload = Jason.encode!(%{event: "page_view", timestamp: 1_234_567_890})
      timestamp = "1234567890"

      signature_data = "#{timestamp}.#{payload}"
      signature = :crypto.mac(:hmac, :sha256, @secret, signature_data)
                  |> Base.encode16(case: :lower)

      # Signature should be 64 hex characters (256 bits = 32 bytes = 64 hex)
      assert byte_size(signature) == 64
      assert String.match?(signature, ~r/^[a-f0-9]{64}$/)
    end

    test "same input produces same signature" do
      payload = Jason.encode!(%{event: "test"})
      timestamp = "1234567890"
      signature_data = "#{timestamp}.#{payload}"

      sig1 = :crypto.mac(:hmac, :sha256, @secret, signature_data) |> Base.encode16(case: :lower)
      sig2 = :crypto.mac(:hmac, :sha256, @secret, signature_data) |> Base.encode16(case: :lower)

      assert sig1 == sig2
    end

    test "different payloads produce different signatures" do
      timestamp = "1234567890"

      payload1 = Jason.encode!(%{event: "page_view"})
      payload2 = Jason.encode!(%{event: "click"})

      sig1 = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload1}")
             |> Base.encode16(case: :lower)
      sig2 = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload2}")
             |> Base.encode16(case: :lower)

      refute sig1 == sig2
    end

    test "different secrets produce different signatures" do
      payload = Jason.encode!(%{event: "test"})
      timestamp = "1234567890"
      signature_data = "#{timestamp}.#{payload}"

      sig1 = :crypto.mac(:hmac, :sha256, "secret1", signature_data) |> Base.encode16(case: :lower)
      sig2 = :crypto.mac(:hmac, :sha256, "secret2", signature_data) |> Base.encode16(case: :lower)

      refute sig1 == sig2
    end
  end

  describe "signature verification" do
    test "valid signature is accepted" do
      payload = Jason.encode!(%{event: "page_view"})
      timestamp = to_string(System.os_time(:second))

      expected = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload}")
                 |> Base.encode16(case: :lower)

      assert verify_signature(payload, timestamp, expected, @secret)
    end

    test "invalid signature is rejected" do
      payload = Jason.encode!(%{event: "page_view"})
      timestamp = to_string(System.os_time(:second))

      invalid_signature = "0000000000000000000000000000000000000000000000000000000000000000"

      refute verify_signature(payload, timestamp, invalid_signature, @secret)
    end

    test "tampered payload is rejected" do
      original_payload = Jason.encode!(%{event: "page_view"})
      tampered_payload = Jason.encode!(%{event: "admin_access"})
      timestamp = to_string(System.os_time(:second))

      signature = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{original_payload}")
                  |> Base.encode16(case: :lower)

      # Signature was generated with original payload
      # Should fail verification with tampered payload
      refute verify_signature(tampered_payload, timestamp, signature, @secret)
    end

    test "tampered timestamp is rejected" do
      payload = Jason.encode!(%{event: "page_view"})
      original_timestamp = to_string(System.os_time(:second))
      tampered_timestamp = to_string(System.os_time(:second) + 1000)

      signature = :crypto.mac(:hmac, :sha256, @secret, "#{original_timestamp}.#{payload}")
                  |> Base.encode16(case: :lower)

      refute verify_signature(payload, tampered_timestamp, signature, @secret)
    end
  end

  describe "timestamp validation (replay prevention)" do
    test "recent timestamp is valid" do
      current = System.os_time(:second)
      timestamp = to_string(current)

      assert timestamp_valid?(timestamp)
    end

    test "future timestamp within window is valid" do
      current = System.os_time(:second)
      future_timestamp = to_string(current + 60)  # 1 minute in future

      assert timestamp_valid?(future_timestamp)
    end

    test "old timestamp outside window is invalid" do
      current = System.os_time(:second)
      old_timestamp = to_string(current - @max_age_seconds - 100)

      refute timestamp_valid?(old_timestamp)
    end

    test "far future timestamp is invalid" do
      current = System.os_time(:second)
      far_future = to_string(current + @max_age_seconds + 100)

      refute timestamp_valid?(far_future)
    end

    test "invalid timestamp format is rejected" do
      refute timestamp_valid?("not_a_number")
      refute timestamp_valid?("")
      refute timestamp_valid?(nil)
    end

    test "negative timestamp is rejected" do
      refute timestamp_valid?("-1234567890")
    end
  end

  describe "timing-safe comparison" do
    test "equal strings return true" do
      sig = "abc123def456"
      assert Plug.Crypto.secure_compare(sig, sig)
    end

    test "different strings return false" do
      sig1 = "abc123def456"
      sig2 = "abc123def457"
      refute Plug.Crypto.secure_compare(sig1, sig2)
    end

    test "different length strings return false" do
      sig1 = "abc123"
      sig2 = "abc123def456"
      refute Plug.Crypto.secure_compare(sig1, sig2)
    end

    test "empty strings" do
      assert Plug.Crypto.secure_compare("", "")
    end
  end

  describe "edge cases and attack vectors" do
    test "handles very long payload" do
      large_payload = String.duplicate("x", 100_000)
      timestamp = to_string(System.os_time(:second))

      signature = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{large_payload}")
                  |> Base.encode16(case: :lower)

      # Should still produce valid 64-char signature
      assert byte_size(signature) == 64
    end

    test "handles unicode in payload" do
      payload = Jason.encode!(%{event: "page_view", page: "日本語ページ"})
      timestamp = to_string(System.os_time(:second))

      signature = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload}")
                  |> Base.encode16(case: :lower)

      assert verify_signature(payload, timestamp, signature, @secret)
    end

    test "handles special characters in payload" do
      payload = Jason.encode!(%{event: "click", selector: "button[data-id=\"123\"]"})
      timestamp = to_string(System.os_time(:second))

      signature = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload}")
                  |> Base.encode16(case: :lower)

      assert verify_signature(payload, timestamp, signature, @secret)
    end

    test "case sensitivity in signature" do
      payload = Jason.encode!(%{event: "test"})
      timestamp = to_string(System.os_time(:second))

      signature_lower = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload}")
                        |> Base.encode16(case: :lower)
      signature_upper = String.upcase(signature_lower)

      # If verification uses case-insensitive comparison, this could be a vulnerability
      # Should consistently use lowercase
      refute signature_lower == signature_upper
    end

    test "null byte injection in payload" do
      payload_with_null = "test\x00evil"
      timestamp = to_string(System.os_time(:second))

      signature = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload_with_null}")
                  |> Base.encode16(case: :lower)

      # Should handle null bytes consistently
      assert verify_signature(payload_with_null, timestamp, signature, @secret)
    end
  end

  describe "concurrent signature verification" do
    test "handles concurrent verifications" do
      payload = Jason.encode!(%{event: "test"})
      timestamp = to_string(System.os_time(:second))

      signature = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload}")
                  |> Base.encode16(case: :lower)

      tasks =
        for _ <- 1..100 do
          Task.async(fn ->
            verify_signature(payload, timestamp, signature, @secret)
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, & &1)
    end
  end

  # Helper functions (simulating endpoint implementation)

  defp verify_signature(body, timestamp, signature, secret) do
    expected = :crypto.mac(:hmac, :sha256, secret, "#{timestamp}.#{body}")
               |> Base.encode16(case: :lower)

    Plug.Crypto.secure_compare(expected, signature)
  end

  defp timestamp_valid?(timestamp) when is_binary(timestamp) do
    case Integer.parse(timestamp) do
      {request_time, ""} when request_time > 0 ->
        current = System.os_time(:second)
        abs(current - request_time) <= @max_age_seconds

      _ ->
        false
    end
  end

  defp timestamp_valid?(_), do: false
end
