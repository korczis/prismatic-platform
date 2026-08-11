defmodule Prismatic.Repo.Migrations.CreateGoogleDorksTable do
  use Ecto.Migration

  def change do
    create table(:google_dorks, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:description, :string)
      add(:category, :string)
      add(:subcategory, :string)
      add(:query_template, :string, null: false)
      add(:variables, {:array, :map}, default: [])
      add(:tags, {:array, :string}, default: [])
      add(:difficulty, :string)
      add(:risk_level, :string)
      add(:legal_status, :string)
      add(:use_cases, {:array, :string}, default: [])
      add(:target_types, {:array, :string}, default: [])
      add(:effectiveness, :string)
      add(:false_positive_rate, :string)
      add(:intelligence_value, :string)
      add(:data_sensitivity, :string)
      add(:collection_method, :string)
      add(:attribution_risk, :string)
      add(:ethical_considerations, {:array, :string}, default: [])
      add(:legal_notes, :string)
      add(:privacy_impact, :string)
      add(:author, :string)
      add(:source_url, :string)
      add(:popularity_score, :integer, default: 0)
      add(:success_rate, :float)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for performance
    create(index(:google_dorks, [:category]))
    create(index(:google_dorks, [:difficulty]))
    create(index(:google_dorks, [:risk_level]))
    create(index(:google_dorks, [:legal_status]))
    create(index(:google_dorks, [:popularity_score]))
    create(index(:google_dorks, [:tags], using: :gin))
    create(index(:google_dorks, [:name]))
    create(index(:google_dorks, [:metadata], using: :gin))
  end
end
