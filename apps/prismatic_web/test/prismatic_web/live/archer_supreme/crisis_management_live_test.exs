defmodule PrismaticWeb.ArcherSupreme.CrisisManagementLiveTest do
  @moduledoc """
  Tests for PrismaticWeb.ArcherSupreme.CrisisManagementLive LiveView.

  Tests mount, rendering, crisis display, specialists, recovery operations,
  and periodic updates based on the real LiveView implementation.
  """

  use PrismaticWeb.ConnCase, async: false

  setup :register_and_log_in_user

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "renders crisis management dashboard title", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "Crisis Management Dashboard"
    end

    test "sets page title to Crisis Management", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert page_title(view) =~ "Crisis Management"
    end
  end

  describe "active crises section" do
    test "displays crisis severity as CRITICAL", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "CRITICAL"
    end

    test "displays crisis type capitalized", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      # String.replace("trait_compliance", "_", " ") |> String.capitalize() = "Trait compliance"
      assert html =~ "Trait compliance"
    end

    test "displays crisis description", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "StorageTrait not implemented for 3 adapters"
    end

    test "displays crisis status as RESOLVING", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "RESOLVING"
    end

    test "renders crisis card with red border", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "border-red-300"
      assert html =~ "bg-red-600"
    end
  end

  describe "specialists deployed section" do
    test "displays Specialists Deployed heading", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "Specialists Deployed"
    end

    test "displays both specialist names", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "storage-core-architect"
      assert html =~ "elixir-core-specialist"
    end

    test "displays task counts for specialists", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "3 tasks"
      assert html =~ "2 tasks"
    end

    test "uses 2-column grid for specialists", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "md:grid-cols-2"
    end
  end

  describe "recovery operations section" do
    test "displays Recovery Operations heading", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "Recovery Operations"
    end

    test "displays all 3 recovery operation names", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "Implement missing trait functions"
      assert html =~ "Run trait compliance verification"
      assert html =~ "Execute integration tests"
    end

    test "displays progress percentages", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "60%"
      assert html =~ "0%"
    end

    test "renders progress bars with blue fill", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "bg-blue-600"
      assert html =~ "rounded-full"
    end
  end

  describe "rendering structure" do
    test "uses dark theme with bg-gray-950", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "bg-gray-950"
    end

    test "uses green borders for specialist cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      assert html =~ "border-green-300"
    end
  end

  describe "handle_info/2 - periodic updates" do
    test "handles :update_crisis_status message without crashing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      send(view.pid, :update_crisis_status)

      html = render(view)
      assert html =~ "Crisis Management Dashboard"
      assert html =~ "CRITICAL"
    end

    test "continues displaying all sections after update", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/hub/archer-supreme/crisis-management")

      send(view.pid, :update_crisis_status)

      html = render(view)
      assert html =~ "Specialists Deployed"
      assert html =~ "Recovery Operations"
    end
  end
end
