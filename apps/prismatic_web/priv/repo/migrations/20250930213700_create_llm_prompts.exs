defmodule PrismaticWeb.Repo.Migrations.CreateLlmPrompts do
  @moduledoc false
  use Ecto.Migration

  def change do
    create table(:llm_prompts, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Core fields
      add(:slug, :string, null: false)
      add(:version, :integer, default: 1, null: false)
      add(:title, :string, null: false)
      add(:body, :text, null: false)

      # Metadata
      add(:front_matter, :map, default: "{}")
      add(:status, :string, default: "draft", null: false)

      timestamps(type: :utc_datetime)
    end

    # Unique constraint: one version per slug
    create(unique_index(:llm_prompts, [:slug, :version]))

    # Core indexes
    create(index(:llm_prompts, [:slug]))
    create(index(:llm_prompts, [:status]))
    create(index(:llm_prompts, [:inserted_at]))
  end
end
