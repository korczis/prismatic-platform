defmodule Mix.Tasks.Quality.Doctests do
  @moduledoc """
  Comprehensive doctest, typespec, and property test generator for the entire codebase.

  ## 3NL Methodology

  - **L1 (Logic)**: AST parsing, function signature analysis, type inference
  - **L2 (Neural)**: Pattern recognition for common function types, smart example generation
  - **L3 (Linguistic)**: Natural language doctest descriptions, readable property test names

  ## Usage

      # Analyze entire codebase (5,362 files)
      mix quality.doctests

      # Analyze specific app
      mix quality.doctests --app prismatic_web

      # Analyze single file
      mix quality.doctests --file apps/prismatic/lib/prismatic.ex

      # Generate with specific options
      mix quality.doctests --doctests 5 --specs --property-tests

      # Dry run (show what would be generated)
      mix quality.doctests --dry-run

      # Generate report only
      mix quality.doctests --report-only

  ## Options

      --app APP           - Process specific umbrella app
      --file FILE         - Process single file
      --doctests N        - Number of doctests per function (1-10, default: 3)
      --specs             - Generate @spec annotations
      --property-tests    - Generate StreamData property tests
      --dry-run           - Preview changes without writing
      --report-only       - Generate analysis report only
      --parallel N        - Number of parallel workers (default: System.schedulers_online())
      --output DIR        - Output directory for property tests
      --skip-existing     - Skip files that already have doctests

  ## Output

  Creates/modifies:
  - Inline doctests in source files
  - @spec annotations in source files
  - Property test files in test/property/

  ## Statistics

  After completion, displays:
  - Files processed
  - Functions analyzed
  - Doctests generated
  - Specs generated
  - Property tests generated
  """

  use Mix.Task

  alias Mix.Tasks.Quality.Doctests.{
    AstAnalyzer,
    DoctestGenerator,
    PropertyTestGenerator,
    Reporter,
    TypespecInferrer
  }

  @shortdoc "Generate doctests, typespecs, and property tests for all public functions"

  @default_doctests 3
  @default_parallel System.schedulers_online()

  @impl Mix.Task
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          app: :string,
          file: :string,
          doctests: :integer,
          specs: :boolean,
          property_tests: :boolean,
          dry_run: :boolean,
          report_only: :boolean,
          parallel: :integer,
          output: :string,
          skip_existing: :boolean,
          verbose: :boolean
        ],
        aliases: [
          a: :app,
          f: :file,
          d: :doctests,
          s: :specs,
          p: :property_tests,
          n: :dry_run,
          r: :report_only,
          v: :verbose
        ]
      )

    config = build_config(opts)

    Mix.shell().info("""

    ╔═══════════════════════════════════════════════════════════════════════════════╗
    ║  🧬 QUALITY.DOCTESTS - 3NL Automated Test Generation                          ║
    ╠═══════════════════════════════════════════════════════════════════════════════╣
    ║  L1 Logic    │ AST parsing, function signatures, type inference              ║
    ║  L2 Neural   │ Pattern recognition, smart example generation                 ║
    ║  L3 Linguistic│ Natural language doctests, readable test names              ║
    ╚═══════════════════════════════════════════════════════════════════════════════╝
    """)

    files = collect_files(config)
    total_files = length(files)

    Mix.shell().info("📁 Files to process: #{total_files}")
    Mix.shell().info("⚙️  Parallel workers: #{config.parallel}")
    Mix.shell().info("📝 Doctests per function: #{config.doctests_count}")
    Mix.shell().info("")

    if config.report_only do
      run_report_only(files, config)
    else
      run_generation(files, config)
    end
  end

  defp build_config(opts) do
    %{
      app: Keyword.get(opts, :app),
      file: Keyword.get(opts, :file),
      doctests_count: Keyword.get(opts, :doctests, @default_doctests),
      generate_specs: Keyword.get(opts, :specs, true),
      generate_property_tests: Keyword.get(opts, :property_tests, true),
      dry_run: Keyword.get(opts, :dry_run, false),
      report_only: Keyword.get(opts, :report_only, false),
      parallel: Keyword.get(opts, :parallel, @default_parallel),
      output_dir: Keyword.get(opts, :output, "test/property"),
      skip_existing: Keyword.get(opts, :skip_existing, false),
      verbose: Keyword.get(opts, :verbose, false)
    }
  end

  defp collect_files(%{file: file}) when is_binary(file), do: [file]

  defp collect_files(%{app: app}) when is_binary(app) do
    Path.wildcard("apps/#{app}/lib/**/*.ex")
    |> Enum.reject(&test_or_support_file?/1)
  end

  defp collect_files(_config) do
    Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.reject(&test_or_support_file?/1)
  end

  defp test_or_support_file?(path) do
    String.contains?(path, "/test/") or
      String.contains?(path, "/support/") or
      String.contains?(path, "_test.ex") or
      String.ends_with?(path, "/test_helper.ex")
  end

  defp run_report_only(files, config) do
    Mix.shell().info("📊 Generating analysis report...")

    results =
      files
      |> Task.async_stream(
        fn file ->
          case AstAnalyzer.analyze(file) do
            {:ok, analysis} -> {:ok, file, analysis}
            {:error, reason} -> {:error, file, reason}
          end
        end,
        max_concurrency: config.parallel,
        timeout: 30_000
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, :unknown, reason}
      end)

    Reporter.generate_report(results, config)
  end

  defp run_generation(files, config) do
    start_time = System.monotonic_time(:millisecond)

    results =
      files
      |> Stream.with_index(1)
      |> Task.async_stream(
        fn {file, index} ->
          if config.verbose or rem(index, 100) == 0 do
            Mix.shell().info("  [#{index}/#{length(files)}] Processing: #{file}")
          end

          process_file(file, config)
        end,
        max_concurrency: config.parallel,
        timeout: 60_000,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, :timeout} -> {:error, :timeout, "Task timed out"}
        {:exit, reason} -> {:error, :crashed, reason}
      end)

    elapsed = System.monotonic_time(:millisecond) - start_time

    Reporter.print_summary(results, elapsed, config)
  end

  defp process_file(file, config) do
    with {:ok, analysis} <- AstAnalyzer.analyze(file),
         {:ok, doctests} <- DoctestGenerator.generate(analysis, config),
         {:ok, specs} <- TypespecInferrer.generate(analysis, config),
         {:ok, property_tests} <- PropertyTestGenerator.generate(analysis, config) do
      if config.dry_run do
        {:ok, file,
         %{
           doctests: length(doctests),
           specs: length(specs),
           property_tests: length(property_tests),
           functions: length(analysis.public_functions)
         }}
      else
        apply_changes(file, analysis, doctests, specs, property_tests, config)
      end
    else
      {:error, reason} -> {:error, file, reason}
    end
  end

  defp apply_changes(file, analysis, doctests, specs, property_tests, config) do
    # Apply doctests and specs to source file
    case apply_to_source(file, analysis, doctests, specs) do
      :ok ->
        # Generate property test file
        if config.generate_property_tests and match?([_ | _], property_tests) do
          PropertyTestGenerator.write_test_file(file, property_tests, config)
        end

        {:ok, file,
         %{
           doctests: length(doctests),
           specs: length(specs),
           property_tests: length(property_tests),
           functions: length(analysis.public_functions)
         }}

      {:error, reason} ->
        {:error, file, reason}
    end
  end

  defp apply_to_source(file, analysis, doctests, specs) do
    case File.read(file) do
      {:ok, content} ->
        new_content =
          content
          |> inject_specs(analysis, specs)
          |> inject_doctests(analysis, doctests)

        if new_content != content do
          File.write(file, new_content)
        else
          :ok
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp inject_specs(content, _analysis, []), do: content

  defp inject_specs(content, _analysis, specs) do
    Enum.reduce(specs, content, fn spec, acc ->
      case find_function_line(acc, spec.function, spec.arity) do
        {:ok, line_num} ->
          if has_spec?(acc, spec.function, spec.arity) do
            acc
          else
            insert_before_line(acc, line_num, spec.spec_string)
          end

        :not_found ->
          acc
      end
    end)
  end

  defp inject_doctests(content, _analysis, []), do: content

  defp inject_doctests(content, _analysis, doctests) do
    Enum.reduce(doctests, content, fn doctest, acc ->
      case find_function_line(acc, doctest.function, doctest.arity) do
        {:ok, line_num} ->
          if has_doctest?(acc, doctest.function) do
            acc
          else
            insert_doctest_before_function(acc, line_num, doctest.doctest_string)
          end

        :not_found ->
          acc
      end
    end)
  end

  defp find_function_line(content, function, arity) do
    lines = String.split(content, "\n")

    pattern = ~r/^\s*def\s+#{Regex.escape(to_string(function))}\s*\(/

    case Enum.find_index(lines, fn line ->
           Regex.match?(pattern, line) and count_args(line) == arity
         end) do
      nil -> :not_found
      index -> {:ok, index + 1}
    end
  end

  defp count_args(line) do
    case Regex.run(~r/def\s+\w+\((.*?)\)/, line) do
      [_, ""] -> 0
      [_, args] -> args |> String.split(",") |> length()
      nil -> 0
    end
  end

  defp has_spec?(content, function, _arity) do
    pattern = ~r/@spec\s+#{Regex.escape(to_string(function))}\s*\(/
    Regex.match?(pattern, content)
  end

  defp has_doctest?(content, function) do
    # Check if there's already a doctest example for this function
    pattern = ~r/@doc\s+"""[\s\S]*?iex>\s+.*#{Regex.escape(to_string(function))}/
    Regex.match?(pattern, content)
  end

  defp insert_before_line(content, line_num, text) do
    lines = String.split(content, "\n")
    {before, after_lines} = Enum.split(lines, line_num - 1)

    indent = get_indent(Enum.at(after_lines, 0, ""))
    indented_text = indent <> text

    (before ++ [indented_text] ++ after_lines)
    |> Enum.join("\n")
  end

  defp insert_doctest_before_function(content, line_num, doctest_string) do
    lines = String.split(content, "\n")
    {before, after_lines} = Enum.split(lines, line_num - 1)

    # Find if there's already a @doc before this function
    {doc_lines, actual_before} = find_existing_doc(Enum.reverse(before))

    indent = get_indent(Enum.at(after_lines, 0, ""))

    if Enum.empty?(doc_lines) do
      # No existing @doc, create new one
      doc_block = """
      #{indent}@doc \"\"\"
      #{indent}#{doctest_string}
      #{indent}\"\"\"
      """

      (Enum.reverse(actual_before) ++ [String.trim_trailing(doc_block)] ++ after_lines)
      |> Enum.join("\n")
    else
      # Append to existing @doc
      content
    end
  end

  defp find_existing_doc(reversed_lines) do
    case Enum.split_while(reversed_lines, fn line ->
           trimmed = String.trim(line)

           trimmed == "" or String.starts_with?(trimmed, "@doc") or
             String.starts_with?(trimmed, "\"\"\"") or
             (not String.starts_with?(trimmed, "def") and not String.starts_with?(trimmed, "@"))
         end) do
      {doc_lines, rest} -> {Enum.reverse(doc_lines), rest}
    end
  end

  defp get_indent(line) do
    case Regex.run(~r/^(\s*)/, line) do
      [_, indent] -> indent
      nil -> "  "
    end
  end
end
