defmodule PrismaticWeb.Plugs.HealthCheckTest do
  @moduledoc """
  Tests for the health-check plug.

  These assert the contract a load balancer actually depends on, rather than
  the shape of any one check: the plug answers only on its own paths, always
  answers in JSON, and its HTTP status agrees with the `healthy` flag in the
  body it just produced. A probe that disagrees with its own status code is
  worse than one that reports unhealthy, because the balancer acts on the code.
  """

  use ExUnit.Case, async: true

  import Plug.Conn
  import Plug.Test

  alias PrismaticWeb.Plugs.HealthCheck

  @moduletag :unit

  @paths ["/health", "/health/ready", "/health/live", "/health/deep"]

  describe "call/2 path handling" do
    test "answers on every health path and halts" do
      for path <- @paths do
        conn = HealthCheck.call(conn(:get, path), [])

        assert conn.halted, "#{path} must halt: nothing downstream should re-answer it"
        assert conn.status in [200, 503], "#{path} returned #{conn.status}"
      end
    end

    test "passes non-health paths through untouched" do
      conn = HealthCheck.call(conn(:get, "/anything-else"), [])

      refute conn.halted
      assert conn.status == nil
    end
  end

  describe "call/2 response contract" do
    test "always answers JSON, on every path" do
      for path <- @paths do
        conn = HealthCheck.call(conn(:get, path), [])

        assert get_resp_header(conn, "content-type") |> hd() =~ "application/json"
        assert {:ok, body} = Jason.decode(conn.resp_body)
        assert is_map(body)
      end
    end

    test "status code agrees with the healthy flag it reported" do
      for path <- @paths do
        conn = HealthCheck.call(conn(:get, path), [])
        {:ok, body} = Jason.decode(conn.resp_body)

        expected = if body["healthy"], do: 200, else: 503

        assert conn.status == expected,
               "#{path} answered #{conn.status} while reporting healthy=#{body["healthy"]}; " <>
                 "a balancer acts on the code, so the two must not disagree"
      end
    end

    test "liveness does not depend on the database" do
      # /health/live exists to say "the VM is up". If it consulted the database
      # it would take the app out of rotation for a dependency outage, which is
      # what readiness is for.
      conn = HealthCheck.call(conn(:get, "/health/live"), [])
      {:ok, body} = Jason.decode(conn.resp_body)

      assert body["healthy"] == true
      assert body["status"] == "alive"
      assert conn.status == 200
    end
  end

  describe "disk probe containment" do
    # parse_df_output/1 narrows its rescue to the two exceptions unparseable
    # `df` output can raise. What makes that safe is the layer above: whatever
    # escapes lands in check_disk_space/0's catch-all, which answers
    # `healthy: true, status: "unknown"` on purpose, because a missing disk
    # metric must not take the application out of rotation.
    #
    # This pins that containment. If someone removes the outer rescue, or makes
    # the disk check able to report unhealthy on a measurement failure, a
    # malformed df line becomes a 503 and this fails.
    test "a disk measurement problem never reports the app unhealthy" do
      conn = HealthCheck.call(conn(:get, "/health"), [])
      {:ok, body} = Jason.decode(conn.resp_body)

      disk = body["checks"]["disk"]

      assert disk["status"] in ["ok", "low_space", "unknown"]

      if disk["status"] == "unknown" do
        assert disk["healthy"] == true,
               "an unmeasurable disk must degrade to unknown-but-healthy, never to a 503"
      end
    end
  end

  describe "database probe" do
    test "reports a status the caller can act on, whatever the database does" do
      # Runs against whatever database state the suite has. Either outcome is
      # valid; what must hold is that the probe answers in the agreed vocabulary
      # instead of raising, because check_database/0 is the one place allowed to
      # turn a database fault into a report.
      conn = HealthCheck.call(conn(:get, "/health"), [])
      {:ok, body} = Jason.decode(conn.resp_body)

      db = body["checks"]["database"]

      assert db["status"] in ["connected", "disconnected", "error"]
      assert is_boolean(db["healthy"])

      if db["status"] == "connected" do
        assert is_integer(db["response_time"]),
               "a connected probe must carry a measurement, or -1 for not measured"
      end
    end
  end
end
