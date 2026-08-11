defmodule Prismatic.Repo.Migrations.CreateDdDataroomTables do
  @moduledoc """
  Creates tables for seller-side DD dataroom foundation.

  Tables:
  - dd_deals - M&A deal lifecycle tracking
  - dd_dataroom_documents - Document checklist and tracking
  - dd_qa_questions - Buyer question queue
  - dd_qa_answer_drafts - Internal answer drafts with approval
  - dd_activity_events - Immutable audit trail
  """

  use Ecto.Migration

  def change do
    # -----------------------------------------------------------
    # Deals
    # -----------------------------------------------------------
    create table(:dd_deals, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:name, :string, null: false)
      add(:code_name, :string)
      add(:description, :text)
      add(:phase, :string, null: false, default: "preparation")
      add(:status, :string, null: false, default: "active")
      add(:target_entity_name, :string)
      add(:locale, :string, default: "en")
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(
      unique_index(:dd_deals, [:code_name],
        where: "code_name IS NOT NULL",
        name: :dd_deals_code_name_index
      )
    )

    create(index(:dd_deals, [:status]))
    create(index(:dd_deals, [:phase]))

    # -----------------------------------------------------------
    # Dataroom Documents
    # -----------------------------------------------------------
    create table(:dd_dataroom_documents, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:deal_id, references(:dd_deals, type: :uuid, on_delete: :delete_all), null: false)
      add(:title, :string, null: false)
      add(:title_local, :string)
      add(:category, :string, null: false)
      add(:subcategory, :string)
      add(:status, :string, null: false, default: "missing")
      add(:responsible_person, :string)
      add(:deadline, :date)
      add(:version, :integer, default: 1)
      add(:tags, {:array, :string}, default: [])
      add(:notes, :text)
      add(:file_reference, :string)
      add(:content_hash, :string)
      add(:risk_flags, {:array, :string}, default: [])
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_dataroom_documents, [:deal_id]))
    create(index(:dd_dataroom_documents, [:deal_id, :category]))
    create(index(:dd_dataroom_documents, [:deal_id, :status]))
    create(index(:dd_dataroom_documents, [:responsible_person]))

    # -----------------------------------------------------------
    # Q&A Questions
    # -----------------------------------------------------------
    create table(:dd_qa_questions, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:deal_id, references(:dd_deals, type: :uuid, on_delete: :delete_all), null: false)
      add(:question_number, :integer)
      add(:question_text, :text, null: false)
      add(:category, :string, null: false)
      add(:priority, :string, null: false, default: "medium")
      add(:source, :string, default: "manual")
      add(:assigned_to, :string)
      add(:status, :string, null: false, default: "new")
      add(:due_date, :date)
      add(:related_document_ids, {:array, :uuid}, default: [])
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_qa_questions, [:deal_id]))
    create(index(:dd_qa_questions, [:deal_id, :status]))
    create(index(:dd_qa_questions, [:deal_id, :category]))
    create(index(:dd_qa_questions, [:assigned_to]))

    create(
      unique_index(:dd_qa_questions, [:deal_id, :question_number],
        where: "question_number IS NOT NULL",
        name: :dd_qa_questions_deal_number_index
      )
    )

    # -----------------------------------------------------------
    # Q&A Answer Drafts
    # -----------------------------------------------------------
    create table(:dd_qa_answer_drafts, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("gen_random_uuid()"))

      add(:question_id, references(:dd_qa_questions, type: :uuid, on_delete: :delete_all),
        null: false
      )

      add(:version, :integer, default: 1)
      add(:answer_text, :text, null: false)
      add(:evidence_references, {:array, :map}, default: [])
      add(:risk_notes, :text)
      add(:disclosure_warnings, {:array, :string}, default: [])
      add(:verification_notes, :text)
      add(:recommended_reviewer, :string)
      add(:approval_status, :string, null: false, default: "draft")
      add(:approved_by, :string)
      add(:approved_at, :utc_datetime_usec)
      add(:rejection_reason, :text)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_qa_answer_drafts, [:question_id]))
    create(index(:dd_qa_answer_drafts, [:approval_status]))

    # -----------------------------------------------------------
    # Activity Events (Audit Trail)
    # -----------------------------------------------------------
    create table(:dd_activity_events, primary_key: false) do
      add(:id, :uuid, primary_key: true, default: fragment("gen_random_uuid()"))
      add(:deal_id, references(:dd_deals, type: :uuid, on_delete: :delete_all), null: false)
      add(:event_type, :string, null: false)
      add(:entity_type, :string, null: false)
      add(:entity_id, :uuid)
      add(:actor, :string)
      add(:details, :map, default: %{})

      # Immutable - only inserted_at, no updated_at
      add(:inserted_at, :utc_datetime_usec, null: false, default: fragment("now()"))
    end

    create(index(:dd_activity_events, [:deal_id]))
    create(index(:dd_activity_events, [:deal_id, :event_type]))
    create(index(:dd_activity_events, [:deal_id, :entity_type]))
    create(index(:dd_activity_events, [:inserted_at]))
  end
end
