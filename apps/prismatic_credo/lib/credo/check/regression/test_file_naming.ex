defmodule Credo.Check.Regression.TestFileNaming do
  @moduledoc """
  Ensures test files follow _test.exs naming convention.

  ## Rationale

  Test files must end with _test.exs to be discovered by ExUnit.
  Files in test/ directory without proper naming won't be executed.

  ## Excluded Files

  The following file patterns are legitimately NOT test files and are excluded:
  - `test_helper.exs` - ExUnit configuration (standard Elixir convention)
  - `*_helper.exs` - Test helpers and utilities
  - `*_bench.exs`, `*_benchmark.exs`, `*_benchmarks.exs` - Benchmark files
  - `*_doctest.exs` - Doctest verification files
  - `*_test_suite.exs` - Test suite orchestration files
  - `demo.exs` - Demonstration files
  - `*_fixed.exs` - Fixed/patched versions of files
  - `*_async.exs` - Async transformation files
  - `*_simple.exs` - Simplified test versions
  - `*_syntax.exs` - Syntax verification files
  - `*_verification.exs` - Verification utilities
  - Files in `test/support/` directory

  ## Historical Context

  - 2025-11-XX: Fixed test module naming conventions (commit ae669da66)
  - 2025-11-27: Added exclusions for legitimate helper files, benchmarks, doctests

  ## Example

      # Bad
      test/my_module_tests.exs  # ❌ Won't be discovered (wrong suffix)
      test/my_module_spec.exs   # ❌ Won't be discovered (wrong suffix)

      # Good
      test/my_module_test.exs   # ✅ Proper test file naming

      # Excluded (legitimate non-test files)
      test/test_helper.exs      # ✅ ExUnit configuration
      test/my_module_bench.exs  # ✅ Benchmark file
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :consistency, base_priority: :high

  alias Credo.SourceFile

  # Patterns for files that are legitimately NOT test files
  @excluded_patterns [
    # ExUnit configuration and helpers
    ~r/test_helper\.exs$/,
    ~r/_helper\.exs$/,
    ~r/_helper_blackboard\.exs$/,
    # Benchmark files
    ~r/_bench\.exs$/,
    ~r/_benchmark\.exs$/,
    ~r/_benchmarks\.exs$/,
    # Doctest files
    ~r/_doctest\.exs$/,
    # Test suite orchestration
    ~r/_test_suite\.exs$/,
    # Demo/example files
    ~r/demo\.exs$/,
    # Fixed/patched versions
    ~r/_fixed\.exs$/,
    # Async transformation files
    ~r/_async\.exs$/,
    # Simplified versions
    ~r/_simple\.exs$/,
    # Syntax verification
    ~r/_syntax\.exs$/,
    ~r/test_syntax\.exs$/,
    # Verification utilities
    ~r/_verification\.exs$/,
    # Smoke tests with numbered suffixes (not ExUnit tests)
    ~r/smoke_test_\d+\.exs$/
  ]

  @doc false
  @impl true
  def run(%SourceFile{filename: filename} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    if should_check?(filename) and not proper_test_naming?(filename) do
      [issue_for(issue_meta, filename)]
    else
      []
    end
  end

  defp should_check?(filename) do
    is_test_directory?(filename) and not is_excluded?(filename)
  end

  defp is_test_directory?(filename) do
    (String.contains?(filename, "/test/") or String.starts_with?(filename, "test/")) and
      String.ends_with?(filename, ".exs") and
      not String.contains?(filename, "/test/support/") and
      not String.starts_with?(filename, "test/support/")
  end

  defp is_excluded?(filename) do
    basename = Path.basename(filename)
    Enum.any?(@excluded_patterns, fn pattern -> Regex.match?(pattern, basename) end)
  end

  defp proper_test_naming?(filename) do
    String.ends_with?(filename, "_test.exs")
  end

  defp issue_for(issue_meta, filename) do
    basename = Path.basename(filename)

    format_issue(
      issue_meta,
      message: "Test file '#{basename}' should end with '_test.exs' to be discovered by ExUnit",
      trigger: basename,
      line_no: 1
    )
  end
end
