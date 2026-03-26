defmodule PrismaticSafety.TestGeneration.TestGenerator do
  @moduledoc """
  Core test generation logic for automated test creation.

  Orchestrates AST analysis and template generation to produce
  comprehensive test files from Elixir source code.

  ## Features

  - **Module Analysis**: Generates tests for all public functions in a module
  - **Commit-Based Generation**: Creates tests for new/modified functions in commits
  - **Coverage Gap Detection**: Identifies untested functions and generates tests
  - **Property Test Suggestions**: Recommends property tests for pure functions

  ## Usage

      # Generate tests for a module
      {:ok, test_code} = TestGenerator.generate_for_module("lib/my_module.ex")

      # Generate tests from a commit
      {:ok, tests} = TestGenerator.generate_from_commit("abc123")

      # Find and fill coverage gaps
      {:ok, tests} = TestGenerator.find_coverage_gaps()

  ## Architecture

  ```
  Source Analysis     Template Selection     Code Generation
       |                    |                     |
       v                    v                     v
  AstAnalyzer -----> TestTemplates -----> Test File Output
       |                    |                     |
       +--- specs          +--- unit            +--- write file
       +--- functions      +--- property        +--- stdout
       +--- guards         +--- integration     +--- clipboard
  ```
  """

  alias PrismaticSafety.TestGeneration.{AstAnalyzer, TestTemplates}

  require Logger

  @type generate_opts :: [
          output: :file | :stdout | :string,
          output_path: String.t() | nil,
          async: boolean(),
          property_tests: boolean(),
          edge_cases: boolean(),
          overwrite: boolean()
        ]

  @doc """
  Generates tests for all public functions in a module.

  ## Parameters

  - `module_path` - Path to the .ex file to analyze
  - `opts` - Generation options

  ## Options

  - `:output` - Output destination (`:file`, `:stdout`, or `:string`)
  - `:output_path` - Custom output file path (default: derived from module path)
  - `:async` - Generate async tests (default: true)
  - `:property_tests` - Include property tests for pure functions (default: false)
  - `:edge_cases` - Generate edge case tests (default: true)
  - `:overwrite` - Overwrite existing test file (default: false)

  ## Returns

  - `{:ok, test_code}` - Generated test code as string
  - `{:error, reason}` - On failure

  ## Example

      {:ok, code} = TestGenerator.generate_for_module(
        "lib/calculator.ex",
        output: :file,
        property_tests: true
      )
  """
  @spec generate_for_module(String.t(), generate_opts()) :: {:ok, String.t()} | {:error, term()}
  def generate_for_module(module_path, opts \\ []) do
    with {:ok, analysis} <- AstAnalyzer.analyze_file(module_path),
         {:ok, test_code} <- generate_tests_from_analysis(analysis, opts) do
      handle_output(test_code, module_path, opts)
    end
  end

  @doc """
  Generates tests from a git commit.

  Analyzes the diff to find new/modified functions and generates
  appropriate tests for each.

  ## Parameters

  - `commit_sha` - Git commit SHA (or "HEAD" for latest)
  - `opts` - Generation options

  ## Returns

  - `{:ok, %{files: [test_files], summary: summary}}` on success
  - `{:error, reason}` on failure

  ## Example

      {:ok, result} = TestGenerator.generate_from_commit("HEAD")
      IO.puts("Generated \#{length(result.files)} test files")
  """
  @spec generate_from_commit(String.t(), generate_opts()) :: {:ok, map()} | {:error, term()}
  def generate_from_commit(commit_sha, opts \\ []) do
    with {:ok, changed_files} <- get_changed_files(commit_sha),
         {:ok, elixir_files} <- filter_elixir_source_files(changed_files),
         {:ok, function_changes} <- analyze_function_changes(elixir_files, commit_sha) do
      generate_tests_for_changes(function_changes, opts)
    end
  end

  @doc """
  Finds coverage gaps and generates tests to fill them.

  Runs coverage analysis, identifies uncovered functions,
  and generates test skeletons for each.

  ## Parameters

  - `opts` - Generation options

  ## Options

  - `:coverage_threshold` - Minimum coverage to consider covered (default: 0.8)
  - `:apps` - List of apps to analyze (default: all)

  ## Returns

  - `{:ok, %{gaps: [...], tests: [...], coverage_before: float, coverage_after: float}}`
  - `{:error, reason}`

  ## Example

      {:ok, result} = TestGenerator.find_coverage_gaps(coverage_threshold: 0.9)
      IO.puts("Found \#{length(result.gaps)} coverage gaps")
  """
  @spec find_coverage_gaps(keyword()) :: {:ok, map()} | {:error, term()}
  def find_coverage_gaps(opts \\ []) do
    threshold = Keyword.get(opts, :coverage_threshold, 0.8)

    with {:ok, coverage_data} <- run_coverage_analysis(),
         gaps <- identify_gaps(coverage_data, threshold),
         {:ok, tests} <- generate_tests_for_gaps(gaps, opts) do
      {:ok,
       %{
         gaps: gaps,
         tests: tests,
         coverage_before: coverage_data.overall_coverage,
         gap_count: length(gaps)
       }}
    end
  end

  @doc """
  Generates property tests for pure functions in a module.

  Identifies functions with no side effects and generates
  StreamData-based property tests.

  ## Parameters

  - `module_path` - Path to the module file
  - `opts` - Generation options

  ## Returns

  - `{:ok, test_code}` on success
  - `{:error, reason}` on failure
  """
  @spec generate_property_tests(String.t(), generate_opts()) ::
          {:ok, String.t()} | {:error, term()}
  def generate_property_tests(module_path, opts \\ []) do
    with {:ok, pure_functions} <- AstAnalyzer.detect_pure_functions(module_path),
         {:ok, analysis} <- AstAnalyzer.analyze_file(module_path) do
      test_code =
        pure_functions
        |> Enum.map(fn func ->
          spec = Map.get(analysis.specs, {func.name, func.arity})
          TestTemplates.property_test_template(analysis.module, func.name, func.arity, spec)
        end)
        |> Enum.join("\n\n")

      handle_output(test_code, module_path, Keyword.put(opts, :suffix, "_property"))
    end
  end

  @doc """
  Suggests tests for a module without generating them.

  Returns a structured analysis of what tests should be written.

  ## Parameters

  - `module_path` - Path to the module file

  ## Returns

  Map containing:
  - `:unit_tests` - Suggested unit tests
  - `:property_tests` - Suggested property tests for pure functions
  - `:edge_cases` - Suggested edge cases based on types
  - `:integration_tests` - Suggested integration tests based on dependencies
  """
  @spec suggest_tests(String.t()) :: {:ok, map()} | {:error, term()}
  def suggest_tests(module_path) do
    with {:ok, analysis} <- AstAnalyzer.analyze_file(module_path) do
      suggestions = %{
        module: analysis.module,
        file: module_path,
        unit_tests:
          Enum.map(analysis.public_functions, fn func ->
            %{
              function: "#{func.name}/#{func.arity}",
              priority: calculate_priority(func),
              spec_available: func.spec != nil,
              test_cases:
                if(func.spec, do: AstAnalyzer.infer_test_cases_from_spec(func.spec), else: []),
              suggested_assertions: suggest_assertions(func)
            }
          end),
        property_tests:
          analysis.public_functions
          |> Enum.filter(& &1.pure)
          |> Enum.map(fn func ->
            %{
              function: "#{func.name}/#{func.arity}",
              reason: "Pure function - no side effects detected",
              properties: suggest_properties(func)
            }
          end),
        edge_cases: suggest_edge_cases(analysis),
        integration_tests: suggest_integration_tests(analysis),
        coverage_estimate: estimate_coverage(analysis),
        dependencies: analysis.imports ++ analysis.uses
      }

      {:ok, suggestions}
    end
  end

  @doc """
  Generates a test file for functions that don't have corresponding tests.

  Scans existing test files to determine which functions are already tested.

  ## Parameters

  - `module_path` - Path to the source module
  - `test_path` - Path to existing test file (or nil)
  - `opts` - Generation options

  ## Returns

  - `{:ok, new_tests}` - Tests for untested functions only
  - `{:ok, :all_covered}` - All functions have tests
  - `{:error, reason}` - On failure
  """
  @spec generate_missing_tests(String.t(), String.t() | nil, generate_opts()) ::
          {:ok, String.t() | :all_covered} | {:error, term()}
  def generate_missing_tests(module_path, test_path, opts \\ []) do
    with {:ok, analysis} <- AstAnalyzer.analyze_file(module_path),
         {:ok, tested_functions} <- get_tested_functions(test_path) do
      untested =
        Enum.reject(analysis.public_functions, fn func ->
          MapSet.member?(tested_functions, {func.name, func.arity})
        end)

      case untested do
        [] ->
          {:ok, :all_covered}

        functions ->
          test_code =
            generate_tests_for_functions(analysis.module, functions, analysis.specs, opts)

          handle_output(test_code, module_path, Keyword.put(opts, :suffix, "_missing"))
      end
    end
  end

  # Private Functions

  defp generate_tests_from_analysis(analysis, opts) do
    async = Keyword.get(opts, :async, true)
    property_tests = Keyword.get(opts, :property_tests, false)
    edge_cases = Keyword.get(opts, :edge_cases, true)

    # Group functions by similarity for describe blocks
    function_groups = group_functions(analysis.public_functions)

    unit_tests =
      Enum.map(function_groups, fn {_group, functions} ->
        Enum.map(functions, fn func ->
          TestTemplates.unit_test_template(
            analysis.module,
            func.name,
            func.arity,
            func.spec,
            async: async,
            edge_cases: edge_cases
          )
        end)
      end)
      |> List.flatten()
      |> Enum.join("\n")

    property_test_code =
      if property_tests do
        analysis.public_functions
        |> Enum.filter(& &1.pure)
        |> Enum.map(fn func ->
          TestTemplates.property_test_template(
            analysis.module,
            func.name,
            func.arity,
            func.spec
          )
        end)
        |> Enum.join("\n")
      else
        ""
      end

    doctest =
      if has_doctests?(analysis) do
        TestTemplates.doctest_template(analysis.module)
      else
        ""
      end

    full_code = """
    #{unit_tests}

    #{property_test_code}

    #{doctest}
    """

    {:ok, String.trim(full_code)}
  end

  defp generate_tests_for_functions(module, functions, specs, opts) do
    functions
    |> Enum.map(fn func ->
      spec = Map.get(specs, {func.name, func.arity})

      TestTemplates.unit_test_template(
        module,
        func.name,
        func.arity,
        spec,
        opts
      )
    end)
    |> Enum.join("\n\n")
  end

  defp handle_output(test_code, source_path, opts) do
    output_mode = Keyword.get(opts, :output, :string)
    suffix = Keyword.get(opts, :suffix, "")

    case output_mode do
      :string ->
        {:ok, test_code}

      :stdout ->
        IO.puts(test_code)
        {:ok, test_code}

      :file ->
        output_path = Keyword.get(opts, :output_path) || derive_test_path(source_path, suffix)
        overwrite = Keyword.get(opts, :overwrite, false)

        if File.exists?(output_path) and not overwrite do
          {:error, {:file_exists, output_path}}
        else
          File.mkdir_p!(Path.dirname(output_path))
          File.write!(output_path, test_code)
          Logger.info("Generated test file: #{output_path}")
          {:ok, test_code}
        end
    end
  end

  defp derive_test_path(source_path, suffix) do
    source_path
    |> String.replace(~r/^lib\//, "test/")
    |> String.replace(~r/\.ex$/, "#{suffix}_test.exs")
  end

  defp get_changed_files(commit_sha) do
    case System.cmd("git", ["diff-tree", "--no-commit-id", "--name-only", "-r", commit_sha]) do
      {output, 0} ->
        files =
          output
          |> String.split("\n", trim: true)

        {:ok, files}

      {error, _} ->
        {:error, {:git_error, error}}
    end
  end

  defp filter_elixir_source_files(files) do
    elixir_files =
      files
      |> Enum.filter(fn file ->
        String.ends_with?(file, ".ex") and
          not String.contains?(file, "/test/") and
          not String.ends_with?(file, "_test.exs")
      end)

    {:ok, elixir_files}
  end

  defp analyze_function_changes(files, commit_sha) do
    changes =
      Enum.flat_map(files, fn file ->
        case get_function_diff(file, commit_sha) do
          {:ok, diff_functions} -> [{file, diff_functions}]
          _ -> []
        end
      end)

    {:ok, changes}
  end

  defp get_function_diff(file, commit_sha) do
    case System.cmd("git", ["diff", "#{commit_sha}~1", commit_sha, "--", file]) do
      {output, 0} ->
        functions = parse_diff_for_functions(output)
        {:ok, functions}

      _ ->
        {:error, :diff_failed}
    end
  end

  defp parse_diff_for_functions(diff_output) do
    # Parse git diff output to find new/modified function definitions
    diff_output
    |> String.split("\n")
    |> Enum.filter(fn line ->
      String.starts_with?(line, "+") and
        (String.contains?(line, "def ") or String.contains?(line, "defp "))
    end)
    |> Enum.map(fn line ->
      # Extract function name from def/defp line
      case Regex.run(~r/def[p]?\s+(\w+)/, line) do
        [_, name] -> String.to_existing_atom(name)
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  defp generate_tests_for_changes(changes, opts) do
    tests =
      Enum.flat_map(changes, fn {file, functions} ->
        case AstAnalyzer.analyze_file(file) do
          {:ok, analysis} ->
            relevant_functions =
              Enum.filter(analysis.public_functions, fn func ->
                func.name in functions
              end)

            if relevant_functions != [] do
              test_code =
                generate_tests_for_functions(
                  analysis.module,
                  relevant_functions,
                  analysis.specs,
                  opts
                )

              [{file, test_code}]
            else
              []
            end

          _ ->
            []
        end
      end)

    {:ok,
     %{
       files: tests,
       summary: %{
         files_analyzed: length(changes),
         tests_generated: length(tests)
       }
     }}
  end

  defp run_coverage_analysis do
    # Run mix test with coverage and parse output
    case System.cmd("mix", ["test", "--cover", "--export-coverage", "default"],
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        coverage = parse_coverage_output(output)
        {:ok, coverage}

      {output, _} ->
        # Still try to parse - tests might have failed but coverage was collected
        coverage = parse_coverage_output(output)

        if coverage.modules != [] do
          {:ok, coverage}
        else
          {:error, {:coverage_failed, output}}
        end
    end
  end

  defp parse_coverage_output(output) do
    # Parse coverage summary from mix output
    lines = String.split(output, "\n")

    modules =
      lines
      |> Enum.filter(&String.contains?(&1, "%"))
      |> Enum.map(fn line ->
        case Regex.run(~r/(\S+)\s+(\d+\.?\d*)%/, line) do
          [_, module, coverage] ->
            %{module: module, coverage: String.to_float(coverage) / 100}

          _ ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    overall =
      case Regex.run(~r/Total:\s+(\d+\.?\d*)%/, output) do
        [_, coverage] -> String.to_float(coverage) / 100
        _ -> 0.0
      end

    %{
      modules: modules,
      overall_coverage: overall
    }
  end

  defp identify_gaps(coverage_data, threshold) do
    coverage_data.modules
    |> Enum.filter(fn %{coverage: cov} -> cov < threshold end)
    |> Enum.map(fn %{module: module, coverage: coverage} ->
      %{
        module: module,
        coverage: coverage,
        gap: threshold - coverage
      }
    end)
    |> Enum.sort_by(& &1.gap, :desc)
  end

  defp generate_tests_for_gaps(gaps, opts) do
    tests =
      Enum.flat_map(gaps, fn gap ->
        # Try to find source file for module
        case find_source_file(gap.module) do
          {:ok, source_path} ->
            case generate_for_module(source_path, Keyword.put(opts, :output, :string)) do
              {:ok, test_code} -> [{gap.module, test_code}]
              _ -> []
            end

          _ ->
            []
        end
      end)

    {:ok, tests}
  end

  defp find_source_file(module_name) do
    # Convert module name to potential file path
    file_path =
      module_name
      |> String.replace(".", "/")
      |> Macro.underscore()

    possible_paths = [
      "lib/#{file_path}.ex",
      "apps/*/lib/#{file_path}.ex"
    ]

    # Pattern matching across umbrella apps requires wildcard for dynamic resolution
    # credo:disable-for-lines:4 Prismatic.Credo.Check.PathWildcardInLib
    found =
      possible_paths
      |> Enum.flat_map(&Path.wildcard/1)
      |> List.first()

    if found do
      {:ok, found}
    else
      {:error, :not_found}
    end
  end

  defp get_tested_functions(nil), do: {:ok, MapSet.new()}

  defp get_tested_functions(test_path) do
    if File.exists?(test_path) do
      case AstAnalyzer.analyze_file(test_path) do
        {:ok, analysis} ->
          # Extract function names being tested from test descriptions
          tested =
            analysis.public_functions
            |> Enum.flat_map(fn func ->
              # Parse test name to extract tested function
              case Regex.run(~r/test\s+"([^"]+)"/, Atom.to_string(func.name)) do
                [_, test_name] -> parse_tested_function(test_name)
                _ -> []
              end
            end)
            |> MapSet.new()

          {:ok, tested}

        error ->
          error
      end
    else
      {:ok, MapSet.new()}
    end
  end

  defp parse_tested_function(test_name) do
    # Try to extract function/arity from test name
    case Regex.run(~r/(\w+)\/(\d+)/, test_name) do
      [_, name, arity] -> [{String.to_existing_atom(name), String.to_integer(arity)}]
      _ -> []
    end
  end

  defp group_functions(functions) do
    # Group by name prefix for organize describe blocks
    Enum.group_by(functions, fn func ->
      name_string = Atom.to_string(func.name)

      cond do
        String.starts_with?(name_string, "get_") -> :getters
        String.starts_with?(name_string, "set_") -> :setters
        String.starts_with?(name_string, "update_") -> :updates
        String.starts_with?(name_string, "delete_") -> :deletes
        String.starts_with?(name_string, "create_") -> :creates
        String.starts_with?(name_string, "validate_") -> :validations
        String.starts_with?(name_string, "parse_") -> :parsing
        String.starts_with?(name_string, "encode_") -> :encoding
        String.starts_with?(name_string, "decode_") -> :decoding
        String.starts_with?(name_string, "transform_") -> :transforms
        String.starts_with?(name_string, "calculate_") -> :calculations
        true -> :other
      end
    end)
  end

  defp has_doctests?(analysis) do
    Enum.any?(analysis.public_functions, fn func ->
      func.doc != nil and String.contains?(func.doc || "", "iex>")
    end)
  end

  defp calculate_priority(func) do
    base_priority = 50

    priority_adjustments = [
      # Functions with specs are easier to test well
      {func.spec != nil, 20},
      # Functions with guards have clear constraints
      {func.guards != [], 10},
      # Pure functions are safer to test
      {func.pure, 15},
      # Documented functions are important
      {func.doc != nil, 10},
      # Higher arity = more complex = higher priority
      {func.arity > 2, 5}
    ]

    Enum.reduce(priority_adjustments, base_priority, fn {condition, adjustment}, acc ->
      if condition, do: acc + adjustment, else: acc
    end)
  end

  defp suggest_assertions(func) do
    base_assertions = ["assert result"]

    type_assertions =
      case func.spec do
        %{return: %{type: :integer}} ->
          ["assert is_integer(result)"]

        %{return: %{type: :binary}} ->
          ["assert is_binary(result)"]

        %{return: %{type: :boolean}} ->
          ["assert is_boolean(result)"]

        %{return: %{type: :tuple, params: [%{type: :literal, params: [:ok]} | _]}} ->
          ["assert {:ok, _} = result"]

        %{return: %{type: :tuple, params: [%{type: :literal, params: [:error]} | _]}} ->
          ["assert {:error, _} = result"]

        _ ->
          []
      end

    guard_assertions =
      Enum.map(func.guards, fn guard ->
        "# Consider testing #{guard.guard} constraint"
      end)

    base_assertions ++ type_assertions ++ guard_assertions
  end

  defp suggest_properties(func) do
    base_properties = ["does not raise for valid input"]

    name_based =
      case Atom.to_string(func.name) do
        "reverse" <> _ -> ["reverse of reverse equals original"]
        "encode" <> _ -> ["can decode what was encoded"]
        "parse" <> _ -> ["can serialize what was parsed"]
        "sort" <> _ -> ["result is sorted", "length preserved"]
        "filter" <> _ -> ["result is subset of input"]
        "map" <> _ -> ["length preserved"]
        _ -> []
      end

    base_properties ++ name_based
  end

  defp suggest_edge_cases(analysis) do
    Enum.flat_map(analysis.public_functions, fn func ->
      case func.spec do
        %{params: params} ->
          Enum.flat_map(params, fn param ->
            case param.type do
              :binary ->
                [
                  "#{func.name}/#{func.arity}: empty string",
                  "#{func.name}/#{func.arity}: unicode string"
                ]

              :list ->
                [
                  "#{func.name}/#{func.arity}: empty list",
                  "#{func.name}/#{func.arity}: large list"
                ]

              :map ->
                [
                  "#{func.name}/#{func.arity}: empty map",
                  "#{func.name}/#{func.arity}: nested map"
                ]

              :integer ->
                ["#{func.name}/#{func.arity}: zero", "#{func.name}/#{func.arity}: negative"]

              _ ->
                []
            end
          end)

        _ ->
          []
      end
    end)
  end

  defp suggest_integration_tests(analysis) do
    deps = analysis.imports ++ analysis.uses

    if deps != [] do
      [
        %{
          name: "integration with dependencies",
          dependencies: deps,
          suggestion: "Test interaction between #{inspect(analysis.module)} and its dependencies"
        }
      ]
    else
      []
    end
  end

  defp estimate_coverage(analysis) do
    total_functions = length(analysis.public_functions)

    if total_functions > 0 do
      testable =
        Enum.count(analysis.public_functions, fn func -> func.spec != nil or func.pure end)

      testable / total_functions * 100
    else
      100.0
    end
  end
end
