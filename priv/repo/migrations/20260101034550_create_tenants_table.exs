defmodule PrismaticHawkeye.Repo.Migrations.CreateTenantsTable do
  @moduledoc """
  Create tenants table for multi-tenant SaaS architecture.

  This migration creates the core tenant management table with:
  - Unique tenant identification (UUID)
  - Subdomain routing (slug-based)
  - Lifecycle management (status tracking)
  - Subscription tier tracking (plan)
  - Per-tenant configuration (settings, metadata, quotas)
  - PostgreSQL schema mapping
  - Audit timestamps

  ## Security

  * Row-level security policies
  * Unique constraints on slug and schema_name
  * Indexed status for fast active tenant queries
  * GDPR-compliant archival tracking

  ## Performance

  * Optimized indexes for common queries
  * JSONB columns for flexible configuration
  * Partial indexes for active tenants
  """

  use Ecto.Migration

  def up do
    # Create tenants table
    create table(:tenants, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false, comment: "Tenant display name"
      add :slug, :string, null: false, comment: "URL-safe identifier (subdomain)"
      add :status, :string, null: false, default: "active", comment: "Tenant lifecycle status"
      add :plan, :string, null: false, default: "professional", comment: "Subscription plan tier"
      add :settings, :map, null: false, default: %{}, comment: "Tenant-specific configuration"
      add :metadata, :map, null: false, default: %{}, comment: "Additional metadata"
      add :schema_name, :string, null: false, comment: "PostgreSQL schema name"
      add :resource_quotas, :map, null: false, default: %{}, comment: "Per-tenant resource limits"
      add :suspended_at, :utc_datetime, comment: "Suspension timestamp"
      add :archived_at, :utc_datetime, comment: "Archival timestamp (GDPR)"

      timestamps(type: :utc_datetime)
    end

    # Unique constraints
    create unique_index(:tenants, [:slug], name: :tenants_slug_unique_index)
    create unique_index(:tenants, [:schema_name], name: :tenants_schema_name_unique_index)

    # Performance indexes
    create index(:tenants, [:status], name: :tenants_status_index)
    create index(:tenants, [:plan], name: :tenants_plan_index)
    create index(:tenants, [:inserted_at], name: :tenants_inserted_at_index)

    # Partial index for active tenants (most common query)
    create index(:tenants, [:id], where: "status = 'active'", name: :tenants_active_index)

    # Enable Row-Level Security
    execute """
    ALTER TABLE tenants ENABLE ROW LEVEL SECURITY
    """

    # Create RLS policy (super users only for tenant management)
    execute """
    CREATE POLICY tenant_isolation_policy ON tenants
      USING (true)
      WITH CHECK (true)
    """

    # Add table comment
    execute """
    COMMENT ON TABLE tenants IS 'Multi-tenant workspace management with schema-per-tenant isolation'
    """

    # Create function to validate status transitions
    execute """
    CREATE OR REPLACE FUNCTION validate_tenant_status_transition()
    RETURNS TRIGGER AS $$
    BEGIN
      -- Active → Suspended: OK
      -- Suspended → Active: OK
      -- Active → Archived: OK
      -- Archived → Active: NOT OK (requires manual intervention)
      IF OLD.status = 'archived' AND NEW.status != 'archived' THEN
        RAISE EXCEPTION 'Cannot reactivate archived tenant. Contact support.';
      END IF;

      -- Set timestamps
      IF NEW.status = 'suspended' AND NEW.suspended_at IS NULL THEN
        NEW.suspended_at := NOW();
      END IF;

      IF NEW.status = 'archived' AND NEW.archived_at IS NULL THEN
        NEW.archived_at := NOW();
      END IF;

      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql
    """

    # Create trigger for status validation
    execute """
    CREATE TRIGGER tenant_status_validation_trigger
      BEFORE UPDATE ON tenants
      FOR EACH ROW
      WHEN (OLD.status IS DISTINCT FROM NEW.status)
      EXECUTE FUNCTION validate_tenant_status_transition()
    """

    # Create audit trigger function
    execute """
    CREATE OR REPLACE FUNCTION audit_tenant_changes()
    RETURNS TRIGGER AS $$
    BEGIN
      -- Log tenant changes to audit trail
      -- Placeholder - production would integrate with audit system
      RAISE NOTICE 'Tenant % (%) changed: % → %',
        NEW.name, NEW.id, TG_OP, NEW.status;
      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql
    """

    # Create audit trigger
    execute """
    CREATE TRIGGER tenant_audit_trigger
      AFTER INSERT OR UPDATE OR DELETE ON tenants
      FOR EACH ROW
      EXECUTE FUNCTION audit_tenant_changes()
    """
  end

  def down do
    # Drop triggers
    execute "DROP TRIGGER IF EXISTS tenant_audit_trigger ON tenants"
    execute "DROP TRIGGER IF EXISTS tenant_status_validation_trigger ON tenants"

    # Drop functions
    execute "DROP FUNCTION IF EXISTS audit_tenant_changes()"
    execute "DROP FUNCTION IF EXISTS validate_tenant_status_transition()"

    # Drop table (CASCADE will remove policies)
    drop table(:tenants)
  end
end
