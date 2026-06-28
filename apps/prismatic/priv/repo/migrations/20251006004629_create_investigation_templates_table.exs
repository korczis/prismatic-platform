defmodule Prismatic.Repo.Migrations.CreateInvestigationTemplatesTable do
  use Ecto.Migration

  def change do
    create table(:investigation_templates, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:slug, :string, null: false)
      add(:category, :string, null: false)
      add(:description, :text)

      # Duration estimate
      add(:duration_hours, :integer)

      # Data-driven configuration
      add(:data_sources, {:array, :map}, default: [])
      add(:report_sections, {:array, :map}, default: [])
      add(:workflow_config, :map, default: %{})
      add(:pricing_config, :map, default: %{})
      add(:metadata, :map, default: %{})

      # Status
      add(:active, :boolean, default: true, null: false)
      add(:version, :string)

      timestamps()
    end

    create(unique_index(:investigation_templates, [:slug]))
    create(index(:investigation_templates, [:category]))
    create(index(:investigation_templates, [:active]))
  end
end
