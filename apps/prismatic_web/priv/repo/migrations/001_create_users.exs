defmodule PrismaticWeb.Repo.Migrations.CreateUsers do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:users, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:email, :string, null: false)
      add(:hashed_password, :string)
      add(:confirmed_at, :naive_datetime)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(unique_index(:users, [:email]))
  end
end
