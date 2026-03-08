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
    case Credo.SourceFile.parse(code, filename) do
      %Credo.SourceFile{} = source_file -> source_file
      {:error, reason} -> raise "Failed to parse code: #{inspect(reason)}"
    end
  end
end
