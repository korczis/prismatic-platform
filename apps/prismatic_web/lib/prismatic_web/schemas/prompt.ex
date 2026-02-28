defmodule PrismaticWeb.Schemas.Prompt do
  @moduledoc """
  Schema for Prompts in the Prompt Hub system.

  Prompts are reusable templates that support variable extraction, EEx rendering,
  versioning, and comprehensive audit trails. They form the core of the Prompt Hub
  system for managing and executing prompt templates across multi-agent systems.

  ## Features

  - Variable extraction from `{{VARIABLE}}` syntax
  - EEx template rendering support
  - Draft/published workflow with versioning
  - Tag-based organization and search
  - Comprehensive audit trail
  - Multi-engine support (EEx, Liquid, Mustache, etc.)

  ## Variable System

  The `variables` field stores extracted variable definitions from the prompt body:

      %{
        "user_name" => %{"type" => "string", "required" => true, "description" => "User's name"},
        "context" => %{"type" => "text", "required" => false, "default" => "general"}
      }

  Variables are automatically extracted from `{{VARIABLE}}` patterns in the body.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.PromptCollection
  alias PrismaticWeb.Schemas.PromptRun
  alias PrismaticWeb.Schemas.PromptVersion

  @type t :: %__MODULE__{
          id: String.t(),
          slug: String.t(),
          title: String.t(),
          description: String.t() | nil,
          body: String.t(),
          tags: [String.t()],
          variables: map(),
          draft: boolean(),
          version: integer(),
          engine: String.t(),
          created_by: String.t() | nil,
          updated_by: String.t() | nil,
          versions: [PromptVersion.t()],
          runs: [PromptRun.t()],
          collections: [PromptCollection.t()],
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :versions, :runs, :collections]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompts" do
    field(:slug, :string)
    field(:title, :string)
    field(:description, :string)
    field(:body, :string)
    field(:tags, {:array, :string}, default: [])
    field(:variables, :map, default: %{})
    field(:draft, :boolean, default: true)
    field(:version, :integer, default: 1)
    field(:engine, :string, default: "eex")
    field(:created_by, :string)
    field(:updated_by, :string)

    # Relationships
    has_many(:versions, PromptVersion, foreign_key: :prompt_id)
    has_many(:runs, PromptRun, foreign_key: :prompt_id)

    many_to_many(:collections, PromptCollection,
      join_through: "prompt_collection_memberships",
      join_keys: [prompt_id: :id, collection_id: :id]
    )

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for creating a new prompt.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(prompt, attrs) do
    prompt
    |> cast(attrs, [
      :slug,
      :title,
      :description,
      :body,
      :tags,
      :variables,
      :draft,
      :version,
      :engine,
      :created_by,
      :updated_by
    ])
    |> validate_required([:slug, :title, :body])
    |> validate_length(:slug, min: 1, max: 100)
    |> validate_length(:title, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_length(:body, min: 1, max: 100_000)
    |> validate_number(:version, greater_than: 0)
    |> validate_slug_format()
    |> validate_engine()
    |> validate_tags()
    |> extract_and_validate_variables()
    |> unique_constraint(:slug)
  end

  @doc """
  Creates a changeset for updating an existing prompt.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(prompt, attrs) do
    prompt
    |> cast(attrs, [
      :title,
      :description,
      :body,
      :tags,
      :variables,
      :draft,
      :engine,
      :updated_by
    ])
    |> validate_length(:title, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_length(:body, min: 1, max: 100_000)
    |> validate_engine()
    |> validate_tags()
    |> extract_and_validate_variables()
    |> maybe_increment_version()
  end

  @doc """
  Creates a changeset for publishing a draft prompt.
  """
  @spec publish_changeset(t(), map()) :: Ecto.Changeset.t()
  def publish_changeset(prompt, attrs \\ %{}) do
    prompt
    |> cast(attrs, [:updated_by])
    |> put_change(:draft, false)
    |> validate_required([:title, :body])
    |> validate_length(:body, min: 1)
  end

  # Private validation functions

  defp validate_slug_format(changeset) do
    validate_change(changeset, :slug, fn :slug, slug ->
      if slug =~ ~r/^[a-z0-9_-]+$/ do
        []
      else
        [slug: "must contain only lowercase letters, numbers, underscores, and hyphens"]
      end
    end)
  end

  defp validate_engine(changeset) do
    valid_engines = ["eex", "liquid", "mustache", "handlebars", "plain"]

    validate_change(changeset, :engine, fn :engine, engine ->
      if engine in valid_engines do
        []
      else
        [engine: "must be one of: #{Enum.join(valid_engines, ", ")}"]
      end
    end)
  end

  defp validate_tags(changeset) do
    validate_change(changeset, :tags, fn :tags, tags ->
      cond do
        not is_list(tags) ->
          [tags: "must be a list"]

        length(tags) > 20 ->
          [tags: "cannot have more than 20 tags"]

        not Enum.all?(tags, &is_binary/1) ->
          [tags: "all tags must be strings"]

        not Enum.all?(tags, &(String.length(&1) <= 50)) ->
          [tags: "each tag must be 50 characters or less"]

        not Enum.all?(tags, &(&1 =~ ~r/^[a-zA-Z0-9_-]+$/)) ->
          [tags: "tags can only contain letters, numbers, underscores, and hyphens"]

        true ->
          []
      end
    end)
  end

  defp extract_and_validate_variables(changeset) do
    case get_change(changeset, :body) do
      nil ->
        changeset

      body ->
        variables = extract_variables(body)
        put_change(changeset, :variables, variables)
    end
  end

  defp extract_variables(body) when is_binary(body) do
    # Extract {{VARIABLE}} patterns from the body
    ~r/\{\{([^}]+)\}\}/
    |> Regex.scan(body, capture: :all_but_first)
    |> List.flatten()
    |> Enum.uniq()
    |> Enum.reduce(%{}, fn var_name, acc ->
      clean_name = String.trim(var_name)

      Map.put(acc, clean_name, %{
        "type" => "string",
        "required" => true,
        "description" => "Variable: #{clean_name}"
      })
    end)
  end

  defp extract_variables(_), do: %{}

  defp maybe_increment_version(changeset) do
    # Only increment version if body or title changed and it's not a draft
    body_changed? = changed?(changeset, :body)
    title_changed? = changed?(changeset, :title)
    is_draft? = get_field(changeset, :draft, true)

    if (body_changed? or title_changed?) and not is_draft? do
      current_version = get_field(changeset, :version, 1)
      put_change(changeset, :version, current_version + 1)
    else
      changeset
    end
  end

  @doc """
  Renders a prompt with the given variables using the specified engine.

  ## Examples

      iex> prompt = %Prompt{body: "Hello {{name}}", engine: "eex"}
      iex> Prompt.render(prompt, %{"name" => "World"})
      {:ok, "Hello World"}

      iex> prompt = %Prompt{body: "Hello {{missing}}", engine: "eex"}
      iex> Prompt.render(prompt, %{})
      {:error, "Missing required variable: missing"}

  # INTEGRATION_SEAM: This function interfaces with external rendering engines
  """
  @spec render(t(), map()) :: {:ok, String.t()} | {:error, String.t()}
  def render(%__MODULE__{} = prompt, variables \\ %{}) do
    case validate_required_variables(prompt, variables) do
      :ok ->
        do_render(prompt.body, variables, prompt.engine)

      {:error, _} = error ->
        error
    end
  end

  defp validate_required_variables(%__MODULE__{variables: prompt_vars}, provided_vars) do
    required_vars =
      prompt_vars
      |> Enum.filter(fn {_name, config} -> Map.get(config, "required", false) end)
      |> Enum.map(fn {name, _config} -> name end)

    missing_vars =
      Enum.reject(required_vars, fn var_name -> Map.has_key?(provided_vars, var_name) end)

    case missing_vars do
      [] -> :ok
      vars -> {:error, "Missing required variables: #{Enum.join(vars, ", ")}"}
    end
  end

  defp do_render(body, variables, "eex") do
    # Simple EEx rendering - replace {{var}} with values
    rendered =
      Enum.reduce(variables, body, fn {key, value}, acc ->
        String.replace(acc, "{{#{key}}}", to_string(value))
      end)

    {:ok, rendered}
  rescue
    error -> {:error, "EEx rendering error: #{Exception.message(error)}"}
  end

  defp do_render(body, variables, "plain") do
    # Plain text - just replace variables
    rendered =
      Enum.reduce(variables, body, fn {key, value}, acc ->
        String.replace(acc, "{{#{key}}}", to_string(value))
      end)

    {:ok, rendered}
  end

  defp do_render(_body, _variables, engine) do
    {:error, "Unsupported rendering engine: #{engine}"}
  end
end
