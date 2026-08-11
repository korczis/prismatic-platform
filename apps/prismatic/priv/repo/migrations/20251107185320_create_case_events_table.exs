defmodule Prismatic.Repo.Migrations.CreateCaseEventsTable do
  use Ecto.Migration

  def change do
    create table(:case_events) do
      add(:case_id, :text, null: false)
      add(:agent, :text, null: false)
      add(:type, :text, null: false)
      add(:data, :map, null: false, default: %{})
      add(:ts, :utc_datetime, null: false)
      add(:event_uid, :text, null: false)

      timestamps()
    end

    # Indexes for efficient querying
    create(index(:case_events, [:case_id]))
    create(index(:case_events, [:case_id, :ts]))
    create(index(:case_events, [:type]))
    create(index(:case_events, [:ts]))

    # Unique constraint for idempotence
    create(unique_index(:case_events, [:event_uid]))
  end
end
