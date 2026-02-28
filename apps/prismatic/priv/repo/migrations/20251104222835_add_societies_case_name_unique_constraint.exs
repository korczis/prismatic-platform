defmodule Prismatic.Repo.Migrations.AddSocietiesCaseNameUniqueConstraint do
  @moduledoc """
  Adds unique constraint ensuring society names are unique within each case.

  This prevents multiple societies with the same name from being created for a single case,
  which is essential for:
  - Clear identification of societies within a case
  - Preventing confusion during investigation workflows
  - Supporting society lookup by case_id + name
  """
  use Ecto.Migration

  def change do
    # Add unique index on [case_id, name] to ensure unique society names per case
    create unique_index(:societies, [:case_id, :name], name: :societies_case_id_name_index)
  end
end
