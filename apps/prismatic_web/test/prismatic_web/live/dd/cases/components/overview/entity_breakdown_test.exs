defmodule PrismaticWeb.DD.Cases.Components.Overview.EntityBreakdownTest do
  @moduledoc """
  Render-only tests for the Phase 11 / M5M Task 3 component
  `Components.Overview.EntityBreakdown` — first locals-passing
  extraction with 5 integer attrs.

  Locks the empty-state contract, the per-type gating (only types with
  count > 0 render), and the percentage calculation that drives the
  bar widths.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.EntityBreakdown

  describe "EntityBreakdown — empty state" do
    test "renders empty-state link when entity_count is 0" do
      html =
        render_component(&EntityBreakdown.entity_breakdown/1,
          entity_count: 0,
          persons: 0,
          companies: 0,
          domains: 0,
          assets: 0
        )

      assert html =~ "No entities in this case yet"
      assert html =~ ~s(href="/hub/dd/entities")
      refute html =~ "Persons"
      refute html =~ "Companies"
    end
  end

  describe "EntityBreakdown — populated state" do
    test "renders only the per-type rows where count > 0" do
      html =
        render_component(&EntityBreakdown.entity_breakdown/1,
          entity_count: 5,
          persons: 2,
          companies: 3,
          domains: 0,
          assets: 0
        )

      assert html =~ "Persons"
      assert html =~ "Companies"
      refute html =~ "Domains"
      refute html =~ "Assets"
    end

    test "computes per-type bar width percentage from count and entity_count" do
      html =
        render_component(&EntityBreakdown.entity_breakdown/1,
          entity_count: 4,
          persons: 1,
          companies: 1,
          domains: 1,
          assets: 1
        )

      # Each type at 25% width (1/4 * 100)
      assert html =~ "width: 25%"
      # All four type counts visible
      assert html =~ "Persons"
      assert html =~ "Companies"
      assert html =~ "Domains"
      assert html =~ "Assets"
    end

    test "renders the section header in both states" do
      for ec <- [0, 3] do
        html =
          render_component(&EntityBreakdown.entity_breakdown/1,
            entity_count: ec,
            persons: ec,
            companies: 0,
            domains: 0,
            assets: 0
          )

        assert html =~ ~r/<h3[^>]*>\s*Entity Breakdown\s*<\/h3>/
      end
    end
  end
end
