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
  def verify_signature(raw_body, headers, secret) when is_binary(raw_body) and is_binary(secret) do
    # DEBUG_TEMP: Log raw body length for debugging
    Logger.info("DEBUG_TEMP: Raw body length: #{byte_size(raw_body)}")

    # DEBUG_TEMP: Log available headers
    header_keys = Map.keys(headers) |> Enum.sort()
    Logger.info("DEBUG_TEMP: Available headers: #{inspect(header_keys)}")

    with {:ok, webhook_id} <- get_header(headers, "webhook-id"),
         {:ok, webhook_timestamp} <- get_header(headers, "webhook-timestamp"),
         {:ok, webhook_signature} <- get_header(headers, "webhook-signature"),
         :ok <- verify_timestamp(webhook_timestamp),
         :ok <- verify_signature_format(webhook_signature),
         :ok <- verify_hmac(webhook_id, webhook_timestamp, raw_body, webhook_signature, secret) do
      :ok
    else
      {:error, reason} = error ->
        # DEBUG_TEMP: Enhanced logging to identify failure point
        Logger.warning("Dodo webhook signature verification failed",
          reason: reason,
          webhook_id: headers["webhook-id"],
          debug_failure_point: "DEBUG_TEMP: Failed at: #{inspect(reason)}"
        )
        error
    end
  end

  def verify_signature(_, _, _) do
    {:error, :invalid_parameters}
  end

  # Extract header value (case-insensitive)
  defp get_header(headers, header_name) do
    # DEBUG_TEMP: Log header lookup attempts
    result = case headers[header_name] do
      nil ->
        # Try with different cases
        normalized_key = String.downcase(header_name)
        case find_header_case_insensitive(headers, normalized_key) do
          nil ->
            # DEBUG_TEMP: Log which header is missing
            Logger.info("DEBUG_TEMP: Missing header: #{header_name}")
            {:error, "missing_header_#{header_name}"}
          value ->
            # DEBUG_TEMP: Found header via case-insensitive search
            Logger.info("DEBUG_TEMP: Found header #{header_name} (case-insensitive): #{String.slice(value || "", 0, 20)}...")
            {:ok, value}
        end
      value ->
        # DEBUG_TEMP: Found header via exact match
        Logger.info("DEBUG_TEMP: Found header #{header_name} (exact): #{String.slice(value || "", 0, 20)}...")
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

  # Verify timestamp is recent (within 5 minutes)
  defp verify_timestamp(timestamp_str) do
    case Integer.parse(timestamp_str) do
      {timestamp, ""} ->
        current_time = System.system_time(:second)
        age = current_time - timestamp

        # Reject if older than 5 minutes or from the future
        if age > 300 do
          {:error, :timestamp_too_old}
        else
          if age < -30 do
            # Allow 30 seconds of clock skew for future timestamps
            {:error, :timestamp_from_future}
          else
            :ok
          end
        end
      _ ->
        {:error, :invalid_timestamp_format}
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

    # DEBUG_TEMP: Log signed payload construction details
    Logger.info("DEBUG_TEMP: Webhook ID: #{String.slice(webhook_id, 0, 10)}...")
    Logger.info("DEBUG_TEMP: Timestamp: #{webhook_timestamp}")
    Logger.info("DEBUG_TEMP: Signed payload length: #{byte_size(signed_payload)}")

    # Compute expected signature
    expected_signature = compute_signature(signed_payload, secret)

    # DEBUG_TEMP: Log first 5 chars of computed signature
    Logger.info("DEBUG_TEMP: Computed sig: #{String.slice(expected_signature, 0, 5)}...")

    # Parse signatures from header (may be multiple)
    signatures = parse_signatures(signature_header)

    # DEBUG_TEMP: Log received signatures (first 5 chars only)
    debug_sigs = Enum.map(signatures, fn sig -> String.slice(sig || "", 0, 5) <> "..." end)
    Logger.info("DEBUG_TEMP: Received sigs: #{inspect(debug_sigs)}")
    Logger.info("DEBUG_TEMP: Number of signatures: #{length(signatures)}")

    # Check if any signature matches (constant-time comparison)
    if verify_any_signature(signatures, expected_signature) do
      :ok
    else
      {:error, :invalid_signature}
    end
  end

  # Compute HMAC-SHA256 signature
  defp compute_signature(payload, secret) do
    # DEBUG_TEMP: Log secret length (never log the actual secret!)
    Logger.info("DEBUG_TEMP: Secret byte length: #{byte_size(secret)}")

    hmac = :crypto.mac(:hmac, :sha256, secret, payload)

    # DEBUG_TEMP: Log raw HMAC bytes (first 5 bytes only as hex)
    hex_preview = hmac |> binary_part(0, min(5, byte_size(hmac))) |> Base.encode16()
    Logger.info("DEBUG_TEMP: HMAC hex preview: #{hex_preview}")

    result = Base.encode64(hmac)

    # DEBUG_TEMP: Log encoding result
    Logger.info("DEBUG_TEMP: Base64 result preview: #{String.slice(result, 0, 10)}...")

    result
  end

  # Parse signatures from header
  defp parse_signatures(signature_header) do
    # DEBUG_TEMP: Log raw signature header before parsing
    Logger.info("DEBUG_TEMP: Raw signature header: #{String.slice(signature_header || "", 0, 50)}...")

    parsed = signature_header
    |> String.split(" ", trim: true)
    |> Enum.map(&extract_signature_value/1)
    |> Enum.filter(&(&1 != nil))

    # DEBUG_TEMP: Log parsing results
    Logger.info("DEBUG_TEMP: Parsed #{length(parsed)} signatures from header")

    parsed
  end

  # Extract signature value from versioned format (e.g., "v1,signature" or "v1=signature")
  defp extract_signature_value(signature_str) do
    # DEBUG_TEMP: Log what we're extracting from
    Logger.info("DEBUG_TEMP: Extracting from signature string: '#{String.slice(signature_str || "", 0, 30)}'...")

    result = cond do
      # Handle "v1,signature" format (Dodo's actual format)
      String.contains?(signature_str, ",") ->
        case String.split(signature_str, ",", parts: 2) do
          [version, value] ->
            # DEBUG_TEMP: Log extraction
            Logger.info("DEBUG_TEMP: Extracted '#{String.slice(value || "", 0, 10)}...' from version '#{version}'")
            String.trim(value)  # IMPORTANT: Trim any whitespace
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

    # DEBUG_TEMP: Log final result
    Logger.info("DEBUG_TEMP: Final extracted value: '#{String.slice(result || "", 0, 10)}'...")

    result
  end

  # Verify if any signature matches (constant-time)
  defp verify_any_signature(signatures, expected) do
    # DEBUG_TEMP: Log comparison details
    Logger.info("DEBUG_TEMP: Comparing #{length(signatures)} signatures")
    Logger.info("DEBUG_TEMP: Expected length: #{byte_size(expected)}")

    result = Enum.any?(signatures, fn signature ->
      # DEBUG_TEMP: Log each comparison
      sig_length = if is_binary(signature), do: byte_size(signature), else: 0
      match = secure_compare(signature, expected)
      Logger.info("DEBUG_TEMP: Comparing sig (len #{sig_length}) - match: #{match}")
      match
    end)

    Logger.info("DEBUG_TEMP: Any signature matched: #{result}")
    result
  end

  # Constant-time string comparison
  defp secure_compare(a, b) when is_binary(a) and is_binary(b) do
    if byte_size(a) == byte_size(b) do
      a_bytes = :erlang.binary_to_list(a)
      b_bytes = :erlang.binary_to_list(b)

      result = Enum.zip(a_bytes, b_bytes)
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
    signature = compute_signature(signed_payload, secret)
    "v1,#{signature}"
  end
end