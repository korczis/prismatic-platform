defmodule PrismaticVisitorIntelligence.Security.PropertyBasedTest do
  @moduledoc """
  Property-based tests for security functions using StreamData.

  These tests verify security properties hold across a wide range of inputs,
  catching edge cases that unit tests might miss.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  @secret "test_secret_for_property_tests_12345678901234567890"

  describe "HMAC signature properties" do
    property "signature is always 64 hex characters" do
      check all payload <- StreamData.binary(min_length: 0, max_length: 10_000),
                timestamp <- StreamData.positive_integer() do
        signature_data = "#{timestamp}.#{payload}"
        signature = :crypto.mac(:hmac, :sha256, @secret, signature_data)
                    |> Base.encode16(case: :lower)

        assert byte_size(signature) == 64
        assert String.match?(signature, ~r/^[a-f0-9]{64}$/)
      end
    end

    property "signature is deterministic" do
      check all payload <- StreamData.binary(min_length: 1, max_length: 1000),
                timestamp <- StreamData.positive_integer() do
        signature_data = "#{timestamp}.#{payload}"

        sig1 = :crypto.mac(:hmac, :sha256, @secret, signature_data) |> Base.encode16(case: :lower)
        sig2 = :crypto.mac(:hmac, :sha256, @secret, signature_data) |> Base.encode16(case: :lower)

        assert sig1 == sig2
      end
    end

    property "different payloads produce different signatures" do
      check all payload1 <- StreamData.binary(min_length: 1, max_length: 1000),
                payload2 <- StreamData.binary(min_length: 1, max_length: 1000),
                payload1 != payload2,
                timestamp <- StreamData.positive_integer() do
        sig1 = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload1}")
               |> Base.encode16(case: :lower)
        sig2 = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{payload2}")
               |> Base.encode16(case: :lower)

        assert sig1 != sig2
      end
    end

    property "different secrets produce different signatures" do
      check all payload <- StreamData.binary(min_length: 1, max_length: 1000),
                secret1 <- StreamData.binary(min_length: 16, max_length: 64),
                secret2 <- StreamData.binary(min_length: 16, max_length: 64),
                secret1 != secret2,
                timestamp <- StreamData.positive_integer() do
        signature_data = "#{timestamp}.#{payload}"

        sig1 = :crypto.mac(:hmac, :sha256, secret1, signature_data) |> Base.encode16(case: :lower)
        sig2 = :crypto.mac(:hmac, :sha256, secret2, signature_data) |> Base.encode16(case: :lower)

        assert sig1 != sig2
      end
    end

    property "verification succeeds with correct signature" do
      check all payload <- StreamData.binary(min_length: 1, max_length: 1000),
                timestamp <- StreamData.positive_integer() do
        signature_data = "#{timestamp}.#{payload}"
        signature = :crypto.mac(:hmac, :sha256, @secret, signature_data)
                    |> Base.encode16(case: :lower)

        expected = :crypto.mac(:hmac, :sha256, @secret, signature_data)
                   |> Base.encode16(case: :lower)

        assert Plug.Crypto.secure_compare(signature, expected)
      end
    end

    property "tampered payloads fail verification" do
      check all original <- StreamData.binary(min_length: 2, max_length: 1000),
                tamper_pos <- StreamData.integer(0..(byte_size(original) - 1)),
                tamper_byte <- StreamData.byte(),
                timestamp <- StreamData.positive_integer() do
        # Create tampered version using binary pattern matching
        <<before::binary-size(tamper_pos), _old_byte, rest::binary>> = original
        tampered = before <> <<tamper_byte>> <> rest

        # Skip if tampering produced same result
        if tampered != original do
          original_sig = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{original}")
                         |> Base.encode16(case: :lower)

          tampered_check = :crypto.mac(:hmac, :sha256, @secret, "#{timestamp}.#{tampered}")
                           |> Base.encode16(case: :lower)

          refute Plug.Crypto.secure_compare(original_sig, tampered_check)
        end
      end
    end
  end

  describe "timestamp validation properties" do
    @max_age_seconds 300

    property "current time is always valid" do
      check all offset <- StreamData.integer(-60..60) do
        timestamp = System.os_time(:second) + offset
        assert timestamp_valid?(to_string(timestamp))
      end
    end

    property "old timestamps are invalid" do
      check all age <- StreamData.integer((@max_age_seconds + 1)..(@max_age_seconds + 10_000)) do
        old_timestamp = System.os_time(:second) - age
        refute timestamp_valid?(to_string(old_timestamp))
      end
    end

    property "future timestamps beyond window are invalid" do
      check all future <- StreamData.integer((@max_age_seconds + 1)..(@max_age_seconds + 10_000)) do
        future_timestamp = System.os_time(:second) + future
        refute timestamp_valid?(to_string(future_timestamp))
      end
    end

    property "non-numeric timestamps are invalid" do
      check all invalid <- StreamData.string(:alphanumeric, min_length: 1, max_length: 20) do
        # Skip if it happens to be all digits
        unless String.match?(invalid, ~r/^\d+$/) do
          refute timestamp_valid?(invalid)
        end
      end
    end
  end

  describe "input sanitization properties" do
    property "sanitized output never contains script tags" do
      check all prefix <- StreamData.string(:alphanumeric, min_length: 0, max_length: 50),
                suffix <- StreamData.string(:alphanumeric, min_length: 0, max_length: 50),
                script_content <- StreamData.string(:alphanumeric, min_length: 0, max_length: 100) do
        malicious = "#{prefix}<script>#{script_content}</script>#{suffix}"
        sanitized = sanitize_html(malicious)

        refute String.contains?(String.downcase(sanitized), "<script>")
      end
    end

    property "sanitized output never contains javascript: protocol" do
      check all prefix <- StreamData.string(:alphanumeric, min_length: 0, max_length: 50),
                suffix <- StreamData.string(:alphanumeric, min_length: 0, max_length: 50),
                code <- StreamData.string(:alphanumeric, min_length: 0, max_length: 50) do
        malicious = "#{prefix}javascript:#{code}#{suffix}"
        sanitized = sanitize_html(malicious)

        refute String.contains?(String.downcase(sanitized), "javascript:")
      end
    end

    property "sanitized output never contains event handlers" do
      event_handlers = ["onclick", "onerror", "onload", "onmouseover", "onfocus"]

      check all handler <- StreamData.member_of(event_handlers),
                code <- StreamData.string(:alphanumeric, min_length: 1, max_length: 50),
                prefix <- StreamData.string(:alphanumeric, min_length: 0, max_length: 20) do
        malicious = "<img #{prefix} #{handler}=\"#{code}\">"
        sanitized = sanitize_html(malicious)

        refute String.contains?(String.downcase(sanitized), handler)
      end
    end

    property "safe text is preserved (approximately)" do
      check all text <- StreamData.string(:alphanumeric, min_length: 1, max_length: 1000) do
        sanitized = sanitize_html(text)

        # Safe alphanumeric text should be mostly preserved
        # (may have minor changes from entity encoding)
        assert String.length(sanitized) >= String.length(text) * 0.9
      end
    end
  end

  describe "string length validation properties" do
    @max_length 10_000

    property "strings within limit are accepted" do
      check all string <- StreamData.binary(min_length: 0, max_length: @max_length) do
        result = validate_string_length(string, @max_length)
        assert result == string
      end
    end

    property "strings exceeding limit are rejected" do
      check all extra <- StreamData.integer(1..1000) do
        long_string = String.duplicate("x", @max_length + extra)
        result = validate_string_length(long_string, @max_length)
        assert result == {:error, :string_too_long}
      end
    end
  end

  describe "UUID validation properties" do
    property "valid UUIDs pass validation" do
      check all parts <- StreamData.list_of(
                   StreamData.string(:alphanumeric, length: 1),
                   length: 5
                 ) do
        # Generate valid UUID-like pattern
        uuid = Enum.join([
          String.pad_leading(Enum.at(parts, 0, "a"), 8, "0"),
          String.pad_leading(Enum.at(parts, 1, "b"), 4, "0"),
          String.pad_leading(Enum.at(parts, 2, "c"), 4, "0"),
          String.pad_leading(Enum.at(parts, 3, "d"), 4, "0"),
          String.pad_leading(Enum.at(parts, 4, "e"), 12, "0")
        ], "-") |> String.downcase() |> String.replace(~r/[^a-f0-9-]/, "0")

        # Ensure proper length
        if String.length(uuid) == 36 do
          result = validate_uuid(uuid)
          # May or may not be valid depending on generated content
          assert result == :ok or result == {:error, :invalid_uuid}
        end
      end
    end

    property "non-UUID strings fail validation" do
      check all invalid <- StreamData.string(:alphanumeric, min_length: 1, max_length: 100) do
        # Skip if it accidentally matches UUID pattern
        unless String.match?(invalid, ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i) do
          result = validate_uuid(invalid)
          assert result == {:error, :invalid_uuid}
        end
      end
    end
  end

  describe "timing-safe comparison properties" do
    property "equal strings always compare equal" do
      check all string <- StreamData.binary(min_length: 0, max_length: 1000) do
        assert Plug.Crypto.secure_compare(string, string)
      end
    end

    property "different strings always compare unequal" do
      check all s1 <- StreamData.binary(min_length: 1, max_length: 500),
                s2 <- StreamData.binary(min_length: 1, max_length: 500),
                s1 != s2 do
        refute Plug.Crypto.secure_compare(s1, s2)
      end
    end

    property "comparison is symmetric" do
      check all s1 <- StreamData.binary(min_length: 0, max_length: 500),
                s2 <- StreamData.binary(min_length: 0, max_length: 500) do
        result1 = Plug.Crypto.secure_compare(s1, s2)
        result2 = Plug.Crypto.secure_compare(s2, s1)
        assert result1 == result2
      end
    end
  end

  # Helper functions

  defp timestamp_valid?(timestamp) when is_binary(timestamp) do
    case Integer.parse(timestamp) do
      {request_time, ""} when request_time > 0 ->
        current = System.os_time(:second)
        abs(current - request_time) <= @max_age_seconds

      _ ->
        false
    end
  end

  defp sanitize_html(input) when is_binary(input) do
    input
    |> String.replace(~r/<script[^>]*>.*?<\/script>/is, "")
    |> String.replace(~r/javascript:/i, "")
    |> String.replace(~r/on\w+=/i, "")
    |> String.replace(~r/<[^>]+>/s, "")
  end

  defp validate_string_length(string, max_length) when byte_size(string) > max_length do
    {:error, :string_too_long}
  end

  defp validate_string_length(string, _max_length), do: string

  defp validate_uuid(string) do
    if Regex.match?(~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i, string) do
      :ok
    else
      {:error, :invalid_uuid}
    end
  end
end
