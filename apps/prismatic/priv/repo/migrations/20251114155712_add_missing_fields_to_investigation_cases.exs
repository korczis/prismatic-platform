defmodule Prismatic.Repo.Migrations.AddMissingFieldsToInvestigationCases do
  @moduledoc """
  Add missing fields to investigation_cases table.

  GOLF SQUAD PHASE 1: Schema Completeness

  Adds:
  - tags: array<string> with GIN index for efficient search
  - assigned_to: string for case assignment tracking

  These fields are referenced in Case schema but missing from database,
  causing test failures in investigations_test.exs.
  """
  use Ecto.Migration

  def up do
    alter table(:investigation_cases) do
      add :tags, {:array, :string}, default: []
      add :assigned_to, :string
    end

    # Add GIN index for efficient array search on tags
    create index(:investigation_cases, [:tags], using: :gin)

    # Add B-tree index for assigned_to lookups
    create index(:investigation_cases, [:assigned_to])
  end

  def down do
    drop index(:investigation_cases, [:assigned_to])
    drop index(:investigation_cases, [:tags])

    alter table(:investigation_cases) do
      remove :assigned_to
      remove :tags
    end
  end
end
