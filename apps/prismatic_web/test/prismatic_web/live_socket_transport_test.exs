defmodule PrismaticWeb.LiveSocketTransportTest do
  @moduledoc """
  Regression spec: `/live` socket transport configuration.

  Local development must not silently downgrade WebSocket failures to
  long-polling. Long-polling masks proxy/CSP/port misconfig under degraded
  UX instead of surfacing the actual disconnect, so it is disabled in
  `:dev` and `:test` and only retained as a corporate-network safety net
  in production.

  Source-level inspection of `endpoint.ex` is the simplest reliable check:
  Phoenix's socket macro stores transport config inside opaque module
  attributes that are not introspectable post-compile, so probing live
  endpoint state would require booting an integration server.
  """

  use ExUnit.Case, async: true

  @endpoint_path Path.expand(
                   "../../lib/prismatic_web/endpoint.ex",
                   __DIR__
                 )

  describe "endpoint.ex source" do
    test "exists at the expected path" do
      assert File.exists?(@endpoint_path),
             "endpoint.ex not found at #{@endpoint_path}"
    end

    test "longpoll is environment-conditional" do
      source = File.read!(@endpoint_path)

      assert source =~ "@longpoll_config",
             "expected @longpoll_config module attribute to gate longpoll per env"

      assert source =~ ~r/case\s+Mix\.env\(\)\s+do/,
             "expected @longpoll_config to be a `case Mix.env() do` expression"

      assert source =~ ~r/env\s+when\s+env\s+in\s+\[:dev,\s*:test\]\s*->\s*\n?\s*false/,
             "expected :dev and :test to evaluate to `false` (no longpoll)"
    end

    test "socket /live references @longpoll_config" do
      source = File.read!(@endpoint_path)

      assert source =~ ~r/socket\s+"\/live"/,
             "expected `/live` socket declaration"

      assert source =~ "longpoll: @longpoll_config",
             "expected `/live` socket to use @longpoll_config (not inline keyword list)"
    end

    test "websocket transport remains enabled with compression" do
      source = File.read!(@endpoint_path)

      assert source =~ ~r/websocket:\s*\[/,
             "websocket transport must stay enabled"

      assert source =~ ~r/compress:\s*true/,
             "permessage-deflate compression must stay enabled"
    end

    test "session cookie is only secure in production" do
      source = File.read!(@endpoint_path)

      refute source =~ ~r/secure:\s*System\.get_env\("MIX_ENV"\)\s*!=\s*"dev"/,
             "dev must not infer cookie security from the MIX_ENV shell variable"

      assert source =~ ~r/secure:\s*Mix\.env\(\)\s*==\s*:prod/,
             "session cookie must only be marked Secure in production"
    end
  end

  describe "dev endpoint config" do
    @dev_config_path Path.expand("../../../../config/dev.exs", __DIR__)

    test "keeps check_origin disabled for local dev" do
      # Note: ip binding is intentionally {127, 0, 0, 1} — see dev.exs comment.
      # {0,0,0,0} was tried but Bandit's WebSocket upgrade failed under IPv6
      # localhost resolution. The reachability rule we actually enforce is
      # `check_origin: false`, which matters for cross-host CSRF in dev.
      assert File.exists?(@dev_config_path),
             "config/dev.exs not found at #{@dev_config_path}"

      source = File.read!(@dev_config_path)

      assert source =~ ~r/check_origin:\s*false/,
             "config/dev.exs must keep check_origin: false for local dev"
    end
  end
end
