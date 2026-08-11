defmodule Prismatic.Repo.Migrations.CreateWorkspaceTrackingKeys do
  use Ecto.Migration

  def change do
    create table(:workspace_tracking_keys) do
      add(:workspace_id, :string, null: false)
      add(:tracking_key, :string, null: false)
      add(:name, :string)
      add(:active, :boolean, default: true, null: false)
      add(:last_used_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    create(unique_index(:workspace_tracking_keys, [:tracking_key]))
    create(index(:workspace_tracking_keys, [:workspace_id]))
    create(index(:workspace_tracking_keys, [:active]))
    create(index(:workspace_tracking_keys, [:last_used_at]))
  end
end
