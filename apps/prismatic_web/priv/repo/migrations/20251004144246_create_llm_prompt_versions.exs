defmodule PrismaticWeb.Repo.Migrations.CreateLlmPromptVersions do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:llm_prompt_versions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Foreign key to prompts table
      add(:prompt_id, references(:llm_prompts, type: :binary_id, on_delete: :delete_all), null: false)

      # Version information
      add(:version, :string, null: false)
      add(:checksum, :string, null: false)
      add(:author, :string)
      add(:message, :string)

      # Content snapshot
      add(:content, :text, null: false)
      add(:metadata, :map, default: "{}")

      # Timestamp
      add(:created_at, :utc_datetime, null: false)
    end

    # Unique constraint: one version number per prompt
    create(
      unique_index(:llm_prompt_versions, [:prompt_id, :version], name: :llm_prompt_versions_prompt_id_version_index)
    )

    # Core indexes
    create_if_not_exists(index(:llm_prompt_versions, [:prompt_id]))
    create_if_not_exists(index(:llm_prompt_versions, [:version]))
    create_if_not_exists(index(:llm_prompt_versions, [:created_at]))
    create_if_not_exists(index(:llm_prompt_versions, [:checksum]))
  end
end
