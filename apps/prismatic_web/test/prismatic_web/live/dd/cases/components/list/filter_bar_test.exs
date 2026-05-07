defmodule PrismaticWeb.DD.Cases.Components.List.FilterBarTest do
  @moduledoc """
  Render-only tests for the Phase 12 / M5M Task 5 component
  `Components.List.FilterBar`. Locks the four status options, the
  active-status `selected` attribute, the search-input bound value,
  and the two `phx-change` event bindings.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.List.FilterBar

  describe "FilterBar — status options" do
    test "renders all five status options" do
      html =
        render_component(&FilterBar.cases_filter_bar/1,
          filter_status: nil,
          search_query: ""
        )

      assert html =~ "All Statuses"
      assert html =~ "Draft"
      assert html =~ "Active"
      assert html =~ "Review"
      assert html =~ "Closed"
    end

    test "marks the active status with the bare selected attribute" do
      html =
        render_component(&FilterBar.cases_filter_bar/1,
          filter_status: :active,
          search_query: ""
        )

      # Phoenix renders boolean-true HTML attrs as bare names (no ="true").
      assert html =~ ~s(<option value="active" selected)
      refute html =~ ~s(<option value="draft" selected)
      refute html =~ ~s(<option value="review" selected)
    end
  end

  describe "FilterBar — search input" do
    test "binds search_query as the input's value" do
      html =
        render_component(&FilterBar.cases_filter_bar/1,
          filter_status: nil,
          search_query: "abc-corp"
        )

      assert html =~ ~s(value="abc-corp")
      assert html =~ ~s(phx-debounce="300")
    end
  end

  describe "FilterBar — phx-change events" do
    test "emits filter_status and search_cases on the right elements" do
      html =
        render_component(&FilterBar.cases_filter_bar/1,
          filter_status: nil,
          search_query: ""
        )

      assert html =~ ~s(phx-change="filter_status")
      assert html =~ ~s(phx-change="search_cases")
    end
  end
end
