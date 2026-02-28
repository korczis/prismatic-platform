defmodule Prismatic.Prompts.Prompt do
  @moduledoc """
  Ecto schema for prompts table.

  Represents a prompt template that can be executed with different variables.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          slug: String.t(),
          description: String.t() | nil,
          scope: String.t(),
          tags: [String.t()],
          created_by: String.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "prompts" do
    field :name, :string
    field :slug, :string
    field :description, :string
    field :scope, :string
    field :tags, {:array, :string}
    field :created_by, :binary_id

    timestamps()
  end

  @doc """
  Changeset for creating and updating prompts.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(prompt, attrs) do
    prompt
    |> cast(attrs, [:name, :slug, :description, :scope, :tags, :created_by])
    |> validate_required([:name, :slug, :scope])
    |> validate_inclusion(:scope, ["private", "workspace"])
    |> unique_constraint(:slug)
  end

  @doc """
  Create a prompt with auto-generated slug if not provided.
  """
  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> maybe_generate_slug()
  end

  defp maybe_generate_slug(changeset) do
    case get_field(changeset, :slug) do
      nil ->
        name = get_field(changeset, :name)

        if name do
          slug =
            name
            |> String.downcase()
            |> String.replace(~r/[^a-z0-9\s]/, "")
            |> String.replace(~r/\s+/, "-")
            |> String.trim("-")

          put_change(changeset, :slug, slug)
        else
          changeset
        end

      _ ->
        changeset
    end
  end
end
