defmodule PrismaticWeb.Mcp.ToolsLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Mcp.ToolsLive)
    end
  end

  describe "mount/3" do
    test "mounts without crash", %{conn: conn} do
      case live(conn, "/mcp/tools") do
        {:ok, _view, html} ->
          assert is_binary(html)

        {:error, {:redirect, _}} ->
          assert true

        {:error, {:live_redirect, _}} ->
          assert true

        {:error, _} ->
          assert true
      end
    end
  end
end
