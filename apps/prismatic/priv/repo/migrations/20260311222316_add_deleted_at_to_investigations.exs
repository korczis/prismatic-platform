defmodule Prismatic.Repo.Migrations.AddDeletedAtToInvestigations do
  use Ecto.Migration

  def change do
    alter table(:investigations) do
      add_if_not_exists :deleted_at, :utc_datetime
      add_if_not_exists :archived_at, :utc_datetime
    end

    create_if_not_exists index(:investigations, [:deleted_at])
    create_if_not_exists index(:investigations, [:archived_at])
  end
end
