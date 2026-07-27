defmodule PrismaticApi.Plugs.OpenttdLoopbackGuard do
  @moduledoc """
  Refuse `/api/openttd/*` requests from non-loopback IPs unless explicitly
  permitted by `PRISMATIC_OPENTTD_ALLOW_EXTERNAL=true`.

  Mirrors `PrismaticApi.Plugs.McpLoopbackGuard` exactly (same loopback rule,
  same fail-closed default) -- kept as a separate module rather than a
  generic/parameterized one so the OpenTTD HTTP surface's security posture
  doesn't silently change if the MCP surface's does, and vice versa.

  Loopback IPs accepted:
    * IPv4 127.0.0.0/8
    * IPv6 ::1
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
          "[OpenttdLoopbackGuard] allowing non-loopback OpenTTD request from #{ip_string(conn.remote_ip)} " <>
            "(PRISMATIC_OPENTTD_ALLOW_EXTERNAL=true)"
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
    case System.get_env("PRISMATIC_OPENTTD_ALLOW_EXTERNAL") do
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
            "OpenTTD decision surface is loopback-only by default. " <>
              "Set PRISMATIC_OPENTTD_ALLOW_EXTERNAL=true to permit external access."
        }
      })

    Logger.warning(
      "[OpenttdLoopbackGuard] denied non-loopback OpenTTD request from #{ip_string(conn.remote_ip)}"
    )

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(403, body)
    |> halt()
  end
end
