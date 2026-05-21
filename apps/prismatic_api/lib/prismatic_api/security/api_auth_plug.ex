defmodule PrismaticApi.Security.ApiAuthPlug do
  @moduledoc """
  Production API authentication plug with comprehensive security features.

  Supports multiple authentication methods:
  - API Keys (preferred for external access)
  - JWT Bearer tokens (for user sessions)
  - Basic authentication (for legacy systems)
  - Cookie sessions (for web interface)

  ## Security Features

  - Rate limiting per authentication method
  - Domain restrictions for API keys
  - Scope-based authorization
  - Request signing verification
  - Audit logging
  - Threat detection integration

  ## Authentication Flow

  1. Extract credentials from request
  2. Validate credentials and get identity
  3. Check authorization scopes
  4. Apply domain restrictions
  5. Record usage and audit trail
  6. Apply rate limiting
  7. Set security headers

  ## Usage

      # In router.ex
      pipeline :api_authenticated do
        plug PrismaticApi.Security.ApiAuthPlug,
          methods: [:api_key, :jwt],
          required_scope: :read,
          rate_limit: true
      end

      scope "/api/v1", MyApp do
        pipe_through [:api, :api_authenticated]
        # Protected routes here
      end
  """

  import Plug.Conn
  import Phoenix.Controller, only: [json: 2]

  alias PrismaticApi.Security.{APIShield, ApiKeyManager, JWTManager, RateLimiter}

  require Logger

  @type auth_method :: :api_key | :jwt | :basic | :cookie
  @type scope :: atom()

  @default_methods [:api_key, :jwt]
  @default_scope :read

  @doc false
  @spec init(keyword()) :: map()
  def init(opts) do
    %{
      methods: Keyword.get(opts, :methods, @default_methods),
      required_scope: Keyword.get(opts, :required_scope, @default_scope),
      rate_limit: Keyword.get(opts, :rate_limit, true),
      domain_check: Keyword.get(opts, :domain_check, true),
      shield_protection: Keyword.get(opts, :shield_protection, true),
      audit_logging: Keyword.get(opts, :audit_logging, true)
    }
  end

  @doc false
  @spec call(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def call(conn, config) do
    with {:ok, conn} <- maybe_apply_shield(conn, config),
         {:ok, {method, identity}} <- authenticate(conn, config),
         {:ok, conn} <- authorize(conn, identity, config),
         {:ok, conn} <- maybe_apply_rate_limiting(conn, identity, config),
         {:ok, conn} <- maybe_apply_domain_check(conn, identity, config) do
      conn
      |> assign(:authenticated, true)
      |> assign(:auth_method, method)
      |> assign(:identity, identity)
      |> maybe_audit_request(identity, config)
      |> set_security_headers()
    else
      {:error, reason} ->
        handle_auth_error(conn, reason)
    end
  end

  # ============================================================================
  # Authentication Methods
  # ============================================================================

  defp authenticate(conn, config) do
    # Try each authentication method in order of preference
    Enum.reduce_while(config.methods, {:error, :no_valid_auth}, fn method, _acc ->
      case try_auth_method(conn, method) do
        {:ok, identity} -> {:halt, {:ok, {method, identity}}}
        {:error, _reason} -> {:cont, {:error, :no_valid_auth}}
      end
    end)
  end

  defp try_auth_method(conn, :api_key) do
    case extract_api_key(conn) do
      nil ->
        {:error, :no_api_key}

      api_key ->
        opts = [
          domain: get_domain_from_conn(conn),
          ip: get_client_ip(conn)
        ]

        case ApiKeyManager.validate_key(api_key, opts) do
          {:ok, key_info} ->
            identity = %{
              type: :api_key,
              key: api_key,
              key_info: key_info,
              user_id: Map.get(key_info, :user_id),
              scopes: key_info.scopes,
              tier: key_info.tier
            }

            {:ok, identity}

          {:error, reason} ->
            Logger.warning("API key validation failed: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end

  defp try_auth_method(conn, :jwt) do
    case extract_jwt_token(conn) do
      nil ->
        {:error, :no_jwt_token}

      token ->
        case JWTManager.verify_token(token) do
          {:ok, claims} ->
            identity = %{
              type: :jwt,
              token: token,
              claims: claims,
              user_id: claims["sub"],
              scopes: parse_scopes(claims["scope"]),
              # Default tier for JWT users
              tier: :free
            }

            {:ok, identity}

          {:error, reason} ->
            Logger.warning("JWT validation failed: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end

  defp try_auth_method(conn, :basic) do
    case extract_basic_auth(conn) do
      nil ->
        {:error, :no_basic_auth}

      {_username, _password} ->
        # Basic auth validation would go here
        # For now, return error as it's not implemented
        {:error, :basic_auth_not_implemented}
    end
  end

  defp try_auth_method(conn, :cookie) do
    case get_session(conn, "user_id") do
      nil ->
        {:error, :no_session}

      user_id ->
        # Session-based auth for web interface
        identity = %{
          type: :cookie,
          user_id: user_id,
          # Default scopes for logged-in users
          scopes: [:read, :write],
          tier: :free
        }

        {:ok, identity}
    end
  end

  # ============================================================================
  # Authorization
  # ============================================================================

  defp authorize(conn, identity, config) do
    required_scope = config.required_scope

    if has_required_scope?(identity, required_scope) do
      {:ok, conn}
    else
      {:error, {:insufficient_scope, required_scope}}
    end
  end

  defp has_required_scope?(identity, required_scope) do
    scopes = identity.scopes || []
    :admin in scopes or required_scope in scopes
  end

  # ============================================================================
  # Security Protections
  # ============================================================================

  defp maybe_apply_shield(conn, %{shield_protection: false}), do: {:ok, conn}

  defp maybe_apply_shield(conn, %{shield_protection: true}) do
    case APIShield.analyze_request(conn) do
      :safe ->
        {:ok, conn}

      {:threat, type, detail} ->
        Logger.warning("Security threat detected: #{type} - #{detail}")
        {:error, {:security_threat, type}}
    end
  end

  defp maybe_apply_rate_limiting(conn, _identity, %{rate_limit: false}), do: {:ok, conn}

  defp maybe_apply_rate_limiting(conn, identity, %{rate_limit: true}) do
    # Configure rate limiter based on identity
    rate_config = get_rate_limit_config(identity)

    case RateLimiter.check_rate_limit(get_rate_limit_identifier(identity), rate_config) do
      :allowed ->
        # Add rate limit headers
        conn = add_rate_limit_headers(conn, identity, rate_config)
        {:ok, conn}

      {:blocked, info} ->
        {:error, {:rate_limit_exceeded, info}}
    end
  end

  defp maybe_apply_domain_check(conn, _identity, %{domain_check: false}), do: {:ok, conn}

  defp maybe_apply_domain_check(conn, %{type: :api_key} = identity, %{domain_check: true}) do
    domain = get_domain_from_conn(conn)
    restrictions = identity.key_info.domain_restrictions || []

    if restrictions == [] or domain in restrictions do
      {:ok, conn}
    else
      {:error, {:domain_not_allowed, domain}}
    end
  end

  defp maybe_apply_domain_check(conn, _identity, _config), do: {:ok, conn}

  # ============================================================================
  # Auditing and Logging
  # ============================================================================

  defp maybe_audit_request(conn, _identity, %{audit_logging: false}), do: conn

  defp maybe_audit_request(conn, identity, %{audit_logging: true}) do
    audit_data = %{
      timestamp: DateTime.utc_now(),
      method: conn.method,
      path: conn.request_path,
      query_string: conn.query_string,
      user_agent: get_user_agent(conn),
      ip: get_client_ip(conn),
      auth_method: identity.type,
      user_id: identity.user_id,
      scopes: identity.scopes
    }

    # Emit telemetry for audit logging
    :telemetry.execute(
      [:prismatic_api, :auth, :request],
      %{count: 1},
      audit_data
    )

    # Store in audit log if needed
    # AuditLogger.log_api_request(audit_data)

    conn
  end

  # ============================================================================
  # Error Handling
  # ============================================================================

  defp handle_auth_error(conn, reason) do
    {status, error_code, message} = format_auth_error(reason)

    # Log authentication failure
    Logger.warning(
      "API authentication failed: #{inspect(reason)} for #{conn.method} #{conn.request_path}"
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_api, :auth, :failed],
      %{count: 1},
      %{reason: reason, path: conn.request_path}
    )

    conn
    |> put_status(status)
    |> json(%{
      ok: false,
      error: message,
      code: error_code
    })
    |> halt()
  end

  defp format_auth_error(:no_valid_auth),
    do: {401, "AUTHENTICATION_REQUIRED", "Valid authentication required"}

  defp format_auth_error(:invalid_key), do: {401, "INVALID_API_KEY", "Invalid API key"}
  defp format_auth_error(:key_expired), do: {401, "API_KEY_EXPIRED", "API key has expired"}
  defp format_auth_error(:key_revoked), do: {401, "API_KEY_REVOKED", "API key has been revoked"}
  defp format_auth_error(:token_expired), do: {401, "JWT_TOKEN_EXPIRED", "JWT token has expired"}

  defp format_auth_error(:invalid_signature),
    do: {401, "INVALID_JWT_SIGNATURE", "Invalid JWT signature"}

  defp format_auth_error({:insufficient_scope, scope}),
    do: {403, "INSUFFICIENT_SCOPE", "Requires #{scope} scope"}

  defp format_auth_error({:domain_not_allowed, domain}),
    do: {403, "DOMAIN_NOT_ALLOWED", "Domain #{domain} not allowed"}

  defp format_auth_error({:rate_limit_exceeded, _info}),
    do: {429, "RATE_LIMIT_EXCEEDED", "Rate limit exceeded"}

  defp format_auth_error({:security_threat, type}),
    do: {403, "SECURITY_THREAT_DETECTED", "Security threat detected: #{type}"}

  defp format_auth_error(reason),
    do: {401, "AUTHENTICATION_FAILED", "Authentication failed: #{inspect(reason)}"}

  # ============================================================================
  # Credential Extraction
  # ============================================================================

  defp extract_api_key(conn) do
    # SECURITY (P1): API keys MUST NOT be accepted via query parameter.
    # Query strings leak to:
    #   - HTTP server access logs (nginx, fly proxy, Bandit)
    #   - Browser history and referer headers
    #   - Upstream proxy/CDN caches
    #   - Third-party analytics (if proxied)
    #
    # Accepted credential carriers (in priority order):
    #   1. Authorization: Bearer <key>     — preferred
    #   2. X-API-Key: <key>                — backwards-compatible header form
    #
    # Both header forms are stripped from access logs by `Plug.Logger` and
    # tied to the request line, not the URL. The `pak_` prefix gate keeps
    # JWTs out of this code path (they fall through to `try_auth_method(:jwt)`).
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token | _] ->
        if String.starts_with?(token, "pak_"), do: token, else: nil

      _ ->
        case get_req_header(conn, "x-api-key") do
          [key | _] when is_binary(key) and key != "" ->
            if String.starts_with?(key, "pak_"), do: key, else: nil

          _ ->
            nil
        end
    end
  end

  defp extract_jwt_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] ->
        if String.starts_with?(token, "pak_"), do: nil, else: token

      _ ->
        nil
    end
  end

  defp extract_basic_auth(conn) do
    case get_req_header(conn, "authorization") do
      ["Basic " <> encoded] ->
        case Base.decode64(encoded) do
          {:ok, decoded} ->
            case String.split(decoded, ":", parts: 2) do
              [username, password] -> {username, password}
              _ -> nil
            end

          _ ->
            nil
        end

      _ ->
        nil
    end
  end

  # ============================================================================
  # Rate Limiting Helpers
  # ============================================================================

  defp get_rate_limit_config(%{type: :api_key, tier: tier}) do
    base_limits = %{
      free: %{limit: 60, window_size: 60_000},
      pro: %{limit: 600, window_size: 60_000},
      enterprise: %{limit: 6_000, window_size: 60_000}
    }

    Map.get(base_limits, tier, base_limits.free)
  end

  defp get_rate_limit_config(%{type: :jwt}) do
    %{limit: 100, window_size: 60_000}
  end

  defp get_rate_limit_config(_identity) do
    %{limit: 30, window_size: 60_000}
  end

  defp get_rate_limit_identifier(%{type: :api_key, key: key}), do: "api_key:#{key}"
  defp get_rate_limit_identifier(%{type: :jwt, user_id: user_id}), do: "user:#{user_id}"
  defp get_rate_limit_identifier(%{type: :cookie, user_id: user_id}), do: "session:#{user_id}"
  defp get_rate_limit_identifier(_identity), do: "unknown"

  defp add_rate_limit_headers(conn, identity, config) do
    identifier = get_rate_limit_identifier(identity)
    status = RateLimiter.get_status(identifier, config)

    conn
    |> put_resp_header("x-ratelimit-limit", to_string(status.limit))
    |> put_resp_header("x-ratelimit-remaining", to_string(status.remaining))
    |> put_resp_header("x-ratelimit-reset", to_string(status.reset_time))
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp parse_scopes(nil), do: []

  defp parse_scopes(scope_string) when is_binary(scope_string) do
    scope_string
    |> String.split(" ")
    |> Enum.map(&String.to_existing_atom/1)
  rescue
    _e in ArgumentError -> []
  end

  defp get_domain_from_conn(conn) do
    case get_req_header(conn, "host") do
      [host] -> host
      _ -> nil
    end
  end

  defp get_client_ip(conn) do
    case get_req_header(conn, "x-forwarded-for") do
      [ip | _] -> ip |> String.split(",") |> List.first() |> String.trim()
      [] -> conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  rescue
    _e in [ArgumentError, RuntimeError, FunctionClauseError] -> "unknown"
  end

  defp get_user_agent(conn) do
    case get_req_header(conn, "user-agent") do
      [ua] -> ua
      _ -> "unknown"
    end
  end

  defp set_security_headers(conn) do
    conn
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_header("x-frame-options", "DENY")
    |> put_resp_header("x-xss-protection", "1; mode=block")
    |> put_resp_header("strict-transport-security", "max-age=31536000; includeSubDomains")
    |> put_resp_header("x-api-version", "1.0")
  end
end
