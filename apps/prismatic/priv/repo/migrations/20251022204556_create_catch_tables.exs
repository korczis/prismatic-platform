defmodule Prismatic.Repo.Migrations.CreateCatchTables do
  use Ecto.Migration

  def change do
    # Cases table
    create table(:catch_cases, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:title, :string, null: false)
      add(:note, :text)
      add(:status, :string, null: false, default: "open")
      add(:consent, :boolean, null: false, default: false)
      add(:consent_text, :text)
      add(:created_by, :binary_id)

      timestamps()
    end

    create(index(:catch_cases, [:created_by]))
    create(index(:catch_cases, [:status]))
    create(index(:catch_cases, [:inserted_at]))

    # Evidence table
    create table(:catch_evidence, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:case_id, references(:catch_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:type, :string, null: false)
      add(:source_url, :text)
      add(:file_key, :text)
      add(:sha256, :string)
      add(:meta, :map)
      add(:extracted_text, :text)

      timestamps()
    end

    create(index(:catch_evidence, [:case_id]))
    create(index(:catch_evidence, [:sha256]))
    create(index(:catch_evidence, [:type]))
    create(index(:catch_evidence, [:inserted_at]))

    # GIN index for full-text search on extracted_text (PostgreSQL specific)
    execute(
      "CREATE INDEX catch_evidence_extracted_text_idx ON catch_evidence USING gin(to_tsvector('english', extracted_text))",
      "DROP INDEX catch_evidence_extracted_text_idx"
    )

    # Manifests table
    create table(:catch_manifests, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:case_id, references(:catch_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:version, :integer, null: false, default: 1)
      add(:body, :map, null: false)
      add(:signature, :text)

      # Only inserted_at timestamp (no updates for audit trail)
      add(:inserted_at, :naive_datetime, null: false)
    end

    create(index(:catch_manifests, [:case_id]))
    create(index(:catch_manifests, [:case_id, :inserted_at]))
  end
end
