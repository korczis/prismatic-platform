defmodule PrismaticCore.Schema.LLM.Prompt do
  @moduledoc """
  Core schema for LLM Prompts shared across the Prismatic Platform.

  This schema defines the structure for prompt templates, which are reusable
  prompt structures that can be parameterized and versioned for consistent
  AI interactions across the platform.

  ## Fields

  - `id` - Unique identifier (UUID)
  - `slug` - URL-friendly identifier
  - `name` - Human-readable prompt name
  - `description` - Prompt description and purpose
  - `template` - Prompt template with variable placeholders
  - `variables` - Schema for template variables
  - `category` - Prompt category (osint, analysis, coordination, etc.)
  - `version` - Version number
  - `is_active` - Whether the prompt is active
  - `metadata` - Additional metadata

  ## Template Variables

  Templates use `{{variable_name}}` syntax for variable substitution:

      template = "Analyze the following {{data_type}}: {{content}}"
      variables = %{
        data_type: %{type: "string", required: true},
        content: %{type: "string", required: true}
      }

  ## Usage

      prompt = %PrismaticCore.Schema.LLM.Prompt{
        slug: "osint-analysis-basic",
        name: "Basic OSINT Analysis",
        template: "Analyze this {{source_type}} data: {{data}}",
        variables: %{
          source_type: %{type: "string", required: true},
          data: %{type: "string", required: true}
        },
        category: :osint
      }

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type category :: :osint | :analysis | :coordination | :generation | :classification | :extraction

  @type t :: %__MODULE__{
          id: String.t(),
          slug: String.t(),
          name: String.t(),
          description: String.t() | nil,
          template: String.t(),
          variables: map(),
          category: category(),
          version: integer(),
          is_active: boolean(),
          metadata: map(),
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__]}
  @primary_key {:id, :binary_id, autogenerate: true}

  schema "llm_prompts" do
    field(:slug, :string)
    field(:name, :string)
    field(:description, :string)
    field(:template, :string)
    field(:variables, :map, default: %{})
    field(:category, Ecto.Enum, values: [:osint, :analysis, :coordination, :generation, :classification, :extraction])
    field(:version, :integer, default: 1)
    field(:is_active, :boolean, default: true)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for an LLM prompt.

  ## Parameters

    - `prompt` - Prompt struct (can be empty for creation)
    - `attrs` - Attributes to change

  ## Returns

    - Ecto changeset

  ## Examples

      changeset = PrismaticCore.Schema.LLM.Prompt.changeset(%PrismaticCore.Schema.LLM.Prompt{}, %{
        slug: "user-analysis",
        name: "User Behavior Analysis",
        template: "Analyze user {{user_id}} behavior: {{actions}}",
        category: :analysis
      })

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.LLM.Prompt.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.LLM.Prompt.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.LLM.Prompt.changeset(arg_3, %{})
    result
  """
  def changeset(prompt, attrs) do
    prompt
    |> cast(attrs, [
      :slug,
      :name,
      :description,
      :template,
      :variables,
      :category,
      :version,
      :is_active,
      :metadata
    ])
    |> validate_required([:slug, :name, :template, :category])
    |> validate_length(:slug, min: 3, max: 100)
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_length(:template, min: 10, max: 20000)
    |> validate_format(:slug, ~r/^[a-z0-9][a-z0-9\-]*[a-z0-9]$/)
    |> validate_number(:version, greater_than: 0)
    |> validate_template_variables()
    |> validate_variables_schema()
    |> unique_constraint([:slug, :version])
    |> trim_fields()
  end

  @doc """
  Creates a changeset for creating a new version of an existing prompt.

  ## Parameters

    - `base_prompt` - Existing prompt to version from
    - `attrs` - New attributes for the version

  ## Returns

    - Ecto changeset for new version

  """
  @spec version_changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes version changeset.

    iex> PrismaticCore.Schema.LLM.Prompt.version_changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.LLM.Prompt.version_changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.LLM.Prompt.version_changeset(arg_3, %{})
    result
  """
  def version_changeset(base_prompt, attrs) do
    new_version = base_prompt.version + 1

    base_attrs = %{
      slug: base_prompt.slug,
      name: base_prompt.name,
      description: base_prompt.description,
      template: base_prompt.template,
      variables: base_prompt.variables,
      category: base_prompt.category,
      version: new_version,
      metadata: base_prompt.metadata
    }

    merged_attrs = Map.merge(base_attrs, attrs)

    changeset(%__MODULE__{}, merged_attrs)
  end

  @doc """
  Renders a prompt template with provided variables.

  ## Parameters

    - `prompt` - Prompt struct with template
    - `variables` - Map of variable values

  ## Returns

    - `{:ok, rendered_text}` or `{:error, reason}`

  ## Examples

      prompt = %PrismaticCore.Schema.LLM.Prompt{
        template: "Analyze {{data_type}}: {{content}}"
      }

      {:ok, rendered} = PrismaticCore.Schema.LLM.Prompt.render(prompt, %{
        data_type: "user behavior",
        content: "User clicked 5 times"
      })

      # rendered = "Analyze user behavior: User clicked 5 times"

  """
  @spec render(t(), map()) :: {:ok, String.t()} | {:error, String.t()}
  def render(%__MODULE__{template: template, variables: variable_schema}, variables) do
    case validate_render_variables(variable_schema, variables) do
      :ok ->
        rendered = render_template(template, variables)
        {:ok, rendered}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Extracts variable names from a template string.

  ## Parameters

    - `template` - Template string with {{variable}} placeholders

  ## Returns

    - List of variable names

  ## Examples

      variables = PrismaticCore.Schema.LLM.Prompt.extract_variables(
        "Analyze {{data_type}} from {{source}}: {{content}}"
      )
      # => ["data_type", "source", "content"]

  """
  @spec extract_variables(String.t()) :: [String.t()]
  @doc """
  Executes extract variables.

    iex> PrismaticCore.Schema.LLM.Prompt.extract_variables(arg_1)
    result

    iex> PrismaticCore.Schema.LLM.Prompt.extract_variables(arg_2)
    result

    iex> PrismaticCore.Schema.LLM.Prompt.extract_variables(arg_3)
    result
  """
  def extract_variables(template) when is_binary(template) do
    Regex.scan(~r/\{\{([^}]+)\}\}/, template, capture: :all_but_first)
    |> List.flatten()
    |> Enum.map(&String.trim/1)
    |> Enum.uniq()
  end

  @doc """
  Validates that a variable schema is well-formed.

  ## Parameters

    - `variables` - Variables schema map

  ## Returns

    - `:ok` or `{:error, reason}`

  ## Examples

      result = PrismaticCore.Schema.LLM.Prompt.validate_variables_schema(%{
        user_id: %{type: "string", required: true},
        limit: %{type: "integer", required: false, default: 10}
      })

  """
  @spec validate_variables_schema_data(map()) :: :ok | {:error, String.t()}
  @doc """
  Validates variables schema data given variables.

    iex> PrismaticCore.Schema.LLM.Prompt.validate_variables_schema_data(arg_1)
    {:ok, validated}

    iex> PrismaticCore.Schema.LLM.Prompt.validate_variables_schema_data(arg_2)
    {:ok, validated}

    iex> PrismaticCore.Schema.LLM.Prompt.validate_variables_schema_data(arg_3)
    {:ok, validated}
  """
  def validate_variables_schema_data(variables) when is_map(variables) do
    variables
    |> Enum.reduce_while(:ok, fn {name, schema}, _acc ->
      case validate_variable_schema(name, schema) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  @doc """
  Gets all available prompt categories.

  ## Returns

    - List of category atoms

  """
  @spec categories() :: [category()]
  def categories do
    [:osint, :analysis, :coordination, :generation, :classification, :extraction]
  end

  @doc """
  Creates a deterministic UUID for a prompt based on slug and version.

  ## Parameters

    - `slug` - Prompt slug
    - `version` - Prompt version

  ## Returns

    - UUID string

  """
  @spec deterministic_id(String.t(), integer()) :: String.t()
  @doc """
  Executes deterministic id.

    iex> PrismaticCore.Schema.LLM.Prompt.deterministic_id(arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.LLM.Prompt.deterministic_id(arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.LLM.Prompt.deterministic_id(arg_3, arg_3)
    result
  """
  def deterministic_id(slug, version) do
    PrismaticCore.Utils.UUID.from_prompt(slug, version)
  end

  # Private helper functions

  defp trim_fields(changeset) do
    changeset
    |> trim_field(:slug)
    |> trim_field(:name)
    |> trim_field(:description)
    |> trim_field(:template)
  end

  defp trim_field(changeset, field) do
    case get_change(changeset, field) do
      nil -> changeset
      value when is_binary(value) -> put_change(changeset, field, String.trim(value))
      _ -> changeset
    end
  end

  defp validate_template_variables(changeset) do
    template = get_field(changeset, :template)
    variables = get_field(changeset, :variables, %{})

    if template do
      template_vars = extract_variables(template)
      schema_vars = Map.keys(variables) |> Enum.map(&to_string/1)

      missing_in_schema = template_vars -- schema_vars
      extra_in_schema = schema_vars -- template_vars

      errors = []

      errors =
        if missing_in_schema != [] do
          ["Variables used in template but not defined in schema: #{Enum.join(missing_in_schema, ", ")}" | errors]
        else
          errors
        end

      errors =
        if extra_in_schema != [] do
          ["Variables defined in schema but not used in template: #{Enum.join(extra_in_schema, ", ")}" | errors]
        else
          errors
        end

      if errors != [] do
        add_error(changeset, :template, Enum.join(errors, "; "))
      else
        changeset
      end
    else
      changeset
    end
  end

  defp validate_variables_schema(changeset) do
    validate_change(changeset, :variables, fn :variables, variables ->
      case validate_variables_schema_data(variables) do
        :ok -> []
        {:error, reason} -> [variables: reason]
      end
    end)
  end

  defp validate_variable_schema(name, schema) when is_map(schema) do
    required_fields = ["type"]
    optional_fields = ["required", "default", "description", "enum"]
    all_allowed_fields = required_fields ++ optional_fields

    schema_keys = Map.keys(schema) |> Enum.map(&to_string/1)

    # Check required fields
    missing_required = required_fields -- schema_keys

    if missing_required != [] do
      {:error, "Variable '#{name}' missing required fields: #{Enum.join(missing_required, ", ")}"}
    else
      # Check for unknown fields
      unknown_fields = schema_keys -- all_allowed_fields

      if unknown_fields != [] do
        {:error, "Variable '#{name}' has unknown fields: #{Enum.join(unknown_fields, ", ")}"}
      else
        # Validate type
        validate_variable_type(name, schema)
      end
    end
  end

  defp validate_variable_schema(name, _schema) do
    {:error, "Variable '#{name}' schema must be a map"}
  end

  defp validate_variable_type(name, schema) do
    type = Map.get(schema, "type") || Map.get(schema, :type)
    valid_types = ["string", "integer", "float", "boolean", "array", "object"]

    if type in valid_types do
      :ok
    else
      {:error, "Variable '#{name}' has invalid type '#{type}'. Valid types: #{Enum.join(valid_types, ", ")}"}
    end
  end

  defp validate_render_variables(variable_schema, variables) do
    variable_schema
    |> Enum.reduce_while(:ok, fn {name, schema}, _acc ->
      name_str = to_string(name)
      value = Map.get(variables, name) || Map.get(variables, name_str)

      required = Map.get(schema, "required", true)

      cond do
        is_nil(value) and required ->
          {:halt, {:error, "Required variable '#{name}' is missing"}}

        is_nil(value) ->
          {:cont, :ok}

        true ->
          case validate_variable_value(name, value, schema) do
            :ok -> {:cont, :ok}
            {:error, reason} -> {:halt, {:error, reason}}
          end
      end
    end)
  end

  defp validate_variable_value(name, value, schema) do
    type = Map.get(schema, "type")

    case {type, value} do
      {"string", v} when is_binary(v) -> :ok
      {"integer", v} when is_integer(v) -> :ok
      {"float", v} when is_float(v) or is_integer(v) -> :ok
      {"boolean", v} when is_boolean(v) -> :ok
      {"array", v} when is_list(v) -> :ok
      {"object", v} when is_map(v) -> :ok
      {expected_type, _} -> {:error, "Variable '#{name}' must be of type #{expected_type}"}
    end
  end

  defp render_template(template, variables) do
    variables
    |> Enum.reduce(template, fn {key, value}, acc ->
      key_str = to_string(key)
      value_str = to_string(value)
      String.replace(acc, "{{#{key_str}}}", value_str)
    end)
  end
end
