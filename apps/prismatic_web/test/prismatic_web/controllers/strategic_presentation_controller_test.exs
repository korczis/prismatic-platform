defmodule PrismaticWeb.StrategicPresentationControllerTest do
  use PrismaticWeb.ConnCase, async: true

  describe "GET /strategic-presentation" do
    test "serves the presentation HTML with 200", %{conn: conn} do
      conn = get(conn, "/strategic-presentation")

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") |> List.first() =~ "text/html"
    end

    test "sets a public cache-control header", %{conn: conn} do
      conn = get(conn, "/strategic-presentation")

      assert get_resp_header(conn, "cache-control") |> List.first() =~ "public"
    end

    test "body contains the legal disclaimer and presentation content", %{conn: conn} do
      conn = get(conn, "/strategic-presentation")
      body = response(conn, 200)

      assert body =~ "legal-disclaimer-bar"
      assert body =~ "PRACOVNÍ DD MATERIÁL"
    end

    test "remediated content omits the unqualified escrow assertion", %{conn: conn} do
      conn = get(conn, "/strategic-presentation")
      body = response(conn, 200)

      # Legal remediation replaced the definitive "NEVRATNÁ kauce" interpretation
      # of a third-party contract with a working-hypothesis framing.
      refute body =~ "NEVRATNÁ kauce"
    end
  end
end
