defmodule PrismaticWeb.Repo.Migrations.AddOllamaToLabTypeConstraint do
  @moduledoc false
  use Ecto.Migration

  def up do
    # Drop existing 4-type constraint
    drop(constraint(:labs_sessions, :valid_lab_type))

    # Add new constraint including 'ollama' as 5th type
    create(
      constraint(:labs_sessions, :valid_lab_type,
        check: "lab_type IN ('playbook', 'blackboard', 'lean4', 'smalltalk', 'ollama')"
      )
    )
  end

  def down do
    # Revert to original 4-type constraint
    drop(constraint(:labs_sessions, :valid_lab_type))

    create(
      constraint(:labs_sessions, :valid_lab_type,
        check: "lab_type IN ('playbook', 'blackboard', 'lean4', 'smalltalk')"
      )
    )
  end
end
