defmodule PrismaticWeb.StrategicPresentationControllerTest do
  # async: false — the missing-file test mutates :strategic_presentation_path app env.
  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  describe "GET /hub/strategic-presentation" do
    test "serves the presentation HTML with 200", %{conn: conn} do
      conn = get(conn, "/hub/strategic-presentation")

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") |> List.first() =~ "text/html"
    end

    test "sets a private no-store cache-control header (sensitive, auth-gated)", %{conn: conn} do
      conn = get(conn, "/hub/strategic-presentation")

      cache_control = get_resp_header(conn, "cache-control") |> List.first()
      assert cache_control =~ "private"
      assert cache_control =~ "no-store"
    end

    test "body contains the legal disclaimer and presentation content", %{conn: conn} do
      conn = get(conn, "/hub/strategic-presentation")
      body = response(conn, 200)

      assert body =~ "legal-disclaimer-bar"
      assert body =~ "PRACOVNÍ DD MATERIÁL"
    end

    test "remediated content omits the unqualified escrow assertion", %{conn: conn} do
      conn = get(conn, "/hub/strategic-presentation")
      body = response(conn, 200)

      # Legal remediation replaced the definitive "NEVRATNÁ kauce" interpretation
      # of a third-party contract with a working-hypothesis framing.
      refute body =~ "NEVRATNÁ kauce"
    end

    test "returns 404 when the priv asset is missing", %{conn: conn} do
      original = Application.get_env(:prismatic_web, :strategic_presentation_path)
      Application.put_env(:prismatic_web, :strategic_presentation_path, "/nonexistent/strategic.html")

      on_exit(fn ->
        if original do
          Application.put_env(:prismatic_web, :strategic_presentation_path, original)
        else
          Application.delete_env(:prismatic_web, :strategic_presentation_path)
        end
      end)

      conn = get(conn, "/hub/strategic-presentation")

      assert conn.status == 404
    end

    test "is dispatched through the authenticated pipeline", %{conn: conn} do
      # Auth enforcement is provided by the :secure_authenticated_browser pipeline.
      # (The test env applies a guest fallback, so a redirect cannot be asserted here;
      # we assert the route reaches the controller, i.e. it is wired under /hub.)
      conn = get(conn, "/hub/strategic-presentation")

      assert conn.private.phoenix_controller == PrismaticWeb.StrategicPresentationController
    end
  end
end
