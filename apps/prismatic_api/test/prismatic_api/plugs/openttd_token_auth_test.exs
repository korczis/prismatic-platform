defmodule PrismaticApi.Plugs.OpenttdTokenAuthTest do
  @moduledoc """
  Direct unit tests for `PrismaticApi.Plugs.OpenttdTokenAuth` — bearer-token
  gate for `/api/openttd/*`. Mirrors `McpTokenAuthTest` for the sibling MCP
  plug.
  """

  use ExUnit.Case, async: false

  import Plug.Conn, only: [put_req_header: 3]
  import Plug.Test

  alias PrismaticApi.Plugs.OpenttdTokenAuth

  describe "token unset (loopback dev mode)" do
    setup do
      original = System.get_env("PRISMATIC_OPENTTD_TOKEN")
      System.delete_env("PRISMATIC_OPENTTD_TOKEN")

      on_exit(fn ->
        if original, do: System.put_env("PRISMATIC_OPENTTD_TOKEN", original)
      end)

      :ok
    end

    test "passes through with no header" do
      conn = conn(:get, "/api/openttd/decision") |> OpenttdTokenAuth.call([])
      refute conn.halted
    end

    test "passes through even with bogus bearer header" do
      conn =
        conn(:get, "/api/openttd/decision")
        |> put_req_header("authorization", "Bearer anything")
        |> OpenttdTokenAuth.call([])

      refute conn.halted
    end
  end

  describe "token set" do
    setup do
      original = System.get_env("PRISMATIC_OPENTTD_TOKEN")
      System.put_env("PRISMATIC_OPENTTD_TOKEN", "secret-test-credential-abc")

      on_exit(fn ->
        if original do
          System.put_env("PRISMATIC_OPENTTD_TOKEN", original)
        else
          System.delete_env("PRISMATIC_OPENTTD_TOKEN")
        end
      end)

      :ok
    end

    test "rejects request with no Authorization header → 401 MISSING_BEARER" do
      conn = conn(:get, "/api/openttd/decision") |> OpenttdTokenAuth.call([])

      assert conn.halted
      assert conn.status == 401
      body = Jason.decode!(conn.resp_body)
      assert body["error"]["code"] == "MISSING_BEARER"
    end

    test "rejects request with wrong credential → 401 INVALID_TOKEN" do
      conn =
        conn(:get, "/api/openttd/decision")
        |> put_req_header("authorization", "Bearer wrong-credential")
        |> OpenttdTokenAuth.call([])

      assert conn.halted
      assert conn.status == 401
      body = Jason.decode!(conn.resp_body)
      assert body["error"]["code"] == "INVALID_TOKEN"
    end

    test "accepts request with correct credential and sets :openttd_authenticated?" do
      conn =
        conn(:get, "/api/openttd/decision")
        |> put_req_header("authorization", "Bearer secret-test-credential-abc")
        |> OpenttdTokenAuth.call([])

      refute conn.halted
      assert conn.assigns[:openttd_authenticated?] == true
    end
  end
end
