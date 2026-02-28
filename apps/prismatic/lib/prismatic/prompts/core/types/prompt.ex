defmodule Prismatic.Prompts.Core.Types.Prompt do
  @moduledoc """
  Core prompt structure with metadata, parameters, and composition.

  Follows TOML front-matter standards for documentation.
  """

  @type param_type :: :string | :integer | :float | :boolean | :enum | :list | :map

  @type param_constraint :: %{
          optional(:regex) => Regex.t(),
          optional(:min) => number(),
          optional(:max) => number(),
          optional(:enum_values) => [term()],
          optional(:custom_validator) => function()
        }

  @type param_def :: %{
          type: param_type(),
          required: boolean(),
          default: term(),
          description: String.t(),
          constraints: param_constraint()
        }

  @type overlay_type :: :persona | :trait | :modality | :environment | :mode

  @type overlay :: %{
          type: overlay_type(),
          id: String.t(),
          weight: float()
        }

  @type constraint_type :: :safety | :policy | :style | :length | :custom

  @type constraint :: %{
          type: constraint_type(),
          rule: String.t(),
          severity: :error | :warning | :info,
          message: String.t()
        }

  @type fragment_ref :: %{
          id: String.t(),
          order: integer(),
          params: map()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          title: String.t(),
          description: String.t(),
          tags: [String.t()],
          audience: [String.t()],
          status: :draft | :published | :archived,
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          params: %{String.t() => param_def()},
          fragments: [fragment_ref()],
          overlays: [overlay()],
          constraints: [constraint()],
          content: String.t(),
          metadata: map()
        }

  @enforce_keys [:id, :title, :content]
  defstruct [
    :id,
    :title,
    :description,
    :content,
    tags: [],
    audience: [],
    status: :draft,
    created_at: nil,
    updated_at: nil,
    params: %{},
    fragments: [],
    overlays: [],
    constraints: [],
    metadata: %{}
  ]

  @doc """
  Creates a new prompt with default values.

  ## Examples

      iex> prompt = Prismatic.Prompts.Core.Types.Prompt.new("test", "Test Prompt", "Hello {{name}}")
      iex> prompt.id
      "test"
      iex> prompt.status
      :draft

  """
  @spec new(String.t(), String.t(), String.t()) :: t()
  def new(id, title, content) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %__MODULE__{
      id: id,
      title: title,
      content: content,
      created_at: now,
      updated_at: now
    }
  end

  @doc """
  Validates prompt structure and required fields.
  """
  @spec validate(t()) :: {:ok, t()} | {:error, [String.t()]}
  def validate(%__MODULE__{} = prompt) do
    errors = []

    errors = if String.trim(prompt.id) == "", do: ["ID cannot be blank" | errors], else: errors

    errors =
      if String.trim(prompt.title) == "", do: ["Title cannot be blank" | errors], else: errors

    errors =
      if String.trim(prompt.content) == "",
        do: ["Content cannot be blank" | errors],
        else: errors

    case errors do
      [] -> {:ok, prompt}
      _ -> {:error, Enum.reverse(errors)}
    end
  end
end
