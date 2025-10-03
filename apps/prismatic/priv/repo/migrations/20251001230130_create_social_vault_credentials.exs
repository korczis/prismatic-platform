defmodule Prismatic.Repo.Migrations.CreateSocialVaultCredentials do
  @moduledoc """
  Migration to create social_vault_credentials table for secure credential storage.
  """
  use Ecto.Migration

  def change do
    create table(:social_vault_credentials, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :platform, :string, null: false
      add :account_identifier, :string, null: false
      add :credential_type, :string, null: false

      # Encrypted OAuth2 fields
      add :access_token, :binary
      add :refresh_token, :binary
      add :token_expires_at, :utc_datetime_usec

      # Encrypted API Key fields
      add :api_key, :binary
      add :api_secret, :binary

      # Encrypted password auth fields
      add :username, :binary
      add :password, :binary

      # Metadata and tracking
      add :metadata, :map, default: %{}
      add :last_used_at, :utc_datetime_usec
      add :last_refreshed_at, :utc_datetime_usec
      add :status, :string, default: "active"
      add :rotation_required_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    # Unique constraint on platform + account_identifier
    create unique_index(:social_vault_credentials, [:platform, :account_identifier],
             name: :social_vault_credentials_platform_account_index
           )

    # Indexes for common queries
    create index(:social_vault_credentials, [:platform])
    create index(:social_vault_credentials, [:status])
    create index(:social_vault_credentials, [:credential_type])
    create index(:social_vault_credentials, [:token_expires_at])
    create index(:social_vault_credentials, [:rotation_required_at])
    create index(:social_vault_credentials, [:last_used_at])
  end
end
