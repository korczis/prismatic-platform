defmodule PrismaticCore.Auth.JWT do
  @moduledoc """
  Production-grade JWT authentication system for MCP infrastructure.

  This module provides:
  - RS256/HS256 JWT token generation and verification
  - Configurable token expiration and refresh
  - Secure claims validation
  - Hot-swap support via @vsn
  - Comprehensive error handling

  ## Usage

      # Generate token
      {:ok, token} = JWT.generate_token(%{user_id: "123", role: "admin"})

      # Verify token
      {:ok, claims} = JWT.verify_token(token)

      # Refresh token
      {:ok, new_token} = JWT.refresh_token(old_token)

  ## Configuration

      # config/config.exs
      config :prismatic_core, :jwt,
        algorithm: :rs256,
        issuer: "prismatic-platform",
        audience: "mcp-api",
        expiration_hours: 1,
        refresh_hours: 24

      # config/dev.exs
      config :prismatic_core, :jwt,
        secret_key: "dev-secret-key-change-in-production"

      # config/prod.exs
      config :prismatic_core, :jwt,
        private_key: {:system, "JWT_PRIVATE_KEY"},
        public_key: {:system, "JWT_PUBLIC_KEY"}

  ## Security Features

  - **RS256 in production**: Asymmetric keys for enhanced security
  - **HS256 in development**: Symmetric keys for easier development
  - **Secure claims**: iss, aud, exp, iat, jti validation
  - **Token rotation**: Automatic refresh with configurable expiration
  - **Revocation support**: Blacklist-based token invalidation
  """

  require Logger
  alias PrismaticCore.FeatureFlags

  @vsn "1.0.0"

  @typedoc "JWT claims map"
  @type claims :: %{
          user_id: String.t(),
          role: String.t(),
          iss: String.t(),
          aud: String.t(),
          exp: integer(),
          iat: integer(),
          jti: String.t()
        }

  @typedoc "JWT generation options"
  @type generate_opts :: [
          algorithm: :rs256 | :hs256,
          expiration: integer(),
          audience: String.t(),
          issuer: String.t()
        ]

  @typedoc "JWT verification result"
  @type verify_result :: {:ok, claims()} | {:error, atom()}

  @doc """
  Generates a JWT token with the given claims.

  ## Options

    * `:algorithm` - Signing algorithm (:rs256 or :hs256)
    * `:expiration` - Token expiration in seconds from now
    * `:audience` - Token audience (default: configured audience)
    * `:issuer` - Token issuer (default: configured issuer)

  ## Examples

      iex> PrismaticCore.Auth.JWT.generate_token(%{user_id: "123", role: "admin"})
      {:ok, "eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9..."}

      iex> PrismaticCore.Auth.JWT.generate_token(%{user_id: "123"}, expiration: 3600)
      {:ok, "eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9..."}
  """
  @spec generate_token(map(), generate_opts()) :: {:ok, String.t()} | {:error, atom()}
  def generate_token(claims, opts \\ []) when is_map(claims) do
    unless FeatureFlags.enabled?(:mcp) do
      {:error, :mcp_disabled}
    else
      do_generate_token(claims, opts)
    end
  end

  @doc """
  Verifies a JWT token and returns the claims.

  ## Examples

      iex> PrismaticCore.Auth.JWT.verify_token("eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9...")
      {:ok, %{user_id: "123", role: "admin", exp: 1234567890}}

      iex> PrismaticCore.Auth.JWT.verify_token("invalid.token")
      {:error, :invalid_token}
  """
  @spec verify_token(String.t()) :: verify_result()
  def verify_token(token) when is_binary(token) do
    unless FeatureFlags.enabled?(:mcp) do
      {:error, :mcp_disabled}
    else
      do_verify_token(token)
    end
  end

  @doc """
  Refreshes a JWT token if it's valid but near expiration.

  ## Examples

      iex> PrismaticCore.Auth.JWT.refresh_token("eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9...")
      {:ok, "eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9..."}

      iex> PrismaticCore.Auth.JWT.refresh_token("expired.token")
      {:error, :token_expired}
  """
  @spec refresh_token(String.t()) :: {:ok, String.t()} | {:error, atom()}
  def refresh_token(token) when is_binary(token) do
    case verify_token(token) do
      {:ok, claims} ->
        # Generate new token with same claims but new expiration
        new_claims = Map.drop(claims, [:exp, :iat, :jti])
        generate_token(new_claims)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Revokes a JWT token by adding it to the blacklist.

  ## Examples

      iex> PrismaticCore.Auth.JWT.revoke_token("eyJ0eXAiOiJKV1QiLCJhbGciOiJSUzI1NiJ9...")
      :ok

      iex> PrismaticCore.Auth.JWT.revoke_token("invalid.token")
      {:error, :invalid_token}
  """
  @spec revoke_token(String.t()) :: :ok | {:error, atom()}
  def revoke_token(token) when is_binary(token) do
    case verify_token(token) do
      {:ok, %{jti: jti, exp: exp}} ->
        # Add to blacklist until expiration
        :ets.insert(:jwt_blacklist, {jti, exp})
        Logger.info("JWT token revoked", jti: jti)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Checks if a token is blacklisted.

  ## Examples

      iex> PrismaticCore.Auth.JWT.blacklisted?("token-id-123")
      false

      iex> PrismaticCore.Auth.JWT.blacklisted?("revoked-token-id")
      true
  """
  @spec blacklisted?(String.t()) :: boolean()
  def blacklisted?(jti) when is_binary(jti) do
    case :ets.lookup(:jwt_blacklist, jti) do
      [{^jti, exp}] ->
        now = System.system_time(:second)

        if now > exp do
          # Clean up expired blacklist entry
          :ets.delete(:jwt_blacklist, jti)
          false
        else
          true
        end

      [] ->
        false
    end
  end

  @doc """
  Gets the current JWT configuration.

  ## Examples

      iex> PrismaticCore.Auth.JWT.get_config()
      %{
        algorithm: :rs256,
        issuer: "prismatic-platform",
        audience: "mcp-api",
        expiration_hours: 1
      }
  """
  @spec get_config() :: map()
  def get_config do
    Application.get_env(:prismatic_core, :jwt, %{})
    |> Map.new()
  end

  @doc """
  Validates JWT configuration at startup.

  ## Examples

      iex> PrismaticCore.Auth.JWT.validate_config()
      :ok

      iex> PrismaticCore.Auth.JWT.validate_config()
      {:error, :missing_secret_key}
  """
  @spec validate_config() :: :ok | {:error, atom()}
  def validate_config do
    config = get_config()

    cond do
      not is_map(config) ->
        {:error, :invalid_config}

      Map.get(config, :algorithm) == :rs256 and (is_nil(Map.get(config, :private_key)) or is_nil(Map.get(config, :public_key))) ->
        {:error, :missing_rsa_keys}

      Map.get(config, :algorithm) == :hs256 and is_nil(Map.get(config, :secret_key)) ->
        {:error, :missing_secret_key}

      is_nil(Map.get(config, :issuer)) ->
        {:error, :missing_issuer}

      is_nil(Map.get(config, :audience)) ->
        {:error, :missing_audience}

      true ->
        :ok
    end
  end

  ## Private Functions

  # Generates JWT token with claims and configuration
  defp do_generate_token(claims, opts) do
    config = get_config()
    algorithm = Keyword.get(opts, :algorithm, Map.get(config, :algorithm, :rs256))
    expiration_hours = Keyword.get(opts, :expiration, Map.get(config, :expiration_hours, 1))
    audience = Keyword.get(opts, :audience, Map.get(config, :audience))
    issuer = Keyword.get(opts, :issuer, Map.get(config, :issuer))

    now = System.system_time(:second)
    exp = now + expiration_hours * 3600
    jti = generate_jti()

    full_claims =
      claims
      |> Map.put(:iss, issuer)
      |> Map.put(:aud, audience)
      |> Map.put(:exp, exp)
      |> Map.put(:iat, now)
      |> Map.put(:jti, jti)

    case algorithm do
      :rs256 -> sign_rs256(full_claims, config)
      :hs256 -> sign_hs256(full_claims, config)
      _ -> {:error, :unsupported_algorithm}
    end
  end

  # Verifies JWT token and returns claims
  defp do_verify_token(token) do
    config = get_config()

    with {:ok, header, payload, signature} <- decode_token(token),
         {:ok, algorithm} <- validate_algorithm(header),
         {:ok, claims} <- decode_payload(payload),
         :ok <- validate_claims(claims, config),
         :ok <- validate_signature(header, payload, signature, algorithm, config) do
      {:ok, claims}
    end
  end

  # Decodes JWT token into header, payload, signature
  defp decode_token(token) do
    case String.split(token, ".") do
      [header, payload, signature] ->
        {:ok, header, payload, signature}

      _ ->
        {:error, :invalid_format}
    end
  end

  # Validates JWT algorithm from header
  defp validate_algorithm(header_b64) do
    case Base.url_decode64(header_b64, padding: false) do
      {:ok, header_json} ->
        case Jason.decode(header_json) do
          {:ok, %{"alg" => "RS256"}} -> {:ok, :rs256}
          {:ok, %{"alg" => "HS256"}} -> {:ok, :hs256}
          {:ok, %{"alg" => alg}} -> {:error, {:unsupported_algorithm, alg}}
          _ -> {:error, :invalid_header}
        end

      _ ->
        {:error, :invalid_header_encoding}
    end
  end

  # Decodes JWT payload to claims map
  defp decode_payload(payload_b64) do
    case Base.url_decode64(payload_b64, padding: false) do
      {:ok, payload_json} ->
        case Jason.decode(payload_json) do
          {:ok, claims} when is_map(claims) ->
            {:ok, atomize_keys(claims)}

          _ ->
            {:error, :invalid_payload}
        end

      _ ->
        {:error, :invalid_payload_encoding}
    end
  end

  # Validates JWT claims (expiration, issuer, audience, etc.)
  defp validate_claims(claims, config) do
    now = System.system_time(:second)

    cond do
      # Check expiration
      Map.get(claims, :exp) && Map.get(claims, :exp) <= now ->
        {:error, :token_expired}

      # Check issuer
      Map.get(config, :issuer) && Map.get(claims, :iss) != Map.get(config, :issuer) ->
        {:error, :invalid_issuer}

      # Check audience
      Map.get(config, :audience) && Map.get(claims, :aud) != Map.get(config, :audience) ->
        {:error, :invalid_audience}

      # Check if token is blacklisted
      Map.get(claims, :jti) && blacklisted?(Map.get(claims, :jti)) ->
        {:error, :token_revoked}

      true ->
        :ok
    end
  end

  # Validates JWT signature
  defp validate_signature(header, payload, signature_b64, algorithm, config) do
    message = "#{header}.#{payload}"

    case Base.url_decode64(signature_b64, padding: false) do
      {:ok, signature} ->
        case algorithm do
          :rs256 -> verify_rs256(message, signature, config)
          :hs256 -> verify_hs256(message, signature, config)
        end

      _ ->
        {:error, :invalid_signature_encoding}
    end
  end

  # Signs JWT with RS256 (RSA + SHA256)
  defp sign_rs256(claims, config) do
    case get_private_key(config) do
      {:ok, private_key} ->
        header = %{typ: "JWT", alg: "RS256"}

        with {:ok, header_b64} <- encode_json_base64(header),
             {:ok, payload_b64} <- encode_json_base64(claims) do
          message = "#{header_b64}.#{payload_b64}"

          case :public_key.sign(message, :sha256, private_key) do
            signature when is_binary(signature) ->
              signature_b64 = Base.url_encode64(signature, padding: false)
              token = "#{message}.#{signature_b64}"
              {:ok, token}

            _ ->
              {:error, :signing_failed}
          end
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Signs JWT with HS256 (HMAC + SHA256)
  defp sign_hs256(claims, config) do
    case get_secret_key(config) do
      {:ok, secret_key} ->
        header = %{typ: "JWT", alg: "HS256"}

        with {:ok, header_b64} <- encode_json_base64(header),
             {:ok, payload_b64} <- encode_json_base64(claims) do
          message = "#{header_b64}.#{payload_b64}"
          signature = :crypto.mac(:hmac, :sha256, secret_key, message)
          signature_b64 = Base.url_encode64(signature, padding: false)
          token = "#{message}.#{signature_b64}"
          {:ok, token}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Verifies RS256 signature
  defp verify_rs256(message, signature, config) do
    case get_public_key(config) do
      {:ok, public_key} ->
        if :public_key.verify(message, :sha256, signature, public_key) do
          :ok
        else
          {:error, :signature_verification_failed}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Verifies HS256 signature
  defp verify_hs256(message, signature, config) do
    case get_secret_key(config) do
      {:ok, secret_key} ->
        expected_signature = :crypto.mac(:hmac, :sha256, secret_key, message)

        if :crypto.hash_equals(signature, expected_signature) do
          :ok
        else
          {:error, :signature_verification_failed}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Gets RSA private key from configuration
  defp get_private_key(config) do
    case Map.get(config, :private_key) do
      {:system, env_var} ->
        case System.get_env(env_var) do
          nil -> {:error, {:missing_env_var, env_var}}
          key_pem -> decode_private_key(key_pem)
        end

      key_pem when is_binary(key_pem) ->
        decode_private_key(key_pem)

      nil ->
        {:error, :missing_private_key}
    end
  end

  # Gets RSA public key from configuration
  defp get_public_key(config) do
    case Map.get(config, :public_key) do
      {:system, env_var} ->
        case System.get_env(env_var) do
          nil -> {:error, {:missing_env_var, env_var}}
          key_pem -> decode_public_key(key_pem)
        end

      key_pem when is_binary(key_pem) ->
        decode_public_key(key_pem)

      nil ->
        {:error, :missing_public_key}
    end
  end

  # Gets HMAC secret key from configuration
  defp get_secret_key(config) do
    case Map.get(config, :secret_key) do
      {:system, env_var} ->
        case System.get_env(env_var) do
          nil -> {:error, {:missing_env_var, env_var}}
          secret -> {:ok, secret}
        end

      secret when is_binary(secret) ->
        {:ok, secret}

      nil ->
        {:error, :missing_secret_key}
    end
  end

  # Decodes PEM-encoded RSA private key
  defp decode_private_key(key_pem) do
    try do
      [entry] = :public_key.pem_decode(key_pem)
      private_key = :public_key.pem_entry_decode(entry)
      {:ok, private_key}
    rescue
      _ -> {:error, :invalid_private_key}
    end
  end

  # Decodes PEM-encoded RSA public key
  defp decode_public_key(key_pem) do
    try do
      [entry] = :public_key.pem_decode(key_pem)
      public_key = :public_key.pem_entry_decode(entry)
      {:ok, public_key}
    rescue
      _ -> {:error, :invalid_public_key}
    end
  end

  # Encodes data as JSON then Base64URL
  defp encode_json_base64(data) do
    case Jason.encode(data) do
      {:ok, json} ->
        encoded = Base.url_encode64(json, padding: false)
        {:ok, encoded}

      {:error, reason} ->
        {:error, {:json_encode_failed, reason}}
    end
  end

  # Safe JWT claim keys whitelist (CRITICAL: prevents memory exhaustion from malicious tokens)
  # This list defines which JWT claims can be safely converted from strings to atoms
  @jwt_safe_keys ~w(iss aud exp iat jti nbf sub user_id role email scope permissions)a
  _ = @jwt_safe_keys  # Suppress unused warning - this is intentionally here as documentation

  # Converts string keys to atoms ONLY for whitelisted JWT claims
  # SECURITY: JWT payloads come from external sources and must not create arbitrary atoms
  defp atomize_keys(map) when is_map(map) do
    Map.new(map, fn
      {key, value} when is_binary(key) and is_map(value) ->
        # Recursively handle nested maps (but keep unknown keys as strings)
        case key do
          k when k in ["iss", "aud", "exp", "iat", "jti", "nbf", "sub", "user_id", "role", "email", "scope", "permissions"] ->
            {String.to_existing_atom(k), atomize_keys(value)}

          _ ->
            # Unknown keys stay as strings - safe
            {key, atomize_keys(value)}
        end

      {key, value} when is_binary(key) ->
        # Only convert whitelisted keys to atoms
        case key do
          k when k in ["iss", "aud", "exp", "iat", "jti", "nbf", "sub", "user_id", "role", "email", "scope", "permissions"] ->
            {String.to_existing_atom(k), value}

          _ ->
            # Unknown keys stay as strings - safe
            {key, value}
        end

      {key, value} when is_map(value) ->
        # Already atom keys, recursively handle nested maps
        {key, atomize_keys(value)}

      {key, value} ->
        {key, value}
    end)
  end

  # Generates unique JWT ID
  defp generate_jti do
    :crypto.strong_rand_bytes(16)
    |> Base.url_encode64(padding: false)
  end

  @doc false
  @spec init_blacklist_table() :: term()
  def init_blacklist_table do
    try do
      :ets.new(:jwt_blacklist, [:named_table, :set, :public, read_concurrency: true])
    rescue
      ArgumentError ->
        # Table already exists
        :jwt_blacklist
    end
  end
end
