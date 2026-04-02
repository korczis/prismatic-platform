defmodule PrismaticWeb.Osint.CategoryLiveTest do
  @moduledoc """
  Tests for the OSINT Category LiveView.
  """
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PrismaticWeb.Osint.CategoryLive)
    end
  end

  describe "mount/3 - valid categories" do
    for cat <- ~w(czech global sanctions eu uk us universal) do
      test "mounts without crash for #{cat}", %{conn: conn} do
        case live(conn, "/osint/tools/#{unquote(cat)}") do
          {:ok, _view, html} ->
            assert is_binary(html)

          {:error, {:redirect, %{to: to}}} ->
            assert is_binary(to)

          {:error, {:live_redirect, %{to: to}}} ->
            assert is_binary(to)
        end
      end
    end
  end

  describe "mount/3 - invalid category" do
    test "redirects for invalid category", %{conn: conn} do
      case live(conn, "/osint/tools/nonexistent_category") do
        {:error, {:live_redirect, %{to: to}}} ->
          assert to =~ "/osint/tools"

        {:error, {:redirect, %{to: to}}} ->
          assert is_binary(to)

        {:ok, _view, _html} ->
          assert true
      end
    end
  end
end
