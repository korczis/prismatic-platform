defmodule PrismaticApi.Plugs.McpTokenAuth do
  @moduledoc """
  Bearer-token gate for the `/api/mcp/*` routes.

  Activation rule:

    * When `PRISMATIC_MCP_TOKEN` is unset or empty, the plug is a no-op —
      this is the loopback-only dev mode (the MCP HTTP surface only binds
      to 127.0.0.1 by default).
    * When `PRISMATIC_MCP_TOKEN` is set, every request through this plug
      must carry `Authorization: Bearer <token>` matching the env value;
      otherwise the connection is halted with HTTP 401 and a JSON envelope.

  This plug never logs or echoes the token. Constant-time comparison is used
  to avoid leaking token length through timing.
  """

  @behaviour Plug

  import Plug.Conn

  @impl Plug
  @spec init(keyword()) :: keyword()
  def init(opts), do: opts

  @impl Plug
  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, _opts) do
    case configured_token() do
      nil -> conn
      "" -> conn
      expected -> authenticate(conn, expected)
    end
  end

  defp authenticate(conn, expected) do
    case extract_bearer(conn) do
      nil ->
        deny(conn, "MISSING_BEARER", "Authorization: Bearer <token> required")

      provided ->
        accept_or_deny(conn, provided, expected)
    end
  end

  defp accept_or_deny(conn, provided, expected) do
    if constant_time_eq?(provided, expected) do
      assign(conn, :mcp_authenticated?, true)
    else
      deny(conn, "INVALID_TOKEN", "Bearer token did not match server token")
    end
  end

  ## ─── helpers ──────────────────────────────────────────────────────────

  defp configured_token, do: System.get_env("PRISMATIC_MCP_TOKEN")

  defp extract_bearer(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token | _] -> String.trim(token)
      _ -> nil
    end
  end

  defp deny(conn, code, message) do
    body =
      Jason.encode!(%{
        ok: false,
        error: %{code: code, message: message}
      })

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(401, body)
    |> halt()
  end

  defp constant_time_eq?(a, b) when is_binary(a) and is_binary(b) do
    Plug.Crypto.secure_compare(a, b)
  end
end
