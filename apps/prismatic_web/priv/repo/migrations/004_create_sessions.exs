defmodule PrismaticWeb.Repo.Migrations.CreateSessions do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:sessions) do
      add(:token, :string, null: false)
      add(:data, :map, default: %{})
      add(:expires_at, :naive_datetime)
      add(:user_id, references(:users, on_delete: :delete_all), null: false)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(unique_index(:sessions, [:token]))
    create_if_not_exists(index(:sessions, [:user_id]))
  end
end
