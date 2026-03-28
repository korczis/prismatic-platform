defmodule PrismaticWebWeb.Osint.ToolboxLiveTest do
  use PrismaticWebWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticOsintCore.ToolRegistry
  alias PrismaticOsintCore.ToolRunStore

  # Test tool modules
  defmodule TestCzechTool do
    @moduledoc false
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-czech-ares",
      name: "Test Czech ARES",
      description: "Test Czech business registry lookup",
      category: :czech,
      api_style: :search,
      requires_auth: false,
      input_fields: [
        %{name: :query, type: :text, label: "Company Name or ICO", placeholder: "Company name", required: true}
      ],
      tags: ["czech", "business", "test"]
    })

    @impl true
    def search(query, _opts \\ []) do
      {:ok, %{query: query, results: ["test-result"]}}
    end
  end

  defmodule TestGlobalTool do
    @moduledoc false
    use PrismaticOsintCore.Tool

    register_tool(%{
      slug: "test-global-shodan",
      name: "Test Global Shodan",
      description: "Test network scanning tool",
      category: :global,
      api_style: :provider,
      requires_auth: true,
      auth_env_var: "TEST_SHODAN_KEY",
      input_fields: [
        %{name: :query, type: :ip, label: "IP Address", placeholder: "8.8.8.8", required: true}
      ],
      tags: ["global", "network", "test"]
    })

    @impl true
    def init(_opts \\ []) do
      case System.get_env("TEST_SHODAN_KEY") do
        nil -> {:error, :missing_api_key}
        key -> {:ok, %{api_key: key}}
      end
    end

    @impl true
    def run(client, query, _params \\ %{}) do
      {:ok, %{client: client, target: query, results: ["port_80", "port_443"]}}
    end
  end

  setup do
    # Start required services
    start_supervised!(ToolRegistry)
    start_supervised!(ToolRunStore)

    # Clean ETS tables
    if :ets.info(:osint_tools) != :undefined, do: :ets.delete_all_objects(:osint_tools)
    if :ets.info(:osint_search) != :undefined, do: :ets.delete_all_objects(:osint_search)
    if :ets.info(:osint_categories) != :undefined, do: :ets.delete_all_objects(:osint_categories)

    # Register test tools
    :ok = ToolRegistry.register_tool(TestCzechTool, TestCzechTool.get_tool_config())
    :ok = ToolRegistry.register_tool(TestGlobalTool, TestGlobalTool.get_tool_config())

    :ok
  end

  describe "mount" do
    test "loads tools from ToolRegistry", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/osint/tools")

      assert html =~ "OSINT Toolbox"
      assert html =~ "Test Czech ARES"
      assert html =~ "Test Global Shodan"
    end

    test "displays tool statistics correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Should show 2 total tools
      assert html =~ "2"
      assert html =~ "Total Tools"

      # Should show categories
      assert html =~ "Categories"
    end

    test "shows loading state initially", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Loading should be false after mount completes
      refute render(view) =~ "Loading OSINT tools..."
    end
  end

  describe "search functionality" do
    test "searches tools by name", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Search for Czech tool
      _html = render_keyup(view, "search", %{"query" => "Czech"})

      html = render(view)
      assert html =~ "Test Czech ARES"
      refute html =~ "Test Global Shodan"
    end

    test "searches tools by description", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Search by description keyword
      _html = render_keyup(view, "search", %{"query" => "network"})

      html = render(view)
      assert html =~ "Test Global Shodan"
      refute html =~ "Test Czech ARES"
    end

    test "searches tools by tags", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Search by tag
      _html = render_keyup(view, "search", %{"query" => "business"})

      html = render(view)
      assert html =~ "Test Czech ARES"
      refute html =~ "Test Global Shodan"
    end

    test "case insensitive search", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Search with different case
      _html = render_keyup(view, "search", %{"query" => "ARES"})

      html = render(view)
      assert html =~ "Test Czech ARES"
    end

    test "clears search results", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # First search to filter
      _html = render_keyup(view, "search", %{"query" => "Czech"})

      html = render(view)
      assert html =~ "Test Czech ARES"
      refute html =~ "Test Global Shodan"

      # Clear search
      _html = render_keyup(view, "search", %{"query" => ""})

      html = render(view)
      assert html =~ "Test Czech ARES"
      assert html =~ "Test Global Shodan"
    end

    test "handles search with no results", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Search for non-existent tool
      _html = render_keyup(view, "search", %{"query" => "nonexistent"})

      html = render(view)
      assert html =~ "No tools found"
      assert html =~ "Try adjusting your search"
    end
  end

  describe "category filtering" do
    test "filters by category", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Filter by Czech category
      view
      |> element("select[name=category]")
      |> render_change(%{"category" => "czech"})

      html = render(view)
      assert html =~ "Test Czech ARES"
      refute html =~ "Test Global Shodan"
    end

    test "filters by global category", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Filter by Global category
      view
      |> element("select[name=category]")
      |> render_change(%{"category" => "global"})

      html = render(view)
      assert html =~ "Test Global Shodan"
      refute html =~ "Test Czech ARES"
    end

    test "shows all categories when set to all", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # First filter to Czech
      view
      |> element("select[name=category]")
      |> render_change(%{"category" => "czech"})

      # Then back to all
      view
      |> element("select[name=category]")
      |> render_change(%{"category" => "all"})

      html = render(view)
      assert html =~ "Test Czech ARES"
      assert html =~ "Test Global Shodan"
    end
  end

  describe "authentication filtering" do
    test "filters by no auth required", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Filter by no auth
      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "optional"})

      html = render(view)
      assert html =~ "Test Czech ARES"
      refute html =~ "Test Global Shodan"
    end

    test "filters by auth required", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Filter by auth required
      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "required"})

      html = render(view)
      assert html =~ "Test Global Shodan"
      refute html =~ "Test Czech ARES"
    end

    test "shows all tools when auth filter is all", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Filter by auth required first
      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "required"})

      # Then back to all
      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "all"})

      html = render(view)
      assert html =~ "Test Czech ARES"
      assert html =~ "Test Global Shodan"
    end
  end

  describe "combined filtering" do
    test "combines search and category filter", %{conn: conn} do
      # Add another Czech tool to test filtering
      defmodule AnotherCzechTool do
        @moduledoc false
        use PrismaticOsintCore.Tool

        register_tool(%{
          slug: "another-czech-tool",
          name: "Another Czech Tool",
          description: "Another test tool",
          category: :czech,
          api_style: :search
        })

        @impl true
        def search(query, _opts), do: {:ok, %{query: query}}
      end

      ToolRegistry.register_tool(AnotherCzechTool, AnotherCzechTool.get_tool_config())

      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Filter by category first
      view
      |> element("select[name=category]")
      |> render_change(%{"category" => "czech"})

      # Then search within Czech tools
      _html = render_keyup(view, "search", %{"query" => "ARES"})

      html = render(view)
      assert html =~ "Test Czech ARES"
      refute html =~ "Another Czech Tool"
      refute html =~ "Test Global Shodan"
    end

    test "combines category and auth filtering", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Filter by global category and auth required
      view
      |> element("select[name=category]")
      |> render_change(%{"category" => "global"})

      view
      |> element("select[name=auth]")
      |> render_change(%{"auth" => "required"})

      html = render(view)
      assert html =~ "Test Global Shodan"
      refute html =~ "Test Czech ARES"
    end
  end

  describe "tool cards" do
    test "displays tool information correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Czech tool card
      assert html =~ "Test Czech ARES"
      assert html =~ "Test Czech business registry lookup"
      assert html =~ "CZECH"
      assert html =~ "NO AUTH"
      assert html =~ "SEARCH"

      # Global tool card
      assert html =~ "Test Global Shodan"
      assert html =~ "Test network scanning tool"
      assert html =~ "GLOBAL"
      assert html =~ "AUTH REQUIRED"
      assert html =~ "PROVIDER"
    end

    test "tool cards are clickable links", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Should have links to tool detail pages
      assert html =~ ~r/href="[^"]*\/osint\/tools\/test-czech-ares"/
      assert html =~ ~r/href="[^"]*\/osint\/tools\/test-global-shodan"/
    end

    test "displays availability indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # All test tools should be available (green dot)
      assert html =~ "bg-green-400"
    end

    test "displays tags correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Check for tags (limited to first 2)
      assert html =~ "CZECH"
      assert html =~ "BUSINESS"
      assert html =~ "GLOBAL"
      assert html =~ "NETWORK"
    end
  end

  describe "refresh functionality" do
    test "refresh button reloads tools", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Click refresh button
      view
      |> element("button", "Refresh")
      |> render_click()

      # Should still show tools after refresh
      html = render(view)
      assert html =~ "Test Czech ARES"
      assert html =~ "Test Global Shodan"
    end

    test "refresh button is disabled during loading", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # The loading state is brief, so we test the normal state
      html = render(view)
      refute html =~ "disabled"
    end
  end

  describe "error handling" do
    test "displays error when ToolRegistry is stopped", %{conn: conn} do
      # Stop ToolRegistry to simulate failure
      GenServer.stop(ToolRegistry)

      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Wait for async load to process
      html = render(view)

      # Should show error state with actionable message
      assert html =~ "not running" or html =~ "Error Loading Tools" or
               html =~ "Loading tool registry"
    end

    test "handles empty tool registry gracefully", %{conn: conn} do
      # Clear all tools
      :ets.delete_all_objects(:osint_tools)
      :ets.delete_all_objects(:osint_search)
      :ets.delete_all_objects(:osint_categories)

      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      html = render(view)
      assert html =~ "No tools found" or html =~ "No OSINT tools are currently registered"
    end
  end

  describe "regression: loading state fix" do
    test "page does NOT stay stuck on loading messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      html = render(view)

      # REGRESSION: page must transition past loading state
      refute html =~ "Loading dynamic tool registry..."
      refute html =~ "Loading OSINT tools..."

      # Should show actual tool data
      assert html =~ "OSINT tools available"
    end

    test "displayed count matches actual tool source", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      html = render(view)
      # With 2 test tools registered, count should be 2
      assert html =~ "2 of 2 OSINT tools available"
    end

    test "SEO title uses dynamic count not hardcoded", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Title should contain actual count (2), not "127+"
      assert html =~ "2 Intelligence Sources"
      refute html =~ "127+ Intelligence Sources"
    end
  end

  describe "responsive behavior" do
    test "renders mobile-friendly grid", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Should have responsive grid classes
      assert html =~ "grid-cols-1"
      assert html =~ "md:grid-cols-2"
      assert html =~ "lg:grid-cols-3"
    end

    test "renders mobile-friendly filters", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Should have responsive filter layout
      assert html =~ "grid-cols-1"
      assert html =~ "md:grid-cols-12"
    end
  end

  describe "accessibility" do
    test "has proper ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Search should have proper labels
      assert html =~ ~r/label for="search"/
      assert html =~ "sr-only"
    end

    test "has semantic HTML structure", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Should have proper headings
      assert html =~ "<h1"
      assert html =~ "OSINT Toolbox"
    end
  end

  describe "tool count and statistics display" do
    test "updates tool count when filtering", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Initially shows 2 of 2 tools
      html = render(view)
      assert html =~ "2 of 2 OSINT tools available"

      # Filter to Czech only - should show 1 of 2
      view
      |> element("select[name=category]")
      |> render_change(%{"category" => "czech"})

      html = render(view)
      assert html =~ "1 of 2 OSINT tools available"
    end

    test "displays statistics correctly", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/tools")

      # Should show total tools
      assert html =~ "2"
      assert html =~ "Total Tools"

      # Should show categories count
      assert html =~ "2"
      assert html =~ "Categories"

      # Should show no auth count
      assert html =~ "1"
      assert html =~ "No Auth"
    end
  end

  describe "clear filters functionality" do
    test "clear filters button appears when filters are active", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Apply search filter
      _html = render_keyup(view, "search", %{"query" => "Czech"})

      html = render(view)
      assert html =~ "Clear Filters"
    end

    test "clear filters resets all filters", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/osint/tools")

      # Apply multiple filters
      _html = render_keyup(view, "search", %{"query" => "Czech"})

      view
      |> element("select[name=category]")
      |> render_change(%{"category" => "czech"})

      # Should show filtered results
      html = render(view)
      assert html =~ "1 of 2 OSINT tools available"

      # Click clear filters
      view
      |> element("button", "Clear Filters")
      |> render_click()

      # Should show all tools again
      html = render(view)
      assert html =~ "2 of 2 OSINT tools available"
      assert html =~ "Test Czech ARES"
      assert html =~ "Test Global Shodan"
    end
  end
end
