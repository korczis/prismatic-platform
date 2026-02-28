defmodule Mix.Tasks.Test.Generate do
  @moduledoc """
  Automated test generation for Elixir modules.

  This task analyzes source code and generates comprehensive test skeletons
  based on function signatures, typespecs, and code patterns.

  ## Usage

      # Generate tests for a specific module
      mix test.generate lib/my_module.ex

      # Generate tests from recent commit changes
      mix test.generate --from-commit HEAD

      # Find and fill coverage gaps
      mix test.generate --coverage-gap

      # Generate property tests for pure functions
      mix test.generate --property lib/my_module.ex

      # Suggest tests without generating files
      mix test.generate --suggest lib/my_module.ex

      # Generate only missing tests (don't overwrite existing)
      mix test.generate --missing lib/my_module.ex

  ## Options

      --from-commit SHA    Generate tests for functions changed in a commit
      --coverage-gap       Find modules with low coverage and generate tests
      --property           Generate property-based tests for pure functions
      --suggest            Show test suggestions without generating files
      --missing            Generate tests only for untested functions
      --output PATH        Custom output file path
      --stdout             Print generated tests to stdout
      --async              Generate async tests (default: true)
      --edge-cases         Include edge case tests (default: true)
      --overwrite          Overwrite existing test files
      --verbose            Show detailed output
      --threshold FLOAT    Coverage threshold for gap detection (default: 0.8)

  ## Examples

      # Generate comprehensive tests for a calculator module
      mix test.generate lib/calculator.ex --property --edge-cases

      # See what tests would be generated for all functions
      mix test.generate --suggest lib/user.ex

      # Fill coverage gaps across the project
      mix test.generate --coverage-gap --threshold 0.9

      # Generate tests for code in latest commit
      mix test.generate --from-commit HEAD --output test/generated/

  ## Generated Test Structure

  The generator creates tests following ExUnit best practices:

      defmodule MyModule.CalculateTest do
        use ExUnit.Case, async: true

        alias MyModule

        describe "calculate/2" do
          test "returns correct result for valid input" do
            # Generated test case
          end

          test "handles edge case: empty input" do
            # Edge case test
          end
        end
      end

  ## Property Test Generation

  For pure functions (no side effects), property tests are generated:

      defmodule MyModule.TransformPropertyTest do
        use ExUnit.Case, async: true
        use ExUnitProperties

        property "maintains invariant" do
          check all(input <- generator()) do
            result = MyModule.transform(input)
            assert invariant_holds?(result)
          end
        end
      end

  ## Integration with Quality Gates

  Generated tests are automatically formatted and can be integrated
  with the platform's quality gates:

      mix test.generate lib/my_module.ex && mix quality.gates

  ## NO MERCY, NO DOUBTS

  This task enforces platform testing standards:
  - All public functions must have tests
  - Tests must cover edge cases
  - Property tests recommended for pure functions
  """

  use Mix.Task

  require Logger

  @shortdoc "Generate tests for Elixir modules"

  # Require prismatic_safety app to be loaded
  @requirements ["app.config"]

  # Alias for the test generation modules (loaded at runtime via app.config)
  # These are defined in prismatic_safety app
  defp test_generator, do: PrismaticSafety.TestGeneration.TestGenerator

  @switches [
    from_commit: :string,
    coverage_gap: :boolean,
    property: :boolean,
    suggest: :boolean,
    missing: :boolean,
    output: :string,
    stdout: :boolean,
    async: :boolean,
    edge_cases: :boolean,
    overwrite: :boolean,
    verbose: :boolean,
    threshold: :float
  ]

  @aliases [
    c: :from_commit,
    g: :coverage_gap,
    p: :property,
    s: :suggest,
    m: :missing,
    o: :output,
    v: :verbose
  ]

  @impl Mix.Task
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start", [])

    {opts, paths, _} = OptionParser.parse(args, strict: @switches, aliases: @aliases)

    cond do
      opts[:coverage_gap] ->
        run_coverage_gap(opts)

      opts[:from_commit] ->
        run_from_commit(opts[:from_commit], opts)

      opts[:suggest] && paths != [] ->
        run_suggest(paths, opts)

      opts[:property] && paths != [] ->
        run_property(paths, opts)

      opts[:missing] && paths != [] ->
        run_missing(paths, opts)

      paths != [] ->
        run_generate(paths, opts)

      true ->
        print_help()
    end
  end

  # Generate tests for module files
  defp run_generate(paths, opts) do
    output_mode =
      cond do
        opts[:stdout] -> :stdout
        opts[:output] -> :file
        true -> :file
      end

    generation_opts = [
      output: output_mode,
      output_path: opts[:output],
      async: Keyword.get(opts, :async, true),
      edge_cases: Keyword.get(opts, :edge_cases, true),
      property_tests: opts[:property] || false,
      overwrite: opts[:overwrite] || false
    ]

    results =
      Enum.map(paths, fn path ->
        print_header("Generating tests for: #{path}", opts)

        case test_generator().generate_for_module(path, generation_opts) do
          {:ok, code} ->
            if opts[:verbose] do
              Mix.shell().info("Generated #{count_tests(code)} test(s)")
            end

            {:ok, path, code}

          {:error, {:file_exists, existing}} ->
            Mix.shell().error("Test file already exists: #{existing}")
            Mix.shell().info("Use --overwrite to replace, or --missing to add only new tests")
            {:error, path, :exists}

          {:error, reason} ->
            Mix.shell().error("Failed to generate tests: #{inspect(reason)}")
            {:error, path, reason}
        end
      end)

    print_summary(results, opts)
  end

  # Generate tests from git commit
  defp run_from_commit(commit_sha, opts) do
    print_header("Generating tests from commit: #{commit_sha}", opts)

    generation_opts = [
      output: if(opts[:stdout], do: :stdout, else: :string),
      async: Keyword.get(opts, :async, true),
      edge_cases: Keyword.get(opts, :edge_cases, true)
    ]

    case test_generator().generate_from_commit(commit_sha, generation_opts) do
      {:ok, %{files: files, summary: summary}} ->
        Mix.shell().info("")
        Mix.shell().info("Analyzed #{summary.files_analyzed} file(s)")
        Mix.shell().info("Generated tests for #{summary.tests_generated} file(s)")
        Mix.shell().info("")

        Enum.each(files, fn {file, code} ->
          if opts[:stdout] do
            Mix.shell().info("# Tests for #{file}")
            Mix.shell().info(code)
            Mix.shell().info("")
          else
            output_path = derive_test_path(file, "")
            File.mkdir_p!(Path.dirname(output_path))
            File.write!(output_path, code)
            Mix.shell().info("Created: #{output_path}")
          end
        end)

        if files == [] do
          Mix.shell().info("No new public functions found in commit.")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to analyze commit: #{inspect(reason)}")
    end
  end

  # Find and fill coverage gaps
  defp run_coverage_gap(opts) do
    print_header("Finding coverage gaps", opts)

    threshold = Keyword.get(opts, :threshold, 0.8)
    Mix.shell().info("Coverage threshold: #{Float.round(threshold * 100, 1)}%")
    Mix.shell().info("")

    case test_generator().find_coverage_gaps(coverage_threshold: threshold) do
      {:ok, result} ->
        Mix.shell().info("Overall coverage: #{Float.round(result.coverage_before * 100, 1)}%")
        Mix.shell().info("Gaps found: #{result.gap_count}")
        Mix.shell().info("")

        if result.gaps != [] do
          Mix.shell().info("Modules below threshold:")

          Enum.each(result.gaps, fn gap ->
            Mix.shell().info("  #{gap.module}: #{Float.round(gap.coverage * 100, 1)}%")
          end)

          Mix.shell().info("")

          if opts[:stdout] || opts[:output] do
            Enum.each(result.tests, fn {module, code} ->
              if opts[:stdout] do
                Mix.shell().info("# Tests for #{module}")
                Mix.shell().info(code)
              else
                output_path = Path.join(opts[:output] || "test/generated", "#{Macro.underscore(module)}_test.exs")
                File.mkdir_p!(Path.dirname(output_path))
                File.write!(output_path, code)
                Mix.shell().info("Created: #{output_path}")
              end
            end)
          end
        else
          Mix.shell().info("All modules meet coverage threshold!")
        end

      {:error, reason} ->
        Mix.shell().error("Failed to analyze coverage: #{inspect(reason)}")
    end
  end

  # Suggest tests without generating files
  defp run_suggest(paths, opts) do
    Enum.each(paths, fn path ->
      print_header("Test suggestions for: #{path}", opts)

      case test_generator().suggest_tests(path) do
        {:ok, suggestions} ->
          print_suggestions(suggestions, opts)

        {:error, reason} ->
          Mix.shell().error("Failed to analyze: #{inspect(reason)}")
      end
    end)
  end

  # Generate property tests for pure functions
  defp run_property(paths, opts) do
    output_mode = if opts[:stdout], do: :stdout, else: :file

    generation_opts = [
      output: output_mode,
      output_path: opts[:output],
      overwrite: opts[:overwrite] || false
    ]

    Enum.each(paths, fn path ->
      print_header("Generating property tests for: #{path}", opts)

      case test_generator().generate_property_tests(path, generation_opts) do
        {:ok, code} ->
          pure_count = count_properties(code)

          if pure_count > 0 do
            Mix.shell().info("Generated #{pure_count} property test(s)")
          else
            Mix.shell().info("No pure functions found for property testing")
          end

        {:error, reason} ->
          Mix.shell().error("Failed: #{inspect(reason)}")
      end
    end)
  end

  # Generate only missing tests
  defp run_missing(paths, opts) do
    output_mode = if opts[:stdout], do: :stdout, else: :file

    generation_opts = [
      output: output_mode,
      output_path: opts[:output],
      async: Keyword.get(opts, :async, true),
      edge_cases: Keyword.get(opts, :edge_cases, true)
    ]

    Enum.each(paths, fn path ->
      print_header("Finding missing tests for: #{path}", opts)

      test_path = derive_test_path(path, "")
      test_path_if_exists = if File.exists?(test_path), do: test_path, else: nil

      case test_generator().generate_missing_tests(path, test_path_if_exists, generation_opts) do
        {:ok, :all_covered} ->
          Mix.shell().info("All public functions have tests!")

        {:ok, code} ->
          count = count_tests(code)
          Mix.shell().info("Generated #{count} test(s) for untested functions")

        {:error, reason} ->
          Mix.shell().error("Failed: #{inspect(reason)}")
      end
    end)
  end

  # Helpers

  defp print_header(message, opts) do
    if opts[:verbose] do
      Mix.shell().info("")
      Mix.shell().info("=" <> String.duplicate("=", String.length(message) + 2) <> "=")
      Mix.shell().info("| #{message} |")
      Mix.shell().info("=" <> String.duplicate("=", String.length(message) + 2) <> "=")
      Mix.shell().info("")
    else
      Mix.shell().info(message)
    end
  end

  defp print_suggestions(suggestions, _opts) do
    Mix.shell().info("")
    Mix.shell().info("Module: #{inspect(suggestions.module)}")
    Mix.shell().info("Coverage estimate: #{Float.round(suggestions.coverage_estimate, 1)}%")
    Mix.shell().info("")

    if suggestions.unit_tests != [] do
      Mix.shell().info("Unit Tests Needed:")

      Enum.each(suggestions.unit_tests, fn test ->
        priority_label =
          cond do
            test.priority >= 80 -> "[HIGH]"
            test.priority >= 60 -> "[MED]"
            true -> "[LOW]"
          end

        spec_label = if test.spec_available, do: "(spec)", else: "(no spec)"

        Mix.shell().info("  #{priority_label} #{test.function} #{spec_label}")

        if test.suggested_assertions != [] do
          Enum.each(test.suggested_assertions, fn assertion ->
            Mix.shell().info("    - #{assertion}")
          end)
        end
      end)

      Mix.shell().info("")
    end

    if suggestions.property_tests != [] do
      Mix.shell().info("Property Tests Recommended:")

      Enum.each(suggestions.property_tests, fn test ->
        Mix.shell().info("  #{test.function}")
        Mix.shell().info("    Reason: #{test.reason}")

        if test.properties != [] do
          Mix.shell().info("    Properties:")

          Enum.each(test.properties, fn prop ->
            Mix.shell().info("      - #{prop}")
          end)
        end
      end)

      Mix.shell().info("")
    end

    if suggestions.edge_cases != [] do
      Mix.shell().info("Edge Cases to Consider:")

      Enum.each(Enum.take(suggestions.edge_cases, 10), fn edge_case ->
        Mix.shell().info("  - #{edge_case}")
      end)

      if length(suggestions.edge_cases) > 10 do
        Mix.shell().info("  ... and #{length(suggestions.edge_cases) - 10} more")
      end

      Mix.shell().info("")
    end

    if suggestions.integration_tests != [] do
      Mix.shell().info("Integration Tests:")

      Enum.each(suggestions.integration_tests, fn test ->
        Mix.shell().info("  #{test.name}")
        Mix.shell().info("    #{test.suggestion}")
      end)
    end
  end

  defp print_summary(results, opts) do
    success_count = Enum.count(results, fn {status, _, _} -> status == :ok end)
    error_count = Enum.count(results, fn {status, _, _} -> status == :error end)

    if opts[:verbose] do
      Mix.shell().info("")
      Mix.shell().info("Summary:")
      Mix.shell().info("  Success: #{success_count}")
      Mix.shell().info("  Errors: #{error_count}")
    end

    if error_count > 0 do
      exit({:shutdown, 1})
    end
  end

  defp count_tests(code) do
    code
    |> String.split("test \"")
    |> length()
    |> Kernel.-(1)
    |> max(0)
  end

  defp count_properties(code) do
    code
    |> String.split("property \"")
    |> length()
    |> Kernel.-(1)
    |> max(0)
  end

  defp derive_test_path(source_path, suffix) do
    source_path
    |> String.replace(~r/^lib\//, "test/")
    |> String.replace(~r/^apps\/([^\/]+)\/lib\//, "apps/\\1/test/")
    |> String.replace(~r/\.ex$/, "#{suffix}_test.exs")
  end

  defp print_help do
    Mix.shell().info(@moduledoc)
  end
end
