defmodule PrismaticWeb.LocaleControllerTest do
  @moduledoc false
  use PrismaticWeb.ConnCase, async: true

  describe "POST /locale/switch" do
    test "switches locale to cs and redirects back", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_req_header("referer", "http://localhost/hub/dashboard")
        |> post("/locale/switch", %{"locale" => "cs"})

      assert redirected_to(conn) == "/hub/dashboard"
      assert get_session(conn, "locale") == "cs"
    end

    test "switches locale to en", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{"locale" => "cs"})
        |> put_req_header("referer", "http://localhost/")
        |> post("/locale/switch", %{"locale" => "en"})

      assert redirected_to(conn) == "/"
      assert get_session(conn, "locale") == "en"
    end

    test "rejects invalid locale and uses default", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_req_header("referer", "http://localhost/")
        |> post("/locale/switch", %{"locale" => "xx"})

      assert redirected_to(conn) == "/"
      assert get_session(conn, "locale") == "en"
    end

    test "redirects to / when no referer", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> post("/locale/switch", %{"locale" => "cs"})

      assert redirected_to(conn) == "/"
    end

    test "handles missing locale param gracefully", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> post("/locale/switch", %{})

      assert redirected_to(conn) == "/"
    end
  end
end
