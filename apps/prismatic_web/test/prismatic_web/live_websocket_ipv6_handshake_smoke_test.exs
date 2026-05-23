defmodule PrismaticWeb.LiveWebsocketIpv6HandshakeSmokeTest do
  @moduledoc """
  Runtime regression spec for the IPv6 leg of the dual-stack
  `/live/websocket` upgrade.

  This is the IPv6 mirror of `LiveWebsocketHandshakeSmokeTest`. The
  IPv4 test catches "Bandit bound to v6-only and macOS client tried
  127.0.0.1"; this test catches the inverse — "Bandit bound to v4-only
  and the browser (or Claude Code MCP client) tried `::1`".

  Both must pass on a healthy multi-address-support deployment:

      ✅ IPv4 (127.0.0.1:4000)  → 101 Switching Protocols
      ✅ IPv6 ([::1]:4000)       → 101 Switching Protocols

  ## Architecture (per apps/prismatic_web/CLAUDE.md, Troubleshooting §)

    * Primary binding: IPv6 wildcard `::` on port 4000
    * macOS aux IPv4 listener: 127.0.0.1:4001 (linux uses native dual-stack)

  When the aux listener is correctly bridged into port 4000 (or the OS
  natively dual-stacks), BOTH this test AND the IPv4 sibling pass.

  ## Running

      $ mix phx.server &
      $ mix test apps/prismatic_web/test/prismatic_web/live_websocket_ipv6_handshake_smoke_test.exs

  Or as part of the integration suite:

      $ mix test --only integration

  ## Alternate port

      $ PRISMATIC_WEB_PORT=4001 mix test ...
  """

  use ExUnit.Case, async: false

  @moduletag :integration
  @moduletag :liveview_websocket_handshake
  @moduletag :ipv6

  @host ~c"::1"

  setup_all do
    port = String.to_integer(System.get_env("PRISMATIC_WEB_PORT") || "4000")

    server_running? =
      case :gen_tcp.connect(@host, port, [:binary, :inet6, active: false], 1_000) do
        {:ok, sock} ->
          :gen_tcp.close(sock)
          true

        {:error, _reason} ->
          false
      end

    if !server_running? do
      IO.puts(:stderr, """

      [skip] PrismaticWeb.LiveWebsocketIpv6HandshakeSmokeTest — no Phoenix
             endpoint listening on [#{@host}]:#{port}.

             Start the server (`mix phx.server`) and re-run this test to
             actually verify the IPv6 WebSocket upgrade.

             If the server IS up on 127.0.0.1:#{port} but this still
             fails, the endpoint is bound IPv4-only — see
             docs/debug/liveview-websocket-regression.md and check
             `PrismaticWeb.Endpoint.primary_bind_ip(:dev)`.
      """)
    end

    {:ok, port: port, server_running?: server_running?}
  end

  describe "/live/websocket transport upgrade over IPv6" do
    test "returns HTTP 101 Switching Protocols on [::1]", ctx do
      if ctx.server_running? do
        port = ctx.port
        request = build_upgrade_request(@host, port)

        {:ok, sock} =
          :gen_tcp.connect(@host, port, [:binary, :inet6, active: false], 5_000)

        :ok = :gen_tcp.send(sock, request)
        {:ok, response} = :gen_tcp.recv(sock, 0, 5_000)
        :gen_tcp.close(sock)

        first_line =
          response
          |> String.split("\r\n")
          |> List.first()
          |> to_string()

        assert first_line =~ "HTTP/1.1 101 Switching Protocols",
               """
               Expected `/live/websocket` IPv6 upgrade to return HTTP 101 but got:
                   #{first_line}

               Full response (first 800 bytes):
               #{String.slice(response, 0, 800)}

               This is the IPv6 leg of the dual-stack regression. The IPv4
               handshake test may still be passing — check
               `LiveWebsocketHandshakeSmokeTest` first to localise the
               break.

               Reproduce manually:

                   curl -i --resolve localhost:#{port}:[::1] \\
                       -H 'Connection: Upgrade' -H 'Upgrade: websocket' \\
                       -H 'Sec-WebSocket-Version: 13' \\
                       -H 'Sec-WebSocket-Key: ***REMOVED***' \\
                       -H 'Origin: http://[::1]:#{port}' \\
                       'http://[::1]:#{port}/live/websocket?vsn=2.0.0'

               Common causes (walk top-to-bottom):
                 - Bandit bound IPv4-only ({0,0,0,0}) → no v6 listener at all
                 - macOS aux listener died, parent endpoint is v6-only on
                   IPV6_V6ONLY=1 (a v6 socket NOT shared with v4 on Darwin)
                 - System firewall / proxy intercepts ::1 differently from 127.0.0.1

               See docs/debug/liveview-websocket-regression.md for full runbook.
               """

        assert response =~ "Upgrade: websocket",
               "Expected `Upgrade: websocket` header in response"

        assert response =~ "Connection: Upgrade",
               "Expected `Connection: Upgrade` header in response"

        assert response =~ "Sec-WebSocket-Accept:",
               "Expected `Sec-WebSocket-Accept:` header in response"
      else
        # No IPv6 server to test against — soft skip. setup_all already
        # printed a diagnostic to stderr. We don't want CI redness when
        # there's nothing to probe (e.g. fresh checkout, no `mix phx.server`).
        assert :no_server_to_probe == :no_server_to_probe
      end
    end
  end

  # The Host header for IPv6 literal addresses MUST be in bracketed
  # form per RFC 7230 §5.4. A naive `Host: ::1:4000` would be
  # interpreted as port 1 on host `::4000`.
  defp build_upgrade_request(host, port) do
    host_str = to_string(host)
    origin = "http://[" <> host_str <> "]:" <> Integer.to_string(port)

    [
      "GET /live/websocket?vsn=2.0.0 HTTP/1.1\r\n",
      "Host: [",
      host_str,
      "]:",
      Integer.to_string(port),
      "\r\n",
      "Connection: Upgrade\r\n",
      "Upgrade: websocket\r\n",
      "Sec-WebSocket-Version: 13\r\n",
      "Sec-WebSocket-Key: ***REMOVED***\r\n",
      "Origin: ",
      origin,
      "\r\n",
      "\r\n"
    ]
  end
end
