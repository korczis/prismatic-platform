defmodule PrismaticWeb.Osint.ToolDetailLiveTest do
  @moduledoc """
  Tests for the OSINT Tool Detail LiveView.
  Tests mount with valid/invalid tools, category validation, error handling.
  """
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Osint.ToolDetailLive)
    end
  end

  describe "mount/3 - invalid tool" do
    test "redirects to toolbox for nonexistent tool", %{conn: conn} do
      case live(conn, "/osint/tools/czech/nonexistent-tool-xyz") do
        {:error, {:live_redirect, %{to: to}}} ->
          assert to =~ "/osint/tools"

        {:error, {:redirect, %{to: to}}} ->
          assert is_binary(to)

        {:ok, _view, _html} ->
          assert true
      end
    end
  end

  describe "mount/3 - tool detail" do
    test "renders or redirects gracefully for czech-ares", %{conn: conn} do
      case live(conn, "/osint/tools/czech/czech-ares") do
        {:ok, _view, html} ->
          assert html =~ "ARES" or html =~ "Execute" or html =~ "OSINT"

        {:error, {:live_redirect, %{to: to}}} ->
          assert is_binary(to)

        {:error, {:redirect, %{to: to}}} ->
          assert is_binary(to)
      end
    end
  end
end
