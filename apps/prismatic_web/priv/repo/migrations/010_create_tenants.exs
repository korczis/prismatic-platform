defmodule PrismaticWeb.Repo.Migrations.CreateTenants do
  @moduledoc """
  Creates the tenants table for multi-tenancy support.

  ## Migration Strategy

  This migration creates the central `tenants` table in the public schema.
  Each tenant record represents a separate PostgreSQL schema that will be
  created dynamically using Triplex.

  ## Indexes

  - Primary key on `id` (binary_id/UUID)
  - Unique indexes on `slug` and `schema_name` for tenant resolution
  - Index on `lifecycle_state` for filtering active/inactive tenants
  - Index on `subscription_tier` for tier-based queries
  - Composite index on `lifecycle_state, trial_ends_at` for trial expiration queries

  ## Performance Considerations

  - GIN indexes on JSONB fields (`features`, `settings`, `metadata`) for fast queries
  - Partial index on active tenants for performance
  - Check constraints for data integrity

  ## Rollback

  Drops the table and all indexes. Note: This does NOT drop tenant schemas.
  Use `Triplex.drop/1` to remove tenant schemas before rolling back this migration.
  """

  use Ecto.Migration

  def up do
    # Create tenants table
    create_if_not_exists table(:tenants, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Core tenant identification
      add(:name, :string, null: false, size: 100)
      add(:slug, :string, null: false, size: 100)
      add(:schema_name, :string, null: false, size: 100)

      # Organization details
      add(:company_name, :string, size: 200)
      add(:contact_email, :string, null: false)
      add(:contact_phone, :string)
      add(:website, :string)

      # Subscription management
      add(:subscription_tier, :string, null: false, default: "starter")
      add(:lifecycle_state, :string, null: false, default: "trial")

      # Lifecycle timestamps
      add(:trial_started_at, :utc_datetime)
      add(:trial_ends_at, :utc_datetime)
      add(:activated_at, :utc_datetime)
      add(:suspended_at, :utc_datetime)
      add(:cancelled_at, :utc_datetime)
      add(:deleted_at, :utc_datetime)

      # Resource quotas
      add(:max_users, :integer, null: false, default: 5)
      add(:max_cases, :integer, null: false, default: 100)
      # 1 GB
      add(:max_storage_bytes, :bigint, null: false, default: 1_073_741_824)
      add(:api_rate_limit, :integer, null: false, default: 1000)

      # Current usage metrics
      add(:current_users, :integer, null: false, default: 0)
      add(:current_cases, :integer, null: false, default: 0)
      add(:current_storage_bytes, :bigint, null: false, default: 0)

      # Billing integration
      add(:stripe_customer_id, :string)
      add(:stripe_subscription_id, :string)
      add(:billing_email, :string)

      # Feature flags (JSONB)
      add(:features, :map, null: false, default: "{}")

      # Settings (JSONB)
      add(:settings, :map, null: false, default: "{}")

      # Metadata (JSONB)
      add(:metadata, :map, null: false, default: "{}")

      # Audit fields
      add(:created_by_id, :binary_id)
      add(:updated_by_id, :binary_id)

      timestamps(type: :utc_datetime)
    end

    # Unique constraints for tenant identification
    create(
      unique_index(:tenants, [:slug],
        name: :tenants_slug_index,
        comment: "Unique slug for tenant URL identification (subdomain/path)"
      )
    )

    create(
      unique_index(:tenants, [:schema_name],
        name: :tenants_schema_name_index,
        comment: "Unique PostgreSQL schema name for tenant data isolation"
      )
    )

    # Performance indexes
    create(
      index(:tenants, [:lifecycle_state],
        name: :tenants_lifecycle_state_index,
        comment: "Fast filtering by lifecycle state (trial, active, suspended, etc.)"
      )
    )

    create(
      index(:tenants, [:subscription_tier],
        name: :tenants_subscription_tier_index,
        comment: "Fast filtering by subscription tier (starter, professional, enterprise)"
      )
    )

    # Composite index for trial expiration queries
    create(
      index(:tenants, [:lifecycle_state, :trial_ends_at],
        name: :tenants_trial_expiration_index,
        where: "lifecycle_state = 'trial'",
        comment: "Partial index for finding expired trials efficiently"
      )
    )

    # Partial index for active tenants (performance optimization)
    create(
      index(:tenants, [:id],
        name: :tenants_active_index,
        where: "lifecycle_state IN ('trial', 'active')",
        comment: "Partial index for active tenant queries (most common query pattern)"
      )
    )

    # GIN indexes for JSONB fields (fast containment queries)
    create(
      index(:tenants, [:features],
        name: :tenants_features_gin_index,
        using: :gin,
        comment: "GIN index for fast feature flag queries"
      )
    )

    create(
      index(:tenants, [:settings],
        name: :tenants_settings_gin_index,
        using: :gin,
        comment: "GIN index for fast settings queries"
      )
    )

    create(
      index(:tenants, [:metadata],
        name: :tenants_metadata_gin_index,
        using: :gin,
        comment: "GIN index for fast metadata queries"
      )
    )

    # Billing indexes
    create(
      index(:tenants, [:stripe_customer_id],
        name: :tenants_stripe_customer_id_index,
        unique: true,
        where: "stripe_customer_id IS NOT NULL",
        comment: "Unique index for Stripe customer ID lookups"
      )
    )

    create(
      index(:tenants, [:stripe_subscription_id],
        name: :tenants_stripe_subscription_id_index,
        where: "stripe_subscription_id IS NOT NULL",
        comment: "Index for Stripe subscription ID lookups"
      )
    )

    # Check constraints for data integrity
    create(
      constraint(:tenants, :valid_subscription_tier,
        check: "subscription_tier IN ('starter', 'professional', 'enterprise')"
      )
    )

    create(
      constraint(:tenants, :valid_lifecycle_state,
        check: "lifecycle_state IN ('trial', 'active', 'suspended', 'cancelled', 'deleted')"
      )
    )

    create(
      constraint(:tenants, :positive_quotas,
        check: """
        max_users > 0 AND
        max_cases > 0 AND
        max_storage_bytes > 0 AND
        api_rate_limit > 0
        """
      )
    )

    create(
      constraint(:tenants, :positive_usage,
        check: """
        current_users >= 0 AND
        current_cases >= 0 AND
        current_storage_bytes >= 0
        """
      )
    )

    create(constraint(:tenants, :valid_slug, check: "slug ~ '^[a-z0-9-]+$'"))

    create(constraint(:tenants, :valid_schema_name, check: "schema_name ~ '^tenant_[a-z0-9_-]+$'"))

    # Add table comment
    execute("""
    COMMENT ON TABLE tenants IS 'Central tenant registry for multi-tenancy support.
    Each tenant has a dedicated PostgreSQL schema for data isolation.
    Supports subscription tiers, resource quotas, and lifecycle management.'
    """)

    # Add column comments for documentation
    execute("COMMENT ON COLUMN tenants.slug IS 'URL-safe tenant identifier (e.g., acme-corp)'")
    execute("COMMENT ON COLUMN tenants.schema_name IS 'PostgreSQL schema name (e.g., tenant_acme_corp)'")
    execute("COMMENT ON COLUMN tenants.subscription_tier IS 'Subscription tier: starter, professional, enterprise'")

    execute(
      "COMMENT ON COLUMN tenants.lifecycle_state IS 'Lifecycle state: trial, active, suspended, cancelled, deleted'"
    )

    execute("COMMENT ON COLUMN tenants.features IS 'JSONB feature flags for tier-based functionality'")
    execute("COMMENT ON COLUMN tenants.settings IS 'JSONB tenant preferences (timezone, language, etc.)'")
    execute("COMMENT ON COLUMN tenants.metadata IS 'JSONB extensible metadata for custom fields'")
  end

  def down do
    # Drop table (cascades to all indexes and constraints)
    drop(table(:tenants))

    # WARNING: This does NOT drop tenant schemas
    # Use the following command to drop tenant schemas before rolling back:
    #
    #   Repo.all(Tenant) |> Enum.each(&Triplex.drop(&1.schema_name))
    #
    # Or manually:
    #
    #   SELECT 'DROP SCHEMA ' || nspname || ' CASCADE;'
    #   FROM pg_namespace
    #   WHERE nspname LIKE 'tenant_%';
  end
end
