defmodule PrismaticWeb.Prompts.Renderer do
  @moduledoc """
  Main rendering interface for the Prompt Hub system.

  This module combines the variable parser, EEx transformer, and validator to provide
  a complete prompt rendering solution with comprehensive error handling and safety checks.

  ## Features

  - **Variable Extraction**: Automatically parses `{{VARIABLE}}` patterns
  - **Type Validation**: Validates and coerces variable values
  - **Security Controls**: Prevents code injection attacks
  - **EEx Rendering**: Safe template rendering with controlled bindings
  - **Error Handling**: Comprehensive error messages for debugging
  - **Preview Mode**: Safe rendering for editor previews
  - **Production Mode**: Optimized rendering for execution

  ## Usage

      # Basic rendering
      {:ok, result} = Renderer.render("Hello {{NAME}}", %{"NAME" => "World"})
      # => {:ok, "Hello World"}

      # With type validation
      prompt = "Age: {{AGE:int=25}}"
      {:ok, result} = Renderer.render(prompt, %{"AGE" => "30"})
      # => {:ok, "Age: 30"}

      # Preview mode (safe for editor)
      {:ok, preview} = Renderer.preview(prompt, %{"AGE" => "invalid"})
      # => {:ok, "Age: [ERROR: must be a valid integer]"}

  ## Security

  This module enforces strict security controls:
  - Rejects any existing `<%` sequences in prompt bodies
  - Only allows controlled EEx generation
  - Validates all variable types before rendering
  - Escapes content appropriately for different contexts
  """

  alias PrismaticWeb.Prompts.EexTransformer
  alias PrismaticWeb.Prompts.VariableParser
  alias PrismaticWeb.Prompts.VariableValidator

  @type render_context :: :text | :html | :raw
  @type render_mode :: :production | :preview
  @type render_result :: {:ok, String.t()} | {:error, String.t() | map()}

  @doc """
  Renders a prompt with the provided variables.

  This is the main rendering function that combines parsing, validation, and rendering
  in a single operation with comprehensive error handling.

  ## Examples

      iex> Renderer.render("Hello {{NAME}}", %{"NAME" => "World"})
      {:ok, "Hello World"}

      iex> Renderer.render("Age: {{AGE:int}}", %{"AGE" => "25"})
      {:ok, "Age: 25"}

      iex> Renderer.render("Status: {{STATUS:enum(active,inactive)}}", %{"STATUS" => "active"})
      {:ok, "Status: active"}

      # Missing required variable
      iex> Renderer.render("Hello {{NAME}}", %{})
      {:error, %{"NAME" => "is required"}}

      # Invalid type
      iex> Renderer.render("Age: {{AGE:int}}", %{"AGE" => "not_a_number"})
      {:error, %{"AGE" => "must be a valid integer"}}

  ## Options

  - `:context` - Rendering context (`:text`, `:html`, `:raw`)
  - `:mode` - Rendering mode (`:production`, `:preview`)

  """
  @spec render(String.t(), map(), keyword()) :: render_result()
  def render(prompt_body, variables \\ %{}, opts \\ []) do
    context = Keyword.get(opts, :context, :text)
    mode = Keyword.get(opts, :mode, :production)

    with {:ok, variable_specs} <- VariableParser.parse(prompt_body),
         {:ok, validated_vars} <- validate_variables(variable_specs, variables, mode),
         {:ok, template} <- EexTransformer.transform(prompt_body) do
      EexTransformer.render(template, validated_vars, context)
    else
      {:error, reason} -> {:error, reason}
      error -> {:error, {:unexpected_error, error}}
    end
  end

  @doc """
  Renders a prompt in preview mode with error placeholders.

  Preview mode is designed for editor use where we want to show a rendered preview
  even when some variables are missing or invalid. Errors are displayed inline
  as placeholders rather than failing the entire render.

  ## Examples

      iex> Renderer.preview("Hello {{NAME}}", %{})
      {:ok, "Hello [MISSING: NAME]"}

      iex> Renderer.preview("Age: {{AGE:int}}", %{"AGE" => "invalid"})
      {:ok, "Age: [ERROR: must be a valid integer]"}

      iex> Renderer.preview("Hello {{NAME}}, age {{AGE:int=25}}", %{"NAME" => "John"})
      {:ok, "Hello John, age 25"}

  """
  @spec preview(String.t(), map(), keyword()) :: render_result()
  def preview(prompt_body, variables \\ %{}, opts \\ []) do
    context = Keyword.get(opts, :context, :text)

    case VariableParser.parse(prompt_body) do
      {:ok, variable_specs} ->
        # In preview mode, we create a safe version with error placeholders
        preview_vars = create_preview_variables(variable_specs, variables)

        case EexTransformer.transform(prompt_body) do
          {:ok, template} ->
            case EexTransformer.render(template, preview_vars, context) do
              {:ok, result} -> {:ok, result}
              {:error, reason} -> {:ok, "[RENDER ERROR: #{reason}]"}
            end

          {:error, reason} ->
            {:ok, "[TRANSFORM ERROR: #{reason}]"}
        end

      {:error, reason} ->
        {:ok, "[PARSE ERROR: #{reason}]"}
    end
  end

  @doc """
  Validates variables against their specifications without rendering.

  Useful for form validation and error display before attempting to render.

  ## Examples

      iex> specs = %{"NAME" => %{"type" => "string", "required" => true}}
      iex> Renderer.validate_variables(specs, %{"NAME" => "John"})
      {:ok, %{"NAME" => "John"}}

      iex> Renderer.validate_variables(specs, %{})
      {:error, %{"NAME" => "is required"}}

  """
  @spec validate_variables(map(), map()) :: {:ok, map()} | {:error, map()}
  def validate_variables(variable_specs, variables) do
    VariableValidator.validate_variables(variable_specs, variables)
  end

  @doc """
  Extracts variable specifications from a prompt body.

  Returns the parsed variable specifications that can be used for form generation
  or validation.

  ## Examples

      iex> Renderer.extract_variables("Hello {{NAME:string}} age {{AGE:int=25}}")
      {:ok, %{
        "NAME" => %{"type" => "string", "required" => true, ...},
        "AGE" => %{"type" => "int", "required" => false, "default" => 25, ...}
      }}

  """
  @spec extract_variables(String.t()) :: {:ok, map()} | {:error, String.t()}
  def extract_variables(prompt_body) do
    VariableParser.parse(prompt_body)
  end

  @doc """
  Validates the security of a prompt body.

  Checks for potential code injection attempts and other security issues.

  ## Examples

      iex> Renderer.validate_security("Hello {{NAME}}")
      :ok

      iex> Renderer.validate_security("Unsafe <% System.cmd(...) %>")
      {:error, "Code injection attempt detected: EEx tags not allowed in prompt body"}

  """
  @spec validate_security(String.t()) :: :ok | {:error, String.t()}
  def validate_security(prompt_body) do
    EexTransformer.validate_security(prompt_body)
  end

  @doc """
  Renders a prompt for production use with strict validation.

  This is an alias for `render/3` with `:mode` set to `:production`.

  ## Examples

      iex> Renderer.render_production("Hello {{NAME}}", %{"NAME" => "World"})
      {:ok, "Hello World"}

  """
  @spec render_production(String.t(), map(), keyword()) :: render_result()
  def render_production(prompt_body, variables, opts \\ []) do
    opts = Keyword.put(opts, :mode, :production)
    render(prompt_body, variables, opts)
  end

  @doc """
  Renders a prompt for preview use with error tolerance.

  This is an alias for `preview/3`.

  ## Examples

      iex> Renderer.render_preview("Hello {{NAME}}", %{})
      {:ok, "Hello [MISSING: NAME]"}

  """
  @spec render_preview(String.t(), map(), keyword()) :: render_result()
  def render_preview(prompt_body, variables, opts \\ []) do
    preview(prompt_body, variables, opts)
  end

  @doc """
  Gets information about a prompt's variables and structure.

  Returns comprehensive information about the prompt including variable specs,
  security status, and rendering capabilities.

  ## Examples

      iex> Renderer.get_prompt_info("Hello {{NAME:string}} age {{AGE:int=25}}")
      {:ok, %{
        variables: %{...},
        variable_count: 2,
        required_variables: ["NAME"],
        optional_variables: ["AGE"],
        has_defaults: true,
        security_status: :safe
      }}

  """
  @spec get_prompt_info(String.t()) :: {:ok, map()} | {:error, String.t()}
  def get_prompt_info(prompt_body) do
    with :ok <- validate_security(prompt_body),
         {:ok, variable_specs} <- VariableParser.parse(prompt_body) do
      required_vars =
        variable_specs
        |> Enum.filter(fn {_name, spec} -> Map.get(spec, "required", false) end)
        |> Enum.map(fn {name, _spec} -> name end)

      optional_vars =
        variable_specs
        |> Enum.filter(fn {_name, spec} -> not Map.get(spec, "required", false) end)
        |> Enum.map(fn {name, _spec} -> name end)

      has_defaults =
        Enum.any?(variable_specs, fn {_name, spec} -> Map.has_key?(spec, "default") end)

      info = %{
        variables: variable_specs,
        variable_count: map_size(variable_specs),
        required_variables: required_vars,
        optional_variables: optional_vars,
        has_defaults: has_defaults,
        security_status: :safe
      }

      {:ok, info}
    else
      {:error, reason} ->
        {:ok,
         %{
           variables: %{},
           variable_count: 0,
           required_variables: [],
           optional_variables: [],
           has_defaults: false,
           security_status: :unsafe,
           security_error: reason
         }}
    end
  end

  # Private functions

  defp validate_variables(variable_specs, variables, :production) do
    # Production mode: strict validation, fail on any error
    VariableValidator.validate_variables(variable_specs, variables)
  end

  defp validate_variables(variable_specs, variables, :preview) do
    # Preview mode: more lenient, apply defaults and continue
    case VariableValidator.validate_variables(variable_specs, variables) do
      {:ok, validated} ->
        {:ok, validated}

      {:error, _errors} ->
        # In preview mode, create safe defaults for invalid variables
        safe_vars = create_safe_variables(variable_specs, variables)
        {:ok, safe_vars}
    end
  end

  defp create_preview_variables(variable_specs, provided_variables) do
    Map.new(variable_specs, fn {var_name, spec} ->
      cond do
        Map.has_key?(provided_variables, var_name) ->
          # Try to validate the provided value
          case VariableValidator.validate_value(provided_variables[var_name], spec) do
            {:ok, validated_value} -> {var_name, validated_value}
            {:error, error_msg} -> {var_name, "[ERROR: #{error_msg}]"}
          end

        Map.has_key?(spec, "default") ->
          # Use default value
          {var_name, Map.get(spec, "default")}

        Map.get(spec, "required", false) ->
          # Required but missing
          {var_name, "[MISSING: #{var_name}]"}

        true ->
          # Optional and missing, use type-appropriate placeholder
          {var_name, get_type_placeholder(Map.get(spec, "type", "string"))}
      end
    end)
  end

  defp create_safe_variables(variable_specs, provided_variables) do
    Map.new(variable_specs, fn {var_name, spec} ->
      cond do
        Map.has_key?(provided_variables, var_name) ->
          # Try to use provided value, fall back to safe default
          case VariableValidator.validate_value(provided_variables[var_name], spec) do
            {:ok, validated_value} -> {var_name, validated_value}
            {:error, _} -> {var_name, get_safe_default(spec)}
          end

        Map.has_key?(spec, "default") ->
          # Use specified default
          {var_name, Map.get(spec, "default")}

        true ->
          # Use type-appropriate safe default
          {var_name, get_safe_default(spec)}
      end
    end)
  end

  defp get_type_placeholder(type) do
    case type do
      "string" -> "[string]"
      "text" -> "[text]"
      "int" -> "[integer]"
      "float" -> "[number]"
      "bool" -> "[true/false]"
      "date" -> "[YYYY-MM-DD]"
      "datetime" -> "[ISO datetime]"
      "enum" -> "[option]"
      "list[string]" -> "[list]"
      "list[int]" -> "[numbers]"
      "json" -> "[JSON]"
      _ -> "[value]"
    end
  end

  defp get_safe_default(spec) do
    type = Map.get(spec, "type", "string")

    case type do
      "string" ->
        ""

      "text" ->
        ""

      "int" ->
        0

      "float" ->
        0.0

      "bool" ->
        false

      "date" ->
        Date.to_iso8601(Date.utc_today())

      "datetime" ->
        DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

      "enum" ->
        case Map.get(spec, "enum_values", []) do
          [first | _] -> first
          [] -> ""
        end

      "list[string]" ->
        []

      "list[int]" ->
        []

      "json" ->
        %{}

      _ ->
        ""
    end
  end

  # INTEGRATION_SEAM: External systems can extend this module to support additional
  # rendering modes, contexts, or post-processing steps by implementing custom renderers.
end
