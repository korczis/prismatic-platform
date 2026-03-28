defmodule Prismatic.Repo.Migrations.AddEntityCaseToToolRuns do
  @moduledoc """
  Adds entity_id and dd_case_id columns to osint_tool_runs table.

  Enables linking OSINT tool executions to DD entities and cases
  for contextual investigation and result enrichment.
  """

  use Ecto.Migration

  def change do
    alter table(:osint_tool_runs) do
      add :entity_id, :binary_id
      add :dd_case_id, :string, size: 256
    end

    create index(:osint_tool_runs, [:entity_id])
    create index(:osint_tool_runs, [:dd_case_id])
    create index(:osint_tool_runs, [:entity_id, :tool_slug])
  end
end
