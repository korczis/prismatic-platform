defmodule Sparkline.Billing.Providers.Dodo.WebhookVerification do
  @moduledoc """
  Webhook signature verification for Dodo payment provider.

  Implements the official Dodo webhook signature verification specification:
  - Headers: webhook-id, webhook-timestamp, webhook-signature
  - Signed payload format: "{webhook_id}.{webhook_timestamp}.{raw_body}"
  - Algorithm: HMAC SHA256 with webhook secret
  - Multiple signatures: Accept if ANY signature matches
  - Comparison: Constant-time validation
  """

  import Bitwise
  require Logger

  @doc """
  Verify Dodo webhook signature according to official specification.

  ## Parameters
  - raw_body: The raw HTTP request body (exact bytes)
  - headers: Map of HTTP headers (keys should be lowercase)
  - secret: The webhook secret from Dodo

  ## Returns
  - :ok if signature is valid
  - {:error, reason} if verification fails
  """
  def verify_signature(raw_body, headers, secret)
      when is_binary(raw_body) and is_binary(secret) do
    with {:ok, webhook_id} <- get_header(headers, "webhook-id"),
         {:ok, webhook_timestamp} <- get_header(headers, "webhook-timestamp"),
         {:ok, webhook_signature} <- get_header(headers, "webhook-signature"),
         :ok <- verify_timestamp(webhook_timestamp),
         :ok <- verify_signature_format(webhook_signature),
         :ok <- verify_hmac(webhook_id, webhook_timestamp, raw_body, webhook_signature, secret) do
      :ok
    else
      {:error, reason} = error ->
        Logger.warning("Dodo webhook signature verification failed",
          reason: reason,
          webhook_id: headers["webhook-id"]
        )

        error
    end
  end

  def verify_signature(_, _, _) do
    {:error, :invalid_parameters}
  end

  # Extract header value (case-insensitive)
  defp get_header(headers, header_name) do
    result =
      case headers[header_name] do
        nil ->
          # Try with different cases
          normalized_key = String.downcase(header_name)

          case find_header_case_insensitive(headers, normalized_key) do
            nil ->
              {:error, "missing_header_#{header_name}"}

            value ->
              {:ok, value}
          end

        value ->
          {:ok, value}
      end

    result
  end

  defp find_header_case_insensitive(headers, normalized_key) do
    Enum.find_value(headers, fn {key, value} ->
      if String.downcase(to_string(key)) == normalized_key do
        value
      end
    end)
  end

  # Verify timestamp is recent (within configured tolerance)
  defp verify_timestamp(timestamp_str) do
    case Integer.parse(timestamp_str) do
      {timestamp, ""} ->
        current_time = System.system_time(:second)
        age = current_time - timestamp

        # Get environment-specific tolerance
        # TEST/STAGING: 30 minutes (1800 seconds) for webhook replays
        # PRODUCTION: 5 minutes (300 seconds) for security
        tolerance = get_timestamp_tolerance()

        # Log timestamp verification details
        Logger.info("Dodo webhook timestamp verification",
          now_ts: current_time,
          received_ts: timestamp,
          delta_seconds: age,
          tolerance_seconds: tolerance,
          environment: Application.get_env(:sparkline, :environment, :prod)
        )

        # Reject if older than tolerance or from the future
        if age > tolerance do
          Logger.warning("Dodo webhook timestamp too old",
            age_seconds: age,
            tolerance_seconds: tolerance,
            environment: Application.get_env(:sparkline, :environment, :prod)
          )

          {:error, :timestamp_too_old}
        else
          if age < -30 do
            # Allow 30 seconds of clock skew for future timestamps
            Logger.warning("Dodo webhook timestamp from future",
              age_seconds: age,
              environment: Application.get_env(:sparkline, :environment, :prod)
            )

            {:error, :timestamp_from_future}
          else
            :ok
          end
        end

      _ ->
        {:error, :invalid_timestamp_format}
    end
  end

  # Get environment-specific timestamp tolerance
  defp get_timestamp_tolerance() do
    case Application.get_env(:sparkline, :environment, :prod) do
      # 30 minutes for test environment
      :test -> 1800
      # 30 minutes for dev environment
      :dev -> 1800
      # 30 minutes for staging environment
      :staging -> 1800
      # 5 minutes for production (default, secure)
      _ -> 300
    end
  end

  # Verify signature format (base64 encoded, may contain multiple signatures)
  defp verify_signature_format(signature_header) do
    # Signatures are space-separated if multiple
    signatures = String.split(signature_header, " ", trim: true)

    if Enum.empty?(signatures) do
      {:error, :empty_signature}
    else
      # Accept both "v1,signature" (comma) and "v1=signature" (equals) formats
      # as well as raw signatures for backward compatibility
      :ok
    end
  end

  # Verify HMAC signature
  defp verify_hmac(webhook_id, webhook_timestamp, raw_body, signature_header, secret) do
    # Build the signed payload according to Dodo spec
    signed_payload = "#{webhook_id}.#{webhook_timestamp}.#{raw_body}"

    # Process the secret (remove whsec_ prefix and base64 decode)
    processed_secret = process_webhook_secret(secret)

    # Compute expected signature
    expected_signature = compute_signature(signed_payload, processed_secret)

    # Parse signatures from header (may be multiple)
    signatures = parse_signatures(signature_header)

    # Check if any signature matches (constant-time comparison)
    if verify_any_signature(signatures, expected_signature) do
      :ok
    else
      {:error, :invalid_signature}
    end
  end

  # Compute HMAC-SHA256 signature
  defp compute_signature(payload, secret) do
    hmac = :crypto.mac(:hmac, :sha256, secret, payload)
    Base.encode64(hmac)
  end

  # Parse signatures from header
  defp parse_signatures(signature_header) do
    parsed =
      signature_header
      |> String.split(" ", trim: true)
      |> Enum.map(&extract_signature_value/1)
      |> Enum.filter(&(&1 != nil))

    parsed
  end

  # Extract signature value from versioned format (e.g., "v1,signature" or "v1=signature")
  defp extract_signature_value(signature_str) do
    result =
      cond do
        # Handle "v1,signature" format (Dodo's actual format)
        String.contains?(signature_str, ",") ->
          case String.split(signature_str, ",", parts: 2) do
            [_version, value] ->
              # IMPORTANT: Trim any whitespace
              String.trim(value)

            _ ->
              signature_str
          end

        # Handle "v1=signature" format (alternative format)
        String.contains?(signature_str, "=") ->
          case String.split(signature_str, "=", parts: 2) do
            [_version, value] -> String.trim(value)
            _ -> signature_str
          end

        # Raw signature without version prefix
        true ->
          signature_str
      end

    result
  end

  # Verify if any signature matches (constant-time)
  defp verify_any_signature(signatures, expected) do
    Enum.any?(signatures, fn signature ->
      secure_compare(signature, expected)
    end)
  end

  # Constant-time string comparison
  defp secure_compare(a, b) when is_binary(a) and is_binary(b) do
    if byte_size(a) == byte_size(b) do
      a_bytes = :erlang.binary_to_list(a)
      b_bytes = :erlang.binary_to_list(b)

      result =
        Enum.zip(a_bytes, b_bytes)
        |> Enum.reduce(0, fn {x, y}, acc ->
          acc ||| bxor(x, y)
        end)

      result == 0
    else
      false
    end
  end

  defp secure_compare(_, _), do: false

  @doc """
  Generate a test signature for webhook testing.

  This is useful for generating valid signatures in tests.
  """
  def generate_test_signature(webhook_id, timestamp, raw_body, secret) do
    signed_payload = "#{webhook_id}.#{timestamp}.#{raw_body}"
    processed_secret = process_webhook_secret(secret)
    signature = compute_signature(signed_payload, processed_secret)
    "v1,#{signature}"
  end

  # Process webhook secret according to Dodo's format (make it public for generate_test_signature)
  defp process_webhook_secret(secret) do
    # Remove whsec_ prefix if present
    secret_without_prefix = String.replace_prefix(secret, "whsec_", "")

    # The remaining part is base64 encoded - decode it to get the actual key
    case Base.decode64(secret_without_prefix) do
      {:ok, decoded_secret} ->
        decoded_secret

      :error ->
        # Fallback to using the secret as-is if decoding fails
        Logger.warning("Failed to decode webhook secret, using as-is")
        secret
    end
  end
end
