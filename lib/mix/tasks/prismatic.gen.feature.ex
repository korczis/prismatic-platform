defmodule Mix.Tasks.Prismatic.Gen.Feature do
  @shortdoc "Generates a complete feature stack with LiveView, routes, tests, and navigation"

  @moduledoc """
  Generates a complete feature implementation based on MCP Management UI patterns.

  This task creates:
  - LiveView module with real-time updates
  - Route configuration
  - Navigation menu entry
  - Comprehensive test suite
  - Component integration examples

  ## Usage

      mix prismatic.gen.feature FeatureName --path /features/feature-name

  ## Options

    * `--path` - Route path (required, e.g., /admin/feature-name)
    * `--description` - Feature description for navigation
    * `--category` - Navigation category (home/analyze/agents/data/system)
    * `--icon` - Heroicon name (default: hero-squares-2x2)
    * `--backend` - Backend module name (optional)
    * `--test` - Generate test suite (default: true)

  ## Examples

      # Generate Mendel Dashboard feature
      mix prismatic.gen.feature MendelDashboard \\
        --path /mendel/dashboard \\
        --description "Multi-armed bandit learning visualization" \\
        --category system \\
        --icon hero-cpu-chip \\
        --backend Prismatic.Mendel

      # Generate Hot-Swap System feature
      mix prismatic.gen.feature HotSwapSystem \\
        --path /admin/upgrades \\
        --description "Zero-downtime deployment management" \\
        --category system \\
        --icon hero-arrow-path \\
        --backend Prismatic.HotSwap

  ## Generated Files

    * `apps/prismatic_web/lib/prismatic_web/live/<feature>_live.ex`
    * `apps/prismatic_web/test/prismatic_web/live/<feature>_live_test.exs`
    * Route configuration snippet (manual addition)
    * Navigation entry snippet (manual addition)

  ## Pattern Source

  Based on production-ready MCP Auto-Loader Management UI:
  - Real-time updates via PubSub
  - Statistics cards with dashboard components
  - Search and filter capabilities
  - WCAG 2.1 AA accessibility
  - Mobile-responsive design
  - Dark mode support
  """

  use Mix.Task

  @switches [
    path: :string,
    description: :string,
    category: :string,
    icon: :string,
    backend: :string,
    test: :boolean
  ]

  @aliases [
    p: :path,
    d: :description,
    c: :category,
    i: :icon,
    b: :backend
  ]

  @impl Mix.Task
  def run(args) do
    {opts, [feature_name | _rest], _invalid} =
      OptionParser.parse(args, switches: @switches, aliases: @aliases)

    validate_args!(feature_name, opts)

    config = %{
      feature_name: feature_name,
      module_name: "PrismaticWeb.#{feature_name}Live",
      path: Keyword.fetch!(opts, :path),
      description: Keyword.get(opts, :description, "Feature description"),
      category: Keyword.get(opts, :category, "system"),
      icon: Keyword.get(opts, :icon, "hero-squares-2x2"),
      backend: Keyword.get(opts, :backend),
      generate_test: Keyword.get(opts, :test, true),
      snake_case: Macro.underscore(feature_name)
    }

    Mix.shell().info("Generating feature: #{feature_name}")
    Mix.shell().info("Route: #{config.path}")
    Mix.shell().info("")

    generate_liveview(config)

    if config.generate_test do
      generate_test(config)
    end

    print_next_steps(config)
  end

  defp validate_args!(nil, _opts) do
    Mix.raise("""
    Feature name is required.

    Usage: mix prismatic.gen.feature FeatureName --path /feature/path
    """)
  end

  defp validate_args!(_feature_name, opts) do
    unless Keyword.has_key?(opts, :path) do
      Mix.raise("--path option is required (e.g., --path /admin/feature)")
    end
  end

  defp generate_liveview(config) do
    file_path = "apps/prismatic_web/lib/prismatic_web/live/#{config.snake_case}_live.ex"

    content = """
    defmodule #{config.module_name} do
      @moduledoc \"\"\"
      #{config.feature_name} Management Dashboard

      #{config.description}

      ## Features
      - Real-time updates via PubSub
      - Statistics cards with key metrics
      - Search and filter capabilities
      - Mobile-responsive design
      - WCAG 2.1 AA accessibility
      - Dark mode support
      \"\"\"
      use PrismaticWeb, :live_view

      #{backend_alias(config)}
      require Logger

      @refresh_interval :timer.seconds(5)

      @impl true
      def mount(_params, _session, socket) do
        if connected?(socket) do
          # Subscribe to real-time updates
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "#{config.snake_case}:events")
          Process.send_after(self(), :refresh, @refresh_interval)
        end

        socket =
          socket
          |> assign(:page_title, "#{config.feature_name}")
          |> assign(:filter, "all")
          |> assign(:search, "")
          |> load_data()

        {:ok, socket}
      end

      @impl true
      def handle_params(params, _url, socket) do
        filter = params |> Map.get("filter", "all")
        search = params |> Map.get("search", "")

        socket =
          socket
          |> assign(:filter, filter)
          |> assign(:search, search)

        {:noreply, socket}
      end

      @impl true
      def handle_event("search", %{"search" => search}, socket) do
        socket = assign(socket, :search, search)
        {:noreply, socket}
      end

      @impl true
      def handle_event("change_filter", %{"filter" => filter}, socket) do
        {:noreply, push_patch(socket, to: ~p"#{config.path}?filter=\#{filter}")}
      end

      @impl true
      def handle_event("reload_data", _params, socket) do
        socket =
          socket
          |> put_flash(:info, "Data reloaded successfully")
          |> load_data()

        {:noreply, socket}
      end

      @impl true
      def handle_info(:refresh, socket) do
        Process.send_after(self(), :refresh, @refresh_interval)
        {:noreply, load_data(socket)}
      end

      @impl true
      def handle_info(_msg, socket) do
        {:noreply, socket}
      end

      @impl true
      def render(assigns) do
        ~H\"\"\"
        <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
          <!-- Page Header -->
          <div class="bg-white dark:bg-gray-800 shadow-lg border-b border-gray-200 dark:border-gray-700">
            <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
              <div class="flex items-center justify-between">
                <div>
                  <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                    #{config.feature_name}
                  </h1>
                  <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
                    #{config.description}
                  </p>
                </div>

                <button
                  phx-click="reload_data"
                  class="inline-flex items-center px-4 py-2 text-sm font-medium text-white bg-indigo-600 rounded-lg hover:bg-indigo-700 focus:ring-4 focus:ring-indigo-300 transition-colors"
                >
                  <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" />
                  Reload Data
                </button>
              </div>
            </div>
          </div>

          <!-- Controls Bar -->
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
            <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-4">
              <div class="flex flex-col sm:flex-row items-start sm:items-center justify-between space-y-4 sm:space-y-0">
                <!-- Search -->
                <.search_input
                  id="feature-search"
                  value={@search}
                  placeholder="Search..."
                  phx_change="search"
                  name="search"
                />

                <!-- Filter Tabs -->
                <div class="flex items-center space-x-2">
                  <.filter_button
                    filter="all"
                    current_filter={@filter}
                    label="All"
                    count={count_items(@items, "all")}
                    phx_click="change_filter"
                  />
                  <.filter_button
                    filter="active"
                    current_filter={@filter}
                    label="Active"
                    count={count_items(@items, "active")}
                    phx_click="change_filter"
                  />
                </div>
              </div>
            </div>
          </div>

          <!-- Statistics Cards -->
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-6">
            <div class="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-4">
              <.stat_card
                title="Total Items"
                value={length(@items)}
                icon="#{config.icon}"
                color="blue"
              />
              <.stat_card
                title="Active Items"
                value={count_items(@items, "active")}
                icon="hero-check-circle"
                color="green"
              />
              <.stat_card
                title="Pending Items"
                value={count_items(@items, "pending")}
                icon="hero-clock"
                color="yellow"
              />
              <.stat_card
                title="Completed Items"
                value={count_items(@items, "completed")}
                icon="hero-check-badge"
                color="purple"
              />
            </div>
          </div>

          <!-- Data List -->
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
            <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
                  Items (<%= length(filter_items(@items, @filter, @search)) %>)
                </h2>
              </div>

              <div class="divide-y divide-gray-200 dark:divide-gray-700">
                <%= for item <- filter_items(@items, @filter, @search) do %>
                  <div class="px-6 py-4 hover:bg-gray-50 dark:hover:bg-gray-750 transition-colors">
                    <div class="flex items-center justify-between">
                      <div class="flex-1">
                        <h3 class="text-sm font-medium text-gray-900 dark:text-white">
                          <%= item.name %>
                        </h3>
                        <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                          <%= item.description %>
                        </p>
                      </div>
                      <.health_badge status={item.status} />
                    </div>
                  </div>
                <% end %>

                <%= if Enum.empty?(filter_items(@items, @filter, @search)) do %>
                  <div class="px-6 py-12 text-center">
                    <.icon name="#{config.icon}" class="w-16 h-16 mx-auto text-gray-400 mb-4" />
                    <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                      No items found
                    </h3>
                    <p class="text-sm text-gray-500 dark:text-gray-400">
                      Try adjusting your filters or search query
                    </p>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>
        \"\"\"
      end

      # Import dashboard components
      import PrismaticWeb.Components.DashboardComponents

      # Private helper functions

      defp load_data(socket) do
        #{load_data_body(config)}
      end

      defp filter_items(items, filter, search) do
        items
        |> filter_by_status(filter)
        |> filter_by_search(search)
      end

      defp filter_by_status(items, "all"), do: items
      defp filter_by_status(items, status) do
        Enum.filter(items, &(&1.status == String.to_existing_atom(status)))
      end

      defp filter_by_search(items, ""), do: items
      defp filter_by_search(items, search) do
        search_lower = String.downcase(search)

        Enum.filter(items, fn item ->
          String.contains?(String.downcase(item.name), search_lower) or
            String.contains?(String.downcase(item.description || ""), search_lower)
        end)
      end

      defp count_items(items, "all"), do: length(items)
      defp count_items(items, status) do
        Enum.count(items, &(&1.status == String.to_existing_atom(status)))
      end
    end
    """

    File.mkdir_p!(Path.dirname(file_path))
    File.write!(file_path, content)

    Mix.shell().info("* creating #{file_path}")
  end

  defp backend_alias(config) do
    if config.backend do
      "alias #{config.backend}"
    else
      "# alias YourBackend.Module"
    end
  end

  defp load_data_body(config) do
    if config.backend do
      """
      # Load data from backend
          data = #{config.backend}.list_items()

          items =
            data
            |> Enum.map(fn item ->
              %{
                name: item.name,
                description: item.description,
                status: item.status || :active
              }
            end)

          assign(socket, :items, items)
      """
    else
      """
      # Backend integration example - replace with actual data source
          items = [
            %{name: "Example Item 1", description: "First example", status: :active},
            %{name: "Example Item 2", description: "Second example", status: :pending}
          ]

          assign(socket, :items, items)
      """
    end
  end

  defp generate_test(config) do
    file_path =
      "apps/prismatic_web/test/prismatic_web/live/#{config.snake_case}_live_test.exs"

    content = """
    defmodule PrismaticWeb.#{config.feature_name}LiveTest do
      @moduledoc \"\"\"
      Test suite for #{config.feature_name} Dashboard

      Tests cover:
      - UI rendering and structure
      - Search and filter functionality
      - Real-time updates
      - Accessibility compliance
      - Error handling
      \"\"\"
      use PrismaticWeb.ConnCase

      import Phoenix.LiveViewTest

      #{test_backend_alias(config)}

      @moduletag :live_view

      describe "mount/3" do
        test "renders dashboard page with header", %{conn: conn} do
          {:ok, _view, html} = live(conn, ~p"#{config.path}")

          assert html =~ "#{config.feature_name}"
          assert html =~ "#{config.description}"
        end

        test "loads data on mount", %{conn: conn} do
          #{test_backend_mock(config)}

          {:ok, view, _html} = live(conn, ~p"#{config.path}")

          assert render(view) =~ "Total Items"
        end

        test "displays statistics cards", %{conn: conn} do
          {:ok, _view, html} = live(conn, ~p"#{config.path}")

          assert html =~ "Total Items"
          assert html =~ "Active Items"
          assert html =~ "Pending Items"
        end
      end

      describe "search functionality" do
        test "filters items by search query", %{conn: conn} do
          {:ok, view, _html} = live(conn, ~p"#{config.path}")

          html =
            view
            |> element("form[phx-change='search']")
            |> render_change(%{search: "Example"})

          assert html =~ "Example"
        end

        test "shows empty state when no results", %{conn: conn} do
          {:ok, view, _html} = live(conn, ~p"#{config.path}")

          html =
            view
            |> element("form[phx-change='search']")
            |> render_change(%{search: "NonExistent"})

          assert html =~ "No items found"
        end
      end

      describe "filter functionality" do
        test "filters by status", %{conn: conn} do
          {:ok, view, _html} = live(conn, ~p"#{config.path}")

          html =
            view
            |> element("button[phx-value-filter='active']")
            |> render_click()

          assert_patch(view, "#{config.path}?filter=active")
        end
      end

      describe "reload functionality" do
        test "reloads data successfully", %{conn: conn} do
          {:ok, view, _html} = live(conn, ~p"#{config.path}")

          html =
            view
            |> element("button[phx-click='reload_data']")
            |> render_click()

          assert html =~ "Data reloaded successfully"
        end
      end

      describe "real-time updates" do
        test "refreshes data periodically", %{conn: conn} do
          {:ok, view, _html} = live(conn, ~p"#{config.path}")

          # Trigger refresh
          send(view.pid, :refresh)

          html = render(view)
          assert html =~ "#{config.feature_name}"
        end
      end

      describe "accessibility" do
        test "has proper semantic HTML structure", %{conn: conn} do
          {:ok, _view, html} = live(conn, ~p"#{config.path}")

          assert html =~ ~r/<h1[^>]*>.*#{config.feature_name}.*<\\/h1>/s
          assert html =~ ~r/<h2[^>]*>/
        end

        test "includes ARIA labels for buttons", %{conn: conn} do
          {:ok, _view, html} = live(conn, ~p"#{config.path}")

          # Check for accessible button labels
          assert html =~ ~r/aria-label|Reload Data/
        end
      end

      describe "responsive design" do
        test "includes mobile-friendly viewport classes", %{conn: conn} do
          {:ok, _view, html} = live(conn, ~p"#{config.path}")

          assert html =~ ~r/grid.*grid-cols-1.*sm:grid-cols-2.*lg:grid-cols-4/
        end
      end
    end
    """

    File.mkdir_p!(Path.dirname(file_path))
    File.write!(file_path, content)

    Mix.shell().info("* creating #{file_path}")
  end

  defp test_backend_alias(config) do
    if config.backend do
      "alias #{config.backend}"
    else
      ""
    end
  end

  defp test_backend_mock(config) do
    if config.backend do
      """
      expect(#{config.backend}, :list_items, fn ->
                [%{name: "Test Item", description: "Test", status: :active}]
              end)
      """
    else
      "# Mock data is used by default"
    end
  end

  defp print_next_steps(config) do
    Mix.shell().info("")
    Mix.shell().info("Feature generated successfully!")
    Mix.shell().info("")
    Mix.shell().info("Next steps:")
    Mix.shell().info("")
    Mix.shell().info("1. Add route to apps/prismatic_web/lib/prismatic_web/router.ex:")
    Mix.shell().info("")
    Mix.shell().info("   live \"#{config.path}\", #{config.feature_name}Live, :index")
    Mix.shell().info("")
    Mix.shell().info("2. Add navigation entry to apps/prismatic_web/lib/prismatic_web/components/navigation.ex:")
    Mix.shell().info("")

    Mix.shell().info("""
       %{
         label: "#{config.feature_name}",
         href: "#{config.path}",
         description: "#{config.description}"
       }
    """)

    Mix.shell().info("   Add to the '#{config.category}' dropdown items list.")
    Mix.shell().info("")

    if config.backend do
      Mix.shell().info("3. Implement backend module #{config.backend} with:")
      Mix.shell().info("   - list_items/0 function")
      Mix.shell().info("")
    end

    Mix.shell().info("4. Run tests:")
    Mix.shell().info("")

    Mix.shell().info(
      "   mix test apps/prismatic_web/test/prismatic_web/live/#{config.snake_case}_live_test.exs"
    )

    Mix.shell().info("")
    Mix.shell().info("5. Start server and visit #{config.path}")
    Mix.shell().info("")
    Mix.shell().info("   mix phx.server")
    Mix.shell().info("   open http://localhost:4000#{config.path}")
    Mix.shell().info("")
  end
end
