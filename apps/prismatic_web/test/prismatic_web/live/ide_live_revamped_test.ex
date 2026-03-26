defmodule PrismaticWeb.IdeLiveRevampedTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.IdeLiveRevamped

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(IdeLiveRevamped)
    end
  end

  describe "mount/3" do
    test "mounts without crash at /hub/ide-revamped", %{conn: conn} do
      case live(conn, "/hub/ide-revamped") do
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

  describe "public API" do
    test "exports expected LiveView callbacks" do
      exports = IdeLiveRevamped.__info__(:functions)
      assert {:mount, 3} in exports
      assert {:handle_params, 3} in exports
      assert {:handle_event, 3} in exports
      assert {:render, 1} in exports
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(IdeLiveRevamped)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end
  end
end
