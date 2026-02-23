defmodule PrismaticWeb.ArcherSupreme.StorageOperationsLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.ArcherSupreme.StorageOperationsLive LiveView.

  Tests mount, rendering, adapter display, trait compliance, data integrity,
  and actual rendered content based on the real LiveView implementation.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders storage operations dashboard title", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "Storage Operations Dashboard"
    end

    test "sets page title to Storage Operations", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert page_title(view) =~ "Storage Operations"
    end
  end

  describe "adapter cards" do
    test "displays all 3 storage adapter names", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "PrismaticStorageEcto"
      assert html =~ "PrismaticStorageEts"
      assert html =~ "PrismaticStorageMeilisearch"
    end

    test "displays trait counts for each adapter", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      # Ecto: 8, Ets: 6, Meilisearch: 5
      assert html =~ "Traits:"
      assert html =~ ">8<"
      assert html =~ ">6<"
      assert html =~ ">5<"
    end

    test "displays 100% compliance for all adapters", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "Compliance:"
      assert html =~ "100%"
    end

    test "displays 100% integrity for all adapters", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "Integrity:"
      assert html =~ "100%"
    end

    test "uses 3-column grid for adapter cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "md:grid-cols-3"
    end

    test "displays compliance and integrity in green text", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "text-green-600"
    end

    test "displays labels in gray text", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "text-gray-400"
    end
  end

  describe "rendering structure" do
    test "uses dark theme with bg-gray-950", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "bg-gray-950"
    end

    test "renders adapter cards with rounded shadow styling", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "rounded-lg"
      assert html =~ "shadow"
    end

    test "uses white text for adapter names", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "text-white"
    end

    test "renders with min-h-screen for full viewport", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/storage")

      assert html =~ "min-h-screen"
    end
  end
end
