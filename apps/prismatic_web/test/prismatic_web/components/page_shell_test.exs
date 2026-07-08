defmodule PrismaticWeb.Components.PageShellTest do
  use ExUnit.Case, async: true

  import Phoenix.Component
  import Phoenix.LiveViewTest
  import PrismaticWeb.Components.PageShell

  describe "page_shell/1 — container" do
    test "renders inner block content" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.page_shell>
              <p>BODY_CONTENT</p>
            </.page_shell>
            """
          end,
          %{}
        )

      assert html =~ "BODY_CONTENT"
    end

    test "applies the default :wide max-width" do
      html = render_component(&page_shell/1, %{inner_block: []})
      assert html =~ "max-w-screen-2xl"
      assert html =~ ~s(data-page-shell="wide")
    end

    test "maps each max_width preset to its Tailwind class" do
      presets = [
        {:wide, "max-w-screen-2xl"},
        {:narrow, "max-w-screen-xl"},
        {:prose, "max-w-3xl"},
        {:full, "max-w-none"}
      ]

      for {preset, class} <- presets do
        html = render_component(&page_shell/1, %{max_width: preset, inner_block: []})
        assert html =~ class, "max_width=#{preset} missing #{class}"
        assert html =~ ~s(data-page-shell="#{preset}")
      end
    end

    test "applies mobile-first responsive padding" do
      html = render_component(&page_shell/1, %{inner_block: []})
      assert html =~ "px-4"
      assert html =~ "sm:px-6"
      assert html =~ "lg:px-8"
    end

    test "merges custom class" do
      html = render_component(&page_shell/1, %{class: "extra-shell-class", inner_block: []})
      assert html =~ "extra-shell-class"
    end
  end

  describe "page_shell/1 — header opt-in" do
    test "renders NO header when title is nil (legacy pages keep their own heading)" do
      html = render_component(&page_shell/1, %{inner_block: []})
      refute html =~ "<h1"
    end

    test "renders a page_header when title is set" do
      html = render_component(&page_shell/1, %{title: "Breach Intelligence", inner_block: []})
      assert html =~ "Breach Intelligence"
      assert html =~ "<h1"
    end

    test "forwards subtitle and breadcrumbs to the header" do
      html =
        render_component(&page_shell/1, %{
          title: "Reports",
          subtitle: "Investigation library",
          breadcrumbs: [%{label: "OSINT", href: "/hub/osint"}, %{label: "Reports"}],
          inner_block: []
        })

      assert html =~ "Investigation library"
      assert html =~ "OSINT"
      assert html =~ "Reports"
    end
  end

  describe "page_shell/1 — full_bleed escape" do
    test "renders raw content with no container wrapper when full_bleed" do
      html =
        render_component(
          fn assigns ->
            ~H"""
            <.page_shell full_bleed={true}>
              <p>BODY_CONTENT</p>
            </.page_shell>
            """
          end,
          %{}
        )

      assert html =~ "BODY_CONTENT"
      refute html =~ "data-page-shell"
      refute html =~ "max-w-screen-2xl"
    end

    test "full_bleed suppresses the header even when title is set" do
      html =
        render_component(&page_shell/1, %{full_bleed: true, title: "Graph Explorer", inner_block: []})

      refute html =~ "<h1"
    end
  end
end
