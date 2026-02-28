defmodule PrismaticPrisc.Repo.Migrations.CreatePriscDecisionInputs do
  @moduledoc """
  Creates the prisc_decision_inputs table for life/death determination signals.

  Stores all signals contributing to death probability calculation
  with weights and evidence chains.
  """

  use Ecto.Migration

  def change do
    create table(:prisc_decision_inputs, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Input data
      add :type, :string, null: false
      add :death_probability, :float, null: false
      add :weight, :float
      add :source, :string
      add :evidence, :map, default: %{}
      add :received_at, :utc_datetime_usec, null: false

      # Verification
      add :verified, :boolean, default: false
      add :verified_by, {:array, :string}, default: []
      add :verified_at, :utc_datetime_usec

      # Processing
      add :processed, :boolean, default: false
      add :contributed_to_score, :float

      timestamps(type: :utc_datetime_usec)
    end

    # Index for type queries
    create index(:prisc_decision_inputs, [:type])
    create index(:prisc_decision_inputs, [:received_at])
    create index(:prisc_decision_inputs, [:death_probability])
    create index(:prisc_decision_inputs, [:processed])

    # Constraint for valid input types
    create constraint(:prisc_decision_inputs, :valid_input_type,
      check: "type IN ('obituary_detection', 'social_silence', 'email_bounce', 'guardian_report', 'official_record', 'employer_notification', 'family_contact')"
    )

    # Constraint for valid probability range
    create constraint(:prisc_decision_inputs, :valid_probability_range,
      check: "death_probability >= 0.0 AND death_probability <= 1.0"
    )
  end
end
