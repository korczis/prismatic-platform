defmodule CredoTestHelper do
  @moduledoc """
  Test helper for running Credo checks against code snippets.

  Provides `run_check/2` which creates a Credo SourceFile from a code string
  and runs the given check against it, returning any issues found.
  """

  @doc """
  Runs a Credo check against a code string and returns the issues found.

  ## Parameters

    - `check_module` - The Credo check module to run
    - `code` - Source code string to analyze
    - `params` - Optional parameters for the check (default: [])

  ## Returns

  A list of `%Credo.Issue{}` structs found by the check.
  """
  @spec run_check(module(), String.t(), keyword()) :: [Credo.Issue.t()]
  def run_check(check_module, code, params \\ []) do
    code
    |> to_source_file()
    |> check_module.run(params)
    |> case do
      issues when is_list(issues) -> issues
      _ -> []
    end
  end

  @doc """
  Converts a code string into a Credo SourceFile struct.
  """
  @spec to_source_file(String.t(), String.t()) :: Credo.SourceFile.t()
  def to_source_file(code, filename \\ "test_module.ex") do
    %Credo.SourceFile{} = Credo.SourceFile.parse(code, filename)
  end

  @doc """
  Creates a Credo SourceFile from code with a specific file path.
  """
  @spec create_source_with_path(String.t(), String.t()) :: Credo.SourceFile.t()
  def create_source_with_path(code, path) do
    to_source_file(code, path)
  end

  @doc """
  Asserts that running the given check on code produces no issues.
  """
  @spec refute_issue(module(), String.t(), keyword()) :: :ok
  def refute_issue(check_module, code, params \\ []) do
    issues = run_check(check_module, code, params)

    if issues != [] do
      raise ExUnit.AssertionError,
        message: "Expected no issues, but got #{length(issues)}: #{inspect(issues)}"
    end

    :ok
  end

  @doc """
  Asserts that running the given check on code produces an issue at the specified line.
  """
  @spec assert_issue_at_line(module(), String.t(), pos_integer(), keyword()) :: :ok
  def assert_issue_at_line(check_module, code, expected_line, params \\ []) do
    issues = run_check(check_module, code, params)

    matching =
      Enum.find(issues, fn issue ->
        Map.get(issue, :line_no) == expected_line
      end)

    if is_nil(matching) do
      lines = Enum.map(issues, &Map.get(&1, :line_no))

      raise ExUnit.AssertionError,
        message:
          "Expected issue at line #{expected_line}, but found issues at lines: #{inspect(lines)}"
    end

    :ok
  end
end
