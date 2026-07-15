defmodule Prismatic.Repo.Migrations.CreateReDomain do
  @moduledoc """
  Creates the residential real-estate (RE) due-diligence domain (`re_*` tables).

  Tables (all binary_id PKs, utc_datetime_usec timestamps):

    * re_projects, re_project_locations, re_developments
    * re_business_plans, re_business_plan_versions, re_business_plan_assumptions
    * re_market_observations, re_competition_zones, re_institutional_reports
    * re_absorption_models, re_validation_results, re_board_challenges
    * re_source_profiles, re_evidence_edges

  Indexes on all FKs, a (lat, lon) index on re_market_observations, and a
  unique index on re_source_profiles.source_id.
  """

  use Ecto.Migration

  def change do
    create table(:re_projects, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:name, :string, null: false)
      add(:developer_name, :string)
      add(:total_nsa_m2, :decimal)
      add(:status, :string, null: false, default: "planning")

      timestamps(type: :utc_datetime_usec)
    end

    create table(:re_project_locations, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:project_id, references(:re_projects, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:lat, :float)
      add(:lon, :float)
      add(:address, :string)
      add(:cadastral_unit, :string)
      add(:district, :string)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_project_locations, [:project_id]))

    create table(:re_developments, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:project_id, references(:re_projects, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:etapa, :integer)
      add(:product, :string, null: false)
      add(:nsa_m2, :decimal)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_developments, [:project_id]))

    create table(:re_business_plans, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:project_id, references(:re_projects, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:source_doc_ref, :string)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_business_plans, [:project_id]))

    create table(:re_business_plan_versions, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :business_plan_id,
        references(:re_business_plans, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:version, :string)
      add(:scenario, :string, null: false)
      add(:ingested_at, :utc_datetime)
      add(:gdv_anchor_czk, :decimal)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_business_plan_versions, [:business_plan_id]))

    create table(:re_business_plan_assumptions, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :business_plan_version_id,
        references(:re_business_plan_versions, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:category, :string, null: false)
      add(:label, :string, null: false)
      add(:value, :decimal)
      add(:unit, :string)
      add(:scenario, :string, null: false)
      add(:source_cell, :string)
      add(:status, :string, null: false, default: "unsupported")
      add(:evidence_score, :float)
      add(:contradiction_score, :float)
      add(:confidence_score, :float)
      add(:risk_score, :float)
      add(:uncertainty_score, :float)
      add(:approval_impact_score, :float)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_business_plan_assumptions, [:business_plan_version_id]))

    create table(:re_market_observations, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:source_id, :string, null: false)
      add(:price_kind, :string, null: false)
      add(:price_per_m2, :decimal)
      add(:segment, :string)
      add(:inventory, :integer)
      add(:velocity, :float)
      add(:lat, :float)
      add(:lon, :float)
      add(:observed_at, :utc_datetime)
      add(:confidence, :float)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_market_observations, [:lat, :lon]))
    create(index(:re_market_observations, [:source_id]))

    create table(:re_competition_zones, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:project_id, references(:re_projects, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:radius_m, :integer)
      add(:competition_density_index, :float)
      add(:supply_saturation_index, :float)
      add(:developer_concentration_index, :float)
      add(:future_supply_risk_index, :float)
      add(:market_pressure_index, :float)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_competition_zones, [:project_id]))

    create table(:re_institutional_reports, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:publisher, :string, null: false)
      add(:metric, :string, null: false)
      add(:value, :decimal)
      add(:unit, :string)
      add(:published_on, :date)
      add(:coverage, :string)

      timestamps(type: :utc_datetime_usec)
    end

    create table(:re_absorption_models, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:project_id, references(:re_projects, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:scenario, :string, null: false)
      add(:monthly_absorption, :float)
      add(:months_of_inventory, :float)
      add(:annual_absorption, :float)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_absorption_models, [:project_id]))

    create table(:re_validation_results, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :assumption_id,
        references(:re_business_plan_assumptions, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:status, :string, null: false)
      add(:rationale, :text)
      add(:confidence, :float)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_validation_results, [:assumption_id]))

    create table(:re_board_challenges, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :assumption_id,
        references(:re_business_plan_assumptions, type: :binary_id, on_delete: :nilify_all)
      )

      add(:persona, :string, null: false)
      add(:question, :text, null: false)
      add(:objection, :text)
      add(:evidence_requested, :text)
      add(:approval_blocker, :boolean, null: false, default: false)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_board_challenges, [:assumption_id]))

    create table(:re_source_profiles, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:source_id, :string, null: false)
      add(:reliability, :float)
      add(:freshness, :float)
      add(:coverage, :float)
      add(:independence, :float)
      add(:bias, :float)
      add(:resolution, :float)
      add(:consistency, :float)

      timestamps(type: :utc_datetime_usec)
    end

    create(unique_index(:re_source_profiles, [:source_id]))

    create table(:re_evidence_edges, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:from_node_id, :string, null: false)
      add(:to_node_id, :string, null: false)
      add(:edge_type, :string, null: false)
      add(:confidence, :float)
      add(:strength, :float)
      add(:evidence_ref, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:re_evidence_edges, [:from_node_id]))
    create(index(:re_evidence_edges, [:to_node_id]))
  end
end
