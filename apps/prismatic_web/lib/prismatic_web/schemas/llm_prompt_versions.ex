defmodule PrismaticWeb.Schemas.LlmPromptVersions do
  @moduledoc """
  Schema for LLM prompt versions.

  Stores immutable version history of prompts for auditing and rollback capabilities.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "llm_prompt_versions" do
    field(:version, :string)
    field(:checksum, :string)
    field(:author, :string)
    field(:message, :string)
    field(:content, :string)
    field(:metadata, :map, default: %{})

    belongs_to(:prompt, PrismaticWeb.Schemas.LlmPrompts, foreign_key: :prompt_id)

    field(:created_at, :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(version, attrs) do
    version
    |> cast(attrs, [:prompt_id, :version, :checksum, :author, :message, :content, :metadata, :created_at])
    |> validate_required([:prompt_id, :version, :checksum, :content])
    |> validate_format(:version, ~r/^\d+\.\d+\.\d+$/, message: "must be semver format (e.g., 1.0.0)")
    |> unique_constraint([:prompt_id, :version], name: :llm_prompt_versions_prompt_id_version_index)
    |> put_timestamp()
  end

  defp put_timestamp(changeset) do
    case get_field(changeset, :created_at) do
      nil ->
        put_change(
          changeset,
          :created_at,
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        )

      _ ->
        changeset
    end
  end
end
