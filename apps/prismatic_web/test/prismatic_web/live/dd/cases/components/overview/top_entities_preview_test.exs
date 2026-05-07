defmodule PrismaticWeb.DD.Cases.Components.Overview.TopEntitiesPreviewTest do
  @moduledoc """
  Render-only tests for the Phase 9 component
  `Components.Overview.TopEntitiesPreview`. Locks down:

    * Empty-list contract (renders nothing visible — no `<h3>Entities</h3>`).
    * Populated-list rendering with section header + counter + per-entity row.
    * Risk-badge surfacing when `entity.analysis["risk_assessment"]` populated.
    * Alpine `x-data` + popover wiring preserved verbatim across the
      component boundary (locks the JS contract).
    * Identifier filtering: only URL identifiers render as social links;
      non-URL identifiers count toward the IDs counter only.

  Mirrors the fixture+assertion shape of `digital_footprint_panel_test.exs`
  (Phase 7) and `investigation_intelligence_test.exs` (Phase 8).
  Uses regex `~r/<tag[^>]*>\\s*Text\\s*<\\/tag>/` for `refute` assertions
  to avoid HTML-comment substring leakage (Phase 8 lesson).
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.TopEntitiesPreview

  @entity_alice %{
    id: "e1",
    name: "Alice Wonderland",
    type: :person,
    identifiers: %{},
    analysis: %{}
  }

  @entity_with_risk %{
    id: "e2",
    name: "RiskCo",
    type: :company,
    identifiers: %{},
    analysis: %{"risk_assessment" => %{"results" => %{"overall_risk" => "high"}}}
  }

  describe "TopEntitiesPreview.top_entities_preview/1 — empty list" do
    test "renders no Entities header when @entities is empty" do
      html = render_component(&TopEntitiesPreview.top_entities_preview/1, entities: [])

      # Match the rendered <h3>, not raw substring (HEEx comment trap)
      refute html =~ ~r/<h3[^>]*>\s*Entities\s*<\/h3>/
    end
  end

  describe "TopEntitiesPreview.top_entities_preview/1 — populated list" do
    test "renders header + 'View all (N)' counter + entity name" do
      html =
        render_component(&TopEntitiesPreview.top_entities_preview/1, entities: [@entity_alice])

      assert html =~ ~r/<h3[^>]*>\s*Entities\s*<\/h3>/
      assert html =~ "View all (1)"
      assert html =~ "Alice Wonderland"
      assert html =~ "Person"
    end

    test "renders risk badge when entity.analysis.risk_assessment is populated" do
      html =
        render_component(&TopEntitiesPreview.top_entities_preview/1,
          entities: [@entity_with_risk]
        )

      assert html =~ "RiskCo"
      assert html =~ ">high<" or html =~ ~r/>\s*high\s*</
    end

    test "caps the rendered rows at 6 entities" do
      many = for i <- 1..10, do: %{@entity_alice | id: "e#{i}", name: "Entity#{i}"}
      html = render_component(&TopEntitiesPreview.top_entities_preview/1, entities: many)

      # All 10 are in counter
      assert html =~ "View all (10)"
      # Only 6 names appear in the row list — verify Entity1..Entity6 present, Entity7..10 absent
      assert html =~ "Entity1"
      assert html =~ "Entity6"
      refute html =~ "Entity7"
      refute html =~ "Entity10"
    end

    test "wires standard phx-click events for switch_tab + quick_investigate_entity" do
      html =
        render_component(&TopEntitiesPreview.top_entities_preview/1, entities: [@entity_alice])

      assert html =~ ~s(phx-click="switch_tab")
      assert html =~ ~s(phx-click="quick_investigate_entity")
      assert html =~ ~s(phx-value-entity_id="e1")
    end
  end

  describe "TopEntitiesPreview.top_entities_preview/1 — Alpine state contract" do
    test "preserves x-data scope + x-show + x-cloak + transition directives" do
      html =
        render_component(&TopEntitiesPreview.top_entities_preview/1, entities: [@entity_alice])

      assert html =~ ~s(x-data="{ showQuickView: false }")
      assert html =~ ~s(x-on:mouseenter="showQuickView = true")
      assert html =~ ~s(x-on:mouseleave="showQuickView = false")
      assert html =~ ~s(x-show="showQuickView")
      assert html =~ "x-cloak"
      assert html =~ "x-transition:enter"
    end
  end

  describe "TopEntitiesPreview.top_entities_preview/1 — identifier filtering" do
    test "renders URL identifiers as anchor tags, ignores non-URL ones" do
      entity = %{
        @entity_alice
        | identifiers: %{
            "twitter" => "https://twitter.com/alice",
            "ico" => "12345678"
          }
      }

      html = render_component(&TopEntitiesPreview.top_entities_preview/1, entities: [entity])

      # URL identifier renders as anchor
      assert html =~ ~s(href="https://twitter.com/alice")
      # IDs counter shows total (2)
      assert html =~ "2 IDs"
      # Non-URL value is NOT used as an href
      refute html =~ ~s(href="12345678")
    end
  end
end
