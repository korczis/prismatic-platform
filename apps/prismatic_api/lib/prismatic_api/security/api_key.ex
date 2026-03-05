defmodule PrismaticApi.Security.ApiKey do
  @moduledoc """
  PostgreSQL schema for API key storage.

  Stores hashed API keys with comprehensive metadata for production use.
  Keys are never stored in plaintext - only SHA-256 hashes are persisted.

  ## Security Features

  - Keys are hashed using SHA-256 before storage
  - Supports key expiration and rotation
  - Audit trail with creation and usage timestamps
  - Revocation support with timestamp tracking
  - Domain-based access restrictions

  ## Indexes

  The following database indexes should be created for optimal performance:
  - `key_hash` (unique) - for fast key lookups
  - `user_id` - for listing user's keys
  - `created_at` - for chronological ordering
  - `expires_at` - for expiration cleanup
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: String.t(),
          key_hash: String.t(),
          user_id: String.t(),
          scopes: [String.t()],
          tier: String.t(),
          description: String.t() | nil,
          domain_restrictions: [String.t()] | nil,
          rate_limits: map() | nil,
          created_at: DateTime.t(),
          expires_at: DateTime.t() | nil,
          last_used_at: DateTime.t() | nil,
          revoked_at: DateTime.t() | nil,
          usage_count: integer()
        }

  @primary_key {:id, Ecto.UUID, autogenerate: false}
  schema "api_keys" do
    field(:key_hash, :string)
    field(:user_id, :string)
    field(:scopes, {:array, :string}, default: ["read"])
    field(:tier, :string, default: "free")
    field(:description, :string)
    field(:domain_restrictions, {:array, :string})
    field(:rate_limits, :map)
    field(:created_at, :utc_datetime)
    field(:expires_at, :utc_datetime)
    field(:last_used_at, :utc_datetime)
    field(:revoked_at, :utc_datetime)
    field(:usage_count, :integer, default: 0)

    # Virtual field for the actual API key (never persisted)
    field(:key, :string, virtual: true)
  end

  @doc """
  Creates a changeset for API key creation.

  ## Required Fields
  - `key_hash` - SHA-256 hash of the API key
  - `user_id` - Identifier of the key owner

  ## Optional Fields
  - `scopes` - Permission scopes (default: ["read"])
  - `tier` - Rate limiting tier (default: "free")
  - `description` - Human-readable description
  - `domain_restrictions` - List of allowed domains
  - `rate_limits` - Custom rate limiting configuration
  - `expires_at` - Key expiration timestamp
  """
  def changeset(api_key, attrs) do
    api_key
    |> cast(attrs, [
      :id,
      :key_hash,
      :user_id,
      :scopes,
      :tier,
      :description,
      :domain_restrictions,
      :rate_limits,
      :created_at,
      :expires_at,
      :last_used_at,
      :revoked_at,
      :usage_count
    ])
    |> validate_required([:id, :key_hash, :user_id, :created_at])
    |> validate_length(:key_hash, min: 40, max: 100)
    |> validate_length(:user_id, min: 1, max: 255)
    |> validate_length(:description, max: 500)
    |> validate_scopes()
    |> validate_tier()
    |> validate_rate_limits()
    |> validate_expiration()
    |> unique_constraint(:key_hash, name: :api_keys_key_hash_index)
  end

  @doc """
  Creates a changeset for updating usage statistics.
  """
  def usage_changeset(api_key, attrs) do
    api_key
    |> cast(attrs, [:last_used_at, :usage_count])
    |> validate_number(:usage_count, greater_than_or_equal_to: 0)
  end

  @doc """
  Creates a changeset for key revocation.
  """
  def revoke_changeset(api_key, revoked_at \\ DateTime.utc_now()) do
    api_key
    |> change(%{revoked_at: revoked_at})
  end

  # Private validation functions

  defp validate_scopes(changeset) do
    scopes = get_change(changeset, :scopes)

    if scopes do
      valid_scopes = ~w(read write admin)

      if Enum.all?(scopes, &(&1 in valid_scopes)) do
        changeset
      else
        add_error(changeset, :scopes, "contains invalid scopes. Valid: #{inspect(valid_scopes)}")
      end
    else
      changeset
    end
  end

  defp validate_tier(changeset) do
    tier = get_change(changeset, :tier)

    if tier do
      valid_tiers = ~w(free pro enterprise)

      if tier in valid_tiers do
        changeset
      else
        add_error(changeset, :tier, "must be one of: #{inspect(valid_tiers)}")
      end
    else
      changeset
    end
  end

  defp validate_rate_limits(changeset) do
    rate_limits = get_change(changeset, :rate_limits)

    if rate_limits && is_map(rate_limits) do
      required_keys = ["requests_per_minute", "requests_per_hour"]

      if Enum.all?(required_keys, &Map.has_key?(rate_limits, &1)) do
        changeset
      else
        add_error(
          changeset,
          :rate_limits,
          "must contain requests_per_minute and requests_per_hour"
        )
      end
    else
      changeset
    end
  end

  defp validate_expiration(changeset) do
    expires_at = get_change(changeset, :expires_at)
    created_at = get_field(changeset, :created_at) || DateTime.utc_now()

    if expires_at && DateTime.compare(expires_at, created_at) != :gt do
      add_error(changeset, :expires_at, "must be in the future")
    else
      changeset
    end
  end

  @doc """
  Returns the database migration for creating the api_keys table.

  This should be run as an Ecto migration to create the necessary table and indexes.
  """
  def migration_up do
    """
    CREATE TABLE api_keys (
      id UUID PRIMARY KEY,
      key_hash VARCHAR(100) NOT NULL UNIQUE,
      user_id VARCHAR(255) NOT NULL,
      scopes TEXT[] DEFAULT ARRAY['read']::TEXT[],
      tier VARCHAR(50) DEFAULT 'free',
      description TEXT,
      domain_restrictions TEXT[],
      rate_limits JSONB,
      created_at TIMESTAMP NOT NULL DEFAULT NOW(),
      expires_at TIMESTAMP,
      last_used_at TIMESTAMP,
      revoked_at TIMESTAMP,
      usage_count INTEGER DEFAULT 0
    );

    -- Indexes for optimal performance
    CREATE INDEX api_keys_user_id_index ON api_keys (user_id);
    CREATE INDEX api_keys_created_at_index ON api_keys (created_at);
    CREATE INDEX api_keys_expires_at_index ON api_keys (expires_at) WHERE expires_at IS NOT NULL;
    CREATE INDEX api_keys_revoked_at_index ON api_keys (revoked_at) WHERE revoked_at IS NOT NULL;
    CREATE INDEX api_keys_tier_index ON api_keys (tier);

    -- Partial index for active keys (not revoked, not expired)
    CREATE INDEX api_keys_active_index ON api_keys (user_id, created_at)
    WHERE revoked_at IS NULL AND (expires_at IS NULL OR expires_at > NOW());
    """
  end

  @doc """
  Returns the database migration for dropping the api_keys table.
  """
  def migration_down do
    "DROP TABLE api_keys CASCADE;"
  end
end
