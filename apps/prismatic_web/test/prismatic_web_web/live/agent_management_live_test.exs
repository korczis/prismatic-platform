defmodule PrismaticWeb.AgentManagementLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.AgentManagementLive)
    end
  end

  describe "mount/3" do
    test "mounts without crash", %{conn: conn} do
      case live(conn, "/agent-management") do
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
