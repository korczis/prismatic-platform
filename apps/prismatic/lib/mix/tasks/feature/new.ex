defmodule Mix.Tasks.Feature.New do
  @moduledoc """
  Scaffolds a new feature with LiveView, tests, routes, and documentation.

  ## Usage

      mix feature.new <slug>

  ## Examples

      mix feature.new system-health-panel
      mix feature.new user-dashboard

  ## What it creates

  - LiveView module and template
  - Route in router.ex
  - Navigation item in navigation.ex
  - LiveView test
  - Route test
  - TODO file in .claude/todos/
  - Documentation stub

  ## Options

  - `--no-tests` - Skip test generation
  - `--no-docs` - Skip documentation generation
  - `--no-route` - Skip route registration
  - `--path` - Custom route path (default: /<slug>)
  """

  use Mix.Task

  @shortdoc "Scaffolds a new feature with LiveView, tests, routes, and docs"

  @switches [
    no_tests: :boolean,
    no_docs: :boolean,
    no_route: :boolean,
    path: :string
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, [slug | _], _} = OptionParser.parse(args, switches: @switches)

    validate_slug!(slug)

    context = build_context(slug, opts)

    Mix.shell().info("🚀 Creating feature: #{slug}")

    create_liveview(context)
    unless Map.get(opts, :no_tests), do: create_tests(context)
    unless Map.get(opts, :no_route), do: add_route(context)
    add_navigation(context)
    create_todo(context)
    unless Map.get(opts, :no_docs), do: create_docs(context)

    Mix.shell().info("✅ Feature '#{slug}' created successfully!")
    Mix.shell().info("")
    Mix.shell().info("Next steps:")

    Mix.shell().info(
      "  1. Implement the feature in apps/prismatic_web/lib/prismatic_web/live/#{context.file_name}"
    )

    Mix.shell().info(
      "  2. Run tests: mix test apps/prismatic_web/test/prismatic_web/live/#{context.test_file_name}"
    )

    Mix.shell().info("  3. Verify: mix feature.verify --slug #{slug}")
    Mix.shell().info("  4. Visit: http://localhost:4000#{context.route_path}")
  end

  defp validate_slug!(slug) do
    unless slug =~ ~r/^[a-z][a-z0-9-]*$/ do
      Mix.raise("Invalid slug: #{slug}. Must be lowercase with hyphens (e.g., 'my-feature')")
    end
  end

  defp build_context(slug, opts) do
    # Convert slug to module name: "system-health-panel" -> "SystemHealthPanel"
    module_name =
      slug
      |> String.split("-")
      |> Enum.map_join("", &String.capitalize/1)

    file_name = "#{String.replace(slug, "-", "_")}_live.ex"
    test_file_name = "#{String.replace(slug, "-", "_")}_live_test.exs"
    route_path = Map.get(opts, :path, "/#{slug}")

    %{
      slug: slug,
      module_name: module_name,
      file_name: file_name,
      test_file_name: test_file_name,
      route_path: route_path,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp create_liveview(context) do
    Mix.shell().info("  📝 Creating LiveView module...")

    content = """
    defmodule PrismaticWeb.#{context.module_name}Live do
      @moduledoc \"\"\"
      LiveView for #{context.slug} feature.

      Created: #{context.timestamp}
      \"\"\"
      use PrismaticWeb, :live_view

      @impl true
      @spec mount(term(), term(), term()) :: term()
      def mount(_params, _session, socket) do
        {:ok,
         socket
         |> assign(:page_title, "#{context.module_name}")
         |> assign(:loading, false)}
      end

      @impl true
      @spec handle_event(term(), term(), term()) :: term()
      def handle_event("refresh", _params, socket) do
        {:noreply, assign(socket, :loading, true)}
      end

      @impl true
      @spec render(term()) :: term()
      def render(assigns) do
        ~H\"\"\"
        <div class="p-6">
          <div class="mb-6">
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              #{context.module_name}
            </h1>
            <p class="mt-2 text-gray-600 dark:text-gray-400">
              Feature implementation placeholder
            </p>
          </div>

          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <p class="text-gray-700 dark:text-gray-300">
              TODO(PLAT-13029): Implement #{context.slug} feature [priority:medium]
            </p>

            <button
              phx-click="refresh"
              class="mt-4 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700"
            >
              Refresh
            </button>
          </div>
        </div>
        \"\"\"
      end
    end
    """

    path = "apps/prismatic_web/lib/prismatic_web/live/#{context.file_name}"
    File.write!(path, content)
    Mix.shell().info("     ✓ Created #{path}")
  end

  defp create_tests(context) do
    Mix.shell().info("  🧪 Creating tests...")

    # LiveView test
    liveview_test = """
    defmodule PrismaticWeb.#{context.module_name}LiveTest do
      use PrismaticWeb.ConnCase, async: true

      import Phoenix.LiveViewTest

      describe "#{context.module_name}Live" do
        test "renders page", %{conn: conn} do
          {:ok, _view, html} = live(conn, "#{context.route_path}")

          assert html =~ "#{context.module_name}"
        end

        test "handles refresh event", %{conn: conn} do
          {:ok, view, _html} = live(conn, "#{context.route_path}")

          assert render_click(view, "refresh") =~ "#{context.module_name}"
        end
      end
    end
    """

    liveview_test_path = "apps/prismatic_web/test/prismatic_web/live/#{context.test_file_name}"
    File.write!(liveview_test_path, liveview_test)
    Mix.shell().info("     ✓ Created #{liveview_test_path}")

    # Route test
    route_test = """
    defmodule PrismaticWeb.#{context.module_name}RouteTest do
      use PrismaticWeb.ConnCase, async: true

      test "GET #{context.route_path}", %{conn: conn} do
        conn = get(conn, "#{context.route_path}")
        assert html_response(conn, 200) =~ "#{context.module_name}"
      end
    end
    """

    route_test_path =
      "apps/prismatic_web/test/prismatic_web/routes/#{context.slug}_route_test.exs"

    File.mkdir_p!("apps/prismatic_web/test/prismatic_web/routes")
    File.write!(route_test_path, route_test)
    Mix.shell().info("     ✓ Created #{route_test_path}")
  end

  defp add_route(context) do
    Mix.shell().info("  🛣️  Adding route to router.ex...")

    router_path = "apps/prismatic_web/lib/prismatic_web/router.ex"
    router_content = File.read!(router_path)

    route_line = "    live \"#{context.route_path}\", #{context.module_name}Live, :index"

    if String.contains?(router_content, route_line) do
      Mix.shell().info("     ⚠ Route already exists")
    else
      # Find the browser scope and add route
      new_content =
        String.replace(
          router_content,
          ~r/(scope "\/", PrismaticWeb do\s+pipe_through :browser\s+)/,
          "\\1\n#{route_line}\n"
        )

      File.write!(router_path, new_content)
      Mix.shell().info("     ✓ Added route to #{router_path}")
    end
  end

  defp add_navigation(context) do
    Mix.shell().info("  🧭 Adding navigation item...")

    Mix.shell().info(
      "     ⚠ Manual step: Add navigation item to apps/prismatic_web/lib/prismatic_web/components/navigation.ex"
    )

    Mix.shell().info("        Suggested item:")

    Mix.shell().info(
      "        <.nav_link navigate=\"#{context.route_path}\">#{context.module_name}</.nav_link>"
    )
  end

  defp create_todo(context) do
    Mix.shell().info("  📋 Creating TODO file...")

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    date_path = Calendar.strftime(now, "%Y/%m/%d")
    timestamp = Calendar.strftime(now, "%Y-%m-%d-%H-%M")
    todo_dir = ".claude/todos/#{date_path}"
    todo_file = "#{todo_dir}/#{timestamp}-#{context.slug}.md"

    File.mkdir_p!(todo_dir)

    content = """
    # Feature: #{context.slug}

    **Created**: #{context.timestamp}
    **Status**: 🏗️ In Progress
    **Priority**: Medium
    **Category**: Feature Development

    ## What Was Completed

    - [x] Scaffolded LiveView module
    - [x] Created tests (LiveView + Route)
    - [x] Added route to router.ex
    - [ ] Implemented feature logic
    - [ ] Added navigation item
    - [ ] Verified tests pass
    - [ ] Documentation complete

    ## What Is Next

    1. Implement feature logic in `apps/prismatic_web/lib/prismatic_web/live/#{context.file_name}`
    2. Add navigation item to `apps/prismatic_web/lib/prismatic_web/components/navigation.ex`
    3. Run tests: `mix test apps/prismatic_web/test/prismatic_web/live/#{context.test_file_name}`
    4. Verify with: `mix feature.verify --slug #{context.slug}`
    5. Generate report: `mix feature.report --slug #{context.slug}`

    ## Implementation Notes

    - Route: `#{context.route_path}`
    - LiveView: `PrismaticWeb.#{context.module_name}Live`
    - Tests: 2 test files created

    ## Success Criteria

    - [ ] All tests pass
    - [ ] Feature accessible at #{context.route_path}
    - [ ] Navigation item added
    - [ ] Zero compilation warnings
    - [ ] Documentation complete
    """

    File.write!(todo_file, content)
    Mix.shell().info("     ✓ Created #{todo_file}")
  end

  defp create_docs(context) do
    Mix.shell().info("  📚 Creating documentation stub...")

    docs_dir = "docs/features/#{context.slug}"
    docs_file = "#{docs_dir}/README.md"

    File.mkdir_p!(docs_dir)

    content = """
    # #{context.module_name}

    **Created**: #{context.timestamp}
    **Route**: `#{context.route_path}`
    **Module**: `PrismaticWeb.#{context.module_name}Live`

    ## Overview

    TODO(PLAT-13030): Describe the feature purpose and functionality [priority:low]

    ## Features

    - TODO(PLAT-13031): List key features [priority:low]

    ## Usage

    Visit `#{context.route_path}` to access this feature.

    ## Implementation Details

    - **LiveView**: `apps/prismatic_web/lib/prismatic_web/live/#{context.file_name}`
    - **Tests**: `apps/prismatic_web/test/prismatic_web/live/#{context.test_file_name}`

    ## Development

    ```bash
    # Run tests
    mix test apps/prismatic_web/test/prismatic_web/live/#{context.test_file_name}

    # Verify feature
    mix feature.verify --slug #{context.slug}

    # Generate report
    mix feature.report --slug #{context.slug}
    ```

    ## Implementation Checklist

    Complete the following steps to finish implementing this feature:

    - [ ] Implement core functionality in the module
    - [ ] Add comprehensive unit and integration tests
    - [ ] Complete module documentation with examples
    - [ ] Add feature to application navigation
    - [ ] Update README with feature description
    - [ ] Add feature to deployment checklist
    """

    File.write!(docs_file, content)
    Mix.shell().info("     ✓ Created #{docs_file}")
  end
end
