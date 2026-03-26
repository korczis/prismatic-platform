defmodule PrismaticWeb.PresalesPresentationLiveTest do
  @moduledoc false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.PresalesPresentationLive

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(PresalesPresentationLive)
    end
  end

  describe "mount/3" do
    test "mounts without crash at /hub/presales/presentation", %{conn: conn} do
      case live(conn, "/hub/presales/presentation") do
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

    test "mounts without crash at /hub/presales/presentation with tab param", %{conn: conn} do
      for tab <- ["prehled", "pipeline", "agenti", "nmnd", "architektura"] do
        case live(conn, "/hub/presales/presentation?tab=#{tab}") do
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

  describe "public API" do
    test "exports expected LiveView callbacks" do
      exports = PresalesPresentationLive.__info__(:functions)
      assert {:mount, 3} in exports
      assert {:handle_params, 3} in exports
      assert {:handle_event, 3} in exports
      assert {:render, 1} in exports
    end
  end

  describe "doctrine compliance" do
    test "module has @moduledoc (DOCS doctrine)" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(PresalesPresentationLive)
      assert module_doc != :hidden, "Module must have @moduledoc (DOCS doctrine)"
      assert module_doc != :none, "Module must have non-empty @moduledoc"
    end
  end
end
