defmodule Prismatic.Repo.Migrations.CreateDecisionCoreTables do
  @moduledoc """
  Creates the generic Decision Core tables for closed-loop decision infrastructure.

  Tables:
  - decision_core_inputs: Decision problems submitted for evaluation
  - decision_core_hypotheses: Competing interpretations per input
  - decision_core_evaluations: Quantified assessment of each hypothesis
  - decision_core_decisions: Selected hypothesis with full reasoning trace
  - decision_core_outcomes: Real-world results attached post-decision
  - decision_core_calibration_events: Predicted vs observed comparison
  """

  use Ecto.Migration

  def change do
    # Decision Inputs - the submitted decision problem
    create table(:decision_core_inputs, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:source_type, :string, null: false, default: "manual")
      add(:title, :string, null: false)
      add(:problem_statement, :text, null: false)
      add(:context, :text)
      add(:structured_data, :map, default: %{})
      add(:unstructured_data, :text)
      add(:constraints, :map, default: %{})
      add(:submitted_by, :string)
      add(:status, :string, null: false, default: "pending")

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:decision_core_inputs, [:status]))
    create(index(:decision_core_inputs, [:source_type]))
    create(index(:decision_core_inputs, [:inserted_at]))

    # Hypotheses - competing interpretations
    create table(:decision_core_hypotheses, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_input_id,
        references(:decision_core_inputs, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:ordinal, :integer, null: false)
      add(:claim, :text, null: false)
      add(:reasoning_summary, :text)
      add(:assumptions, {:array, :string}, default: [])
      add(:supporting_signals, {:array, :string}, default: [])
      add(:contradictory_signals, {:array, :string}, default: [])

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:decision_core_hypotheses, [:decision_input_id]))
    create(unique_index(:decision_core_hypotheses, [:decision_input_id, :ordinal]))

    # Evaluations - quantified assessment per hypothesis
    create table(:decision_core_evaluations, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :hypothesis_id,
        references(:decision_core_hypotheses, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:confidence_score, :float, null: false)
      add(:uncertainty_score, :float, null: false)
      add(:risk_score, :float, null: false)
      add(:novelty_score, :float)
      add(:missing_data, {:array, :string}, default: [])
      add(:risk_factors, {:array, :string}, default: [])
      add(:evaluator_version, :string, null: false)
      add(:evaluation_trace, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:decision_core_evaluations, [:hypothesis_id]))

    # Decisions - the selected hypothesis with full trace
    create table(:decision_core_decisions, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_input_id,
        references(:decision_core_inputs, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(
        :selected_hypothesis_id,
        references(:decision_core_hypotheses, type: :binary_id, on_delete: :restrict),
        null: false
      )

      add(:decision_score, :float, null: false)
      add(:confidence_score, :float, null: false)
      add(:uncertainty_score, :float, null: false)
      add(:risk_score, :float, null: false)
      add(:selection_rationale, :text, null: false)
      add(:reasoning_trace, :map, default: %{})
      add(:engine_version, :string, null: false)
      add(:deterministic_fingerprint, :string, null: false)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:decision_core_decisions, [:decision_input_id]))
    create(index(:decision_core_decisions, [:deterministic_fingerprint]))

    create(
      unique_index(:decision_core_decisions, [:decision_input_id],
        name: :decision_core_decisions_input_unique
      )
    )

    # Outcomes - real-world results
    create table(:decision_core_outcomes, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_id,
        references(:decision_core_decisions, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:outcome_label, :string, null: false)
      add(:outcome_value, :string)
      add(:success_score, :float, null: false)
      add(:observed_facts, {:array, :string}, default: [])
      add(:notes, :text)
      add(:measured_at, :utc_datetime_usec, null: false)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:decision_core_outcomes, [:decision_id]))

    create(
      unique_index(:decision_core_outcomes, [:decision_id],
        name: :decision_core_outcomes_decision_unique
      )
    )

    # Calibration Events - predicted vs observed
    create table(:decision_core_calibration_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_id,
        references(:decision_core_decisions, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:predicted_confidence, :float, null: false)
      add(:observed_success, :float, null: false)
      add(:calibration_delta, :float, null: false)
      add(:absolute_error, :float, null: false)
      add(:bucket, :string, null: false)
      add(:model_version, :string, null: false)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:decision_core_calibration_events, [:decision_id]))
    create(index(:decision_core_calibration_events, [:bucket]))
    create(index(:decision_core_calibration_events, [:model_version]))
  end
end
