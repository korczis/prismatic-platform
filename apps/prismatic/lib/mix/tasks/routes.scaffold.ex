defmodule Mix.Tasks.Routes.Scaffold do
  @moduledoc """
  Generates test scaffolds for routes without tests.

  Usage:
      mix routes.scaffold
      mix routes.scaffold --dry-run
      mix routes.scaffold --force

  This task analyzes routes that don't have tests and generates
  boilerplate test files with basic test cases for each endpoint.
  """

  use Mix.Task

  @shortdoc "Generate test scaffolds for routes without tests"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("compile")
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        strict: [dry_run: :boolean, force: :boolean],
        aliases: [d: :dry_run, f: :force]
      )

    # Get coverage data
    routes = get_all_routes()
    test_files = find_all_test_files()
    coverage_data = analyze_coverage(routes, test_files)

    if coverage_data.uncovered_routes == 0 do
      Mix.shell().info("✅ All routes already have tests!")
      :ok
    else
      Mix.shell().info(
        "📝 Generating test scaffolds for #{coverage_data.uncovered_routes} routes..."
      )

      # Group routes by controller
      routes_by_controller = Enum.group_by(coverage_data.missing_tests, & &1.controller)

      generated_files =
        Enum.flat_map(routes_by_controller, fn {controller, routes} ->
          generate_controller_tests(controller, routes, opts)
        end)

      if Map.get(opts, :dry_run) do
        Mix.shell().info("\n🔍 Dry run - no files created")
        Mix.shell().info("Would create #{length(generated_files)} test files:")

        Enum.each(generated_files, fn file ->
          Mix.shell().info("  - #{file}")
        end)
      else
        Mix.shell().info("\n✅ Generated #{length(generated_files)} test files:")

        Enum.each(generated_files, fn file ->
          Mix.shell().info("  ✓ #{file}")
        end)
      end
    end
  end

  defp get_all_routes do
    router = PrismaticWeb.Router

    # Phoenix.Router.routes/1 may not be available at compile time in umbrella apps
    # Use runtime invocation to avoid compilation warnings
    if function_exported?(Phoenix.Router, :routes, 1) do
      apply(Phoenix.Router, :routes, [router])
      |> Enum.filter(fn route ->
        not is_nil(route.plug_opts) and route.plug_opts != :not_found
      end)
      |> Enum.map(fn route ->
        controller = route.plug |> inspect() |> String.replace("Elixir.", "")
        action = route.plug_opts |> to_string()

        %{
          verb: route.verb |> to_string() |> String.upcase(),
          path: route.path,
          controller: controller,
          action: action,
          test_key: "#{controller}##{action}"
        }
      end)
    else
      Mix.shell().error("Phoenix.Router.routes/1 not available. Ensure Phoenix is loaded.")
      []
    end
  end

  defp find_all_test_files do
    test_dirs = [
      "apps/prismatic_web/test",
      "test"
    ]

    test_dirs
    |> Enum.flat_map(fn dir ->
      if File.dir?(dir) do
        Path.wildcard("#{dir}/**/*_test.exs")
      else
        []
      end
    end)
    |> Enum.map(&File.read!/1)
  end

  defp analyze_coverage(routes, test_files) do
    test_content = Enum.join(test_files, "\n")

    routes_with_coverage =
      Enum.map(routes, fn route ->
        has_test =
          test_content =~ route.controller or
            test_content =~ route.action or
            test_content =~ route.path

        Map.put(route, :has_test, has_test)
      end)

    covered = Enum.count(routes_with_coverage, & &1.has_test)
    total = length(routes_with_coverage)

    missing_tests = Enum.reject(routes_with_coverage, & &1.has_test)

    %{
      total_routes: total,
      covered_routes: covered,
      uncovered_routes: total - covered,
      missing_tests: missing_tests
    }
  end

  defp generate_controller_tests(controller, routes, opts) do
    # Determine test file path
    test_path = controller_to_test_path(controller)

    # Check if file already exists
    if File.exists?(test_path) and not Map.get(opts, :force) do
      Mix.shell().info("⏭️  Skipping #{test_path} (already exists, use --force to overwrite)")
      []
    else
      # Generate test content
      content = generate_test_content(controller, routes)

      unless Map.get(opts, :dry_run) do
        # Ensure directory exists
        test_path |> Path.dirname() |> File.mkdir_p!()
        File.write!(test_path, content)
      end

      [test_path]
    end
  end

  defp controller_to_test_path(controller) do
    # PrismaticWeb.ApiController -> apps/prismatic_web/test/prismatic_web/controllers/api_controller_test.exs
    # PrismaticWeb.API.ValidationController -> apps/prismatic_web/test/prismatic_web/controllers/api/validation_controller_test.exs

    path_parts =
      controller
      |> String.replace("PrismaticWeb.", "")
      |> String.split(".")
      |> Enum.map(fn part ->
        part
        |> Macro.underscore()
        |> String.replace("_controller", "")
      end)

    base_path = "apps/prismatic_web/test/prismatic_web/controllers"
    file_name = "#{List.last(path_parts)}_controller_test.exs"

    path_without_last = Enum.drop(path_parts, -1)

    if length(path_without_last) > 0 do
      Path.join([base_path | path_without_last] ++ [file_name])
    else
      Path.join(base_path, file_name)
    end
  end

  defp generate_test_content(controller, routes) do
    module_name = controller |> String.replace(".", "") |> Kernel.<>("Test")

    test_cases =
      Enum.map_join(routes, "\n\n", fn route ->
        generate_test_case(route)
      end)

    """
    defmodule #{module_name} do
      use PrismaticWeb.ConnCase

      describe "#{controller}" do
    #{test_cases |> String.split("\n") |> Enum.map(&("    " <> &1)) |> Enum.join("\n")}
      end
    end
    """
  end

  defp generate_test_case(route) do
    # Generate appropriate assertions based on HTTP verb and expected response type
    assertions = generate_assertions_for_route(route)

    """
    test "#{route.verb} #{route.path} - #{route.action}", %{conn: conn} do
      conn = #{http_method(route.verb)}(conn, "#{route.path}")
    #{assertions}
    end
    """
  end

  defp generate_assertions_for_route(route) do
    case route.verb do
      "GET" ->
        """
          # Verify successful response
          assert response(conn, 200) || response(conn, 302)

          # For JSON API endpoints
          # assert %{"data" => _data} = json_response(conn, 200)

          # For HTML endpoints
          # assert html_response(conn, 200) =~ "expected content"
        """

      "POST" ->
        """
          # Verify resource created
          assert response(conn, 201) || response(conn, 200) || response(conn, 302)

          # For JSON API endpoints
          # assert %{"data" => %{"id" => _id}} = json_response(conn, 201)

          # For redirects after creation
          # assert redirected_to(conn) == "/some/path"
        """

      verb when verb in ["PUT", "PATCH"] ->
        """
          # Verify resource updated
          assert response(conn, 200) || response(conn, 204) || response(conn, 302)

          # For JSON API endpoints
          # assert %{"data" => updated_data} = json_response(conn, 200)

          # For redirects after update
          # assert redirected_to(conn) == "/some/path"
        """

      "DELETE" ->
        """
          # Verify resource deleted
          assert response(conn, 204) || response(conn, 200) || response(conn, 302)

          # For JSON API endpoints
          # assert json_response(conn, 200)

          # For redirects after deletion
          # assert redirected_to(conn) == "/some/path"
        """

      _ ->
        """
          # Verify successful response
          assert response(conn, 200)
        """
    end
    |> String.split("\n")
    |> Enum.map(&("      " <> &1))
    |> Enum.join("\n")
  end

  defp http_method("GET"), do: "get"
  defp http_method("POST"), do: "post"
  defp http_method("PUT"), do: "put"
  defp http_method("PATCH"), do: "patch"
  defp http_method("DELETE"), do: "delete"
  defp http_method(other), do: String.downcase(other)
end
