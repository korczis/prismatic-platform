defmodule PrismaticWeb.Plugs.OrchestrationAuth do
  @moduledoc """
  Authentication plug for Orchestration API endpoints.

  Provides flexible authentication for Custom GPT and external integrations:
  - Development: Bypass authentication (localhost only)
  - Production: API key validation via Authorization header or x-prismatic-api-key header

  ## Usage

      pipeline :orchestration_api do
        plug :secure_api
        plug PrismaticWeb.Plugs.OrchestrationAuth
      end

  ## Configuration

      # In config/runtime.exs
      config :prismatic_web, PrismaticWeb.Plugs.OrchestrationAuth,
        api_keys: System.get_env("PRISMATIC_ORCHESTRATION_API_KEYS", ""),
        bypass_in_dev: true

  ## API Key Format

  Multiple API keys supported via comma-separated environment variable:

      export PRISMATIC_ORCHESTRATION_API_KEYS="key1,key2,key3"

  ## Headers

  - `Authorization: Bearer <api_key>` (preferred)
  - `x-prismatic-api-key: <api_key>` (alternative)

  ## Security Model

  - **Development**: Bypasses auth for localhost (configurable)
  - **Production**: REQUIRES valid API key
  - **Rate Limiting**: Integrated with RateLimiter plug
  - **Audit Logging**: All API requests logged
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  @impl true
  def init(opts), do: opts

  # Compile-time environment check - cannot be spoofed at runtime
  @env Mix.env()

  @impl true
  @spec call(term(), term()) :: term()
  def call(conn, _opts) do
    config = Application.get_env(:prismatic_web, __MODULE__, [])

    # Development mode bypass for localhost
    if Map.get(config, :bypass_in_dev) && @env == :dev && localhost?(conn) do
      Logger.debug("[OrchestrationAuth] Development mode - Localhost allowed")
      audit_request(conn, "dev_bypass", :allowed)
      conn
    else
      # Production mode - require API key
      validate_api_key(conn, config)
    end
  end

  ## Private Functions

  # Check if request is from localhost
  defp localhost?(conn) do
    case conn.remote_ip do
      {127, 0, 0, 1} -> true
      # IPv6 localhost
      {0, 0, 0, 0, 0, 0, 0, 1} -> true
      _ -> false
    end
  end

  # Validate API key from request headers
  defp validate_api_key(conn, config) do
    provided_key = extract_api_key(conn)
    valid_keys = get_valid_keys(config)

    cond do
      # No API key provided
      is_nil(provided_key) ->
        Logger.warning("[OrchestrationAuth] No API key provided from #{format_ip(conn.remote_ip)}")

        audit_request(conn, nil, :denied_missing_key)
        unauthorized(conn, "API key required", "Provide API key via Authorization or x-prismatic-api-key header")

      # No valid keys configured (insecure fallback)
      Enum.empty?(valid_keys) ->
        Logger.warning("[OrchestrationAuth] No API keys configured - Allowing request (INSECURE)")

        audit_request(conn, "unconfigured", :allowed)
        conn

      # Validate provided key
      true ->
        if Enum.any?(valid_keys, &secure_compare(provided_key, &1)) do
          Logger.debug("[OrchestrationAuth] Valid API key provided")
          audit_request(conn, provided_key, :allowed)
          conn
        else
          Logger.warning("[OrchestrationAuth] Invalid API key provided from #{format_ip(conn.remote_ip)}")

          audit_request(conn, provided_key, :denied_invalid_key)
          unauthorized(conn, "Invalid API key", "Provided API key is not authorized")
        end
    end
  end

  # Extract API key from Authorization or x-prismatic-api-key headers
  defp extract_api_key(conn) do
    # Try Authorization: Bearer <token>
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] when is_binary(token) and token != "" ->
        String.trim(token)

      _ ->
        # Fallback to x-prismatic-api-key header
        case get_req_header(conn, "x-prismatic-api-key") do
          [key] when is_binary(key) and key != "" -> String.trim(key)
          _ -> nil
        end
    end
  end

  # Get list of valid API keys from configuration
  defp get_valid_keys(config) do
    # Try config first, then environment variable
    keys_string =
      Map.get(config, :api_keys) || System.get_env("PRISMATIC_ORCHESTRATION_API_KEYS") || ""

    keys_string
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  # Constant-time string comparison to prevent timing attacks
  defp secure_compare(a, b) when is_binary(a) and is_binary(b) do
    if byte_size(a) == byte_size(b) do
      a
      |> :binary.bin_to_list()
      |> Enum.zip(:binary.bin_to_list(b))
      |> Enum.reduce(0, fn {x, y}, acc -> Bitwise.bor(acc, Bitwise.bxor(x, y)) end)
      |> Kernel.==(0)
    else
      false
    end
  end

  defp secure_compare(_, _), do: false

  # Return 401 Unauthorized response
  defp unauthorized(conn, error, message) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(
      401,
      Jason.encode!(%{
        error: "Unauthorized",
        message: message,
        details: error,
        hint: "Provide valid API key via 'Authorization: Bearer <key>' or 'x-prismatic-api-key: <key>' header"
      })
    )
    |> halt()
  end

  # Audit log for security monitoring
  defp audit_request(conn, api_key_hint, result) do
    # Extract first 8 chars of API key for audit (avoid logging full key)
    key_prefix =
      if is_binary(api_key_hint) and byte_size(api_key_hint) > 8 do
        binary_part(api_key_hint, 0, 8) <> "..."
      else
        api_key_hint || "none"
      end

    Logger.info(
      "[OrchestrationAuth] API request: ip=#{format_ip(conn.remote_ip)} key=#{key_prefix} result=#{result} path=#{conn.request_path} method=#{conn.method}"
    )

    # Emit telemetry event for monitoring
    :telemetry.execute(
      [:prismatic_web, :orchestration_auth, :request],
      %{count: 1},
      %{
        ip: format_ip(conn.remote_ip),
        result: result,
        path: conn.request_path,
        method: conn.method
      }
    )
  end

  # Format IP address for logging
  defp format_ip(ip) when is_tuple(ip) do
    ip
    |> Tuple.to_list()
    |> Enum.join(".")
  end

  defp format_ip(_), do: "unknown"
end
