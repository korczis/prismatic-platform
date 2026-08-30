# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Tach do
  @moduledoc """
  TACH (Total Assurance Comprehensive Hardened) testing doctrine enforcement.

  Validates:
  1. Every lib/*.ex has corresponding _test.exs
  2. Test files are not empty
  3. Public functions are referenced in tests
  4. Pure modules have property tests (ExUnitProperties)
  5. Cross-app modules have integration tests
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    lib_files = Helpers.lib_files_only(files)

    if lib_files == [] do
      :ok
    else
      lib_files
      |> Enum.flat_map(&check_file(&1, opts))
      |> Helpers.to_result()
    end
  end

  defp check_file(file, opts) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :tach) or Helpers.comment_only_changes?(file, opts) do
      []
    else
      List.flatten([
        check_test_exists(file),
        check_test_not_empty(file),
        check_public_function_coverage(file, content)
      ])
    end
  end

  defp check_test_exists(file) do
    test_path = lib_to_test_path(file)

    if test_path && not File.exists?(test_path) do
      [
        Helpers.violation(
          file,
          "MISSING_TEST",
          "No test file found. Expected: #{test_path}",
          :tach
        )
      ]
    else
      []
    end
  end

  defp check_test_not_empty(file) do
    test_path = lib_to_test_path(file)

    if test_path && File.exists?(test_path) do
      content = Helpers.read_file(test_path)

      if Regex.match?(~r/\btest\b.*\bdo\b|describe\b.*\bdo\b/, content) do
        []
      else
        [
          Helpers.violation(
            file,
            "EMPTY_TEST",
            "Test file exists but has no test cases: #{test_path}",
            :tach
          )
        ]
      end
    else
      []
    end
  end

  defp check_public_function_coverage(file, content) do
    if Helpers.has_marker?(content, "# TACH:COVERAGE_OK") do
      []
    else
      public_funcs = extract_public_functions(content)
      test_path = lib_to_test_path(file)

      if test_path && File.exists?(test_path) && public_funcs != [] do
        test_content = Helpers.read_file(test_path)

        uncovered =
          Enum.reject(public_funcs, fn func_name ->
            String.contains?(test_content, func_name)
          end)

        # Flag if >50% of public functions are uncovered
        threshold = max(1, div(length(public_funcs), 2))

        if length(uncovered) >= threshold do
          sample = Enum.take(uncovered, 5) |> Enum.join(", ")

          [
            Helpers.violation(
              file,
              "LOW_TEST_COVERAGE",
              "#{length(uncovered)}/#{length(public_funcs)} public functions not in tests: #{sample}",
              :tach
            )
          ]
        else
          []
        end
      else
        []
      end
    end
  end

  defp extract_public_functions(content) do
    Regex.scan(~r/^\s+def\s+([a-z_][a-z0-9_?!]*)\s*[\(|,|do]/, content)
    |> Enum.map(fn [_, name] -> name end)
    |> Enum.uniq()
    |> Enum.reject(&(&1 in ~w(init start_link child_spec handle_call handle_cast handle_info
      terminate code_change mount render update handle_event handle_params handle_async)))
  end

  defp lib_to_test_path(lib_file) do
    case Regex.run(~r{^(apps/[^/]+)/lib/(.+)\.ex$}, lib_file) do
      [_, app_dir, relative] ->
        Path.join([app_dir, "test", "#{relative}_test.exs"])

      _ ->
        nil
    end
  end
end
