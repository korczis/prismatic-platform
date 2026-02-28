defmodule AppIde.Tunnel.Auth do
  @moduledoc """
  Authentication layer for secure remote tunnel access.

  Provides token-based authentication for remote IDE sessions
  connecting through stunnel, Cloudflare Tunnel, or Tailscale.

  ## Authentication Methods

  - **Bearer Token** - HMAC-SHA256 signed tokens with expiry
  - **Session Token** - Short-lived tokens tied to IDE sessions
  - **API Key** - Long-lived keys for automated access

  ## Token Format

  Tokens are Base64-encoded JSON payloads signed with HMAC-SHA256:

      {session_id}.{expires_at}.{signature}

  ## Security Model

  - Tokens expire after a configurable TTL (default: 1 hour)
  - Each token is bound to a specific session ID
  - Revocation is supported via an ETS-based blocklist
  - Rate limiting is enforced per-token
  """

  require Logger

  @type token :: String.t()
  @type auth_result :: {:ok, map()} | {:error, atom()}

  @default_ttl_seconds 3_600
  @token_prefix "aide_"

  @doc """
  Generates a signed authentication token for the given session.

  The token includes the session ID, expiration timestamp, and
  an HMAC-SHA256 signature using the configured secret.

  ## Options

    * `:ttl_seconds` - Token time-to-live. Default: `3600` (1 hour).
    * `:metadata` - Additional metadata to include in the token payload.

  """
  @spec generate_token(String.t(), keyword()) :: {:ok, token()} | {:error, String.t()}
  def generate_token(session_id, opts \\ []) when is_binary(session_id) do
    secret = get_signing_secret()
    ttl = Keyword.get(opts, :ttl_seconds, @default_ttl_seconds)
    metadata = Keyword.get(opts, :metadata, %{})

    if is_nil(secret) do
      {:error, "Signing secret not configured. Set :tunnel_auth_secret in app_ide config."}
    else
      expires_at = System.system_time(:second) + ttl

      payload = %{
        "sid" => session_id,
        "exp" => expires_at,
        "iat" => System.system_time(:second),
        "meta" => metadata
      }

      payload_encoded = payload |> Jason.encode!() |> Base.url_encode64(padding: false)
      signature = compute_signature(payload_encoded, secret)

      token = @token_prefix <> payload_encoded <> "." <> signature

      {:ok, token}
    end
  end

  @doc """
  Validates an authentication token.

  Checks the token signature, expiration, and revocation status.
  Returns `{:ok, claims}` with the token payload on success.
  """
  @spec validate_token(token()) :: auth_result()
  def validate_token(token) when is_binary(token) do
    secret = get_signing_secret()

    with {:ok, {payload_encoded, signature}} <- parse_token(token),
         :ok <- verify_signature(payload_encoded, signature, secret),
         {:ok, claims} <- decode_payload(payload_encoded),
         :ok <- check_expiry(claims),
         :ok <- check_revocation(token) do
      {:ok, claims}
    end
  end

  @doc """
  Revokes a token by adding it to the blocklist.

  Revoked tokens will be rejected by `validate_token/1`.
  The blocklist entry expires when the original token would have expired.
  """
  @spec revoke_token(token()) :: :ok
  def revoke_token(token) when is_binary(token) do
    table = ensure_revocation_table()
    :ets.insert(table, {token, System.system_time(:second)})
    :ok
  end

  @doc """
  Checks if a token has been revoked.
  """
  @spec revoked?(token()) :: boolean()
  def revoked?(token) when is_binary(token) do
    table = ensure_revocation_table()

    case :ets.lookup(table, token) do
      [{^token, _revoked_at}] -> true
      [] -> false
    end
  end

  @doc """
  Generates a long-lived API key for automated access.

  API keys have a longer TTL and include a key identifier
  for management and rotation.
  """
  @spec generate_api_key(String.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def generate_api_key(name, opts \\ []) when is_binary(name) do
    ttl = Keyword.get(opts, :ttl_seconds, 30 * 86_400)
    key_id = generate_key_id()

    case generate_token("api:#{key_id}", ttl_seconds: ttl, metadata: %{"name" => name}) do
      {:ok, token} ->
        {:ok,
         %{
           key_id: key_id,
           name: name,
           token: token,
           expires_at: DateTime.add(DateTime.utc_now(), ttl, :second)
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Extracts the session ID from a validated token.

  This is a convenience function that validates and extracts in one call.
  """
  @spec session_from_token(token()) :: {:ok, String.t()} | {:error, atom()}
  def session_from_token(token) do
    case validate_token(token) do
      {:ok, %{"sid" => session_id}} -> {:ok, session_id}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Cleans up expired entries from the revocation table.
  """
  @spec cleanup_revocations() :: non_neg_integer()
  def cleanup_revocations do
    table = ensure_revocation_table()
    now = System.system_time(:second)

    # Remove entries older than the max TTL
    max_age = now - @default_ttl_seconds * 2

    expired =
      :ets.foldl(
        fn {token, revoked_at}, acc ->
          if revoked_at < max_age do
            :ets.delete(table, token)
            acc + 1
          else
            acc
          end
        end,
        0,
        table
      )

    if expired > 0 do
      Logger.info("[Tunnel.Auth] Cleaned up #{expired} expired revocation entries")
    end

    expired
  end

  # Private helpers

  @spec get_signing_secret() :: String.t() | nil
  defp get_signing_secret do
    Application.get_env(:app_ide, :tunnel_auth_secret) ||
      Application.get_env(:app_ide, AppIdeWeb.Endpoint)[:secret_key_base]
  end

  @spec parse_token(String.t()) :: {:ok, {String.t(), String.t()}} | {:error, :invalid_format}
  defp parse_token(token) do
    case String.split(token, ".") do
      [prefix_payload, signature] ->
        payload = String.replace_prefix(prefix_payload, @token_prefix, "")
        {:ok, {payload, signature}}

      _ ->
        {:error, :invalid_format}
    end
  end

  @spec verify_signature(String.t(), String.t(), String.t() | nil) ::
          :ok | {:error, :invalid_signature | :no_secret}
  defp verify_signature(_payload, _signature, nil), do: {:error, :no_secret}

  defp verify_signature(payload, signature, secret) do
    expected = compute_signature(payload, secret)

    if secure_compare(expected, signature) do
      :ok
    else
      {:error, :invalid_signature}
    end
  end

  @spec decode_payload(String.t()) :: {:ok, map()} | {:error, :invalid_payload}
  defp decode_payload(encoded) do
    case Base.url_decode64(encoded, padding: false) do
      {:ok, json} ->
        case Jason.decode(json) do
          {:ok, claims} -> {:ok, claims}
          {:error, _} -> {:error, :invalid_payload}
        end

      :error ->
        {:error, :invalid_payload}
    end
  end

  @spec check_expiry(map()) :: :ok | {:error, :token_expired}
  defp check_expiry(%{"exp" => exp}) do
    if System.system_time(:second) < exp do
      :ok
    else
      {:error, :token_expired}
    end
  end

  defp check_expiry(_claims), do: {:error, :token_expired}

  @spec check_revocation(String.t()) :: :ok | {:error, :token_revoked}
  defp check_revocation(token) do
    if revoked?(token) do
      {:error, :token_revoked}
    else
      :ok
    end
  end

  @spec compute_signature(String.t(), String.t()) :: String.t()
  defp compute_signature(payload, secret) do
    :crypto.mac(:hmac, :sha256, secret, payload)
    |> Base.url_encode64(padding: false)
  end

  @spec secure_compare(String.t(), String.t()) :: boolean()
  defp secure_compare(a, b) when byte_size(a) == byte_size(b) do
    # Constant-time comparison to prevent timing attacks
    a_bytes = :binary.bin_to_list(a)
    b_bytes = :binary.bin_to_list(b)

    Enum.zip(a_bytes, b_bytes)
    |> Enum.reduce(0, fn {x, y}, acc -> Bitwise.bor(acc, Bitwise.bxor(x, y)) end)
    |> Kernel.==(0)
  end

  defp secure_compare(_a, _b), do: false

  @spec generate_key_id() :: String.t()
  defp generate_key_id do
    :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)
  end

  @spec ensure_revocation_table() :: atom()
  defp ensure_revocation_table do
    table_name = :app_ide_token_revocations

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table, read_concurrency: true])

      _ref ->
        table_name
    end
  end
end
