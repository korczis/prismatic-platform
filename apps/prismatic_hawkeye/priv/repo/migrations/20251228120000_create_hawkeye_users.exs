defmodule PrismaticHawkeye.Repo.Migrations.CreateHawkeyeUsers do
  @moduledoc """
  Creates hawkeye_users table for isolated Hawkeye authentication.

  This table is completely separate from the main users table to maintain
  hard isolation between Hawkeye (4001) and Prismatic (4000).
  """
  use Ecto.Migration

  def up do
    create table(:hawkeye_users, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:email, :string, null: false)
      add(:hashed_password, :string, null: false)
      add(:confirmed_at, :naive_datetime)

      timestamps(type: :utc_datetime)
    end

    # Unique index on email for case-insensitive lookups
    create unique_index(:hawkeye_users, [:email])

    # Index on confirmed_at for filtering confirmed users
    create index(:hawkeye_users, [:confirmed_at])
  end

  def down do
    drop table(:hawkeye_users)
  end
end
