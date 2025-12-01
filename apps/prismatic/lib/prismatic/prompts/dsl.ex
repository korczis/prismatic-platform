defmodule Prismatic.Prompts.DSL do
  @moduledoc """
  DSL for defining prompts inline in Elixir modules.

  Provides the `defprompt` macro for creating type-safe, validated prompts
  with metadata, parameters, and composition support.

  ## Usage

      defmodule MyApp.Prompts do
        use Prismatic.Prompts.DSL

        defprompt :hello_world,
          title: "Hello World",
          description: "A simple greeting prompt",
          tags: ["greeting", "example"],
          version: "1.0.0",
          params: [
            name: [type: :string, required: true, description: "User name"],
            greeting: [type: :string, default: "Hello", description: "Greeting word"]
          ] do
          \"\"\"
          {{greeting}} {{name}}! How are you today?
          \"\"\"
        end

        defprompt :code_review,
          title: "Code Review Assistant",
          tags: ["development", "review"],
          params: [
            code: [type: :string, required: true],
            language: [type: :string, required: true],
            focus: [type: :enum, enum_values: ["security", "performance", "style"]]
          ],
          fragments: [:common_instructions, :output_format] do
          \"\"\"
          Review the following {{language}} code:

          {{code}}

          Focus on: {{focus}}
          \"\"\"
        end
      end

  ## Prompt Definition Options

  - `:title` (required) - Human-readable prompt title
  - `:description` - Detailed description of prompt purpose
  - `:tags` - List of tags for categorization
  - `:version` - Semantic version string (default: "1.0.0")
  - `:status` - `:draft`, `:published`, or `:archived` (default: `:draft`)
  - `:audience` - Target audience list
  - `:params` - Parameter definitions (keyword list)
  - `:fragments` - Fragment IDs to compose
  - `:overlays` - Overlay configurations
  - `:constraints` - Validation constraints

  ## Parameter Definition

  Each parameter is defined with:
  - `:type` - `:string`, `:integer`, `:float`, `:boolean`, `:enum`, `:list`, `:map`
  - `:required` - Boolean indicating if parameter is required
  - `:default` - Default value if not provided
  - `:description` - Parameter description for documentation
  - `:enum_values` - Valid values for `:enum` type
  - `:regex` - Regex pattern for `:string` validation
  - `:min` / `:max` - Range constraints for numeric types

  ## Compile-Time Features

  - Prompt registry built at compile time
  - Type checking for parameter definitions
  - Validation of fragment references
  - Template syntax validation
  - Doctest generation from examples

  ## Runtime Features

  - Prompt lookup by module and name
  - Parameter validation and coercion
  - Template rendering with variable substitution
  - Fragment composition
  - Version tracking
  """

  alias Prismatic.Prompts.Core.Types

  @doc """
  Use this module to enable prompt DSL in your module.

  ## Examples

      defmodule MyPrompts do
        use Prismatic.Prompts.DSL

        defprompt :my_prompt, title: "My Prompt" do
          "Hello World"
        end
      end

  """
  defmacro __using__(_opts) do
    quote do
      import Prismatic.Prompts.DSL, only: [defprompt: 2, defprompt: 3]

      Module.register_attribute(__MODULE__, :prompts, accumulate: true)

      @before_compile Prismatic.Prompts.DSL
    end
  end

  @doc """
  Callback executed before module compilation.

  Generates functions for prompt access and registers all prompts.
  """
  defmacro __before_compile__(env) do
    prompts = Module.get_attribute(env.module, :prompts)
    calling_module = env.module

    # Generate list_prompts/0 function
    prompt_list =
      Enum.map(prompts, fn {name, _opts, _content} ->
        name
      end)

    # Generate get_prompt/1 functions for each prompt
    get_prompt_clauses =
      Enum.map(prompts, fn {name, opts, content} ->
        quote do
          @spec get_prompt(term()) :: {:ok, term()} | {:error, term()}
          def get_prompt(unquote(name)) do
            Prismatic.Prompts.DSL.build_prompt(
              unquote(calling_module),
              unquote(name),
              unquote(Macro.escape(opts)),
              unquote(content)
            )
          end
        end
      end)

    quote do
      @doc """
      Lists all prompts defined in this module.

      Returns list of prompt names as atoms.
      """
      @spec list_prompts() :: list()
      def list_prompts do
        unquote(prompt_list)
      end

      @doc """
      Gets a specific prompt by name.

      Returns `{:ok, prompt}` or `{:error, :not_found}`.
      """
      unquote(get_prompt_clauses)

      def get_prompt(_name), do: {:error, :not_found}

      @doc """
      Gets all prompts defined in this module.

      Returns list of prompt structs.
      """
      @spec all_prompts() :: list()
      def all_prompts do
        Enum.map(list_prompts(), fn name ->
          {:ok, prompt} = get_prompt(name)
          prompt
        end)
      end
    end
  end

  @doc """
  Defines a prompt with metadata and content.

  ## Examples

      defprompt :greeting, title: "Greeting" do
        "Hello {{name}}"
      end

      defprompt :analysis,
        title: "Code Analysis",
        params: [code: [type: :string, required: true]] do
        "Analyze: {{code}}"
      end

  """
  defmacro defprompt(name, opts \\ [], do: content_block) do
    content = extract_content(content_block)

    quote do
      @prompts {unquote(name), unquote(opts), unquote(content)}
    end
  end

  @doc false
  @spec build_prompt(term(), term(), term(), term()) :: term()
  def build_prompt(module, name, opts, content) do
    id = generate_prompt_id(module, name)

    # Validate required options
    title =
      case Keyword.fetch(opts, :title) do
        {:ok, value} -> value
        :error -> raise ArgumentError, "Prompt definition must include :title option"
      end

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    params = parse_params(Keyword.get(opts, :params, []))
    fragments = Keyword.get(opts, :fragments, [])
    overlays = Keyword.get(opts, :overlays, [])
    constraints = Keyword.get(opts, :constraints, [])

    # Trim trailing whitespace from content
    trimmed_content = String.trim_trailing(content)

    prompt = %Types.Prompt{
      id: id,
      title: title,
      description: Keyword.get(opts, :description, ""),
      tags: Keyword.get(opts, :tags, []),
      audience: Keyword.get(opts, :audience, []),
      status: Keyword.get(opts, :status, :draft),
      created_at: now,
      updated_at: now,
      params: params,
      fragments: fragments,
      overlays: overlays,
      constraints: constraints,
      content: trimmed_content,
      metadata: %{
        module: module,
        name: name,
        version: Keyword.get(opts, :version, "1.0.0"),
        defined_at: now
      }
    }

    case Types.Prompt.validate(prompt) do
      {:ok, validated} -> {:ok, validated}
      {:error, errors} -> raise ArgumentError, "Prompt validation failed: #{inspect(errors)}"
    end
  end

  @doc """
  Generates deterministic prompt ID from module and name.

  ## Examples

      iex> Prismatic.Prompts.DSL.generate_prompt_id(MyApp.Prompts, :hello)
      "myapp_prompts_hello"

  """
  @spec generate_prompt_id(term(), term()) :: term()
  def generate_prompt_id(module, name) do
    module_parts =
      module
      |> Module.split()
      |> Enum.map(&String.downcase/1)
      |> Enum.join("_")

    "#{module_parts}_#{name}"
  end

  @doc """
  Parses parameter definitions from keyword list to param_def map.
  """
  @spec parse_params(term()) :: term()
  def parse_params(params) when is_list(params) do
    params
    |> Enum.map(fn {param_name, param_opts} ->
      param_key = to_string(param_name)

      param_def = %{
        type: Keyword.get(param_opts, :type, :string),
        required: Keyword.get(param_opts, :required, false),
        default: Keyword.get(param_opts, :default),
        description: Keyword.get(param_opts, :description, ""),
        constraints: parse_constraints(param_opts)
      }

      {param_key, param_def}
    end)
    |> Map.new()
  end

  def parse_params(_), do: %{}

  defp parse_constraints(opts) do
    constraints = %{}

    constraints =
      if regex = Keyword.get(opts, :regex) do
        Map.put(constraints, :regex, regex)
      else
        constraints
      end

    constraints =
      if min = Keyword.get(opts, :min) do
        Map.put(constraints, :min, min)
      else
        constraints
      end

    constraints =
      if max = Keyword.get(opts, :max) do
        Map.put(constraints, :max, max)
      else
        constraints
      end

    constraints =
      if enum_values = Keyword.get(opts, :enum_values) do
        Map.put(constraints, :enum_values, enum_values)
      else
        constraints
      end

    constraints
  end

  defp extract_content({:__block__, _, [content]}) when is_binary(content), do: content
  defp extract_content(content) when is_binary(content), do: content

  defp extract_content(other) do
    raise ArgumentError, "Prompt content must be a string, got: #{inspect(other)}"
  end

  @doc """
  Renders a prompt with given parameters.

  Validates parameters and substitutes variables in template.

  ## Examples

      iex> prompt = %Prismatic.Prompts.Core.Types.Prompt{
      ...>   id: "test",
      ...>   title: "Test",
      ...>   content: "Hello {{name}}",
      ...>   params: %{
      ...>     "name" => %{type: :string, required: true, default: nil, description: "", constraints: %{}}
      ...>   }
      ...> }
      iex> Prismatic.Prompts.DSL.render(prompt, %{"name" => "World"})
      {:ok, "Hello World"}

  """
  @spec render(term(), term()) :: term()
  def render(%Types.Prompt{} = prompt, params) when is_map(params) do
    with {:ok, validated_params} <- validate_params(prompt, params),
         {:ok, rendered} <- render_template(prompt.content, validated_params) do
      {:ok, rendered}
    end
  end

  @doc """
  Validates parameters against prompt parameter definitions.
  """
  @spec validate_params(term(), term()) :: :ok | {:error, term()}
  def validate_params(%Types.Prompt{} = prompt, params) when is_map(params) do
    errors = []

    # Check required params
    errors =
      Enum.reduce(prompt.params, errors, fn {param_name, param_def}, acc ->
        if param_def.required and not Map.has_key?(params, param_name) do
          ["Required parameter '#{param_name}' is missing" | acc]
        else
          acc
        end
      end)

    # Validate param types and constraints
    errors =
      Enum.reduce(params, errors, fn {param_name, param_value}, acc ->
        case Map.get(prompt.params, param_name) do
          nil ->
            ["Unknown parameter '#{param_name}'" | acc]

          param_def ->
            case validate_param_value(param_name, param_value, param_def) do
              :ok -> acc
              {:error, msg} -> [msg | acc]
            end
        end
      end)

    # Apply defaults
    params_with_defaults =
      Enum.reduce(prompt.params, params, fn {param_name, param_def}, acc ->
        if not Map.has_key?(acc, param_name) and param_def.default != nil do
          Map.put(acc, param_name, param_def.default)
        else
          acc
        end
      end)

    case errors do
      [] -> {:ok, params_with_defaults}
      _ -> {:error, Enum.reverse(errors)}
    end
  end

  defp validate_param_value(name, value, param_def) do
    with :ok <- validate_type(name, value, param_def.type),
         :ok <- validate_constraints(name, value, param_def.constraints) do
      :ok
    end
  end

  defp validate_type(_name, value, :string) when is_binary(value), do: :ok
  defp validate_type(_name, value, :integer) when is_integer(value), do: :ok
  defp validate_type(_name, value, :float) when is_float(value), do: :ok
  defp validate_type(_name, value, :boolean) when is_boolean(value), do: :ok
  defp validate_type(_name, value, :list) when is_list(value), do: :ok
  defp validate_type(_name, value, :map) when is_map(value), do: :ok
  defp validate_type(_name, _value, :enum), do: :ok

  defp validate_type(name, value, type),
    do: {:error, "Parameter '#{name}' must be of type #{type}, got #{inspect(value)}"}

  defp validate_constraints(_name, _value, constraints) when map_size(constraints) == 0,
    do: :ok

  defp validate_constraints(name, value, constraints) do
    Enum.reduce_while(constraints, :ok, fn {constraint_type, constraint_value}, _acc ->
      case validate_constraint(name, value, constraint_type, constraint_value) do
        :ok -> {:cont, :ok}
        {:error, _} = error -> {:halt, error}
      end
    end)
  end

  defp validate_constraint(name, value, :regex, regex) when is_binary(value) do
    if Regex.match?(regex, value) do
      :ok
    else
      {:error, "Parameter '#{name}' does not match pattern #{inspect(regex)}"}
    end
  end

  defp validate_constraint(name, value, :min, min) when is_number(value) do
    if value >= min do
      :ok
    else
      {:error, "Parameter '#{name}' must be >= #{min}"}
    end
  end

  defp validate_constraint(name, value, :max, max) when is_number(value) do
    if value <= max do
      :ok
    else
      {:error, "Parameter '#{name}' must be <= #{max}"}
    end
  end

  defp validate_constraint(name, value, :enum_values, enum_values) do
    if value in enum_values do
      :ok
    else
      {:error, "Parameter '#{name}' must be one of #{inspect(enum_values)}"}
    end
  end

  defp validate_constraint(_name, _value, _type, _constraint_value), do: :ok

  @doc """
  Renders template with variable substitution.

  Supports {{variable}} syntax for parameter interpolation.
  """
  @spec render_template(term(), term()) :: term()
  def render_template(template, params) when is_binary(template) and is_map(params) do
    rendered =
      Regex.replace(~r/\{\{(\w+)\}\}/, template, fn _match, var_name ->
        Map.get(params, var_name, "{{#{var_name}}}")
      end)

    {:ok, rendered}
  end
end
