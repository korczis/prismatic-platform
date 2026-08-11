defmodule Prismatic.Repo.Migrations.CreateDdDecisionEngineTables do
  @moduledoc """
  Creates the decision engine tables for evidence-based DD decision support.

  Tables:
  - dd_decision_cases: Decision cases linking to DD cases with lifecycle tracking
  - dd_evidence_items: Structured evidence with provenance and reliability
  - dd_hypotheses: Explicit hypotheses with supporting/contradicting evidence links
  - dd_score_cards: Multi-dimension scorecards with weighted breakdowns
  - dd_recommendations: Decision outputs with confidence and explanation
  - dd_outcome_records: Post-decision reality tracking for calibration
  """

  use Ecto.Migration

  def change do
    # Decision Cases - the central decision unit
    create table(:dd_decision_cases, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:case_id, :string, null: true)
      add(:title, :string, null: false)
      add(:description, :text)
      add(:subject_name, :string, null: false)
      add(:subject_type, :string, null: false, default: "company")
      add(:status, :string, null: false, default: "open")
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_decision_cases, [:status]))
    create(index(:dd_decision_cases, [:case_id]))
    create(index(:dd_decision_cases, [:inserted_at]))

    # Evidence Items - traceable evidence with provenance
    create table(:dd_evidence_items, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_case_id,
        references(:dd_decision_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:title, :string, null: false)
      add(:content, :text)
      add(:category, :string, null: false)
      add(:source_type, :string, null: false, default: "manual")
      add(:source_ref, :string)
      add(:reliability, :float, null: false, default: 0.5)
      add(:direction, :string, null: false, default: "neutral")
      add(:finding_id, :binary_id)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_evidence_items, [:decision_case_id]))
    create(index(:dd_evidence_items, [:category]))
    create(index(:dd_evidence_items, [:direction]))

    # Hypotheses - competing explanations
    create table(:dd_hypotheses, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_case_id,
        references(:dd_decision_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:label, :string, null: false)
      add(:description, :text)
      add(:category, :string, null: false, default: "risk")
      add(:prior_confidence, :float, null: false, default: 0.5)
      add(:posterior_confidence, :float)
      add(:supporting_evidence_ids, {:array, :binary_id}, default: [])
      add(:contradicting_evidence_ids, {:array, :binary_id}, default: [])
      add(:status, :string, null: false, default: "active")
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_hypotheses, [:decision_case_id]))
    create(index(:dd_hypotheses, [:status]))

    # Score Cards - multi-dimension assessment
    create table(:dd_score_cards, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_case_id,
        references(:dd_decision_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:version, :integer, null: false, default: 1)
      add(:engine_version, :string, null: false)
      add(:scoring_hash, :string)

      # Dimension scores (0-100 each)
      add(:legal_compliance_score, :integer, null: false, default: 0)
      add(:financial_operational_score, :integer, null: false, default: 0)
      add(:integrity_transparency_score, :integer, null: false, default: 0)
      add(:evidence_completeness_score, :integer, null: false, default: 0)

      # Weights (sum to 1.0)
      add(:legal_weight, :float, null: false, default: 0.3)
      add(:financial_weight, :float, null: false, default: 0.25)
      add(:integrity_weight, :float, null: false, default: 0.25)
      add(:evidence_weight, :float, null: false, default: 0.2)

      # Computed aggregates
      add(:overall_score, :integer, null: false, default: 0)
      add(:confidence, :float, null: false, default: 0.0)
      add(:contradiction_index, :float, null: false, default: 0.0)
      add(:evidence_coverage, :float, null: false, default: 0.0)

      # Breakdown details
      add(:dimension_details, :map, default: %{})
      add(:top_drivers, {:array, :map}, default: [])
      add(:missing_evidence, {:array, :string}, default: [])
      add(:contradictions, {:array, :map}, default: [])

      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_score_cards, [:decision_case_id]))
    create(unique_index(:dd_score_cards, [:decision_case_id, :version]))

    # Recommendations - the decision output
    create table(:dd_recommendations, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_case_id,
        references(:dd_decision_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:score_card_id, references(:dd_score_cards, type: :binary_id, on_delete: :nilify_all))

      add(:verdict, :string, null: false)
      add(:confidence, :float, null: false)
      add(:risk_level, :string, null: false, default: "medium")

      # Explanation
      add(:summary, :text, null: false)
      add(:top_drivers, {:array, :map}, default: [])
      add(:counter_evidence, {:array, :map}, default: [])
      add(:what_would_change, {:array, :string}, default: [])
      add(:missing_critical, {:array, :string}, default: [])

      # Hypothesis selection
      add(:selected_hypothesis_id, :binary_id)
      add(:hypothesis_ranking, {:array, :map}, default: [])

      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_recommendations, [:decision_case_id]))
    create(index(:dd_recommendations, [:verdict]))

    # Outcome Records - feedback loop
    create table(:dd_outcome_records, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_case_id,
        references(:dd_decision_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(
        :recommendation_id,
        references(:dd_recommendations, type: :binary_id, on_delete: :nilify_all)
      )

      # What actually happened
      add(:decision_taken, :string, null: false)
      add(:actual_outcome, :string)
      add(:outcome_date, :date)
      add(:correctness, :string)
      add(:hindsight_notes, :text)

      # Calibration data
      add(:recommended_verdict, :string)
      add(:recommended_confidence, :float)
      add(:score_at_decision, :integer)
      add(:confidence_delta, :float)

      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_outcome_records, [:decision_case_id]))
    create(index(:dd_outcome_records, [:correctness]))
  end
end
