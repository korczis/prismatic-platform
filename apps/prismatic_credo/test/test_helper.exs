ExUnit.start()

# Start Credo application for testing
Application.ensure_all_started(:credo)

defmodule CredoTestHelper do
  @moduledoc """
  Shared test utilities for Prismatic Credo custom checks.

  Provides helper functions for:
  - Creating test source files
  - Running Credo checks
  - Asserting check results
  - Coverage verification
  """

  import ExUnit.Assertions

  @doc """
  Creates a temporary Credo SourceFile for testing.
  """
  def create_source(code, filename \\ "test.ex") do
    Credo.SourceFile.parse(code, filename)
  end

  @doc """
  Runs a Credo check on source code and returns issues.
  """
  def run_check(check_module, code, params \\ []) when is_binary(code) do
    code
    |> create_source()
    |> check_module.run(params)
  end

  @doc """
  Asserts that a check finds an issue in the given code.
  """
  def assert_issue(check_module, code, expected_trigger \\ nil) do
    issues = run_check(check_module, code)

    assert length(issues) > 0, """
    Expected check #{inspect(check_module)} to find an issue in:
    #{code}

    But got no issues.
    """

    if expected_trigger do
      triggers = Enum.map(issues, & &1.trigger)

      assert expected_trigger in triggers, """
      Expected trigger "#{expected_trigger}" not found.
      Found triggers: #{inspect(triggers)}
      """
    end

    issues
  end

  @doc """
  Asserts that a check finds NO issues in the given code.
  """
  def refute_issue(check_module, code) do
    issues = run_check(check_module, code)

    assert length(issues) == 0, """
    Expected check #{inspect(check_module)} to find NO issues in:
    #{code}

    But found #{length(issues)} issue(s):
    #{inspect(issues, pretty: true)}
    """
  end

  @doc """
  Asserts issue at specific line number.
  """
  def assert_issue_at_line(check_module, code, line_no) do
    issues = run_check(check_module, code)
    line_numbers = Enum.map(issues, & &1.line_no)

    assert line_no in line_numbers, """
    Expected issue at line #{line_no}, but found issues at lines: #{inspect(line_numbers)}
    """
  end

  @doc """
  Creates a source file with specific filename for path-based checks.
  """
  def create_source_with_path(code, path) do
    create_source(code, path)
  end
end
