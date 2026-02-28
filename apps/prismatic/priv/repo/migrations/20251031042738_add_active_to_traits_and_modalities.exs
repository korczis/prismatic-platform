defmodule Prismatic.Repo.Migrations.AddActiveToTraitsAndModalities do
  use Ecto.Migration

  def change do
    alter table(:traits) do
      add :active, :boolean, default: true, null: false
    end

    alter table(:modalities) do
      add :active, :boolean, default: true, null: false
    end
  end
end
