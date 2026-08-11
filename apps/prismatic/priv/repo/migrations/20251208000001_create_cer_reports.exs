defmodule PrismaticCer.Repo.Migrations.CreateCerReports do
  use Ecto.Migration

  def change do
    create table(:cer_reports, primary_key: false) do
      # Primary key
      add(:id, :uuid, primary_key: true, default: fragment("gen_random_uuid()"))

      # Identifikátory
      add(:case_id, :string, size: 255, null: false)
      add(:ico, :string, size: 8)

      # Typ auditu
      add(:audit_type, :string, size: 50, null: false)
      add(:depth, :string, size: 20)

      # Metadata (JSONB pro flexibilitu)
      add(:metadata, :map, null: false, default: %{})

      # Report obsah
      add(:html_report, :text, null: false)
      add(:json_report, :map)

      # Timestamps
      timestamps(type: :utc_datetime)
    end

    # Unique constraint na case_id (každý report je unikátní)
    create(unique_index(:cer_reports, [:case_id]))

    # Indexy pro rychlé vyhledávání
    create(index(:cer_reports, [:ico]))
    create(index(:cer_reports, [:audit_type]))
    create(index(:cer_reports, [:inserted_at]))

    # GIN index pro JSONB metadata (podporuje dotazy do JSON struktury)
    execute(
      "CREATE INDEX cer_reports_metadata_gin_idx ON cer_reports USING gin(metadata)",
      "DROP INDEX cer_reports_metadata_gin_idx"
    )
  end
end
