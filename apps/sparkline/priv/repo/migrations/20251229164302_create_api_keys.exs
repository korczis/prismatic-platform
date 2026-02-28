defmodule Sparkline.Repo.Migrations.CreateApiKeys do
  use Ecto.Migration

  def change do
    # API Keys table
    create table(:api_keys, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :workspace_id, references(:workspaces, type: :uuid, on_delete: :delete_all), null: false
      add :created_by_id, references(:users, type: :uuid, on_delete: :nilify_all)
      add :name, :string, null: false
      add :description, :text
      add :key_hash, :string, null: false
      add :key_prefix, :string, null: false
      add :last_used_at, :utc_datetime_usec
      add :last_used_ip, :inet
      add :usage_count, :integer, default: 0
      add :expires_at, :utc_datetime_usec
      add :revoked_at, :utc_datetime_usec
      add :revoked_by_id, references(:users, type: :uuid, on_delete: :nilify_all)
      add :revoked_reason, :text
      add :permissions, {:array, :string}, default: []
      add :rate_limit_per_minute, :integer, default: 60
      add :rate_limit_per_hour, :integer, default: 1000
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:api_keys, [:workspace_id])
    create index(:api_keys, [:key_prefix])
    create index(:api_keys, [:expires_at])
    create index(:api_keys, [:revoked_at])
    create unique_index(:api_keys, [:key_hash])

    # API Key usage logs
    create table(:api_key_logs, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :api_key_id, references(:api_keys, type: :uuid, on_delete: :delete_all), null: false
      add :workspace_id, references(:workspaces, type: :uuid, on_delete: :delete_all), null: false
      add :endpoint, :string, null: false
      add :method, :string, null: false
      add :status_code, :integer
      add :ip_address, :inet
      add :user_agent, :text
      add :request_id, :string
      add :response_time_ms, :integer
      add :error_message, :text

      add :inserted_at, :utc_datetime_usec, null: false
    end

    create index(:api_key_logs, [:api_key_id])
    create index(:api_key_logs, [:workspace_id])
    create index(:api_key_logs, [:inserted_at])
    create index(:api_key_logs, [:endpoint, :method])
  end
end
