defmodule PrismaticWeb.Navigation.ArcherSupremeNavigationTest do
  @moduledoc """
  ARCHER SUPREME navigation test suite for the 5-section sidebar structure.
  Validates all sidebar sections and their route groupings.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  @sidebar_sections %{
    "Investigate" => [
      "/hub/dashboard",
      "/hub/dd/investigate",
      "/hub/dd/cases",
      "/hub/dd/entities",
      "/hub/dd/graph",
      "/hub/osint/tools",
      "/hub/osint/reports"
    ],
    "Monitor" => ["/hub/perimeter/assets", "/hub/osint/breach", "/hub/ai-drift/dashboard", "/hub/intelligence/live"],
    "Decide" => ["/hub/enterprise/risk", "/hub/dd/capital", "/hub/enterprise/market", "/hub/analytics/dashboard"],
    "Learn" => ["/hub/academy", "/hub/glossary", "/hub/crisis/simulation-lab", "/hub/prompts"],
    "System" => ["/hub/health-dashboard", "/hub/agents", "/hub/mcp", "/hub/blackboard", "/hub/llm", "/hub/kernel"]
  }

  describe "sidebar section presence" do
    for {section, _links} <- @sidebar_sections do
      test "#{section} section renders in sidebar", %{conn: conn} do
        {:ok, _view, html} = live(conn, "/hub/dashboard")
        assert html =~ unquote(section)
      end
    end
  end

  describe "sidebar link coverage" do
    for {section, links} <- @sidebar_sections do
      test "#{section} section contains expected links", %{conn: conn} do
        {:ok, _view, html} = live(conn, "/hub/dashboard")

        for link <- unquote(links) do
          assert html =~ ~s(href="#{link}"),
                 "#{unquote(section)} section missing link: #{link}"
        end
      end
    end
  end

  describe "sidebar dropdown menus" do
    @dropdown_ids [
      "sidebar-cases-submenu",
      "sidebar-entities-submenu",
      "sidebar-sources-submenu",
      "sidebar-perimeter-submenu",
      "sidebar-system-health-submenu",
      "sidebar-agents-submenu",
      "sidebar-pipelines-submenu",
      "sidebar-knowledge-submenu",
      "sidebar-llm-submenu",
      "sidebar-ops-submenu",
      "sidebar-admin-submenu"
    ]

    test "all dropdown submenus have unique IDs", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      for id <- @dropdown_ids do
        assert html =~ ~s(id="#{id}"), "Missing dropdown: #{id}"
      end
    end

    test "all dropdowns have collapse toggle buttons", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      for id <- @dropdown_ids do
        assert html =~ ~s(data-collapse-toggle="#{id}"),
               "Missing collapse toggle for: #{id}"
      end
    end
  end
end
