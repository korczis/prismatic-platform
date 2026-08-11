defmodule Prismatic.Repo.Migrations.CreateUsersTable do
  use Ecto.Migration

  def change do
    create table(:users, primary_key: false) do
      add(:id, :binary_id, primary_key: true, null: false)
      add(:email, :string, null: false)
      add(:hashed_password, :string, null: false)
      add(:name, :string, null: false)
      add(:role, :string, null: false, default: "user")

      # Email verification
      add(:confirmed_at, :utc_datetime)
      add(:confirmation_token, :string)

      # Password reset
      add(:reset_password_token, :string)
      add(:reset_password_sent_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    # Indexes for performance and uniqueness
    create(unique_index(:users, [:email]))
    create(index(:users, [:role]))
    create(index(:users, [:confirmed_at]))
    create(index(:users, [:confirmation_token]))
    create(index(:users, [:reset_password_token]))
  end
end
