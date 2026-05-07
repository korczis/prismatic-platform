defmodule PrismaticWeb.DD.Cases.Components.OverviewAndModalTest do
  @moduledoc """
  Render smoke tests for the Phase 5 components extracted from
  `cases_live_new.ex`:

    * `Overview.FootprintCards` — 4-card quick stats grid at the top of
      the overview tab.
    * `Overview.StatsGrid` — entity / relationship / document /
      identifier counts.
    * `DigitalFootprintModal` — gated modal with 4 focus tabs (`score`,
      `platforms`, `entities`, `progress`) plus a fallback prompt.

  Same shape as `components_render_test.exs` — no socket, no
  LiveViewTest mount. Locks down the visible-HTML contract.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.DigitalFootprintModal
  alias PrismaticWeb.DD.Cases.Components.Overview.FootprintCards
  alias PrismaticWeb.DD.Cases.Components.Overview.StatsGrid

  describe "Overview.FootprintCards.footprint_cards/1" do
    test "renders all 4 quick cards with focus markers" do
      aggregate = %{
        total_score: 7,
        platform_categories: %{social: 3, code: 2},
        contributing_entities: [
          %{name: "Alice", footprint_score: 8},
          %{name: "Bob", footprint_score: 5}
        ]
      }

      html =
        render_component(&FootprintCards.footprint_cards/1,
          digital_footprint_aggregate: aggregate,
          entities: [%{id: "e1"}, %{id: "e2"}, %{id: "e3"}]
        )

      assert html =~ "Digital Footprint Analysis"
      assert html =~ "Total Score"
      assert html =~ "Platform Coverage"
      assert html =~ "Top Contributors"
      assert html =~ "Analysis Progress"
      # Each card carries a phx-value-focus marker for the modal router
      assert html =~ ~s(phx-value-focus="score")
      assert html =~ ~s(phx-value-focus="platforms")
      assert html =~ ~s(phx-value-focus="entities")
      assert html =~ ~s(phx-value-focus="progress")
      # Total score is rendered in the header
      assert html =~ "7/10"
    end

    test "tolerates empty aggregate (zero state)" do
      aggregate = %{total_score: 0, platform_categories: %{}, contributing_entities: []}

      html =
        render_component(&FootprintCards.footprint_cards/1,
          digital_footprint_aggregate: aggregate,
          entities: []
        )

      assert html =~ "0/10"
      assert html =~ "Total Score"
    end
  end

  describe "Overview.StatsGrid.stats_grid/1" do
    test "renders the 4 stat tiles with the supplied counts" do
      html =
        render_component(&StatsGrid.stats_grid/1,
          entities: [%{id: "e1"}, %{id: "e2"}, %{id: "e3"}],
          graph: [%{id: "r1"}],
          documents_count: 5,
          total_identifiers: 11
        )

      assert html =~ "Entities"
      assert html =~ "Relationships"
      assert html =~ "Documents"
      assert html =~ "Identifiers"
      # The numeric counts must appear verbatim
      assert html =~ ">3<"
      assert html =~ ">1<"
      assert html =~ ">5<"
      assert html =~ ">11<"
    end
  end

  describe "DigitalFootprintModal.digital_footprint_modal/1" do
    @aggregate %{
      total_score: 6,
      platform_categories: %{social: 2, professional: 1},
      contributing_entities: [%{name: "Alice", footprint_score: 7, platforms: [:linkedin, :github]}]
    }

    test "renders nothing when @show_footprint_modal is false" do
      html =
        render_component(&DigitalFootprintModal.digital_footprint_modal/1,
          show_footprint_modal: false,
          footprint_focus: "score",
          digital_footprint_aggregate: @aggregate,
          entities: [],
          case_entities: []
        )

      refute html =~ "Digital Footprint Analysis"
    end

    test "renders score tab content for focus=\"score\"" do
      html =
        render_component(&DigitalFootprintModal.digital_footprint_modal/1,
          show_footprint_modal: true,
          footprint_focus: "score",
          digital_footprint_aggregate: @aggregate,
          entities: [%{id: "e1"}],
          case_entities: [%{id: "e1"}]
        )

      assert html =~ "Score Analysis"
      assert html =~ "Score Distribution"
      assert html =~ "Quality Rating"
      assert html =~ "6/10"
    end

    test "renders platforms tab content for focus=\"platforms\"" do
      html =
        render_component(&DigitalFootprintModal.digital_footprint_modal/1,
          show_footprint_modal: true,
          footprint_focus: "platforms",
          digital_footprint_aggregate: @aggregate,
          entities: [],
          case_entities: []
        )

      assert html =~ "Platform Coverage Details"
    end

    test "renders entities tab content for focus=\"entities\"" do
      html =
        render_component(&DigitalFootprintModal.digital_footprint_modal/1,
          show_footprint_modal: true,
          footprint_focus: "entities",
          digital_footprint_aggregate: @aggregate,
          entities: [],
          case_entities: []
        )

      assert html =~ "Entity Breakdown"
      assert html =~ "Alice"
    end

    test "renders progress tab content for focus=\"progress\"" do
      html =
        render_component(&DigitalFootprintModal.digital_footprint_modal/1,
          show_footprint_modal: true,
          footprint_focus: "progress",
          digital_footprint_aggregate: @aggregate,
          entities: [%{id: "e1"}, %{id: "e2"}],
          case_entities: [%{id: "e1"}, %{id: "e2"}]
        )

      assert html =~ "Analysis Progress"
      assert html =~ "Entities Analyzed"
    end

    test "renders fallback prompt for unknown focus" do
      html =
        render_component(&DigitalFootprintModal.digital_footprint_modal/1,
          show_footprint_modal: true,
          footprint_focus: "unknown",
          digital_footprint_aggregate: @aggregate,
          entities: [],
          case_entities: []
        )

      assert html =~ "Select a focus area"
    end
  end
end
