defmodule PrismaticWeb.Hawkeye.RouterInvariantsTest do
  @moduledoc """
  Hawkeye Greenfield Router Invariants Test

  Tests core routes served by Prismatic after legacy removal.
  Hard isolation: Tests only greenfield Hawkeye routes.
  """

  use ExUnit.Case, async: false
  use PrismaticWeb.ConnCase

  @moduletag :router_invariants

  describe "prismatic core routes (port 4000)" do
    test "GET / returns 200", %{conn: conn} do
      # Route: live "/", UnifiedConsoleLive, :index
      conn = get(conn, "/")
      assert conn.status == 200
    end

    test "GET /health returns 200", %{conn: conn} do
      # Route: get "/health", ApiController, :health
      conn = get(conn, "/health")
      assert conn.status == 200
    end
  end

  describe "hawkeye greenfield routes" do
    test "GET /hawkeye/register returns 200", %{conn: conn} do
      # Route: get "/hawkeye/register", AuthController, :new_register
      conn = get(conn, "/hawkeye/register")
      assert conn.status == 200
    end

    test "GET /login returns 200", %{conn: conn} do
      # Route: live "/login", Auth.LoginLive, :index
      conn = get(conn, "/login")
      assert conn.status == 200
    end
  end

  describe "greenfield route invariants" do
    test "hawkeye auth routes serve proper responses", %{conn: conn} do
      # LiveView routes serve HTML
      conn = get(conn, "/login")
      assert conn.status == 200
      assert conn |> get_resp_header("content-type") |> hd() =~ "text/html"
    end

    test "health route provides JSON response", %{conn: conn} do
      conn = get(conn, "/health")
      assert conn.status == 200
      assert conn |> get_resp_header("content-type") |> hd() =~ "application/json"
    end
  end
end
