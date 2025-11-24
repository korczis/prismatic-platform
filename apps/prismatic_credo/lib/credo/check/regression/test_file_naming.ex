defmodule Credo.Check.Regression.TestFileNaming do
  @moduledoc """
  Ensures test files follow _test.exs naming convention.

  ## Rationale

  Test files must end with _test.exs to be discovered by ExUnit.
  Files in test/ directory without proper naming won't be executed.

  ## Historical Context

  - 2025-11-XX: Fixed test module naming conventions (commit ae669da66)

  ## Example

      # Bad
      test/my_module_tests.exs  # ❌ Won't be discovered
      test/my_module_spec.exs   # ❌ Won't be discovered

      # Good
      test/my_module_test.exs  # ✅ Proper naming
  """

  @explanation [check: @moduledoc]

  use Credo.Check, category: :consistency, base_priority: :high

  alias Credo.SourceFile

  @doc false
  @impl true
  def run(%SourceFile{filename: filename} = source_file, params) do
    issue_meta = IssueMeta.for(source_file, params)

    if is_test_directory?(filename) and not proper_test_naming?(filename) do
      [issue_for(issue_meta, filename)]
    else
      []
    end
  end

  defp is_test_directory?(filename) do
    (String.contains?(filename, "/test/") or String.starts_with?(filename, "test/")) and
      String.ends_with?(filename, ".exs") and
      not String.contains?(filename, "/test/support/") and
      not String.starts_with?(filename, "test/support/")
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
