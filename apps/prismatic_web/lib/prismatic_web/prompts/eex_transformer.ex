defmodule PrismaticWeb.Prompts.EexTransformer do
  @moduledoc """
  EEx transformation engine for the Prompt Hub system.

  This module safely transforms `{{VAR}}` patterns to EEx syntax and renders
  prompts with strict security controls. It prevents code injection by rejecting
  any existing `<%` sequences in author text and only allowing our controlled
  transformation to generate EEx tokens.

  ## Security Model

  **Critical Security Requirements:**
  - NEVER allow arbitrary code execution
  - Only our transformation should generate `<%=` tokens
  - Reject any `<%` sequences in stored prompt body
  - Validate all variable types before rendering
  - Escape content appropriately for HTML contexts

  ## Transformation Process

  1. **Security Check**: Scan for existing `<%` sequences and reject if found
  2. **Variable Extraction**: Parse `{{VAR}}` patterns using VariableParser
  3. **Safe Transformation**: Convert to `<%= vars["VAR"] %>` syntax
  4. **Controlled Rendering**: Render with validated variable binding

  ## Examples

      # Safe transformation
      "Hello {{NAME}}" -> "Hello <%= vars[\"NAME\"] %>"

      # Security rejection
      "Hello <% System.cmd(...) %>" -> {:error, "Code injection attempt detected"}

  ## HTML Context Handling

  The transformer supports different rendering contexts:
  - `:text` - Plain text output (default)
  - `:html` - HTML-safe output with escaping
  - `:raw` - Raw output (use with extreme caution)
  """

  alias PrismaticWeb.Prompts.VariableParser

  @type render_context :: :text | :html | :raw
  @type transform_result :: {:ok, String.t()} | {:error, String.t()}
  @type render_result :: {:ok, String.t()} | {:error, String.t()}

  # Security patterns to detect code injection attempts
  @code_injection_patterns [
    ~r/<%/,           # Any EEx opening tag
    ~r/%>/,           # Any EEx closing tag
    ~r/<script/i,     # Script tags
    ~r/javascript:/i, # JavaScript URLs
    ~r/data:.*base64/i # Data URLs with base64
  ]

  @doc """
  Transforms a prompt body from `{{VAR}}` syntax to safe EEx syntax.

  This function performs security validation and converts variable placeholders
  to EEx expressions that can be safely rendered.

  ## Examples

      iex> EexTransformer.transform("Hello {{NAME}}")
      {:ok, "Hello <%= vars[\"NAME\"] %>"}

      iex> EexTransformer.transform("Unsafe <% code %>")
      {:error, "Code injection attempt detected: EEx tags not allowed in prompt body"}

      iex> EexTransformer.transform("Complex: {{USER:string}} has {{COUNT:int=5}} items")
      {:ok, "Complex: <%= vars[\"USER\"] %> has <%= vars[\"COUNT\"] %> items"}

  """
  @spec transform(String.t()) :: transform_result()
  def transform(body) when is_binary(body) do
    with :ok <- validate_security(body),
         {:ok, _variables} <- VariableParser.parse(body) do
      transformed = transform_variables(body)
      {:ok, transformed}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def transform(_), do: {:error, "Body must be a string"}

  @doc """
  Renders a transformed EEx template with provided variables.

  This function takes an EEx template (previously transformed by `transform/1`)
  and renders it with the provided variable values in a controlled environment.

  ## Examples

      iex> template = "Hello <%= vars[\"NAME\"] %>"
      iex> EexTransformer.render(template, %{"NAME" => "World"})
      {:ok, "Hello World"}

      iex> template = "Count: <%= vars[\"COUNT\"] %>"
      iex> EexTransformer.render(template, %{"COUNT" => 42})
      {:ok, "Count: 42"}

  ## Context Options

  The context parameter controls output escaping:
  - `:text` - Plain text (default, no escaping)
  - `:html` - HTML-safe (escapes HTML entities)
  - `:raw` - Raw output (dangerous, use with caution)

  """
  @spec render(String.t(), map(), render_context()) :: render_result()
  def render(template, variables \\ %{}, context \\ :text)

  def render(template, variables, context) when is_binary(template) and is_map(variables) do
    try do
      # Create safe binding with only our controlled variables
      binding = [vars: prepare_variables(variables, context)]

      # Render the EEx template with controlled binding
      result = EEx.eval_string(template, binding)

      {:ok, to_string(result)}
    rescue
      error -> {:error, "EEx rendering error: #{Exception.message(error)}"}
    end
  end

  def render(_, _, _), do: {:error, "Template must be a string and variables must be a map"}

  @doc """
  Transforms and renders a prompt body in a single operation.

  This is a convenience function that combines `transform/1` and `render/3`.

  ## Examples

      iex> EexTransformer.transform_and_render("Hello {{NAME}}", %{"NAME" => "World"})
      {:ok, "Hello World"}

      iex> EexTransformer.transform_and_render("Count: {{COUNT:int}}", %{"COUNT" => 42}, :html)
      {:ok, "Count: 42"}

  """
  @spec transform_and_render(String.t(), map(), render_context()) :: render_result()
  def transform_and_render(body, variables \\ %{}, context \\ :text) do
    with {:ok, template} <- transform(body) do
      render(template, variables, context)
    end
  end

  @doc """
  Validates that a prompt body is safe for transformation.

  Checks for potential code injection attempts and malformed syntax.

  ## Examples

      iex> EexTransformer.validate_security("Hello {{NAME}}")
      :ok

      iex> EexTransformer.validate_security("Unsafe <% code %>")
      {:error, "Code injection attempt detected: EEx tags not allowed in prompt body"}

  """
  @spec validate_security(String.t()) :: :ok | {:error, String.t()}
  def validate_security(body) when is_binary(body) do
    case detect_code_injection(body) do
      nil -> :ok
      reason -> {:error, reason}
    end
  end

  def validate_security(_), do: {:error, "Body must be a string"}

  @doc """
  Extracts variable names that would be created by transformation.

  This is useful for validation and preview purposes.

  ## Examples

      iex> EexTransformer.extract_variable_names("Hello {{NAME}} and {{AGE:int}}")
      ["NAME", "AGE"]

  """
  @spec extract_variable_names(String.t()) :: [String.t()]
  def extract_variable_names(body) when is_binary(body) do
    VariableParser.extract_names(body)
  end

  def extract_variable_names(_), do: []

  @doc """
  Checks if a string contains variable placeholders.

  ## Examples

      iex> EexTransformer.has_variables?("Hello {{NAME}}")
      true

      iex> EexTransformer.has_variables?("Hello World")
      false

  """
  @spec has_variables?(String.t()) :: boolean()
  def has_variables?(body) when is_binary(body) do
    VariableParser.has_variables?(body)
  end

  def has_variables?(_), do: false

  # Private functions

  defp detect_code_injection(body) do
    cond do
      String.contains?(body, "<%") ->
        "Code injection attempt detected: EEx tags not allowed in prompt body"

      String.contains?(body, "%>") ->
        "Code injection attempt detected: EEx tags not allowed in prompt body"

      String.contains?(body, "<script") or String.contains?(body, "<SCRIPT") ->
        "Code injection attempt detected: Script tags not allowed"

      String.match?(body, ~r/javascript:/i) ->
        "Code injection attempt detected: JavaScript URLs not allowed"

      String.match?(body, ~r/data:.*base64/i) ->
        "Code injection attempt detected: Base64 data URLs not allowed"

      true ->
        nil
    end
  end

  defp transform_variables(body) do
    # Use the same regex as VariableParser to find and replace variables
    variable_regex = ~r/\{\{\s*([A-Z0-9_\.]+)(?::([a-zA-Z0-9_\[\]]+(?:\([^\)]*\))?))?(?:\s*=\s*([^}]+))?\s*\}\}/

    Regex.replace(variable_regex, body, fn _match, var_name, _type_spec, _default ->
      # Transform {{VAR}} to <%= vars["VAR"] %>
      ~s(<%= vars["#{var_name}"] %>)
    end)
  end

  defp prepare_variables(variables, context) do
    variables
    |> Enum.into(%{}, fn {key, value} ->
      {to_string(key), format_value(value, context)}
    end)
  end

  defp format_value(value, :html) when is_binary(value) do
    # HTML escape the value for safe HTML rendering
    value
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&#39;")
  end

  defp format_value(value, :text) when is_binary(value) do
    # Plain text - no escaping needed
    value
  end

  defp format_value(value, :raw) do
    # Raw output - pass through as-is (dangerous!)
    value
  end

  defp format_value(value, _context) do
    # Convert non-strings to string representation
    to_string(value)
  end

  # INTEGRATION_SEAM: External systems can extend this module to support additional
  # transformation patterns or security checks by implementing custom validators.
end
