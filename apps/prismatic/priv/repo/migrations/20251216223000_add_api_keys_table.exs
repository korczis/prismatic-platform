defmodule Prismatic.Repo.Migrations.AddApiKeysTable do
  use Ecto.Migration

  def change do
    create table(:api_keys, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :key_hash, :string, null: false
      add :customer_id, :string, null: false
      add :name, :string, null: false
      add :active, :boolean, default: true, null: false
      add :rate_limit_per_minute, :integer, default: 100
      add :rate_limit_per_hour, :integer, default: 1000
      add :last_used_at, :utc_datetime
      add :request_count, :integer, default: 0

      timestamps()
    end

    create unique_index(:api_keys, [:key_hash])
    create index(:api_keys, [:customer_id])
    create index(:api_keys, [:active])
  end
end
