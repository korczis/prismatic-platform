defmodule Prismatic.Repo.Migrations.CreateApiKeysTable do
  use Ecto.Migration

  def up do
    create table(:api_keys, primary_key: false) do
      add :id, :uuid, primary_key: true, null: false
      add :key_hash, :string, size: 100, null: false
      add :user_id, :string, size: 255, null: false
      add :scopes, {:array, :string}, default: ["read"], null: false
      add :tier, :string, size: 50, default: "free", null: false
      add :description, :text
      add :domain_restrictions, {:array, :string}
      add :rate_limits, :map
      add :created_at, :utc_datetime, null: false, default: fragment("NOW()")
      add :expires_at, :utc_datetime
      add :last_used_at, :utc_datetime
      add :revoked_at, :utc_datetime
      add :usage_count, :integer, default: 0, null: false
    end

    # Indexes for optimal performance
    create unique_index(:api_keys, [:key_hash], name: :api_keys_key_hash_index)
    create index(:api_keys, [:user_id], name: :api_keys_user_id_index)
    create index(:api_keys, [:created_at], name: :api_keys_created_at_index)
    create index(:api_keys, [:expires_at], name: :api_keys_expires_at_index, where: "expires_at IS NOT NULL")
    create index(:api_keys, [:revoked_at], name: :api_keys_revoked_at_index, where: "revoked_at IS NOT NULL")
    create index(:api_keys, [:tier], name: :api_keys_tier_index)

    # Partial index for active keys (not revoked, not expired)
    create index(:api_keys, [:user_id, :created_at],
      name: :api_keys_active_index,
      where: "revoked_at IS NULL AND (expires_at IS NULL OR expires_at > NOW())"
    )

    # Check constraints for data integrity
    execute """
    ALTER TABLE api_keys ADD CONSTRAINT api_keys_tier_check
    CHECK (tier IN ('free', 'pro', 'enterprise'))
    """

    execute """
    ALTER TABLE api_keys ADD CONSTRAINT api_keys_scopes_check
    CHECK (array_length(scopes, 1) > 0)
    """

    execute """
    ALTER TABLE api_keys ADD CONSTRAINT api_keys_expires_at_check
    CHECK (expires_at IS NULL OR expires_at > created_at)
    """

    execute """
    ALTER TABLE api_keys ADD CONSTRAINT api_keys_revoked_at_check
    CHECK (revoked_at IS NULL OR revoked_at >= created_at)
    """
  end

  def down do
    drop table(:api_keys)
  end
end