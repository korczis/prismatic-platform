defmodule PrismaticIrPvm.Repo.Migrations.AddUpdatedAtIndex do
  @moduledoc """
  Adds performance index on updated_at for IRCase table.

  This index optimizes the list_cases_paginated query which orders by updated_at DESC.
  """
  use Ecto.Migration

  def up do
    # Add index for updated_at ordering (used in LiveView pagination)
    create index(:ir_cases, [:tenant_id, :updated_at],
             name: :ir_cases_tenant_updated_at_idx
           )

    # Composite index for filtered pagination
    create index(:ir_cases, [:tenant_id, :status, :updated_at],
             name: :ir_cases_tenant_status_updated_at_idx
           )
  end

  def down do
    drop index(:ir_cases, [:tenant_id, :updated_at],
           name: :ir_cases_tenant_updated_at_idx
         )

    drop index(:ir_cases, [:tenant_id, :status, :updated_at],
           name: :ir_cases_tenant_status_updated_at_idx
         )
  end
end
