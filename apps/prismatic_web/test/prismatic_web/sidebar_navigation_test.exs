defmodule PrismaticWeb.SidebarNavigationTest do
  @moduledoc """
  Sidebar navigation regression test.

  Verifies sidebar renders with all expected links by mounting a single
  LiveView and parsing the rendered HTML. Does NOT crawl every link
  (that would be an E2E/integration concern).
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    %{conn: conn, user: user} = register_and_log_in_user(%{conn: conn})
    %{conn: conn, user: user}
  end

  test "sidebar renders with navigation links", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/hub/dashboard")

    doc = Floki.parse_document!(html)
    sidebar = Floki.find(doc, "aside#sidebar-navigation")

    assert length(sidebar) == 1, "Sidebar element not found"

    sidebar_links =
      sidebar
      |> Floki.find("a[href]")
      |> Enum.map(fn link -> Floki.attribute(link, "href") end)
      |> List.flatten()
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    assert length(sidebar_links) > 30,
           "Expected 30+ sidebar links, got #{length(sidebar_links)}"

    # Verify critical navigation links exist
    critical_links = [
      "/hub/dashboard",
      "/hub/dd/investigate",
      "/hub/cases",
      "/hub/dd/cases",
      "/hub/dd/entities",
      "/hub/dd/graph",
      "/hub/osint/tools",
      "/hub/osint/reports",
      "/hub/perimeter/assets",
      "/hub/osint/breach",
      "/hub/enterprise/risk",
      "/hub/analytics/dashboard",
      "/hub/academy",
      "/hub/glossary",
      "/hub/health-dashboard",
      "/hub/agents",
      "/hub/mcp",
      "/hub/blackboard",
      "/hub/llm",
      "/hub/kernel",
      "/hub/adapters"
    ]

    for link <- critical_links do
      assert link in sidebar_links,
             "Missing critical sidebar link: #{link}. Found: #{inspect(sidebar_links)}"
    end
  end

  test "sidebar has five navigation sections", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/hub/dashboard")

    for section <- ["Investigate", "Monitor", "Decide", "Learn", "System"] do
      assert html =~ section,
             "Missing sidebar section: #{section}"
    end
  end

  test "all sidebar links start with /hub/ or /dev/", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/hub/dashboard")

    doc = Floki.parse_document!(html)

    sidebar_links =
      doc
      |> Floki.find("aside#sidebar-navigation a[href]")
      |> Enum.map(fn link -> Floki.attribute(link, "href") end)
      |> List.flatten()
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()

    for link <- sidebar_links do
      assert String.starts_with?(link, "/hub/") or String.starts_with?(link, "/dev/"),
             "Sidebar link #{link} does not start with /hub/ or /dev/"
    end
  end

  test "sidebar dropdown submenus have unique IDs", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/hub/dashboard")

    doc = Floki.parse_document!(html)

    submenu_ids =
      doc
      |> Floki.find("aside#sidebar-navigation [data-collapse-toggle]")
      |> Enum.map(fn el -> Floki.attribute(el, "data-collapse-toggle") end)
      |> List.flatten()
      |> Enum.reject(&is_nil/1)

    assert length(submenu_ids) == length(Enum.uniq(submenu_ids)),
           "Duplicate submenu IDs: #{inspect(submenu_ids -- Enum.uniq(submenu_ids))}"
  end
end
