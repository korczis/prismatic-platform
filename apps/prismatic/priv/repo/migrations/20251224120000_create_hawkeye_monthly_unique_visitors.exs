defmodule Prismatic.Repo.Migrations.CreateHawkeyeMonthlyUniqueVisitors do
  @moduledoc """
  Creates the hawkeye_monthly_unique_visitors table for billing-safe monthly unique visitor tracking.

  This table enforces DB-level uniqueness constraints to ensure billing correctness:
  - One visitor can only be counted once per workspace per month
  - Deterministic visitor identification via SHA256 hashing
  - Indexed for fast billing calculations
  - Audit trail with first/last seen timestamps
  """

  use Ecto.Migration

  def up do
    create table(:hawkeye_monthly_unique_visitors, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Workspace identification (maps to tenant_id in billing context)
      add :workspace_id, :binary_id, null: false

      # Year-month for billing period (YYYY-MM format)
      add :year_month, :string, null: false, size: 7

      # SHA256 hash of visitor_id (canonical billing key)
      # 64 chars hex encoded SHA256
      add :visitor_hash, :string, null: false, size: 64

      # Audit timestamps
      add :first_seen_at, :utc_datetime, null: false
      add :last_seen_at, :utc_datetime, null: false

      # Standard timestamps
      timestamps(type: :utc_datetime)
    end

    # CRITICAL: DB-enforced uniqueness for billing safety
    # One visitor can only be counted once per workspace per month
    create unique_index(
             :hawkeye_monthly_unique_visitors,
             [:workspace_id, :year_month, :visitor_hash],
             name: :unique_visitor_per_workspace_month
           )

    # Fast billing calculations index
    create index(
             :hawkeye_monthly_unique_visitors,
             [:workspace_id, :year_month],
             name: :workspace_billing_period_idx
           )

    # Performance index for visitor tracking
    create index(
             :hawkeye_monthly_unique_visitors,
             [:visitor_hash],
             name: :visitor_hash_idx
           )
  end

  def down do
    drop table(:hawkeye_monthly_unique_visitors)
  end
end
