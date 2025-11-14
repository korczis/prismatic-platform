defmodule PrismaticWeb.Repo.Migrations.FixSessionsBinaryId do
  @moduledoc false
  use Ecto.Migration

  def up do
    # Drop existing sessions table
    drop_if_exists(table(:sessions))

    # Recreate with binary_id primary key
    create table(:sessions, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:token, :string, null: false)
      add(:data, :map, default: %{})
      add(:expires_at, :naive_datetime)
      add(:user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false)

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:sessions, [:token]))
    create(index(:sessions, [:user_id]))
  end

  def down do
    # Drop binary_id version
    drop(table(:sessions))

    # Recreate original integer version
    create table(:sessions) do
      add(:token, :string, null: false)
      add(:data, :map, default: %{})
      add(:expires_at, :naive_datetime)
      add(:user_id, references(:users, on_delete: :delete_all), null: false)

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:sessions, [:token]))
    create(index(:sessions, [:user_id]))
  end
end
