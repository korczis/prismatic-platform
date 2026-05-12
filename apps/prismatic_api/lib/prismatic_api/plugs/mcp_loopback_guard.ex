defmodule PrismaticApi.Plugs.McpLoopbackGuard do
  @moduledoc """
  Refuse `/api/mcp/*` requests from non-loopback IPs unless explicitly
  permitted by `PRISMATIC_MCP_ALLOW_EXTERNAL=true`.

  Loopback IPs accepted:
    * IPv4 127.0.0.0/8
    * IPv6 ::1

  When enabled (default — no env var), non-loopback requests receive
  HTTP 403 with structured error `{code: "EXTERNAL_BIND_DENIED"}`.

  When disabled (`PRISMATIC_MCP_ALLOW_EXTERNAL=true`), the plug is a
  no-op and any IP that satisfies the rest of the pipeline (token,
  rate limit) is allowed.

  This is defense-in-depth: the underlying Phoenix endpoint *should*
  bind only to 127.0.0.1 by default, but this guard ensures the MCP
  HTTP surface stays loopback-only even if the endpoint is later
  reconfigured to bind broadly for non-MCP traffic.
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  @impl Plug
  @spec init(keyword()) :: keyword()
  def init(opts), do: opts

  @impl Plug
  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, _opts) do
    cond do
      loopback?(conn.remote_ip) ->
        conn

      allow_external?() ->
        Logger.info(
          "[McpLoopbackGuard] allowing non-loopback MCP request from #{ip_string(conn.remote_ip)} " <>
            "(PRISMATIC_MCP_ALLOW_EXTERNAL=true)"
        )

        conn

      true ->
        deny(conn)
    end
  end

  ## ─── helpers ──────────────────────────────────────────────────────────

  defp loopback?({127, _, _, _}), do: true
  defp loopback?({0, 0, 0, 0, 0, 0, 0, 1}), do: true
  defp loopback?(_), do: false

  defp allow_external? do
    case System.get_env("PRISMATIC_MCP_ALLOW_EXTERNAL") do
      "true" -> true
      "1" -> true
      _ -> false
    end
  end

  defp ip_string({a, b, c, d}), do: "#{a}.#{b}.#{c}.#{d}"
  defp ip_string({_, _, _, _, _, _, _, _} = ipv6), do: :inet.ntoa(ipv6) |> List.to_string()
  defp ip_string(other), do: inspect(other)

  defp deny(conn) do
    body =
      Jason.encode!(%{
        ok: false,
        error: %{
          code: "EXTERNAL_BIND_DENIED",
          message:
            "MCP HTTP surface is loopback-only by default. " <>
              "Set PRISMATIC_MCP_ALLOW_EXTERNAL=true to permit external access."
        }
      })

    Logger.warning(
      "[McpLoopbackGuard] denied non-loopback MCP request from #{ip_string(conn.remote_ip)}"
    )

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(403, body)
    |> halt()
  end
end
