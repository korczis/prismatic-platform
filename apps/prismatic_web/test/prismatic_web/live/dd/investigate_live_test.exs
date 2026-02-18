defmodule PrismaticWeb.DD.InvestigateLiveTest do
  @moduledoc """
  Tests for the DD InvestigateLive LiveView.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticDd.Investigation

  describe "mount and handle_params" do
    test "redirects to cases list when case not found", %{conn: conn} do
      assert {:error, {:live_redirect, %{to: "/hub/dd/cases"}}} =
               live(conn, ~p"/hub/dd/cases/nonexistent-case-id/investigate")
    end

    test "renders investigation page for valid case", %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Test Investigation Case")
      {:ok, entity} = PrismaticDd.create_company("Test Corp s.r.o.")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, entity.id)

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      assert html =~ "Test Investigation Case"
      assert html =~ "Test Corp s.r.o."
      assert html =~ "OSINT Sources"
      assert html =~ "Run Investigation"
    end

    test "pre-selects all entities on mount", %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Selection Test")
      {:ok, entity1} = PrismaticDd.create_company("Company A")
      {:ok, entity2} = PrismaticDd.create_person("Person B")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, entity1.id)
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, entity2.id)

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      # Both entities should appear as checked checkboxes
      assert html =~ "Company A"
      assert html =~ "Person B"
    end

    test "shows empty state when no entities in case", %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Empty Case")

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      assert html =~ "No entities in this case"
    end

    test "displays all OSINT sources grouped by category", %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Source Display Test")

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      # Check source categories are displayed
      assert html =~ "Business Registry"
      assert html =~ "ARES"
      assert html =~ "InfoDeska"
    end

    test "shows back to case link", %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Nav Test")

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      assert html =~ "Back to Case"
    end
  end

  describe "entity selection events" do
    setup %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Toggle Test")
      {:ok, entity} = PrismaticDd.create_company("Toggle Corp")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, entity.id)

      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      %{view: view, entity: entity, case_data: case_data}
    end

    test "toggle_entity deselects a selected entity", %{view: view, entity: entity} do
      # Entity is pre-selected on mount, toggle should deselect
      html = view |> element("input[phx-value-id='#{entity.id}']") |> render_click()

      # After deselect, the button should show 0 entities
      assert html =~ "0 entities"
    end

    test "select_all_entities selects all entities", %{view: view} do
      html = view |> element("button", "All") |> render_click()

      assert html =~ "1 entities"
    end

    test "deselect_all_entities deselects all entities", %{view: view} do
      html = view |> element("button", "None") |> render_click()

      assert html =~ "0 entities"
    end
  end

  describe "source selection events" do
    setup %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Source Toggle Test")
      {:ok, entity} = PrismaticDd.create_company("Source Corp")
      {:ok, _} = PrismaticDd.add_entity_to_case(case_data.id, entity.id)

      {:ok, view, _html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      %{view: view, case_data: case_data}
    end

    test "toggle_source toggles source selection", %{view: view} do
      # Toggle a source by ID
      render_click(view, "toggle_source", %{"id" => "ares"})

      # The view should update (we just verify no crash)
      assert render(view) =~ "ARES"
    end

    test "select_recommended selects sources for entity types", %{view: view} do
      html = view |> element("button", "Recommended") |> render_click()

      # For a company entity, recommended sources should include ARES
      assert html =~ "ARES"
    end
  end

  describe "empty state" do
    test "shows empty state message when no investigation run", %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Empty State Test")

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      assert html =~ "No investigation run yet"
      assert html =~ "Select entities and sources"
    end
  end

  describe "risk and progress helpers" do
    test "displays case risk level badge", %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Risk Badge Test")
      PrismaticDd.set_case_risk(case_data.id, :high)

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      assert html =~ "Risk:"
      assert html =~ "High"
    end

    test "displays case status badge", %{conn: conn} do
      {:ok, case_data} = PrismaticDd.create_case("Status Badge Test")

      {:ok, _view, html} = live(conn, ~p"/hub/dd/cases/#{case_data.id}/investigate")

      assert html =~ "Draft"
    end
  end

  describe "all_sources metadata" do
    test "all_sources returns expected structure" do
      sources = Investigation.all_sources()

      assert is_list(sources)
      assert length(sources) == 13

      Enum.each(sources, fn source ->
        assert Map.has_key?(source, :module)
        assert Map.has_key?(source, :id)
        assert Map.has_key?(source, :name)
        assert Map.has_key?(source, :category)
      end)
    end
  end
end
