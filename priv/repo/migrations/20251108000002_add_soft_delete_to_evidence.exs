defmodule Prismatic.Repo.Migrations.AddSoftDeleteToEvidence do
  use Ecto.Migration

  @moduledoc """
  Resolves PLAT-2028 by adding soft delete support to evidence records.

  This migration enables:
  - Soft delete with deleted_at timestamp
  - Status tracking (active, deleted, archived)
  - Evidence recovery capability
  - Audit trail preservation
  """

  def change do
    alter table(:catch_evidence) do
      add :deleted_at, :utc_datetime_usec
      add :status, :string, default: "active", null: false
    end

    # Create index for efficient queries excluding deleted records
    create index(:catch_evidence, [:status])
    create index(:catch_evidence, [:deleted_at])
    create index(:catch_evidence, [:case_id, :status])
  end
end
