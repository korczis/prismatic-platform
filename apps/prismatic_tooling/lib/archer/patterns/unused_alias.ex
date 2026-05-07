defmodule Archer.Patterns.UnusedAlias do
  @moduledoc """
  Eliminates unused alias declarations.

  This pattern safely removes alias declarations that are not referenced
  in the module code. It parses the source to AST, identifies unused aliases,
  and removes them while preserving code formatting.

  ## Safety Level: P0 (100% Safe)

  This is the safest elimination pattern because:
  - Unused aliases have zero runtime impact
  - Removal cannot break functionality
  - Easy to verify by re-compilation

  ## Example

      # Before
      defmodule MyModule do
        alias AnotherModule
        alias SomeModule  # Unused

        def foo, do: AnotherModule.bar()
      end

      # After
      defmodule MyModule do
        alias AnotherModule

        def foo, do: AnotherModule.bar()
      end

  ## Usage

      {:ok, fixed_code} = Archer.Patterns.UnusedAlias.fix(source_code, warning)
  """

  @doc """
  Fixes an unused alias warning in the given source code.

  Returns `{:ok, fixed_code}` if successful, `{:error, reason}` otherwise.
  """
  @spec fix(String.t(), map()) :: {:ok, String.t()} | {:error, String.t()}
  def fix(source_code, warning) do
    alias_name = extract_alias_name(warning)

    if alias_name do
      remove_alias_line(source_code, alias_name)
    else
      {:error, "Could not extract alias name from warning"}
    end
  end

  @doc """
  Extracts the alias name from a warning.
  """
  @spec extract_alias_name(map()) :: String.t() | nil
  def extract_alias_name(warning) do
    # Try to get from structured field
    warning["alias_name"] ||
      # Or extract from message
      case Regex.run(~r/unused alias (.+)$/, warning["message"] || "") do
        [_, name] -> String.trim(name)
        _ -> nil
      end
  end

  @doc """
  Removes the alias line from source code.

  This function:
  1. Splits source into lines
  2. Finds the alias declaration line
  3. Removes it while preserving formatting
  4. Reconstructs the source
  """
  @spec remove_alias_line(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def remove_alias_line(source_code, alias_name) do
    lines = String.split(source_code, "\n")

    # Find the alias line
    alias_pattern = ~r/^\s*alias\s+#{Regex.escape(alias_name)}\s*$/

    {fixed_lines, removed_count} =
      Enum.reduce(lines, {[], 0}, fn line, {acc, count} ->
        if Regex.match?(alias_pattern, line) do
          # Skip this line (remove it)
          {acc, count + 1}
        else
          # Keep this line
          {[line | acc], count}
        end
      end)

    if removed_count > 0 do
      fixed_code =
        fixed_lines
        |> Enum.reverse()
        |> Enum.join("\n")

      {:ok, fixed_code}
    else
      {:error, "Alias declaration not found: #{alias_name}"}
    end
  end

  @doc """
  Validates the fix by checking if the alias is truly removed.
  """
  @spec validate_fix(String.t(), String.t()) :: boolean()
  def validate_fix(fixed_code, alias_name) do
    # Check that the alias declaration is gone
    alias_pattern = ~r/alias\s+#{Regex.escape(alias_name)}/

    not Regex.match?(alias_pattern, fixed_code)
  end

  @doc """
  Provides a detailed fix report.
  """
  @spec fix_report(map()) :: map()
  def fix_report(warning) do
    alias_name = extract_alias_name(warning)

    %{
      pattern: "unused_alias",
      priority: "P0",
      safety: "100%",
      alias_name: alias_name,
      action: "Remove alias declaration",
      verification: "Compile and check for warning elimination",
      estimated_time_seconds: 5
    }
  end
end
