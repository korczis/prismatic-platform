defmodule Prismatic.Repo.Migrations.CreateOsintInvestigationsStub do
  use Ecto.Migration

  def change do
    # Stub table to satisfy foreign key constraints from old migrations
    # This table is not used by the DD MVP but is referenced by legacy Czech OSINT tables
    create table(:osint_investigations, primary_key: false) do
      add :id, :uuid, primary_key: true
      timestamps()
    end
  end
end
