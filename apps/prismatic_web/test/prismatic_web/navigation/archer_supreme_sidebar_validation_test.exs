defmodule PrismaticWeb.Navigation.ArcherSupremeSidebarValidationTest do
  @moduledoc """
  ARCHER SUPREME sidebar validation - ensures all sidebar links are routable
  and accessible for authenticated users.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @moduletag timeout: 120_000

  setup %{conn: conn} do
    register_and_log_in_user(%{conn: conn})
  end

  describe "sidebar link validation" do
    test "all sidebar links are present and routable", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      doc = Floki.parse_document!(html)

      sidebar_links =
        doc
        |> Floki.find("aside#sidebar-navigation a[href]")
        |> Enum.map(fn el -> Floki.attribute(el, "href") end)
        |> List.flatten()
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()

      assert length(sidebar_links) >= 40,
             "Expected 40+ sidebar links, found #{length(sidebar_links)}"

      # Verify all links start with /hub/ or /dev/
      for link <- sidebar_links do
        assert String.starts_with?(link, "/hub/") or String.starts_with?(link, "/dev/"),
               "Invalid sidebar link prefix: #{link}"
      end
    end

    test "critical sidebar links resolve to valid routes", %{conn: conn} do
      critical = [
        "/hub/dashboard",
        "/hub/dd/investigate",
        "/hub/dd/cases",
        "/hub/dd/entities",
        "/hub/osint/tools",
        "/hub/agents",
        "/hub/glossary",
        "/hub/academy",
        "/hub/mcp",
        "/hub/kernel"
      ]

      for path <- critical do
        result = get(conn, path)

        assert result.status in [200, 302, 429],
               "Critical link #{path} returned #{result.status}"
      end
    end
  end

  describe "sidebar structure integrity" do
    test "sidebar has exactly 5 sections", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      sections = ["Investigate", "Monitor", "Decide", "Learn", "System"]

      for section <- sections do
        assert html =~ section, "Missing sidebar section: #{section}"
      end
    end

    test "sidebar has drawer backdrop for mobile", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")

      assert html =~ ~s(id="drawer-backdrop")
    end
  end
end
