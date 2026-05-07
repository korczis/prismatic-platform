defmodule PrismaticWeb.DD.Cases.Components.Overview.RelationshipTypesTest do
  @moduledoc """
  Render-only tests for the Phase 11 / M5M Task 1 component
  `Components.Overview.RelationshipTypes`. Locks down empty-list
  contract, populated render with labels + counts, and the
  `phx-click="switch_tab"` event wiring to the graph tab.

  Mirrors the fixture+assertion shape of `quick_actions_test.exs`
  (Phase 10). Uses regex `~r/<tag[^>]*>\\s*Text\\s*<\\/tag>/` for
  `refute` assertions to avoid HEEx-comment substring leakage.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.RelationshipTypes

  describe "RelationshipTypes.relationship_types/1" do
    test "renders nothing visible when @rel_types is empty" do
      html = render_component(&RelationshipTypes.relationship_types/1, rel_types: [])

      # HEEx-comment trap: bare `refute html =~ "Relationship Types"` would
      # match the literal `<!-- Relationship Types -->` comment. Pin to <h3>.
      refute html =~ ~r/<h3[^>]*>\s*Relationship Types\s*<\/h3>/
    end

    test "renders header + per-type badges with labels and counts when populated" do
      html =
        render_component(&RelationshipTypes.relationship_types/1,
          rel_types: [{"Owns", 5}, {"Controls", 2}]
        )

      assert html =~ ~r/<h3[^>]*>\s*Relationship Types\s*<\/h3>/
      assert html =~ "Owns"
      assert html =~ "Controls"
      assert html =~ ~r/>\s*5\s*</
      assert html =~ ~r/>\s*2\s*</
      assert html =~ "View graph"
    end

    test "wires the switch_tab event to the graph tab" do
      html =
        render_component(&RelationshipTypes.relationship_types/1,
          rel_types: [{"Owns", 1}]
        )

      assert html =~ ~s(phx-click="switch_tab")
      assert html =~ ~s(phx-value-tab="graph")
    end
  end
end
