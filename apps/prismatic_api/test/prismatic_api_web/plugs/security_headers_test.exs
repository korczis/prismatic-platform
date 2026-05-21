defmodule PrismaticApiWeb.Plugs.SecurityHeadersTest do
  use ExUnit.Case, async: true

  @moduletag :smoke

  alias PrismaticApiWeb.Plugs.SecurityHeaders

  describe "plug contract" do
    test "exports init/1 and call/2 (Plug behaviour)" do
      assert function_exported?(SecurityHeaders, :init, 1)
      assert function_exported?(SecurityHeaders, :call, 2)
    end

    test "init/1 returns the opts unchanged for default invocation" do
      assert SecurityHeaders.init([]) == []
    end

    test "init/1 preserves explicit options" do
      opts = [hsts_max_age: 63_072_000]
      assert SecurityHeaders.init(opts) == opts
    end
  end

  describe "call/2" do
    test "adds Strict-Transport-Security header on HTTPS-ish conn" do
      conn = build_conn() |> SecurityHeaders.call([])

      assert get_resp_header(conn, "strict-transport-security") != []
    end

    test "adds X-Content-Type-Options: nosniff" do
      conn = build_conn() |> SecurityHeaders.call([])

      assert ["nosniff"] = get_resp_header(conn, "x-content-type-options")
    end

    test "adds X-Frame-Options: DENY" do
      conn = build_conn() |> SecurityHeaders.call([])

      assert ["DENY"] = get_resp_header(conn, "x-frame-options")
    end

    test "adds Referrer-Policy: no-referrer" do
      conn = build_conn() |> SecurityHeaders.call([])

      assert ["no-referrer"] = get_resp_header(conn, "referrer-policy")
    end
  end

  defp build_conn do
    Plug.Test.conn(:get, "/api/v1/health")
  end

  defp get_resp_header(conn, name) do
    Plug.Conn.get_resp_header(conn, name)
  end
end
