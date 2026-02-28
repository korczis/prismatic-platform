defmodule Sparkline.Repo.Migrations.AddBusinessDashboardIndexes do
  @moduledoc """
  Adds performance indexes for Phase 1 Business Dashboard metrics.

  These indexes optimize the queries used by the business dashboard,
  as approved in the Phase 1 Implementation Verification Report.
  """
  use Ecto.Migration

  def up do
    # Index for registration metrics (users.inserted_at)
    # Already exists from initial migration

    # Index for workspace activity queries (analyses.workspace_id, analyses.inserted_at)
    create_if_not_exists index(:analyses, [:workspace_id, :inserted_at])

    # Index for payment intents by workspace and status
    create_if_not_exists index(:payment_intents, [:workspace_id, :status])

    # Index for payment intents by status and inserted_at (for first purchase queries)
    create_if_not_exists index(:payment_intents, [:status, :inserted_at])

    # Index for workspaces subscription plan queries (excluding archived)
    create_if_not_exists index(:workspaces, [:subscription_plan], where: "archived_at IS NULL")
  end

  def down do
    drop_if_exists index(:analyses, [:workspace_id, :inserted_at])
    drop_if_exists index(:payment_intents, [:workspace_id, :status])
    drop_if_exists index(:payment_intents, [:status, :inserted_at])
    drop_if_exists index(:workspaces, [:subscription_plan], where: "archived_at IS NULL")
  end
end
