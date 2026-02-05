defmodule Prismatic.Repo.Migrations.AddStrictDiscoveryConstraints do
  use Ecto.Migration

  def change do
    # Remove DEFAULT 'pending' value and add CHECK constraint for STRICT mode
    # In STRICT mode, we only persist discoveries with status='completed'

    alter table(:discoveries) do
      # Remove the default value first
      modify :status, :string, null: false, default: nil
    end

    # Add CHECK constraint to enforce only 'completed' status
    create constraint(:discoveries, :status_must_be_completed, check: "status = 'completed'")

    # Note: Assets constraint removed due to PostgreSQL subquery limitation
    # Foreign key with ON DELETE CASCADE already ensures referential integrity
    # Application logic will enforce that only completed discoveries persist
  end
end
