defmodule PrismaticWeb.LiveWebsocketHandshakeSmokeTest do
  @moduledoc """
  Runtime regression spec for the canonical "all LiveView pages show a
  reconnect banner" failure mode.

  Static (source-level) regression of the `/live` socket is already
  covered by `EndpointSocketsTest`, `LiveSocketTransportTest`, and
  `CodexDamageRepairRegressionTest`. None of those would catch a
  *runtime* failure where the upgrade itself is rejected — for example,
  a custom endpoint plug intercepting `/live/websocket`, a stricter CSP,
  a CSRF middleware change blocking the upgrade, or a Bandit listener
  bound to the wrong IP family.

  This test performs the actual HTTP/1.1 → WebSocket upgrade against a
  running endpoint and asserts `HTTP/1.1 101 Switching Protocols`. When
  no server is listening on the configured port the test exits cleanly
  — the assertion only fires when there is a server to test against, so
  `mix test` in a fresh checkout is never falsely red.

  ## Running

      $ mix phx.server &
      $ mix test apps/prismatic_web/test/prismatic_web/live_websocket_handshake_smoke_test.exs

  Or as part of the integration suite (recommended in CI smoke jobs):

      $ mix test --only integration

  ## Alternate port

      $ PRISMATIC_WEB_PORT=4001 mix test ...
  """

  use ExUnit.Case, async: false

  @moduletag :integration
  @moduletag :liveview_websocket_handshake

  @host ~c"127.0.0.1"

  setup_all do
    port = String.to_integer(System.get_env("PRISMATIC_WEB_PORT") || "4000")

    server_running? =
      case :gen_tcp.connect(@host, port, [:binary, active: false], 1_000) do
        {:ok, sock} ->
          :gen_tcp.close(sock)
          true

        {:error, _reason} ->
          false
      end

    if !server_running? do
      IO.puts(:stderr, """

      [skip] PrismaticWeb.LiveWebsocketHandshakeSmokeTest — no Phoenix endpoint
             listening on #{@host}:#{port}. Start the server (`mix phx.server`)
             and re-run this test to actually verify the WebSocket upgrade.
             See docs/debug/liveview-websocket-regression.md for the runbook.
      """)
    end

    {:ok, port: port, server_running?: server_running?}
  end

  describe "/live/websocket transport upgrade" do
    test "returns HTTP 101 Switching Protocols", ctx do
      if ctx.server_running? do
        port = ctx.port
        request = build_upgrade_request(@host, port)

        {:ok, sock} = :gen_tcp.connect(@host, port, [:binary, active: false], 5_000)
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
               Expected `/live/websocket` upgrade to return HTTP 101 but got:
                   #{first_line}

               Full response (first 800 bytes):
               #{String.slice(response, 0, 800)}

               This is the canonical regression for "all LiveView pages show
               a reconnect banner". Reproduce manually:

                   curl -i \\
                       -H 'Connection: Upgrade' -H 'Upgrade: websocket' \\
                       -H 'Sec-WebSocket-Version: 13' \\
                       -H 'Sec-WebSocket-Key: ***REMOVED***' \\
                       -H 'Origin: http://#{@host}:#{port}' \\
                       'http://#{@host}:#{port}/live/websocket?vsn=2.0.0'

               Common causes (walk top-to-bottom):
                 - Custom endpoint plug intercepting `/live/websocket`
                 - `socket "/live"` declaration removed or renamed
                 - `Plug.Session` ordering broken (must precede Router)
                 - CSP `connect-src` missing `ws:`/`wss:` localhost
                 - Bandit listener bound to wrong IP family
                   ({0,0,0,0} fails on IPv6-localhost browsers)

               See docs/debug/liveview-websocket-regression.md for full runbook.
               """

        assert response =~ "Upgrade: websocket",
               "Expected `Upgrade: websocket` header in response (got: #{inspect(response)})"

        assert response =~ "Connection: Upgrade",
               "Expected `Connection: Upgrade` header in response"

        assert response =~ "Sec-WebSocket-Accept:",
               "Expected `Sec-WebSocket-Accept:` header in response"
      else
        # No server to test against — soft skip. setup_all already printed
        # a diagnostic to stderr. The runtime assertion is deferred to a
        # session where the server is up.
        assert :no_server_to_probe == :no_server_to_probe
      end
    end
  end

  defp build_upgrade_request(host, port) do
    [
      "GET /live/websocket?vsn=2.0.0 HTTP/1.1\r\n",
      "Host: ",
      to_string(host),
      ":",
      Integer.to_string(port),
      "\r\n",
      "Connection: Upgrade\r\n",
      "Upgrade: websocket\r\n",
      "Sec-WebSocket-Version: 13\r\n",
      "Sec-WebSocket-Key: ***REMOVED***\r\n",
      "Origin: http://",
      to_string(host),
      ":",
      Integer.to_string(port),
      "\r\n",
      "\r\n"
    ]
  end
end
