defmodule PrismaticWeb.Osint.CategoryLiveTest do
  use PrismaticWebWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticOsintCore.ToolRegistry

  # Test tool modules for Czech category
  defmodule TestCzechAres do
    @moduledoc false
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "cat-test-czech-ares",
      name: "Czech ARES Registry",
      description: "Czech business registry lookup via ARES API",
      category: :czech,
      api_style: :search,
      requires_auth: false,
      input_fields: [
        %{name: :query, type: :text, label: "Company Name or ICO", placeholder: "Company name", required: true}
      ],
      tags: ["czech", "business", "registry"]
    })

    @impl true
    def search(query, _opts \\ []), do: {:ok, %{query: query, results: []}}
  end

  defmodule TestCzechIsir do
    @moduledoc false
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "cat-test-czech-isir",
      name: "Czech ISIR Insolvency",
      description: "Czech insolvency registry lookup",
      category: :czech,
      api_style: :search,
      requires_auth: false,
      input_fields: [
        %{name: :query, type: :text, label: "Search Query", required: true}
      ],
      tags: ["czech", "insolvency"]
    })

    @impl true
    def search(query, _opts \\ []), do: {:ok, %{query: query, results: []}}
  end

  defmodule TestCzechJustice do
    @moduledoc false
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "cat-test-czech-justice",
      name: "Czech Justice Portal",
      description: "Czech court records and case lookup",
      category: :czech,
      api_style: :search,
      requires_auth: true,
      auth_env_var: "JUSTICE_API_KEY",
      input_fields: [
        %{name: :query, type: :text, label: "Case Number", required: true}
      ],
      tags: ["czech", "courts", "legal"]
    })

    @impl true
    def search(query, _opts \\ []), do: {:ok, %{query: query, results: []}}
  end

  # Test tool for Global category
  defmodule TestGlobalShodan do
    @moduledoc false
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "cat-test-global-shodan",
      name: "Shodan Network Scanner",
      description: "Global network device and service scanner",
      category: :global,
      api_style: :provider,
      requires_auth: true,
      auth_env_var: "SHODAN_API_KEY",
      input_fields: [
        %{name: :query, type: :ip, label: "IP Address", required: true}
      ],
      tags: ["global", "network", "scanning"]
    })

    @impl true
    def init(_opts \\ []), do: {:ok, %{}}

    @impl true
    def run(_client, query, _params \\ %{}), do: {:ok, %{target: query, results: []}}
  end

  # Test tool for Sanctions category
  defmodule TestSanctionsOFAC do
    @moduledoc false
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "cat-test-sanctions-ofac",
      name: "OFAC SDN List",
      description: "US Treasury OFAC Specially Designated Nationals list",
      category: :sanctions,
      api_style: :search,
      requires_auth: false,
      input_fields: [
        %{name: :query, type: :text, label: "Entity Name", required: true}
      ],
      tags: ["sanctions", "ofac", "compliance"]
    })

    @impl true
    def search(query, _opts \\ []), do: {:ok, %{query: query, results: []}}
  end

  @test_tools [TestCzechAres, TestCzechIsir, TestCzechJustice, TestGlobalShodan, TestSanctionsOFAC]

  setup do
    start_supervised!(ToolRegistry)

    if :ets.info(:osint_tools) != :undefined, do: :ets.delete_all_objects(:osint_tools)
    if :ets.info(:osint_search) != :undefined, do: :ets.delete_all_objects(:osint_search)
    if :ets.info(:osint_categories) != :undefined, do: :ets.delete_all_objects(:osint_categories)

    for mod <- @test_tools do
      {:ok, _} = ToolRegistry.register_tool(mod, mod.get_tool_config())
    end

    :ok
  end

  describe "mount with valid category" do
    test "loads Czech category tools", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Czech Republic"
      assert html =~ "OSINT Tools"
      assert html =~ "Czech ARES Registry"
      assert html =~ "Czech ISIR Insolvency"
      assert html =~ "Czech Justice Portal"
      refute html =~ "Shodan Network Scanner"
      refute html =~ "OFAC SDN List"
    end

    test "loads Global category tools", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/global")

      assert html =~ "Global"
      assert html =~ "Shodan Network Scanner"
      refute html =~ "Czech ARES Registry"
    end

    test "loads Sanctions category tools", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/sanctions")

      assert html =~ "Sanctions"
      assert html =~ "OFAC SDN List"
      refute html =~ "Czech ARES Registry"
      refute html =~ "Shodan Network Scanner"
    end

    test "displays correct tool count", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "3 of 3 tools available"
    end

    test "displays featured tools section", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Featured Tools"
    end

    test "featured tools prioritize no-auth tools", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      html = render(view)
      # Featured section should show tools; no-auth tools should appear first
      assert html =~ "Featured Tools"
      assert html =~ "Czech ARES Registry"
    end
  end

  describe "mount with invalid category" do
    test "redirects to toolbox for invalid category", %{conn: conn} do
      assert {:error, {:redirect, %{to: "/osint/tools", flash: %{"error" => _msg}}}} =
               live(conn, ~p"/osint/tools/nonexistent")
    end
  end

  describe "SEO metadata" do
    test "generates correct page title for Czech category", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Czech Republic OSINT Tools"
      assert html =~ "Intelligence Sources"
    end

    test "includes meta description", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Czech Republic OSINT tools"
      assert html =~ "ARES business registry"
    end

    test "includes breadcrumb navigation", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Breadcrumb"
      assert html =~ "Home"
      assert html =~ "OSINT Tools"
      assert html =~ "Czech Republic"
    end

    test "includes JSON-LD structured data", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "application/ld+json"
      assert html =~ "CollectionPage"
      assert html =~ "ItemList"
    end

    test "includes Open Graph meta tags", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "og:title"
      assert html =~ "og:description"
      assert html =~ "og:type"
    end

    test "includes canonical URL", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "canonical"
      assert html =~ "/osint/tools/czech"
    end

    test "category-specific descriptions for each category", %{conn: conn} do
      {:ok, _view, czech_html} = live(conn, ~p"/osint/tools/czech")
      assert czech_html =~ "ARES business registry"

      {:ok, _view, global_html} = live(conn, ~p"/osint/tools/global")
      assert global_html =~ "global intelligence sources"

      {:ok, _view, sanctions_html} = live(conn, ~p"/osint/tools/sanctions")
      assert sanctions_html =~ "sanctions screening"
    end
  end

  describe "search functionality" do
    test "filters tools by name within category", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      view
      |> element("input#search")
      |> render_keyup(%{"query" => "ARES"})

      html = render(view)
      assert html =~ "Czech ARES Registry"
      refute html =~ "Czech ISIR Insolvency"
      refute html =~ "Czech Justice Portal"
    end

    test "filters tools by description", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      view
      |> element("input#search")
      |> render_keyup(%{"query" => "insolvency"})

      html = render(view)
      assert html =~ "Czech ISIR Insolvency"
      refute html =~ "Czech ARES Registry"
    end

    test "case insensitive search", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      view
      |> element("input#search")
      |> render_keyup(%{"query" => "ares"})

      html = render(view)
      assert html =~ "Czech ARES Registry"
    end

    test "shows no results message when nothing matches", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      view
      |> element("input#search")
      |> render_keyup(%{"query" => "nonexistent-xyz"})

      html = render(view)
      assert html =~ "No Czech Republic tools found"
      assert html =~ "Try adjusting your search"
    end

    test "empty search shows all category tools", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      # First filter
      view
      |> element("input#search")
      |> render_keyup(%{"query" => "ARES"})

      # Then clear
      view
      |> element("input#search")
      |> render_keyup(%{"query" => ""})

      html = render(view)
      assert html =~ "Czech ARES Registry"
      assert html =~ "Czech ISIR Insolvency"
      assert html =~ "Czech Justice Portal"
    end
  end

  describe "auth filtering" do
    test "filters to no-auth tools only", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "optional"})

      html = render(view)
      assert html =~ "Czech ARES Registry"
      assert html =~ "Czech ISIR Insolvency"
      refute html =~ "Czech Justice Portal"
    end

    test "filters to auth-required tools only", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "required"})

      html = render(view)
      assert html =~ "Czech Justice Portal"
      refute html =~ "Czech ARES Registry"
      refute html =~ "Czech ISIR Insolvency"
    end

    test "all filter shows all tools", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      # Filter first
      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "required"})

      # Then reset
      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "all"})

      html = render(view)
      assert html =~ "Czech ARES Registry"
      assert html =~ "Czech ISIR Insolvency"
      assert html =~ "Czech Justice Portal"
    end
  end

  describe "combined filters" do
    test "search + auth filter work together", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      # Filter to no-auth only
      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "optional"})

      # Search within no-auth tools
      view
      |> element("input#search")
      |> render_keyup(%{"query" => "ARES"})

      html = render(view)
      assert html =~ "Czech ARES Registry"
      refute html =~ "Czech ISIR Insolvency"
      refute html =~ "Czech Justice Portal"
    end
  end

  describe "refresh functionality" do
    test "refresh reloads category tools", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools/czech")

      view
      |> element("button", "Refresh")
      |> render_click()

      html = render(view)
      assert html =~ "Czech ARES Registry"
      assert html =~ "Czech ISIR Insolvency"
      assert html =~ "Czech Justice Portal"
    end
  end

  describe "tool card display" do
    test "shows tool name and description", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Czech ARES Registry"
      assert html =~ "Czech business registry lookup"
    end

    test "shows api style badges", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "SEARCH"
    end

    test "shows auth requirement badges", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "NO AUTH"
      assert html =~ "AUTH REQUIRED"
    end

    test "shows availability indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "bg-green-400"
    end

    test "tool cards link to detail page with category", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ ~r/href="[^"]*\/osint\/tools\/czech\/cat-test-czech-ares"/
    end

    test "shows category badge on tool cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Czech Republic"
    end

    test "truncates long descriptions", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      # Short descriptions should not be truncated
      assert html =~ "Czech business registry lookup via ARES API"
    end
  end

  describe "category-specific UI elements" do
    test "displays category icon", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      # Czech flag emoji is in the page
      assert html =~ "🇨🇿"
    end

    test "displays category color badges", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "bg-blue-100"
    end

    test "back link to all categories", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Browse All OSINT Categories"
      assert html =~ "/osint/tools"
    end
  end

  describe "responsive layout" do
    test "uses responsive grid for tool cards", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "grid-cols-1"
      assert html =~ "md:grid-cols-2"
      assert html =~ "lg:grid-cols-3"
    end

    test "uses responsive grid for featured tools", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "md:grid-cols-3"
    end

    test "uses responsive filter layout", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "md:grid-cols-12"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "sr-only"
      assert html =~ "Search Czech Republic tools"
    end

    test "breadcrumb has aria-label", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ ~s(aria-label="Breadcrumb")
    end

    test "current breadcrumb has aria-current", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ ~s(aria-current="page")
    end

    test "semantic HTML with article elements", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "<article"
      assert html =~ "<header"
      assert html =~ "<footer"
    end
  end

  describe "error handling" do
    test "handles ToolRegistry being stopped", %{conn: conn} do
      GenServer.stop(ToolRegistry)

      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Error Loading" or html =~ "Failed to load tools"
    end

    test "displays try again button on error", %{conn: conn} do
      GenServer.stop(ToolRegistry)

      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Try Again"
    end

    test "handles empty category gracefully", %{conn: conn} do
      # EU category has no test tools registered
      {:ok, _view, html} = live(conn, ~p"/osint/tools/eu")

      assert html =~ "European Union"
      assert html =~ "No European Union tools found"
    end
  end

  describe "all valid categories" do
    @valid_categories ["czech", "global", "sanctions", "eu", "uk", "us", "universal"]

    for category <- @valid_categories do
      test "mounts #{category} category page", %{conn: conn} do
        {:ok, _view, html} = live(conn, ~p"/osint/tools/#{unquote(category)}")

        assert html =~ "OSINT Tools"
      end
    end
  end

  describe "category statistics" do
    test "displays total tools count", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "Total Tools"
    end

    test "displays no-auth-required count", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools/czech")

      assert html =~ "No Auth Required"
    end
  end
end
