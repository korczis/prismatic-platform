defmodule PrismaticWeb.Schemas.LlmPrompts do
  @moduledoc """
  Schema for LLM Prompts - versioned prompt templates with metadata.

  Prompts are reusable templates that can be used across agents and conversations,
  with versioning support and rich metadata including ADR references.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmRuns

  @type status :: :draft | :stable | :deprecated
  @type t :: %__MODULE__{
          id: String.t(),
          slug: String.t(),
          version: integer(),
          title: String.t(),
          front_matter: map(),
          body: String.t(),
          status: status(),
          agents: [LlmAgents.t()],
          runs: [LlmRuns.t()],
          inserted_at: NaiveDateTime.t(),
          updated_at: NaiveDateTime.t()
        }

  @derive {Jason.Encoder, except: [:__meta__, :agents, :runs]}
  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_prompts" do
    field(:slug, :string)
    field(:version, :integer, default: 1)
    field(:title, :string)
    field(:front_matter, :map, default: %{})
    field(:body, :string)
    field(:status, Ecto.Enum, values: [:draft, :stable, :deprecated], default: :draft)

    has_many(:agents, LlmAgents, foreign_key: :system_prompt_id)
    has_many(:runs, LlmRuns, foreign_key: :prompt_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a prompt.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(prompt, attrs) do
    prompt
    |> cast(attrs, [:slug, :version, :title, :front_matter, :body, :status])
    |> validate_required([:slug, :title, :body])
    |> validate_length(:slug, min: 1, max: 100)
    |> validate_length(:title, min: 1, max: 255)
    |> validate_length(:body, min: 1, max: 50_000)
    |> validate_number(:version, greater_than: 0)
    |> validate_slug_format()
    |> validate_front_matter()
    |> unique_constraint([:slug, :version])
  end

  defp validate_slug_format(changeset) do
    validate_change(changeset, :slug, fn :slug, slug ->
      if slug =~ ~r/^[a-z0-9_-]+$/ do
        []
      else
        [slug: "must contain only lowercase letters, numbers, underscores, and hyphens"]
      end
    end)
  end

  defp validate_front_matter(changeset) do
    validate_change(changeset, :front_matter, fn :front_matter, front_matter ->
      case front_matter do
        %{} = map ->
          errors =
            []
            |> validate_fm_field(map, "role", &is_binary/1)
            |> validate_fm_field(map, "params", &is_map/1)
            |> validate_fm_field(map, "guards", &is_list/1)
            |> validate_fm_field(map, "adr_refs", &is_list/1)

          if Enum.empty?(errors), do: [], else: [front_matter: "contains invalid fields"]

        _ ->
          [front_matter: "must be a map"]
      end
    end)
  end

  defp validate_fm_field(errors, map, field, validator) do
    case Map.get(map, field) do
      nil -> errors
      value -> if validator.(value), do: errors, else: ["#{field} is invalid" | errors]
    end
  end
end
