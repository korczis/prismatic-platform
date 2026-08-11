defmodule Prismatic.Repo.Migrations.CreateDdScoringWeightProfiles do
  @moduledoc """
  Creates the append-only history table for DD scoring weight profiles.

  Every row is a snapshot of a weight profile at a point in time. The
  current active weights for a profile are the row with the most recent
  `inserted_at` for that `profile_name`. Rows are never updated in
  place — adaptive learning produces new rows only.

  This is what turns the DD decision feedback loop from observational
  into adaptive: `PrismaticDd.Decision.WeightUpdater` reads the latest
  row for a profile, applies improvement signals from a reconciliation
  report, and inserts a new row.
  """

  use Ecto.Migration

  def change do
    create table(:dd_scoring_weight_profiles, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:profile_name, :string, null: false)
      add(:weights, :map, null: false)
      add(:source_reconciliation_id, :binary_id, null: true)
      add(:learning_rate, :float, null: true)
      add(:changes, {:array, :map}, null: false, default: [])
      add(:reason, :text, null: true)

      timestamps(type: :utc_datetime_usec)
    end

    # Fast lookup of the current weights for a profile.
    create(index(:dd_scoring_weight_profiles, [:profile_name, :inserted_at]))

    # Lookup by the reconciliation report that drove the update
    # (audit trail: "which outcomes changed these weights?").
    create(index(:dd_scoring_weight_profiles, [:source_reconciliation_id]))
  end
end
