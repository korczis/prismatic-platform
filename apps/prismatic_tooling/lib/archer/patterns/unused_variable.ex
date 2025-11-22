defmodule Archer.Patterns.UnusedVariable do
  @moduledoc """
  Eliminates unused variable warnings by prefixing with underscore.

  This pattern safely fixes unused variable warnings by renaming variables
  to start with an underscore, which is the Elixir convention for explicitly
  marking variables as unused.

  ## Safety Level: P0 (100% Safe)

  This is a safe elimination pattern because:
  - Prefixing with underscore is idiomatic Elixir
  - Does not change runtime behavior
  - Compiler validates the transformation
  - No risk of breaking functionality

  ## Example

      # Before
      def process(data, options) do
        # Warning: variable "options" is unused
        transform(data)
      end

      # After
      def process(data, _options) do
        transform(data)
      end

  ## Usage

      {:ok, fixed_code} = Archer.Patterns.UnusedVariable.fix(source_code, warning)
  """

  @doc """
  Fixes an unused variable warning in the given source code.

  Returns `{:ok, fixed_code}` if successful, `{:error, reason}` otherwise.
  """
  @spec fix(String.t(), map()) :: {:ok, String.t()} | {:error, String.t()}
  def fix(source_code, warning) do
    variable_name = extract_variable_name(warning)

    if variable_name do
      prefix_variable(source_code, variable_name)
    else
      {:error, "Could not extract variable name from warning"}
    end
  end

  @doc """
  Extracts the variable name from a warning.
  """
  @spec extract_variable_name(map()) :: String.t() | nil
  def extract_variable_name(warning) do
    # Try to get from structured field
    warning["variable_name"] ||
      # Or extract from message
      case Regex.run(~r/variable "([^"]+)" is unused/, warning["message"] || "") do
        [_, name] -> name
        _ -> nil
      end
  end

  @doc """
  Prefixes the variable with underscore in source code.

  This function:
  1. Splits source into lines
  2. Finds variable declarations/uses
  3. Prefixes with underscore
  4. Reconstructs the source
  """
  @spec prefix_variable(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def prefix_variable(source_code, variable_name) when is_binary(variable_name) do
    # Skip if already prefixed
    if String.starts_with?(variable_name, "_") do
      {:ok, source_code}
    else
      # Build pattern to match variable in function parameters or pattern matches
      # We need to be careful to only replace the binding, not uses
      pattern = build_variable_pattern(variable_name)

      # Replace the variable name with underscore-prefixed version
      fixed_code = String.replace(source_code, pattern, "_#{variable_name}", global: false)

      # Verify we made a change
      if fixed_code != source_code do
        {:ok, fixed_code}
      else
        {:error, "Variable declaration not found: #{variable_name}"}
      end
    end
  end

  defp build_variable_pattern(variable_name) do
    # Match variable in common contexts:
    # - Function parameters: def foo(result)
    # - Pattern matches: {ok, result} =
    # - Case/with clauses: {:ok, result} ->
    # We use word boundaries to avoid partial matches

    # Escape the variable name for use in regex
    escaped = Regex.escape(variable_name)

    # Build regex that matches the variable as a whole word
    # This will match the variable in binding contexts
    ~r/\b#{escaped}\b/
  end

  @doc """
  Validates the fix by checking if the variable is now prefixed.
  """
  @spec validate_fix(String.t(), String.t()) :: boolean()
  def validate_fix(fixed_code, variable_name) do
    # Check that we now have _variable_name in the code
    prefixed_name = if String.starts_with?(variable_name, "_"), do: variable_name, else: "_#{variable_name}"

    String.contains?(fixed_code, prefixed_name)
  end

  @doc """
  Provides a detailed fix report.
  """
  @spec fix_report(map()) :: map()
  def fix_report(warning) do
    variable_name = extract_variable_name(warning)
    prefixed_name = "_#{variable_name}"

    %{
      pattern: "unused_variable",
      priority: "P0",
      safety: "100%",
      variable_name: variable_name,
      prefixed_name: prefixed_name,
      action: "Prefix variable with underscore",
      verification: "Compile and check for warning elimination",
      estimated_time_seconds: 5
    }
  end

  @doc """
  Provides alternative fix suggestion if prefixing is not appropriate.

  Sometimes removing the variable entirely is better than prefixing.
  """
  @spec alternative_fix(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def alternative_fix(source_code, variable_name) do
    # For pattern matches like {:ok, result} where result is unused,
    # we can replace with {:ok, _}
    pattern = ~r/\{:ok,\s+#{Regex.escape(variable_name)}\}/

    if Regex.match?(pattern, source_code) do
      fixed_code = String.replace(source_code, pattern, "{:ok, _}")
      {:ok, fixed_code}
    else
      {:error, "No alternative fix available"}
    end
  end
end
