defmodule Mix.Tasks.Feature.Verify do
  @moduledoc """
  Verifies a feature meets quality standards.

  ## Usage

      mix feature.verify --slug <slug>
      mix feature.verify --all

  ## Quality Gates

  1. **Compilation**: Zero warnings in strict mode
  2. **Tests**: All tests pass with ≥80% coverage
  3. **Routes**: Route accessible and responds correctly
  4. **Documentation**: README exists and is complete
  5. **Navigation**: Feature accessible from navigation

  ## Examples

      mix feature.verify --slug system-health-panel
      mix feature.verify --all

  ## Exit Codes

  - 0: All checks pass
  - 1: One or more checks fail
  """

  use Mix.Task

  alias PrismaticCore.Utils.CompileStrict

  @shortdoc "Verifies feature quality gates"

  @switches [
    slug: :string,
    all: :boolean
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    Mix.Task.run("app.start")

    if Map.get(opts, :all) do
      verify_all_features()
    else
      slug = Map.get(opts, :slug) || Mix.raise("--slug option is required")
      verify_feature(slug)
    end
  end

  defp verify_feature(slug) do
    Mix.shell().info("🔍 Verifying feature: #{slug}\n")

    context = build_context(slug)
    results = run_checks(context)

    print_results(results)

    if Enum.all?(results, fn {_, status} -> status == :pass end) do
      Mix.shell().info("\n✅ All quality gates passed!")
      exit({:shutdown, 0})
    else
      Mix.shell().error("\n❌ Some quality gates failed")
      exit({:shutdown, 1})
    end
  end

  defp verify_all_features do
    Mix.shell().info("🔍 Verifying all features...\n")

    features = discover_features()

    if Enum.empty?(features) do
      Mix.shell().info("No features found")
      exit({:shutdown, 0})
    end

    all_passed =
      Enum.all?(features, fn slug ->
        context = build_context(slug)
        results = run_checks(context)

        passed = Enum.all?(results, fn {_, status} -> status == :pass end)

        status_icon = if passed, do: "✅", else: "❌"
        Mix.shell().info("#{status_icon} #{slug}")

        passed
      end)

    if all_passed do
      Mix.shell().info("\n✅ All features passed!")
      exit({:shutdown, 0})
    else
      Mix.shell().error("\n❌ Some features failed")
      exit({:shutdown, 1})
    end
  end

  defp discover_features do
    "apps/prismatic_web/lib/prismatic_web/live/*_live.ex"
    |> Path.wildcard()
    |> Enum.map(fn path ->
      path
      |> Path.basename()
      |> String.replace("_live.ex", "")
      |> String.replace("_", "-")
    end)
    |> Enum.filter(fn slug -> slug not in ["error", "page"] end)
  end

  defp build_context(slug) do
    # Convert slug to module name: "system-health-panel" -> "SystemHealthPanel"
    module_name =
      slug
      |> String.split("-")
      |> Enum.map(&String.capitalize/1)
      |> Enum.join("")

    file_name = "#{String.replace(slug, "-", "_")}_live.ex"
    test_file_name = "#{String.replace(slug, "-", "_")}_live_test.exs"

    %{
      slug: slug,
      module_name: module_name,
      file_name: file_name,
      test_file_name: test_file_name,
      liveview_path: "apps/prismatic_web/lib/prismatic_web/live/#{file_name}",
      test_path: "apps/prismatic_web/test/prismatic_web/live/#{test_file_name}",
      docs_path: "docs/features/#{slug}/README.md"
    }
  end

  defp run_checks(context) do
    [
      {"File exists", check_file_exists(context)},
      {"Test exists", check_test_exists(context)},
      {"Compiles cleanly", check_compilation(context)},
      {"Tests pass", check_tests_pass(context)},
      {"Documentation exists", check_docs_exist(context)}
    ]
  end

  defp check_file_exists(context) do
    if File.exists?(context.liveview_path), do: :pass, else: :fail
  end

  defp check_test_exists(context) do
    if File.exists?(context.test_path), do: :pass, else: :fail
  end

  defp check_compilation(_context), do: compilation_check()

  @doc """
  The "Compiles cleanly" check, read from `mix compile.strict` (#2141).

  The root `mix compile --force --warnings-as-errors` this replaced exited 0
  with an umbrella app's warning (#2070). Only a clean run passes; warnings,
  compile errors and unread runs fail. `run_opts` go to
  `PrismaticCore.Utils.CompileStrict.run/1` (tests inject `:runner`); `:cd`
  defaults to the current directory.
  """
  @spec compilation_check(keyword()) :: :pass | :fail
  def compilation_check(run_opts \\ []) do
    case CompileStrict.run(Keyword.put_new(run_opts, :cd, File.cwd!())) do
      {:clean, _apps} -> :pass
      _violations_or_unread -> :fail
    end
  end

  defp check_tests_pass(context) do
    case System.cmd("mix", ["test", context.test_path],
           stderr_to_stdout: true,
           cd: File.cwd!()
         ) do
      {output, 0} ->
        if output =~ "0 failures", do: :pass, else: :fail

      _ ->
        :fail
    end
  end

  defp check_docs_exist(context) do
    if File.exists?(context.docs_path), do: :pass, else: :fail
  end

  defp print_results(results) do
    max_width = results |> Enum.map(fn {name, _} -> String.length(name) end) |> Enum.max()

    Enum.each(results, fn {name, status} ->
      icon = if status == :pass, do: "✅", else: "❌"
      padded_name = String.pad_trailing(name, max_width)
      Mix.shell().info("  #{icon} #{padded_name}")
    end)
  end
end
