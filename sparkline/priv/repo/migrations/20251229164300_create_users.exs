defmodule Sparkline.Repo.Migrations.CreateUsers do
  use Ecto.Migration

  def change do
    # Create extensions
    execute "CREATE EXTENSION IF NOT EXISTS citext", ""
    execute "CREATE EXTENSION IF NOT EXISTS pgcrypto", ""

    # Users table
    create table(:users, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :email, :citext, null: false
      add :hashed_password, :string, null: false
      add :confirmed_at, :naive_datetime
      add :locked_at, :naive_datetime
      add :failed_attempts, :integer, default: 0
      add :last_sign_in_at, :naive_datetime
      add :last_sign_in_ip, :inet
      add :current_sign_in_at, :naive_datetime
      add :current_sign_in_ip, :inet
      add :sign_in_count, :integer, default: 0
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:users, [:email])
    create index(:users, [:confirmed_at])
    create index(:users, [:locked_at])
    create index(:users, [:inserted_at])

    # User tokens for various purposes (sessions, confirmation, reset password, etc.)
    create table(:user_tokens, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :user_id, references(:users, type: :uuid, on_delete: :delete_all), null: false
      add :token, :binary, null: false
      add :context, :string, null: false
      add :sent_to, :string
      add :used_at, :naive_datetime

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create index(:user_tokens, [:user_id])
    create unique_index(:user_tokens, [:context, :token])
  end
end
