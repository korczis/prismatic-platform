defmodule PrismaticWeb.DD.Cases.Components.EntitiesTabTest do
  @moduledoc """
  Render-only tests for the Phase 6 components extracted from
  `entities_tab/1`:

    * `EntitiesFilterBar` — search input + filter dropdown + counter +
      Add Entity toggle.
    * `EntitiesAddModal` — add-entity panel gated by `@show_add_entity`.
    * `EntitiesTable` — grid of entity cards (assumes non-empty list;
      empty-state branches stay at the parent).

  Mirrors the fixture+assertion shape of
  `components_render_test.exs` and `overview_and_modal_test.exs`.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.EntitiesAddModal
  alias PrismaticWeb.DD.Cases.Components.EntitiesFilterBar
  alias PrismaticWeb.DD.Cases.Components.EntitiesTable

  describe "EntitiesFilterBar.entities_filter_bar/1" do
    test "renders search input pre-populated with current query" do
      html =
        render_component(&EntitiesFilterBar.entities_filter_bar/1,
          entity_search_query: "alice",
          entity_filter: :all,
          filtered_count: 12,
          total_count: 30
        )

      assert html =~ ~s(value="alice")
      assert html =~ ~s(phx-change="search_entities")
      assert html =~ ~s(phx-change="filter_entities")
      assert html =~ ~s(phx-click="toggle_add_entity")
      assert html =~ "Add Entity"
    end

    test "marks the matching <option> selected for current entity_filter" do
      html =
        render_component(&EntitiesFilterBar.entities_filter_bar/1,
          entity_search_query: "",
          entity_filter: :company,
          filtered_count: 5,
          total_count: 5
        )

      # Phoenix renders selected={true} as a bare `selected` attribute on the option
      assert html =~ ~s(<option value="company" selected)
      refute html =~ ~s(<option value="all" selected)
    end

    test "renders filtered/total counter" do
      html =
        render_component(&EntitiesFilterBar.entities_filter_bar/1,
          entity_search_query: "",
          entity_filter: :all,
          filtered_count: 3,
          total_count: 17
        )

      assert html =~ "3 of 17"
    end
  end

  describe "EntitiesAddModal.entities_add_modal/1" do
    test "renders nothing when @show_add_entity is false" do
      html =
        render_component(&EntitiesAddModal.entities_add_modal/1,
          show_add_entity: false,
          available_entities: [%{id: "e1", name: "Alice", type: :person}],
          case_entity_ids: []
        )

      refute html =~ "Add Entity to Case"
      refute html =~ "Alice"
    end

    test "lists only entities NOT already in @case_entity_ids" do
      html =
        render_component(&EntitiesAddModal.entities_add_modal/1,
          show_add_entity: true,
          available_entities: [
            %{id: "e1", name: "Alice", type: :person},
            %{id: "e2", name: "Bob", type: :person},
            %{id: "e3", name: "Acme Corp", type: :company}
          ],
          case_entity_ids: ["e1"]
        )

      assert html =~ "Add Entity to Case"
      refute html =~ "Alice"
      assert html =~ "Bob"
      assert html =~ "Acme Corp"
      assert html =~ ~s(phx-click="add_entity_to_case")
      assert html =~ ~s(phx-value-entity_id="e2")
    end
  end

  describe "EntitiesTable.entities_table/1" do
    @entity_alice %{
      id: "e1",
      name: "Alice Wonderland",
      type: :person,
      identifiers: %{"email" => "alice@example.com", "linkedin" => "https://linkedin.com/in/alice"},
      documents: [%{id: "d1"}],
      analysis: %{
        "risk_assessment" => %{"results" => %{"overall_risk" => "medium"}},
        "digital_footprint" => %{"results" => %{"footprint_score" => 7}}
      }
    }

    @entity_corp %{
      id: "e2",
      name: "TechCorp Inc",
      type: :company,
      identifiers: %{"domain" => "techcorp.com"},
      documents: [],
      analysis: %{}
    }

    test "renders a card per entity with name, type, action buttons" do
      html =
        render_component(&EntitiesTable.entities_table/1,
          filtered_entities: [@entity_alice, @entity_corp]
        )

      assert html =~ "Alice Wonderland"
      assert html =~ "TechCorp Inc"
      assert html =~ "Person"
      assert html =~ "Company"
      assert html =~ ~s(phx-click="remove_entity")
      assert html =~ ~s(phx-click="investigate_entity_labs")
      assert html =~ ~s(phx-click="quick_investigate_entity")
      assert html =~ "Details"
      assert html =~ "Labs"
      assert html =~ "Investigate"
    end

    test "surfaces the risk badge when analysis.risk_assessment is populated" do
      html =
        render_component(&EntitiesTable.entities_table/1, filtered_entities: [@entity_alice])

      # "medium" is the configured risk level for Alice
      assert html =~ "medium"
      # Footprint analysis chip
      assert html =~ "Footprint: 7/10"
    end

    test "renders the per-card stats counter row (IDs / docs / analyses)" do
      html =
        render_component(&EntitiesTable.entities_table/1, filtered_entities: [@entity_alice])

      assert html =~ "2 IDs"
      assert html =~ "1 docs"
      assert html =~ "2 analyses"
    end
  end
end
