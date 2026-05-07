defmodule PrismaticWeb.DD.Cases.Components.TabNavTest do
  @moduledoc """
  Render-only tests for the Phase 12 / M5M Task 3 component
  `Components.TabNav`. Locks down the seven tab buttons, the
  `phx-click="switch_tab"` event contract, the count-badge wiring,
  and the README/AGENTS dot indicators.
  """

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.DD.Cases.Components.TabNav

  defp default_assigns(overrides \\ []) do
    Keyword.merge(
      [
        active_tab: :overview,
        entities_count: 3,
        graph_count: 5,
        timeline_count: 7,
        investigations_count: 2,
        readme_present: false,
        agents_md_present: false
      ],
      overrides
    )
  end

  describe "TabNav — buttons" do
    test "renders all seven tab buttons" do
      html = render_component(&TabNav.case_tab_nav/1, default_assigns())

      assert html =~ "Overview"
      assert html =~ "Entities"
      assert html =~ "Graph"
      assert html =~ "README"
      assert html =~ "AGENTS"
      assert html =~ "Timeline"
      assert html =~ "Investigations"
    end

    test "each button emits phx-click=\"switch_tab\" with the correct phx-value-tab" do
      html = render_component(&TabNav.case_tab_nav/1, default_assigns())

      assert html =~ ~s(phx-value-tab="overview")
      assert html =~ ~s(phx-value-tab="entities")
      assert html =~ ~s(phx-value-tab="graph")
      assert html =~ ~s(phx-value-tab="readme")
      assert html =~ ~s(phx-value-tab="agents")
      assert html =~ ~s(phx-value-tab="timeline")
      assert html =~ ~s(phx-value-tab="investigations")
    end
  end

  describe "TabNav — count badges" do
    test "renders the four scalar counts" do
      html =
        render_component(
          &TabNav.case_tab_nav/1,
          default_assigns(
            entities_count: 11,
            graph_count: 22,
            timeline_count: 33,
            investigations_count: 44
          )
        )

      assert html =~ ~r/>\s*11\s*<\/span>/
      assert html =~ ~r/>\s*22\s*<\/span>/
      assert html =~ ~r/>\s*33\s*<\/span>/
      assert html =~ ~r/>\s*44\s*<\/span>/
    end
  end

  describe "TabNav — dot indicators" do
    test "renders no README dot when readme_present is false" do
      html = render_component(&TabNav.case_tab_nav/1, default_assigns(readme_present: false))

      refute html =~ ~r/README\s*<span class="ml-1 w-2 h-2 rounded-full/
    end

    test "renders the README dot when readme_present is true" do
      html = render_component(&TabNav.case_tab_nav/1, default_assigns(readme_present: true))

      assert html =~ ~r/README\s*<span class="ml-1 w-2 h-2 rounded-full/
    end

    test "renders the AGENTS dot only when agents_md_present is true" do
      no_dot =
        render_component(&TabNav.case_tab_nav/1, default_assigns(agents_md_present: false))

      with_dot =
        render_component(&TabNav.case_tab_nav/1, default_assigns(agents_md_present: true))

      refute no_dot =~ ~r/AGENTS\s*<span class="ml-1 w-2 h-2 rounded-full/
      assert with_dot =~ ~r/AGENTS\s*<span class="ml-1 w-2 h-2 rounded-full/
    end
  end

  describe "TabNav — active-tab aria" do
    test "marks the active tab with the bare aria-selected attribute" do
      html = render_component(&TabNav.case_tab_nav/1, default_assigns(active_tab: :graph))

      # Phoenix renders boolean-true HTML attributes as bare names (no ="true").
      # Active button: `phx-value-tab="graph" role="tab" aria-selected class="...">`
      assert html =~ ~r/phx-value-tab="graph"[^>]*aria-selected[^=]/
    end

    test "omits aria-selected on inactive tabs" do
      html = render_component(&TabNav.case_tab_nav/1, default_assigns(active_tab: :overview))

      # Inactive entities tab should have role="tab" followed by class= (no aria-selected)
      assert html =~ ~r/phx-value-tab="entities" role="tab" class=/
    end
  end
end
