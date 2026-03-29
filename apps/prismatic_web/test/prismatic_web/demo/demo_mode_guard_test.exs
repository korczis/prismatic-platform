defmodule PrismaticWeb.Plugs.DemoModeGuardTest do
  @moduledoc """
  Tests for the DemoModeGuard plug that blocks dangerous routes in demo mode.
  """

  use PrismaticWeb.ConnCase, async: false

  setup do
    original = Application.get_env(:prismatic, :demo_mode)
    on_exit(fn -> Application.put_env(:prismatic, :demo_mode, original) end)
    :ok
  end

  describe "when demo mode is disabled" do
    setup do
      Application.put_env(:prismatic, :demo_mode, %{enabled: false})
      :ok
    end

    test "passes through all routes", %{conn: conn} do
      conn =
        conn
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      refute conn.halted
    end
  end

  describe "when demo mode is enabled" do
    setup do
      Application.put_env(:prismatic, :demo_mode, %{enabled: true})
      :ok
    end

    test "blocks admin routes with 403", %{conn: conn} do
      conn =
        conn
        |> Map.put(:request_path, "/admin/users")
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      assert conn.halted
      assert conn.status == 403

      body = Jason.decode!(conn.resp_body)
      assert body["error"] == "blocked_in_demo"
    end

    test "blocks billing routes", %{conn: conn} do
      conn =
        conn
        |> Map.put(:request_path, "/hub/billing/checkout")
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      assert conn.halted
      assert conn.status == 403
    end

    test "blocks revenue dashboard", %{conn: conn} do
      conn =
        conn
        |> Map.put(:request_path, "/hub/revenue-dashboard")
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      assert conn.halted
      assert conn.status == 403
    end

    test "blocks browser tasks", %{conn: conn} do
      conn =
        conn
        |> Map.put(:request_path, "/hub/browser-tasks")
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      assert conn.halted
      assert conn.status == 403
    end

    test "blocks visitor intelligence", %{conn: conn} do
      conn =
        conn
        |> Map.put(:request_path, "/hub/visitor-intelligence")
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      assert conn.halted
      assert conn.status == 403
    end

    test "redirects /hub/dd to /demo/dd", %{conn: conn} do
      conn =
        conn
        |> Map.put(:request_path, "/hub/dd")
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      assert conn.halted
      assert get_resp_header(conn, "location") == ["/demo/dd"]
    end

    test "redirects /hub/osint to /demo/osint", %{conn: conn} do
      conn =
        conn
        |> Map.put(:request_path, "/hub/osint")
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      assert conn.halted
      assert get_resp_header(conn, "location") == ["/demo/osint"]
    end

    test "redirects /investigate to /demo/investigate", %{conn: conn} do
      conn =
        conn
        |> Map.put(:request_path, "/investigate")
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      assert conn.halted
      assert get_resp_header(conn, "location") == ["/demo/investigate"]
    end

    test "passes through safe public routes", %{conn: conn} do
      for path <- ["/", "/glossary", "/developers", "/demo", "/health", "/labs"] do
        conn =
          conn
          |> Map.put(:request_path, path)
          |> PrismaticWeb.Plugs.DemoModeGuard.call([])

        refute conn.halted, "Expected #{path} to pass through, but it was halted"
      end
    end

    test "blocked response does not leak internal paths", %{conn: conn} do
      conn =
        conn
        |> Map.put(:request_path, "/admin/users")
        |> PrismaticWeb.Plugs.DemoModeGuard.call([])

      refute conn.resp_body =~ "/Users/"
      refute conn.resp_body =~ "apps/"
      refute conn.resp_body =~ "lib/"
    end
  end
end
