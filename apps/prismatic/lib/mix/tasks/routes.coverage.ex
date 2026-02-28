defmodule Mix.Tasks.Routes.Coverage do
  @moduledoc """
  Analyzes route test coverage.

  Usage:
      mix routes.coverage
      mix routes.coverage --json
      mix routes.coverage --fail-under 80

  This task checks which routes have corresponding tests and generates
  a coverage report. It can be used in CI to enforce minimum coverage.
  """

  use Mix.Task

  @shortdoc "Check which routes have test coverage"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("compile")
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        strict: [json: :boolean, fail_under: :integer, output: :string],
        aliases: [j: :json, f: :fail_under, o: :output]
      )

    routes = get_all_routes()
    test_files = find_all_test_files()

    coverage_data = analyze_coverage(routes, test_files)

    if Map.get(opts, :json) do
      output_json(coverage_data, Map.get(opts, :output))
    else
      output_human_readable(coverage_data)
    end

    # Check minimum coverage threshold
    if threshold = Map.get(opts, :fail_under) do
      if coverage_data.coverage_percentage < threshold do
        Mix.shell().error(
          "❌ Route coverage #{coverage_data.coverage_percentage}% is below threshold #{threshold}%"
        )

        System.halt(1)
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
        # Filter out LiveView and static routes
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
    percentage = if total > 0, do: Float.round(covered / total * 100, 2), else: 0.0

    missing_tests = Enum.reject(routes_with_coverage, & &1.has_test)

    %{
      total_routes: total,
      covered_routes: covered,
      uncovered_routes: total - covered,
      coverage_percentage: percentage,
      routes: routes_with_coverage,
      missing_tests: missing_tests,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp output_human_readable(data) do
    Mix.shell().info("\n📊 Route Test Coverage Report")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("Total Routes: #{data.total_routes}")
    Mix.shell().info("Covered: #{data.covered_routes} (#{data.coverage_percentage}%)")
    Mix.shell().info("Uncovered: #{data.uncovered_routes}")
    Mix.shell().info("")

    if data.uncovered_routes > 0 do
      Mix.shell().info("❌ Routes without tests:")
      Mix.shell().info("-" |> String.duplicate(60))

      Enum.each(data.missing_tests, fn route ->
        Mix.shell().info("  #{route.verb} #{route.path}")
        Mix.shell().info("    → #{route.controller}##{route.action}")
      end)
    else
      Mix.shell().info("✅ All routes have test coverage!")
    end
  end

  defp output_json(data, output_path) do
    path = output_path || "tmp/route_coverage.json"
    path |> Path.dirname() |> File.mkdir_p!()

    File.write!(path, Jason.encode!(data, pretty: true))
    Mix.shell().info("✅ Coverage report saved to: #{path}")
  end
end
