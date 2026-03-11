defmodule PrismaticWeb.Plugs.McpAuth do
  @moduledoc """
  Authentication plug for Model Context Protocol (MCP) endpoints.

  Provides flexible authentication for MCP endpoints:
  - Development: IP whitelist (localhost)
  - Production: API key validation via X-MCP-API-Key header
  - Emergency: Environment variable bypass

  ## Usage

      pipeline :mcp_api do
        plug :accepts, ["json", "event-stream"]
        plug PrismaticWeb.Plugs.McpAuth
      end

  ## Configuration

      # In config/runtime.exs
      config :prismatic_web, PrismaticWeb.Plugs.McpAuth,
        enabled: true,
        api_key: System.get_env("MCP_API_KEY"),
        allowed_ips: ["127.0.0.1", "::1"],
        bypass_in_dev: true

  ## Security Model

  - **Development environment**: Allows localhost without API key
  - **Production environment**: REQUIRES valid API key via X-MCP-API-Key header
  - **Emergency bypass**: MCP_AUTH_BYPASS=true disables all checks (DANGEROUS)

  ## API Key Generation

      # Generate secure MCP API key
      mix run -e "IO.puts(:crypto.strong_rand_bytes(32) |> Base.encode64(padding: false))"
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  @impl true
  def init(opts), do: opts

  # Compile-time environment checks - cannot be spoofed at runtime
  @dev_or_test Mix.env() in [:dev, :test]
  @is_dev Mix.env() == :dev

  @impl true
  @spec call(term(), term()) :: term()
  def call(conn, _opts) do
    config = Application.get_env(:prismatic_web, __MODULE__, [])

    cond do
      # Emergency bypass (DANGEROUS - only for debugging, dev/test only)
      @dev_or_test and System.get_env("MCP_AUTH_BYPASS") == "true" ->
        Logger.warning("[McpAuth] BYPASS ENABLED - All MCP requests allowed (INSECURE)")
        conn

      # Development mode bypass for localhost
      Map.get(config, :bypass_in_dev) && @is_dev && localhost?(conn) ->
        Logger.debug("[McpAuth] Development mode - Localhost allowed")
        conn

      # Production mode - require API key
      true ->
        validate_api_key(conn, config)
    end
  end

  # Check if request is from localhost
  defp localhost?(conn) do
    case conn.remote_ip do
      {127, 0, 0, 1} -> true
      # IPv6 localhost
      {0, 0, 0, 0, 0, 0, 0, 1} -> true
      _ -> false
    end
  end

  # Validate API key from request header
  defp validate_api_key(conn, config) do
    configured_key = Map.get(config, :api_key) || System.get_env("MCP_API_KEY")

    case get_req_header(conn, "x-mcp-api-key") do
      [provided_key] when is_binary(provided_key) ->
        if configured_key && secure_compare(provided_key, configured_key) do
          Logger.debug("[McpAuth] Valid API key provided")
          conn
        else
          Logger.warning("[McpAuth] Invalid API key provided from #{format_ip(conn.remote_ip)}")
          unauthorized(conn, "Invalid MCP API key")
        end

      [] ->
        if configured_key do
          Logger.warning("[McpAuth] No API key provided from #{format_ip(conn.remote_ip)}")
          unauthorized(conn, "MCP API key required")
        else
          # No API key configured - allow (backward compatibility)
          Logger.warning("[McpAuth] No API key configured - Allowing request (INSECURE)")
          conn
        end

      _ ->
        Logger.warning("[McpAuth] Multiple API keys provided from #{format_ip(conn.remote_ip)}")
        unauthorized(conn, "Multiple API keys not allowed")
    end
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
  defp unauthorized(conn, message) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(
      401,
      Jason.encode!(%{
        error: "Unauthorized",
        message: message,
        hint: "Provide valid API key via X-MCP-API-Key header"
      })
    )
    |> halt()
  end

  # Format IP address for logging
  defp format_ip(ip) when is_tuple(ip) do
    ip
    |> Tuple.to_list()
    |> Enum.join(".")
  end

  defp format_ip(_), do: "unknown"
end
