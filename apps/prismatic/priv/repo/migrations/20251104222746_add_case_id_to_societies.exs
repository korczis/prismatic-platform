defmodule Prismatic.Repo.Migrations.AddCaseIdToSocieties do
  @moduledoc """
  Adds case_id column to societies table to support Society Layer integration with CATCH framework.

  This migration enables societies to be linked to investigation cases, allowing:
  - Societies to be created for specific cases
  - Society state and history to be associated with case lifecycle
  - Case context to be accessible within society operations

  Note: This is additive and preserves existing llm_society_id functionality.
  Both columns can coexist, supporting multiple society creation patterns.
  """
  use Ecto.Migration

  def change do
    alter table(:societies) do
      # Add case_id column with foreign key to catch_cases
      # Optional (null: true) to support societies not tied to cases
      add :case_id, references(:catch_cases, type: :binary_id, on_delete: :nilify_all)
    end

    # Add index for efficient case-based society lookups
    create index(:societies, [:case_id])
  end
end
