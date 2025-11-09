defmodule Prismatic.Repo.Migrations.AddPersonRelationshipForeignKeys do
  use Ecto.Migration

  @moduledoc """
  Resolves PLAT-1179, PLAT-1180, PLAT-1181 by adding proper foreign key associations
  for person relationships and investigation events.

  This migration enables:
  - Bidirectional person-to-person relationships
  - Investigation event tracking per person
  - Efficient queries for relationship graphs
  """

  def change do
    # PLAT-1179: Add source_id foreign key to PersonRelationship
    # (table may already exist from previous migrations)
    alter table(:osint_person_relationships) do
      # Add source_id if not exists (handle idempotent migration)
      add_if_not_exists :source_id, references(:osint_persons, type: :binary_id, on_delete: :delete_all)
      add_if_not_exists :target_id, references(:osint_persons, type: :binary_id, on_delete: :delete_all)
    end

    # Create indexes for efficient relationship queries
    create_if_not_exists index(:osint_person_relationships, [:source_id])
    create_if_not_exists index(:osint_person_relationships, [:target_id])
    create_if_not_exists index(:osint_person_relationships, [:source_id, :target_id])

    # PLAT-1181: Add person_id foreign key to InvestigationEvent
    alter table(:osint_investigation_events) do
      add_if_not_exists :person_id, references(:osint_persons, type: :binary_id, on_delete: :delete_all)
    end

    create_if_not_exists index(:osint_investigation_events, [:person_id])
    create_if_not_exists index(:osint_investigation_events, [:person_id, :inserted_at])
  end
end
