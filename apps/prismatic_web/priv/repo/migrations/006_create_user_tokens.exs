defmodule PrismaticWeb.Repo.Migrations.CreateUserTokens do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:user_tokens, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:user_id, references(:users, on_delete: :delete_all, type: :binary_id), null: false)
      add(:token, :binary, null: false)
      add(:context, :string, null: false)
      add(:sent_to, :string)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create_if_not_exists(index(:user_tokens, [:user_id]))
    create_if_not_exists(unique_index(:user_tokens, [:context, :token]))
  end
end
