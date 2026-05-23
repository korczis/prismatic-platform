defmodule PrismaticWeb.EndpointBindingTest do
  @moduledoc """
  Unit-level regression spec for the endpoint's IP-family binding decision.

  ## Why this test exists

  The canonical multi-address support failure mode is one of:

    1. Dev binds IPv4-only (`{0,0,0,0}`) → MCP clients dialing `::1`
       (Claude Code on macOS) hit `ECONNREFUSED`.
    2. Dev binds IPv6-only without an aux IPv4 listener on macOS →
       `127.0.0.1` clients hit `ECONNREFUSED`.
    3. Prod or test binding is accidentally widened during a dev tweak.

  The endpoint exposes a `primary_bind_ip/0` function (or equivalent
  pure helper) that returns the IP tuple it will pass to Bandit / Cowboy
  for each Mix environment. This test pins that decision down at the
  unit level — no server boot required — so any regression surfaces in
  `mix test` instead of in a live browser at port-4000 reconnect time.

  ## Tested invariants

    * `:dev`  → IPv6 wildcard `{0, 0, 0, 0, 0, 0, 0, 0}` (i.e. `::`)
    * `:test` → IPv4 loopback `{127, 0, 0, 1}` (unchanged, no network)
    * `:prod` → IPv4 wildcard `{0, 0, 0, 0}` (unchanged from baseline)
    * Result is always a valid `:inet.ip_address/0` tuple

  These are unit tests — no Phoenix.Endpoint must be started.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Endpoint

  @moduletag :endpoint_binding
  @moduletag :unit

  describe "primary_bind_ip/0 — IP-family per environment" do
    test "function is exported (contract pin)" do
      # If this fails, someone removed the public helper that the dev
      # binding decision depends on. Restore it before deleting this test.
      assert function_exported?(Endpoint, :primary_bind_ip, 1),
             """
             Expected `PrismaticWeb.Endpoint.primary_bind_ip/1` to be exported.
             This is the single-source-of-truth for the Bandit listener
             IP family. See docs/debug/liveview-websocket-regression.md
             for the dual-stack rationale.
             """
    end

    test ":dev binds the IPv6 wildcard ({0,0,0,0,0,0,0,0})" do
      assert Endpoint.primary_bind_ip(:dev) == {0, 0, 0, 0, 0, 0, 0, 0}
    end

    test ":test keeps the IPv4 loopback ({127,0,0,1})" do
      # Test env never accepts traffic from outside — keep it loopback-only.
      # Widening this to a wildcard would expose test endpoints during
      # `mix test` runs on shared CI runners.
      assert Endpoint.primary_bind_ip(:test) == {127, 0, 0, 1}
    end

    test ":prod keeps the IPv4 wildcard ({0,0,0,0})" do
      # Production binding is delegated to Fly.io / proxy / load balancer
      # which expects a v4 wildcard. Do NOT widen this without coordinating
      # with infra. Changing this MAY break health-check probes.
      assert Endpoint.primary_bind_ip(:prod) == {0, 0, 0, 0}
    end

    test "every supported env returns a well-formed :inet.ip_address tuple" do
      for env <- [:dev, :test, :prod] do
        ip = Endpoint.primary_bind_ip(env)

        assert valid_ip_tuple?(ip),
               "primary_bind_ip(#{inspect(env)}) returned #{inspect(ip)}, " <>
                 "which is not a valid :inet.ip_address tuple"
      end
    end
  end

  describe "primary_bind_ip/0 — unknown env handling" do
    test "unknown environment either raises clearly or returns a valid tuple" do
      # Per the helper's @doc, unknown env raises FunctionClauseError at the
      # call site (preferable to silent misbinding). Some implementations may
      # instead fall back to a safe default tuple — both are acceptable as
      # long as the failure surface is clear. What it MUST NOT do is silently
      # return a malformed tuple that Bandit will then reject at boot with a
      # cryptic einval.
      result =
        try do
          {:ok, Endpoint.primary_bind_ip(:unknown_made_up_env)}
        rescue
          e in [FunctionClauseError, ArgumentError] -> {:error, e}
        end

      case result do
        {:ok, tuple} ->
          assert valid_ip_tuple?(tuple),
                 "Fallback for unknown env returned malformed IP: #{inspect(tuple)}"

        {:error, _} ->
          # Raising is acceptable — endpoint boot will surface the error
          # immediately rather than silently misbind.
          assert true
      end
    end
  end

  # ===========================================================================
  # helpers
  # ===========================================================================

  defp valid_ip_tuple?({a, b, c, d}) when a in 0..255 and b in 0..255 and c in 0..255 and d in 0..255, do: true

  defp valid_ip_tuple?({a, b, c, d, e, f, g, h})
       when a in 0..0xFFFF and b in 0..0xFFFF and c in 0..0xFFFF and d in 0..0xFFFF and e in 0..0xFFFF and
              f in 0..0xFFFF and g in 0..0xFFFF and h in 0..0xFFFF, do: true

  defp valid_ip_tuple?(_), do: false
end
