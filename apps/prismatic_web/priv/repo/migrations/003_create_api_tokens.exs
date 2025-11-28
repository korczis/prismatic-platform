defmodule PrismaticWeb.Repo.Migrations.CreateApiTokens do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:api_tokens, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:token_hash, :string, null: false)
      add(:name, :string)
      add(:type, :string, null: false)
      add(:scopes, {:array, :string}, default: [])
      add(:expires_at, :naive_datetime)
      add(:revoked_at, :naive_datetime)
      add(:user_id, references(:users, on_delete: :delete_all, type: :binary_id), null: false)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(unique_index(:api_tokens, [:token_hash]))
    create_if_not_exists(index(:api_tokens, [:user_id]))
  end
end
