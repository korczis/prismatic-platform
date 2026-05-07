defmodule PrismaticWeb.DD.Cases.Components.Overview.DigitalFootprintPanelTest do
  @moduledoc """
  Render-only tests for the Phase 7 component
  `Components.Overview.DigitalFootprintPanel`. Locks down the three
  display states (aggregate-populated / metadata-fallback / empty)
  plus the platform-categories sub-grid.

  Mirrors the fixture+assertion shape of `overview_and_modal_test.exs`
  (Phase 5) and `entities_tab_test.exs` (Phase 6).
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.Overview.DigitalFootprintPanel

  @populated_aggregate %{
    total_score: 7,
    platform_categories: %{social: 3, professional: 2},
    contributing_entities: [
      %{name: "Alice", type: :person, footprint_score: 8, platforms: [:linkedin, :github]},
      %{name: "Bob", type: :person, footprint_score: 6, platforms: [:twitter]}
    ]
  }

  @empty_aggregate %{
    total_score: 0,
    platform_categories: %{},
    contributing_entities: []
  }

  describe "DigitalFootprintPanel.digital_footprint_panel/1 — populated aggregate" do
    test "renders the central score gauge + entity breakdown when total_score > 0" do
      html =
        render_component(&DigitalFootprintPanel.digital_footprint_panel/1,
          digital_footprint_aggregate: @populated_aggregate,
          case_data: %{metadata: %{}}
        )

      assert html =~ "Digital Footprint"
      assert html =~ "Aggregate Score"
      assert html =~ "Entity Breakdown"
      # Score appears in the gauge label (with surrounding whitespace from HEEx indentation)
      assert html =~ ~r/>\s*7\s*<\/span>/
      # Both contributing entities surface in the per-entity breakdown
      assert html =~ "Alice"
      assert html =~ "Bob"
      # Contributors counter
      assert html =~ "2 entities"
    end

    test "renders platform category breakdown when categories non-empty" do
      html =
        render_component(&DigitalFootprintPanel.digital_footprint_panel/1,
          digital_footprint_aggregate: @populated_aggregate,
          case_data: %{metadata: %{}}
        )

      # Categories rendered with capitalize directive
      assert html =~ "social"
      assert html =~ "professional"
    end

    test "renders +N more overflow indicator when contributors > 6" do
      many_contributors =
        for i <- 1..10,
            do: %{
              name: "Entity#{i}",
              type: :person,
              footprint_score: 5,
              platforms: []
            }

      aggregate = %{@populated_aggregate | contributing_entities: many_contributors}

      html =
        render_component(&DigitalFootprintPanel.digital_footprint_panel/1,
          digital_footprint_aggregate: aggregate,
          case_data: %{metadata: %{}}
        )

      assert html =~ "+4 more entities"
    end
  end

  describe "DigitalFootprintPanel.digital_footprint_panel/1 — metadata fallback" do
    test "renders the case-level platform grid when aggregate empty + metadata.digital_footprint present" do
      case_data = %{
        metadata: %{
          "digital_footprint" => %{
            "linkedin" => "https://linkedin.com/in/alice",
            "github" => "https://github.com/alice"
          }
        }
      }

      html =
        render_component(&DigitalFootprintPanel.digital_footprint_panel/1,
          digital_footprint_aggregate: @empty_aggregate,
          case_data: case_data
        )

      assert html =~ "Platforms Found"
      # Both platform names appear in the grid
      assert html =~ "linkedin"
      assert html =~ "github"
      # External-link href present
      assert html =~ ~s(href="https://linkedin.com/in/alice")
      # Platform count badge (with whitespace from HEEx indentation)
      assert html =~ ~r/>\s*2\s*<\/span>/
    end
  end

  describe "DigitalFootprintPanel.digital_footprint_panel/1 — empty state" do
    test "renders the no-data prompt when aggregate empty + metadata absent" do
      html =
        render_component(&DigitalFootprintPanel.digital_footprint_panel/1,
          digital_footprint_aggregate: @empty_aggregate,
          case_data: %{metadata: %{}}
        )

      assert html =~ "No digital footprint data"
      assert html =~ "Run entity analysis"
    end

    test "tolerates non-map metadata field" do
      html =
        render_component(&DigitalFootprintPanel.digital_footprint_panel/1,
          digital_footprint_aggregate: @empty_aggregate,
          case_data: %{metadata: nil}
        )

      assert html =~ "No digital footprint data"
    end
  end
end
