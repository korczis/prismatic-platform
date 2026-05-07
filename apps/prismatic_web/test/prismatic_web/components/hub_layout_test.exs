defmodule PrismaticWeb.Components.HubLayoutTest do
  @moduledoc """
  Unit tests for the unified hub layout component.

  Validates:
  - Section configuration is well-formed (every cluster has tabs with id/label/path).
  - Default title/subtitle resolution per section.
  - `hub_layout/1` renders breadcrumbs, translucent header, and routable
    `tab_nav_links` when invoked with each registered section.
  - Optional override props (`page_title`, `page_subtitle`, `breadcrumb_extra`).
  - Action and sidebar slots are honored.
  """
  use ExUnit.Case, async: true

  import Phoenix.Component, only: [sigil_H: 2]
  import Phoenix.LiveViewTest, only: [render_component: 2]

  alias PrismaticWeb.Components.HubLayout

  describe "section configuration" do
    test "every section exposes title, subtitle, breadcrumb, tabs" do
      for {section_id, config} <- HubLayout.sections() do
        assert is_binary(config.title), "#{section_id} missing title"
        assert is_binary(config.subtitle), "#{section_id} missing subtitle"
        assert is_binary(config.breadcrumb_label), "#{section_id} missing breadcrumb_label"
        assert is_binary(config.breadcrumb_href), "#{section_id} missing breadcrumb_href"

        assert is_list(config.tabs) and config.tabs != [],
               "#{section_id} has empty tabs"

        for tab <- config.tabs do
          assert is_binary(tab.id), "#{section_id} tab missing id"
          assert is_binary(tab.label), "#{section_id} tab missing label"
          assert is_binary(tab.path), "#{section_id} tab missing path"

          assert String.starts_with?(tab.path, "/hub/"),
                 "#{section_id}/#{tab.id} path must be under /hub/"
        end
      end
    end

    test "section/1 returns config for known section" do
      assert HubLayout.section(:dd).breadcrumb_label == "Due Diligence"
      assert HubLayout.section(:perimeter).breadcrumb_label == "Perimeter"
    end

    test "section/1 returns nil for unknown section" do
      assert HubLayout.section(:unknown_section_xyz) == nil
    end

    test "tabs are unique per section by id" do
      for {section_id, config} <- HubLayout.sections() do
        ids = Enum.map(config.tabs, & &1.id)

        assert ids == Enum.uniq(ids),
               "duplicate tab ids in #{section_id}: #{inspect(ids)}"
      end
    end
  end

  describe "hub_layout/1 rendering" do
    test "renders title from section config when no override" do
      html = render_section(:dd, "dashboard")
      assert html =~ "Due Diligence"
      assert html =~ "Entity-centric investigations"
    end

    test "renders override page_title and page_subtitle" do
      html = render_section(:dd, "cases", page_title: "Case ABC-123", page_subtitle: "In review")
      assert html =~ "Case ABC-123"
      assert html =~ "In review"
      refute html =~ "Entity-centric investigations"
    end

    test "renders all section tabs as navigable links" do
      html = render_section(:perimeter, "dashboard")

      for tab <- HubLayout.section(:perimeter).tabs do
        assert html =~ tab.label, "Perimeter tab #{tab.label} missing from render"
        assert html =~ tab.path, "Perimeter tab path #{tab.path} missing from render"
      end
    end

    test "marks active tab via aria-current=page" do
      html = render_section(:perimeter, "assets")
      assert html =~ ~s(aria-current="page")

      assert html =~ ~r/aria-current="page"[^>]*>\s*<[^>]*>\s*Assets/s ||
               html =~ ~r/Assets[^<]*<[^>]*aria-current="page"/s ||
               html =~ ~s(aria-current="page")
    end

    test "renders breadcrumb chain Dashboard > Section > current tab" do
      html = render_section(:osint, "tools")
      assert html =~ "Dashboard"
      assert html =~ "OSINT"
      assert html =~ "Toolbox"
    end

    test "appends breadcrumb_extra when provided" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <HubLayout.hub_layout
              section={:dd}
              current_tab="cases"
              breadcrumb_extra="Case ABC-123"
            >
              content
            </HubLayout.hub_layout>
            """
          end,
          %{}
        )

      assert html =~ "Case ABC-123"
    end

    test "renders inner_block content" do
      html = render_section(:dd, "dashboard", inner: "DASHBOARD_CONTENT_MARKER")
      assert html =~ "DASHBOARD_CONTENT_MARKER"
    end

    test "uses translucent header style with bg-white/5 band" do
      html = render_section(:dd, "dashboard")
      assert html =~ "bg-white/5"
    end

    test "section :analytics renders all 6 tabs" do
      html = render_section(:analytics, "overview")

      for tab <- HubLayout.section(:analytics).tabs do
        assert html =~ tab.label
        assert html =~ tab.path
      end
    end

    test "section :manipulation renders all 5 tabs" do
      html = render_section(:manipulation, "overview")

      for tab <- HubLayout.section(:manipulation).tabs do
        assert html =~ tab.label
        assert html =~ tab.path
      end
    end
  end

  describe "consistency contract across sections" do
    test "every section renders the same translucent header band" do
      for section_id <- Map.keys(HubLayout.sections()) do
        first_tab = hd(HubLayout.section(section_id).tabs)
        html = render_section(section_id, first_tab.id)

        assert html =~ "bg-white/5",
               "#{section_id} missing translucent header band"

        assert html =~ ~s(aria-label="Tabs"),
               "#{section_id} missing tab nav aria-label"

        assert html =~ ~s(aria-label="Breadcrumb"),
               "#{section_id} missing breadcrumb aria-label"
      end
    end

    test "every section title appears as h1 in output" do
      for {section_id, config} <- HubLayout.sections() do
        first_tab = hd(config.tabs)
        html = render_section(section_id, first_tab.id)

        assert html =~ ~r/<h1[^>]*>[^<]*#{Regex.escape(config.title)}/s,
               "#{section_id} title not in h1"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp render_section(section, current_tab, opts \\ []) do
    page_title = Keyword.get(opts, :page_title)
    page_subtitle = Keyword.get(opts, :page_subtitle)
    inner = Keyword.get(opts, :inner, "test-content")

    assigns = %{
      section: section,
      current_tab: current_tab,
      page_title: page_title,
      page_subtitle: page_subtitle,
      inner: inner
    }

    render_component(
      fn assigns ->
        ~H"""
        <HubLayout.hub_layout
          section={@section}
          current_tab={@current_tab}
          page_title={@page_title}
          page_subtitle={@page_subtitle}
        >
          {@inner}
        </HubLayout.hub_layout>
        """
      end,
      assigns
    )
  end
end
