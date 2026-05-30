defmodule PrismaticWeb.Plugs.AssetPathResolverTest do
  use PrismaticWebWeb.ConnCase

  alias PrismaticWeb.Plugs.AssetPathResolver

  describe "asset path resolution" do
    test "redirects scoped asset requests to global assets path", %{conn: conn} do
      conn =
        conn
        |> bypass_through(PrismaticWebWeb.Router, :browser)
        |> get("/perimeter/assets/app.tailwind.css")

      assert redirected_to(conn) == "/assets/app.tailwind.css"
    end

    test "passes through non-asset requests unchanged", %{conn: conn} do
      conn =
        conn
        |> AssetPathResolver.call(AssetPathResolver.init([]))

      assert conn.request_path == "/"
    end

    test "handles invalid asset extensions", %{conn: conn} do
      conn =
        %{conn | request_path: "/perimeter/assets/invalid"}
        |> AssetPathResolver.call(AssetPathResolver.init([]))

      refute conn.halted
    end
  end
end
