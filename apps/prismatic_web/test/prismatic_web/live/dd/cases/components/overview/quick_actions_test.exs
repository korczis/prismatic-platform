defmodule PrismaticWeb.DD.Cases.Components.Overview.QuickActionsTest do
  @moduledoc """
  Render-only tests for the Phase 10 component
  `Components.Overview.QuickActions`. Locks down the section header,
  navigate URL with `case_id` interpolation, all 5 phx-click event
  bindings (4× switch_tab + 1× export_case_json), and the dynamic
  count interpolation in the Entities/Graph button labels.

  Mirrors the fixture+assertion shape of `top_entities_preview_test.exs`
  (Phase 9). Uses regex `~r/<tag[^>]*>\\s*Text\\s*<\\/tag>/` for
  assertions where text could appear in HEEx comments (Phase 8 lesson).
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.QuickActions

  @base_attrs %{case_id: "case-123", entities_count: 3, graph_count: 2}

  describe "QuickActions.quick_actions/1 — section + labels" do
    test "renders the section header + all 6 action labels" do
      html = render_component(&QuickActions.quick_actions/1, @base_attrs)

      assert html =~ ~r/<span[^>]*>\s*Quick Actions\s*<\/span>/
      assert html =~ "Run OSINT Investigation"
      assert html =~ "Entities (3)"
      assert html =~ "Graph (2)"
      assert html =~ "Report"
      assert html =~ "Timeline"
      assert html =~ "Export JSON"
    end

    test "interpolates count attrs into button labels" do
      html =
        render_component(&QuickActions.quick_actions/1, %{
          @base_attrs
          | entities_count: 0,
            graph_count: 17
        })

      assert html =~ "Entities (0)"
      assert html =~ "Graph (17)"
      refute html =~ "Entities (3)"
    end
  end

  describe "QuickActions.quick_actions/1 — navigation + events" do
    test "builds the OSINT investigation link with case_id interpolated" do
      html =
        render_component(&QuickActions.quick_actions/1, %{
          @base_attrs
          | case_id: "case-xyz"
        })

      assert html =~ ~s(href="/hub/dd/cases/case-xyz/investigate")
    end

    test "wires switch_tab events for entities, graph, readme, timeline" do
      html = render_component(&QuickActions.quick_actions/1, @base_attrs)

      assert html =~ ~s(phx-click="switch_tab")
      assert html =~ ~s(phx-value-tab="entities")
      assert html =~ ~s(phx-value-tab="graph")
      assert html =~ ~s(phx-value-tab="readme")
      assert html =~ ~s(phx-value-tab="timeline")
    end

    test "wires the export_case_json event for the export button" do
      html = render_component(&QuickActions.quick_actions/1, @base_attrs)

      assert html =~ ~s(phx-click="export_case_json")
    end
  end
end
