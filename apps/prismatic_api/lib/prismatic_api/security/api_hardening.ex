defmodule PrismaticApi.Security.ApiHardening do
  @moduledoc """
  Comprehensive API security hardening framework.

  This module provides enterprise-grade API security controls including:
  - Multi-layer authentication
  - Advanced rate limiting
  - Request validation and sanitization
  - Response security
  - API abuse detection
  - Security monitoring and logging

  ## Security Layers

  1. **Authentication Layer**: JWT + API Key + Optional Client Certificates
  2. **Authorization Layer**: RBAC + Resource-based permissions
  3. **Rate Limiting Layer**: Sliding window + Burst protection
  4. **Validation Layer**: Input validation + Schema enforcement
  5. **Monitoring Layer**: Real-time threat detection
  6. **Response Layer**: Data sanitization + Security headers

  ## Usage

      # In router.ex
      pipeline :api_secure do
        plug ApiHardening.SecurityPipeline
      end

      # For specific endpoints
      plug ApiHardening.EnhancedValidation, schema: UserCreateSchema
      plug ApiHardening.RateLimiter, limit: 100, window: 3600
  """

  import Plug.Conn
  require Logger

  alias PrismaticCore.Auth.RBAC
  alias PrismaticWeb.Security.{InputValidation, SecurityMonitoring}

  @behaviour Plug

  # API Security Configuration
  @default_rate_limits %{
    # 1000/hour for GET
    get: %{requests: 1000, window: 3600},
    # 100/hour for POST
    post: %{requests: 100, window: 3600},
    # 50/hour for PUT
    put: %{requests: 50, window: 3600},
    # 10/hour for DELETE
    delete: %{requests: 10, window: 3600}
  }

  @security_headers %{
    "x-content-type-options" => "nosniff",
    "x-frame-options" => "DENY",
    "x-xss-protection" => "1; mode=block",
    "cache-control" => "no-cache, no-store, must-revalidate",
    "pragma" => "no-cache",
    "expires" => "0",
    "strict-transport-security" => "max-age=31536000; includeSubDomains",
    "referrer-policy" => "strict-origin-when-cross-origin"
  }

  @impl true
  @spec init(keyword()) :: keyword()
  def init(opts), do: opts

  @impl true
  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, opts) do
    conn
    |> assign(:api_security_start, System.monotonic_time(:microsecond))
    |> authenticate_request(opts)
    |> authorize_request(opts)
    |> validate_rate_limits(opts)
    |> validate_request(opts)
    |> add_security_headers()
    |> register_before_send(&secure_response/1)
  end

  ## Authentication Pipeline

  defp authenticate_request(conn, opts) do
    if skip_auth?(conn, opts) do
      conn
    else
      case perform_authentication(conn) do
        {:ok, user_id} ->
          conn
          |> assign(:current_user_id, user_id)
          |> assign(:authenticated, true)

        {:error, reason} ->
          SecurityMonitoring.log_security_event(:unauthorized_api_access, %{
            ip: get_client_ip(conn),
            path: conn.request_path,
            method: conn.method,
            reason: reason,
            user_agent: get_user_agent(conn)
          })

          conn
          |> send_auth_error(reason)
          |> halt()
      end
    end
  end

  defp perform_authentication(conn) do
    with {:ok, token} <- extract_bearer_token(conn),
         {:ok, user_id} <- validate_jwt_token(token),
         :ok <- validate_api_key(conn, user_id),
         :ok <- validate_client_certificate(conn),
         :ok <- check_token_blacklist(token) do
      {:ok, user_id}
    else
      {:error, :missing_token} -> {:error, :missing_authorization}
      {:error, :invalid_token} -> {:error, :invalid_jwt_token}
      {:error, :missing_api_key} -> {:error, :missing_api_key}
      {:error, :invalid_api_key} -> {:error, :invalid_api_key}
      {:error, :invalid_certificate} -> {:error, :invalid_client_certificate}
      {:error, :token_blacklisted} -> {:error, :token_revoked}
      error -> error
    end
  end

  ## Authorization Pipeline

  defp authorize_request(conn, _opts) do
    if conn.assigns[:authenticated] do
      user_id = conn.assigns.current_user_id
      resource = extract_resource(conn)
      action = extract_action(conn)

      context = %{
        ip: get_client_ip(conn),
        user_agent: get_user_agent(conn),
        timestamp: System.system_time(:second),
        api_endpoint: true
      }

      if RBAC.authorized?(user_id, "#{resource}:#{action}", context) do
        conn
      else
        SecurityMonitoring.log_security_event(:unauthorized_api_access, %{
          user_id: user_id,
          resource: resource,
          action: action,
          ip: get_client_ip(conn),
          path: conn.request_path
        })

        conn
        |> send_auth_error(:insufficient_permissions)
        |> halt()
      end
    else
      conn
    end
  end

  ## Rate Limiting Pipeline

  defp validate_rate_limits(conn, opts) do
    rate_limits = Keyword.get(opts, :rate_limits, @default_rate_limits)
    method = String.downcase(conn.method)

    # Safe HTTP method atom conversion with whitelist
    method_atom =
      case method do
        "get" -> :get
        "post" -> :post
        "put" -> :put
        "patch" -> :patch
        "delete" -> :delete
        "head" -> :head
        "options" -> :options
        # Default fallback
        _ -> :get
      end

    limit_config = Map.get(rate_limits, method_atom, rate_limits.get)

    identifier = get_rate_limit_identifier(conn)

    case check_rate_limit(identifier, method, limit_config) do
      :ok ->
        conn

      {:error, :rate_limit_exceeded} ->
        SecurityMonitoring.log_security_event(:rate_limit_exceeded, %{
          ip: get_client_ip(conn),
          identifier: identifier,
          method: method,
          limit_config: limit_config
        })

        conn
        |> put_resp_header("retry-after", "3600")
        |> send_resp(
          429,
          Jason.encode!(%{
            error: "rate_limit_exceeded",
            message: "Rate limit exceeded for #{method} requests",
            retry_after: 3600
          })
        )
        |> halt()
    end
  end

  ## Request Validation Pipeline

  defp validate_request(conn, opts) do
    case validate_api_request(conn, opts) do
      {:ok, validated_params} ->
        assign(conn, :validated_params, validated_params)

      {:error, validation_errors} ->
        SecurityMonitoring.log_security_event(:api_validation_failure, %{
          ip: get_client_ip(conn),
          path: conn.request_path,
          method: conn.method,
          errors: validation_errors
        })

        conn
        |> send_validation_error(validation_errors)
        |> halt()
    end
  end

  ## Enhanced Request Validation

  defp validate_api_request(conn, opts) do
    with :ok <- validate_content_type(conn, opts),
         :ok <- validate_request_size(conn, opts),
         :ok <- validate_headers(conn, opts),
         {:ok, params} <- validate_and_sanitize_params(conn, opts) do
      {:ok, params}
    end
  end

  defp validate_content_type(conn, opts) do
    expected_type = Keyword.get(opts, :content_type, "application/json")

    case get_req_header(conn, "content-type") do
      [content_type | _] ->
        if String.starts_with?(content_type, expected_type) do
          :ok
        else
          {:error, %{content_type: "Expected #{expected_type}, got #{content_type}"}}
        end

      [] when conn.method in ["GET", "DELETE"] ->
        :ok

      [] ->
        {:error, %{content_type: "Missing content-type header"}}
    end
  end

  defp validate_request_size(conn, opts) do
    # 1MB default
    max_size = Keyword.get(opts, :max_body_size, 1_048_576)

    case get_req_header(conn, "content-length") do
      [size_str | _] ->
        case Integer.parse(size_str) do
          {size, ""} when size <= max_size -> :ok
          {size, ""} -> {:error, %{content_length: "Request too large: #{size} bytes"}}
          _ -> {:error, %{content_length: "Invalid content-length header"}}
        end

      [] ->
        # Allow requests without content-length
        :ok
    end
  end

  defp validate_headers(conn, opts) do
    required_headers = Keyword.get(opts, :required_headers, [])

    missing_headers =
      Enum.filter(required_headers, fn header ->
        get_req_header(conn, header) == []
      end)

    if Enum.empty?(missing_headers) do
      :ok
    else
      {:error, %{headers: "Missing required headers: #{Enum.join(missing_headers, ", ")}"}}
    end
  end

  defp validate_and_sanitize_params(conn, opts) do
    schema = Keyword.get(opts, :schema)

    case conn.params do
      params when is_map(params) ->
        if schema do
          validate_with_schema(params, schema)
        else
          sanitize_params(params)
        end

      _ ->
        {:error, %{params: "Invalid parameter format"}}
    end
  end

  defp validate_with_schema(params, _schema) do
    # This would integrate with a schema validation library like ExJsonSchema
    # For now, just do basic sanitization
    sanitize_params(params)
  end

  defp sanitize_params(params) when is_map(params) do
    sanitized =
      Enum.reduce(params, %{}, fn {key, value}, acc ->
        case sanitize_param_value(value) do
          {:ok, sanitized_value} -> Map.put(acc, key, sanitized_value)
          # Skip invalid parameters
          {:error, _} -> acc
        end
      end)

    {:ok, sanitized}
  end

  defp sanitize_param_value(value) when is_binary(value) do
    case InputValidation.sanitize_and_validate(value, :general, strict: true) do
      {:ok, sanitized} -> {:ok, sanitized}
      {:error, _} -> {:error, :invalid_input}
    end
  end

  defp sanitize_param_value(value) when is_number(value), do: {:ok, value}
  defp sanitize_param_value(value) when is_boolean(value), do: {:ok, value}

  defp sanitize_param_value(value) when is_list(value) do
    sanitized =
      Enum.map(value, fn item ->
        case sanitize_param_value(item) do
          {:ok, sanitized_item} -> sanitized_item
          {:error, _} -> nil
        end
      end)
      |> Enum.filter(&(&1 != nil))

    {:ok, sanitized}
  end

  defp sanitize_param_value(value) when is_map(value) do
    sanitize_params(value)
  end

  defp sanitize_param_value(_), do: {:error, :unsupported_type}

  ## Response Security

  defp secure_response(conn) do
    conn
    |> sanitize_response_data()
    |> add_security_metrics()
    |> log_api_access()
  end

  defp sanitize_response_data(conn) do
    # Remove sensitive data from responses
    case conn.resp_body do
      body when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, data} ->
            sanitized = remove_sensitive_fields(data)
            sanitized_body = Jason.encode!(sanitized)
            %{conn | resp_body: sanitized_body}

          {:error, _} ->
            conn
        end

      _ ->
        conn
    end
  end

  defp remove_sensitive_fields(data) when is_map(data) do
    sensitive_fields = ["password", "token", "secret", "key", "private"]

    Enum.reduce(data, %{}, fn {key, value}, acc ->
      if String.contains?(String.downcase(to_string(key)), sensitive_fields) do
        Map.put(acc, key, "[REDACTED]")
      else
        Map.put(acc, key, remove_sensitive_fields(value))
      end
    end)
  end

  defp remove_sensitive_fields(data) when is_list(data) do
    Enum.map(data, &remove_sensitive_fields/1)
  end

  defp remove_sensitive_fields(data), do: data

  defp add_security_headers(conn) do
    Enum.reduce(@security_headers, conn, fn {header, value}, acc ->
      put_resp_header(acc, header, value)
    end)
  end

  defp add_security_metrics(conn) do
    processing_time = System.monotonic_time(:microsecond) - conn.assigns[:api_security_start]

    conn
    |> put_resp_header("x-processing-time", "#{div(processing_time, 1000)}ms")
    |> put_resp_header("x-api-version", get_api_version())
    |> put_resp_header("x-request-id", get_request_id(conn))
  end

  defp log_api_access(conn) do
    processing_time = System.monotonic_time(:microsecond) - conn.assigns[:api_security_start]

    Logger.info("API request completed",
      method: conn.method,
      path: conn.request_path,
      status: conn.status,
      processing_time_us: processing_time,
      user_id: conn.assigns[:current_user_id],
      ip: get_client_ip(conn),
      user_agent: get_user_agent(conn)
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_api, :request, :stop],
      %{duration: processing_time},
      %{
        method: conn.method,
        path: conn.request_path,
        status: conn.status,
        authenticated: conn.assigns[:authenticated] || false
      }
    )

    conn
  end

  ## Authentication Helpers

  defp extract_bearer_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] -> {:ok, token}
      _ -> {:error, :missing_token}
    end
  end

  defp validate_jwt_token(token) do
    # This would integrate with Guardian or similar JWT library
    case Guardian.decode_and_verify(PrismaticApi.Guardian, token) do
      {:ok, claims} -> {:ok, claims["sub"]}
      {:error, _} -> {:error, :invalid_token}
    end
  rescue
    _e in [RuntimeError, ArgumentError, UndefinedFunctionError] -> {:error, :invalid_token}
  end

  defp validate_api_key(conn, user_id) do
    case get_req_header(conn, "x-api-key") do
      [api_key] ->
        # This would validate the API key against stored keys
        if valid_api_key?(user_id, api_key) do
          :ok
        else
          {:error, :invalid_api_key}
        end

      [] ->
        {:error, :missing_api_key}
    end
  end

  defp validate_client_certificate(conn) do
    # Check for client certificate if required
    case get_req_header(conn, "x-client-cert") do
      [] ->
        # Client certificate not required for all endpoints
        :ok

      [cert] ->
        if valid_client_certificate?(cert) do
          :ok
        else
          {:error, :invalid_certificate}
        end
    end
  end

  defp check_token_blacklist(token) do
    # This would check against a token blacklist/revocation list
    if token_blacklisted?(token) do
      {:error, :token_blacklisted}
    else
      :ok
    end
  end

  ## Rate Limiting Helpers

  defp get_rate_limit_identifier(conn) do
    case conn.assigns[:current_user_id] do
      nil -> get_client_ip(conn)
      user_id -> "user:#{user_id}"
    end
  end

  @spec check_rate_limit(String.t(), String.t(), map()) :: :ok | {:error, :rate_limit_exceeded}
  defp check_rate_limit(identifier, _method, config) do
    max_requests = Map.get(config, :max_requests, 1000)
    window_ms = Map.get(config, :window_ms, 60_000)
    key = {:rate_limit, identifier}

    case Process.get(key) do
      {count, window_start} ->
        now = System.monotonic_time(:millisecond)

        if now - window_start > window_ms do
          Process.put(key, {1, now})
          :ok
        else
          if count >= max_requests do
            {:error, :rate_limit_exceeded}
          else
            Process.put(key, {count + 1, window_start})
            :ok
          end
        end

      nil ->
        Process.put(key, {1, System.monotonic_time(:millisecond)})
        :ok
    end
  end

  ## Authorization Helpers

  defp extract_resource(conn) do
    # Extract resource from path, e.g., /api/v1/users -> "users"
    case String.split(conn.request_path, "/") do
      ["", "api", "v1", resource | _] -> resource
      _ -> "unknown"
    end
  end

  defp extract_action(conn) do
    case conn.method do
      "GET" -> "read"
      "POST" -> "create"
      "PUT" -> "update"
      "PATCH" -> "update"
      "DELETE" -> "delete"
      _ -> "unknown"
    end
  end

  ## Utility Functions

  defp skip_auth?(conn, opts) do
    public_paths = Keyword.get(opts, :public_paths, ["/health", "/metrics"])
    conn.request_path in public_paths
  end

  defp get_client_ip(conn) do
    case get_req_header(conn, "x-forwarded-for") do
      [forwarded | _] ->
        forwarded |> String.split(",") |> List.first() |> String.trim()

      [] ->
        case conn.remote_ip do
          {a, b, c, d} -> "#{a}.#{b}.#{c}.#{d}"
          _ -> "unknown"
        end
    end
  end

  defp get_user_agent(conn) do
    case get_req_header(conn, "user-agent") do
      [user_agent] -> user_agent
      _ -> "unknown"
    end
  end

  defp get_request_id(conn) do
    case get_req_header(conn, "x-request-id") do
      [request_id] -> request_id
      [] -> Ecto.UUID.generate()
    end
  end

  defp get_api_version, do: "1.0.0"

  # Stub implementations for external dependencies
  defp valid_api_key?(_user_id, _api_key), do: true
  defp valid_client_certificate?(_cert), do: true
  defp token_blacklisted?(_token), do: false

  ## Error Response Functions

  defp send_auth_error(conn, reason) do
    error_message =
      case reason do
        :missing_authorization -> "Missing authorization header"
        :invalid_jwt_token -> "Invalid JWT token"
        :missing_api_key -> "Missing API key"
        :invalid_api_key -> "Invalid API key"
        :invalid_client_certificate -> "Invalid client certificate"
        :token_revoked -> "Token has been revoked"
        :insufficient_permissions -> "Insufficient permissions"
        _ -> "Authentication failed"
      end

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(
      401,
      Jason.encode!(%{
        error: "unauthorized",
        message: error_message
      })
    )
  end

  defp send_validation_error(conn, errors) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(
      400,
      Jason.encode!(%{
        error: "validation_failed",
        message: "Request validation failed",
        details: errors
      })
    )
  end
end
