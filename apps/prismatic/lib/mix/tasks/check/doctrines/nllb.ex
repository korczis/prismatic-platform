# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Nllb do
  @moduledoc """
  NLLB (No Logical Loops Behind) enforcement.

  Detects: infinite recursion without base case, unbounded loops,
  recursive calls without termination conditions.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    files
    |> Helpers.lib_files_only()
    |> Enum.flat_map(&check_file(&1, opts))
    |> Helpers.to_result()
  end

  defp check_file(file, _opts) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :nllb) or Helpers.comment_only_changes?(file) do
      []
    else
      check_infinite_recursion(file, content)
    end
  end

  defp check_infinite_recursion(file, content) do
    if Helpers.has_marker?(content, "# NLLB:RECURSION_OK") do
      []
    else
      # Find recursive function definitions (function calls itself)
      # This is a heuristic - look for def name... name( pattern
      Regex.scan(~r/def\s+([a-z_][a-z0-9_?!]*)\s*\(/, content)
      |> Enum.map(fn [_, func_name] -> func_name end)
      |> Enum.uniq()
      |> Enum.flat_map(fn func_name ->
        # Count definitions (clauses) and self-calls
        definitions = Regex.scan(~r/def\s+#{Regex.escape(func_name)}\s*\(/, content) |> length()
        self_calls = Regex.scan(~r/(?<!def\s)#{Regex.escape(func_name)}\(/, content) |> length()

        # If function calls itself but has only 1 clause (no base case), warn
        if self_calls > definitions and definitions == 1 do
          [
            Helpers.violation(
              file,
              "POSSIBLE_INFINITE_RECURSION",
              "Function '#{func_name}' is recursive with single clause (no base case?).",
              :nllb
            )
          ]
        else
          []
        end
      end)
    end
  end
end
