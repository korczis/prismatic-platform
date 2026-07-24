defmodule PrismaticApi.Controllers.OpenttdControllerTest do
  @moduledoc """
  Router + controller tests for `PrismaticApi.Controllers.OpenttdController`,
  the decision endpoint consumed by the OpenTTD ↔ Prismatic bridge's
  `POST /decision/pull` (~/dev/openttd-prismatic-bridge, bridge/main.py).

  Covers:
    GET /api/openttd/decision

  One test talks to a real, deliberately-closed local port to get a genuine
  connection failure (no mocking of the HTTP layer) -- consistent with how
  bridge/legal_data.py's own tests exercise real upstreams rather than mocks.
  The "real live decision" test is skipped unless an actual OpenTTD bridge is
  reachable at OPENTTD_BRIDGE_URL (or the default localhost:8730) with at
  least one company running, mirroring bridge/tests/test_legal_data.py's
  `_ares_reachable()`-style conditional skip.
  """

  use PrismaticApi.ConnCase, async: false

  @unreachable_bridge_url "http://127.0.0.1:1"

  setup do
    original = System.get_env("OPENTTD_BRIDGE_URL")

    on_exit(fn ->
      case original do
        nil -> System.delete_env("OPENTTD_BRIDGE_URL")
        value -> System.put_env("OPENTTD_BRIDGE_URL", value)
      end
    end)

    :ok
  end

  describe "GET /api/openttd/decision" do
    test "returns BRIDGE_UNREACHABLE when the OpenTTD bridge can't be reached", %{conn: conn} do
      System.put_env("OPENTTD_BRIDGE_URL", @unreachable_bridge_url)

      conn = get(conn, "/api/openttd/decision")
      body = json_response(conn, 502)

      assert body["ok"] == false
      assert body["error"]["code"] == "BRIDGE_UNREACHABLE"
    end

    @describetag :requires_openttd_bridge
    test "runs a real Monte Carlo evaluation against a live bridge company", %{conn: conn} do
      bridge_url = System.get_env("OPENTTD_BRIDGE_URL", "http://localhost:8730")

      case Req.get(bridge_url <> "/companies", receive_timeout: 3_000) do
        {:ok, %Req.Response{status: 200, body: [_ | _]}} ->
          conn = get(conn, "/api/openttd/decision")
          body = json_response(conn, 200)

          assert body["ai"] == "PrismaticAI"
          assert body["engine"] == "PrismaticMonteCarlo.simulate/3"
          assert is_integer(body["company_id"])
          assert body["settings"] =~ ~r/^aggressiveness=(0|25|50|75|100)$/
          assert length(body["candidates"]) == 5

          Enum.each(body["candidates"], fn c ->
            assert c["aggressiveness"] in [0, 25, 50, 75, 100]
            assert is_number(c["expected_value"])
            assert is_number(c["std_dev"])
            assert length(c["confidence_interval_95"]) == 2
          end)

          chosen = Enum.max_by(body["candidates"], & &1["expected_value"])
          assert chosen["aggressiveness"] == body["chosen_aggressiveness"]

        _ ->
          # No live bridge / no company running -- not this test's job to
          # start one. See bridge/README.md for how to bring one up.
          :ok
      end
    end
  end
end
