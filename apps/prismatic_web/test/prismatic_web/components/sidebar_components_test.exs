defmodule PrismaticWeb.Components.SidebarComponentsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import Phoenix.Component, only: [assign: 2]

  alias PrismaticWeb.Components.SidebarComponents, as: SC

  defp render(component_fn, assigns) do
    assigns =
      assigns
      |> Map.put_new(:__changed__, %{})
      |> assign([])

    assigns
    |> component_fn.()
    |> Phoenix.HTML.Safe.to_iodata()
    |> IO.iodata_to_binary()
  end

  defp make_slot(text) do
    [%{__slot__: :inner_block, inner_block: fn _assigns, _slot -> text end}]
  end

  describe "sidebar_section/1" do
    test "renders section title with correct styling" do
      html =
        render(&SC.sidebar_section/1, %{
          title: "Investigate",
          inner_block: make_slot("content")
        })

      assert html =~ "Investigate"
      assert html =~ "uppercase"
      assert html =~ "tracking-wider"
      assert html =~ "text-gray-400"
      assert html =~ "<ul"
    end

    test "renders inner block content" do
      html =
        render(&SC.sidebar_section/1, %{
          title: "Test",
          inner_block: make_slot("my-content")
        })

      assert html =~ "my-content"
    end
  end

  describe "sidebar_link/1" do
    test "renders inactive link with correct classes" do
      html =
        render(&SC.sidebar_link/1, %{
          href: "/hub/dashboard",
          icon: "hero-chart-bar-square",
          page_atoms: [:dashboard],
          href_prefix: nil,
          inner_block: make_slot("Dashboard")
        })

      assert html =~ "/hub/dashboard"
      assert html =~ "text-gray-400"
      assert html =~ "hover:text-white"
      refute html =~ "bg-indigo-600/20"
    end

    test "renders active link when page atom matches" do
      html =
        render(&SC.sidebar_link/1, %{
          href: "/hub/dashboard",
          icon: "hero-chart-bar-square",
          page_atoms: [:dashboard],
          href_prefix: nil,
          current_page: :dashboard,
          inner_block: make_slot("Dashboard")
        })

      assert html =~ "bg-indigo-600/20"
      assert html =~ "ring-indigo-500/20"
      assert html =~ "font-medium"
    end

    test "renders active link when URI prefix matches" do
      html =
        render(&SC.sidebar_link/1, %{
          href: "/hub/dashboard",
          icon: "hero-chart-bar-square",
          page_atoms: [:dashboard],
          href_prefix: nil,
          current_uri: "/hub/dashboard/widgets",
          inner_block: make_slot("Dashboard")
        })

      assert html =~ "bg-indigo-600/20"
    end

    test "uses custom href_prefix when provided" do
      html =
        render(&SC.sidebar_link/1, %{
          href: "/hub/osint/breach",
          icon: "hero-arrow-trending-down",
          page_atoms: [:osint_breach],
          href_prefix: "/hub/osint",
          current_uri: "/hub/osint/breach/settings",
          inner_block: make_slot("Breach")
        })

      assert html =~ "bg-indigo-600/20"
    end

    test "renders icon component" do
      html =
        render(&SC.sidebar_link/1, %{
          href: "/hub/test",
          icon: "hero-heart",
          page_atoms: [:test],
          href_prefix: nil,
          inner_block: make_slot("Test")
        })

      assert html =~ "hero-heart"
    end

    test "renders within li element" do
      html =
        render(&SC.sidebar_link/1, %{
          href: "/hub/test",
          icon: "hero-heart",
          page_atoms: [:test],
          href_prefix: nil,
          inner_block: make_slot("Test")
        })

      assert html =~ "<li>"
      assert html =~ "</li>"
    end
  end

  describe "sidebar_dropdown/1" do
    test "renders collapsed dropdown when inactive" do
      html =
        render(&SC.sidebar_dropdown/1, %{
          title: "Cases",
          icon: "hero-folder-open",
          id: "sidebar-cases",
          href_prefixes: ["/hub/cases"],
          page_atoms: [:cases],
          inner_block: make_slot("items")
        })

      assert html =~ "Cases"
      assert html =~ "data-collapse-toggle=\"sidebar-cases\""
      assert html =~ "aria-controls=\"sidebar-cases\""
      assert html =~ "hidden py-1"
    end

    test "renders expanded dropdown when section active via page atom" do
      html =
        render(&SC.sidebar_dropdown/1, %{
          title: "Cases",
          icon: "hero-folder-open",
          id: "sidebar-cases",
          href_prefixes: ["/hub/cases"],
          page_atoms: [:dd_cases],
          current_page: :dd_cases,
          inner_block: make_slot("items")
        })

      # Submenu should NOT have hidden class
      refute html =~ "hidden py-1"
      # Button should have active styling
      assert html =~ "bg-indigo-600/20"
    end

    test "renders expanded dropdown when section active via URI" do
      html =
        render(&SC.sidebar_dropdown/1, %{
          title: "Cases",
          icon: "hero-folder-open",
          id: "sidebar-cases",
          href_prefixes: ["/hub/cases", "/hub/dd/cases"],
          page_atoms: [:cases],
          current_uri: "/hub/dd/cases/123",
          inner_block: make_slot("items")
        })

      refute html =~ "hidden py-1"
      assert html =~ "bg-indigo-600/20"
    end

    test "renders chevron SVG" do
      html =
        render(&SC.sidebar_dropdown/1, %{
          title: "Test",
          icon: "hero-heart",
          id: "test-menu",
          href_prefixes: ["/test"],
          page_atoms: [:test],
          inner_block: make_slot("")
        })

      assert html =~ "<svg"
      assert html =~ "aria-hidden=\"true\""
    end

    test "renders submenu with correct id" do
      html =
        render(&SC.sidebar_dropdown/1, %{
          title: "Test",
          icon: "hero-heart",
          id: "my-custom-id",
          href_prefixes: ["/test"],
          page_atoms: [:test],
          inner_block: make_slot("")
        })

      assert html =~ "id=\"my-custom-id\""
    end
  end

  describe "sidebar_sublink/1" do
    test "renders inactive sublink" do
      html =
        render(&SC.sidebar_sublink/1, %{
          href: "/hub/dd/cases",
          page_atoms: [:dd_cases],
          href_prefix: nil,
          icon: nil,
          inner_block: make_slot("DD Cases")
        })

      assert html =~ "/hub/dd/cases"
      assert html =~ "text-gray-400"
      assert html =~ "pl-11"
      refute html =~ "bg-white/10"
    end

    test "renders active sublink with left border" do
      html =
        render(&SC.sidebar_sublink/1, %{
          href: "/hub/dd/cases",
          page_atoms: [:dd_cases],
          href_prefix: nil,
          icon: nil,
          current_page: :dd_cases,
          inner_block: make_slot("DD Cases")
        })

      assert html =~ "bg-white/10"
      assert html =~ "border-indigo-500"
      assert html =~ "font-medium"
    end

    test "renders active sublink via URI match" do
      html =
        render(&SC.sidebar_sublink/1, %{
          href: "/hub/dd/cases",
          page_atoms: [:dd_cases],
          href_prefix: nil,
          icon: nil,
          current_uri: "/hub/dd/cases",
          inner_block: make_slot("DD Cases")
        })

      assert html =~ "bg-white/10"
    end

    test "renders optional icon when provided" do
      html =
        render(&SC.sidebar_sublink/1, %{
          href: "/hub/test",
          page_atoms: [:test],
          href_prefix: nil,
          icon: "hero-star",
          inner_block: make_slot("Test")
        })

      assert html =~ "hero-star"
    end

    test "does not render icon when nil" do
      html =
        render(&SC.sidebar_sublink/1, %{
          href: "/hub/test",
          page_atoms: [:test],
          href_prefix: nil,
          icon: nil,
          inner_block: make_slot("Test")
        })

      refute html =~ "hero-"
    end

    test "uses custom href_prefix for active detection" do
      html =
        render(&SC.sidebar_sublink/1, %{
          href: "/hub/osint/eu/providers",
          page_atoms: [:osint_eu_providers],
          href_prefix: "/hub/osint/eu",
          icon: nil,
          current_uri: "/hub/osint/eu/details",
          inner_block: make_slot("EU Providers")
        })

      assert html =~ "bg-white/10"
    end
  end

  describe "FLLM compliance" do
    test "no inline styles in any component" do
      components = [
        {&SC.sidebar_section/1, %{title: "Test", inner_block: make_slot("")}},
        {&SC.sidebar_link/1,
         %{
           href: "/test",
           icon: "hero-heart",
           page_atoms: [:test],
           href_prefix: nil,
           inner_block: make_slot("T")
         }},
        {&SC.sidebar_dropdown/1,
         %{
           title: "Test",
           icon: "hero-heart",
           id: "test",
           href_prefixes: ["/test"],
           page_atoms: [:test],
           inner_block: make_slot("")
         }},
        {&SC.sidebar_sublink/1,
         %{
           href: "/test",
           page_atoms: [:test],
           href_prefix: nil,
           icon: nil,
           inner_block: make_slot("T")
         }}
      ]

      for {func, assigns} <- components do
        html = render(func, assigns)
        refute html =~ "style=\"", "Component rendered inline style attribute"
      end
    end

    test "uses Tailwind utility classes only" do
      html =
        render(&SC.sidebar_link/1, %{
          href: "/test",
          icon: "hero-heart",
          page_atoms: [:test],
          href_prefix: nil,
          inner_block: make_slot("Test")
        })

      # Verify Tailwind patterns present
      assert html =~ "flex"
      assert html =~ "items-center"
      assert html =~ "rounded-lg"
      assert html =~ "transition-all"
    end
  end

  describe "accessibility" do
    test "dropdown has aria-controls" do
      html =
        render(&SC.sidebar_dropdown/1, %{
          title: "Cases",
          icon: "hero-folder-open",
          id: "cases-menu",
          href_prefixes: ["/cases"],
          page_atoms: [:cases],
          inner_block: make_slot("")
        })

      assert html =~ "aria-controls=\"cases-menu\""
    end

    test "dropdown button has type=button" do
      html =
        render(&SC.sidebar_dropdown/1, %{
          title: "Test",
          icon: "hero-heart",
          id: "test",
          href_prefixes: ["/test"],
          page_atoms: [:test],
          inner_block: make_slot("")
        })

      assert html =~ "type=\"button\""
    end

    test "chevron SVG is aria-hidden" do
      html =
        render(&SC.sidebar_dropdown/1, %{
          title: "Test",
          icon: "hero-heart",
          id: "test",
          href_prefixes: ["/test"],
          page_atoms: [:test],
          inner_block: make_slot("")
        })

      assert html =~ "aria-hidden=\"true\""
    end
  end
end
