defmodule PrismaticApi.Plugs.OpenttdTokenAuth do
  @moduledoc """
  Bearer-token gate for the `/api/openttd/*` routes.

  Mirrors `PrismaticApi.Plugs.McpTokenAuth`: a no-op (dev/loopback mode) when
  `PRISMATIC_OPENTTD_TOKEN` is unset, constant-time bearer-token check when
  it is. Kept as its own module (see `OpenttdLoopbackGuard`'s moduledoc for
  why this isn't shared with the MCP plug).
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
      assign(conn, :openttd_authenticated?, true)
    else
      deny(conn, "INVALID_TOKEN", "Bearer token did not match server token")
    end
  end

  ## ─── helpers ──────────────────────────────────────────────────────────

  defp configured_token, do: System.get_env("PRISMATIC_OPENTTD_TOKEN")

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
