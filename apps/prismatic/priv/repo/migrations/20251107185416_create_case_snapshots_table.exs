defmodule Prismatic.Repo.Migrations.CreateCaseSnapshotsTable do
  use Ecto.Migration

  def change do
    create table(:case_snapshots) do
      add(:case_id, :text, null: false)
      add(:seq, :integer, null: false)
      add(:payload, :binary, null: false)
      add(:ts, :utc_datetime, null: false)
      add(:event_count, :integer, null: false, default: 0)
      add(:checksum, :text, null: false)

      timestamps()
    end

    # Indexes for efficient querying
    create(index(:case_snapshots, [:case_id]))

    # Unique constraint for case_id + sequence (this serves as both index and constraint)
    create(unique_index(:case_snapshots, [:case_id, :seq]))
  end
end
