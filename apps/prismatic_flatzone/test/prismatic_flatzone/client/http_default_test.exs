defmodule PrismaticFlatzone.Client.HttpDefaultTest do
  use ExUnit.Case, async: true

  alias PrismaticFlatzone.Client.HttpDefault

  setup do
    bypass = Bypass.open()
    Application.put_env(:prismatic_flatzone, :base_url, "http://localhost:#{bypass.port}")
    Application.put_env(:prismatic_flatzone, :graphql_path, "/graphql/")
    Application.put_env(:prismatic_flatzone, :api_token, "test-token")

    on_exit(fn ->
      Application.delete_env(:prismatic_flatzone, :base_url)
      Application.delete_env(:prismatic_flatzone, :graphql_path)
    end)

    {:ok, bypass: bypass}
  end

  describe "post_graphql/3" do
    test "sends Bearer token header on success", %{bypass: bypass} do
      Bypass.expect_once(bypass, "POST", "/graphql/", fn conn ->
        auth = Plug.Conn.get_req_header(conn, "authorization")
        assert auth == ["Bearer test-token"]

        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, ~s({"data":{"ok":true}}))
      end)

      assert {:ok, %{"ok" => true}} =
               HttpDefault.post_graphql("query { ok }", %{})
    end

    test "returns :unauthorized on 401", %{bypass: bypass} do
      Bypass.expect_once(bypass, "POST", "/graphql/", fn conn ->
        Plug.Conn.resp(conn, 401, "")
      end)

      assert {:error, :unauthorized} = HttpDefault.post_graphql("query { ok }", %{})
    end

    test "returns :forbidden on 403", %{bypass: bypass} do
      Bypass.expect_once(bypass, "POST", "/graphql/", fn conn ->
        Plug.Conn.resp(conn, 403, "")
      end)

      assert {:error, :forbidden} = HttpDefault.post_graphql("query { ok }", %{})
    end

    test "returns graphql_errors when response has errors[]", %{bypass: bypass} do
      Bypass.expect_once(bypass, "POST", "/graphql/", fn conn ->
        conn
        |> Plug.Conn.put_resp_header("content-type", "application/json")
        |> Plug.Conn.resp(200, ~s({"errors":[{"message":"oops"}]}))
      end)

      assert {:error, {:graphql_errors, [%{"message" => "oops"}]}} =
               HttpDefault.post_graphql("query { ok }", %{})
    end

    test "returns connection_error when server is down", %{bypass: bypass} do
      Bypass.down(bypass)
      assert {:error, {:connection_error, _}} = HttpDefault.post_graphql("query { ok }", %{})
    end
  end
end
