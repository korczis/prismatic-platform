defmodule PrismaticWeb.Repo.Migrations.CreateProspects do
  @moduledoc """
  Creates prospects table for customer discovery management.

  PLAT-3029: Complete Ecto schema and database persistence implementation.

  ## Schema Overview

  - **prospects**: Customer discovery prospects with outreach tracking,
    interview scheduling, and response management.

  ## Features

  - Segment and status enums for structured data
  - Soft delete support via deleted_at timestamp
  - Comprehensive indexing for query performance
  - Email uniqueness constraint
  - PostgreSQL check constraints for data validation
  """

  use Ecto.Migration

  def up do
    # Create prospects table
    create table(:prospects, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Basic information
      add :name, :string, null: false, comment: "Prospect name"
      add :company, :string, comment: "Company name"
      add :email, :string, null: false, comment: "Email address (unique)"

      add :linkedin_url, :string,
        comment: "LinkedIn profile URL"

      add :segment, :string,
        null: false,
        comment: "Target segment (law_enforcement, legal_professionals, etc.)"

      add :status, :string,
        null: false,
        default: "new",
        comment: "Current status (new, contacted, responded, scheduled, etc.)"

      add :notes, :text,
        null: false,
        default: "",
        comment: "Additional notes about the prospect"

      # Outreach tracking
      add :outreach_template, :string,
        comment: "Template ID used for outreach"

      add :outreach_sent_at, :utc_datetime,
        comment: "Timestamp when outreach was sent"

      add :last_contact, :utc_datetime,
        comment: "Timestamp of last contact"

      # Interview scheduling
      add :interview_scheduled_at, :utc_datetime,
        comment: "Scheduled interview timestamp"

      add :interview_duration, :integer,
        comment: "Interview duration in minutes"

      add :interview_notes, :text,
        comment: "Notes from the interview"

      # Response tracking
      add :response_type, :string,
        comment: "Type of response (positive, neutral, negative, etc.)"

      add :response_received_at, :utc_datetime,
        comment: "Timestamp when response was received"

      # Soft delete support
      add :deleted_at, :utc_datetime,
        comment: "Soft delete timestamp (NULL = active)"

      timestamps(type: :utc_datetime)
    end

    # Unique constraint on email
    create unique_index(:prospects, [:email],
             name: :prospects_email_unique_idx,
             comment: "Enforce unique email addresses"
           )

    # Index on segment for filtering
    create index(:prospects, [:segment],
             name: :prospects_segment_idx,
             comment: "Optimize filtering by segment"
           )

    # Index on status for filtering
    create index(:prospects, [:status],
             name: :prospects_status_idx,
             comment: "Optimize filtering by status"
           )

    # Composite index for segment + status queries
    create index(:prospects, [:segment, :status],
             name: :prospects_segment_status_idx,
             comment: "Optimize combined segment and status queries"
           )

    # Index on inserted_at for sorting
    create index(:prospects, [:inserted_at],
             name: :prospects_inserted_at_idx,
             comment: "Optimize sorting by creation date"
           )

    # Index for soft delete queries (only active prospects)
    create index(:prospects, [:deleted_at],
             where: "deleted_at IS NULL",
             name: :prospects_active_idx,
             comment: "Optimize queries for active (non-deleted) prospects"
           )

    # Index on last_contact for follow-up tracking
    create index(:prospects, [:last_contact],
             name: :prospects_last_contact_idx,
             comment: "Optimize follow-up tracking queries"
           )

    # Index on interview_scheduled_at for calendar views
    create index(:prospects, [:interview_scheduled_at],
             where: "interview_scheduled_at IS NOT NULL",
             name: :prospects_interview_scheduled_idx,
             comment: "Optimize interview scheduling queries"
           )

    # Check constraint for valid segment values
    execute("""
    ALTER TABLE prospects
    ADD CONSTRAINT prospects_segment_check
    CHECK (segment IN (
      'law_enforcement',
      'legal_professionals',
      'journalists',
      'investigators',
      'compliance_officers',
      'risk_analysts',
      'other'
    ))
    """)

    # Check constraint for valid status values
    execute("""
    ALTER TABLE prospects
    ADD CONSTRAINT prospects_status_check
    CHECK (status IN (
      'new',
      'contacted',
      'responded',
      'scheduled',
      'interviewed',
      'converted',
      'declined',
      'inactive'
    ))
    """)

    # Check constraint for valid response_type values
    execute("""
    ALTER TABLE prospects
    ADD CONSTRAINT prospects_response_type_check
    CHECK (
      response_type IS NULL OR
      response_type IN (
        'positive',
        'neutral',
        'negative',
        'interested',
        'not_interested',
        'need_more_info'
      )
    )
    """)

    # Check constraint for valid interview_duration
    execute("""
    ALTER TABLE prospects
    ADD CONSTRAINT prospects_interview_duration_check
    CHECK (
      interview_duration IS NULL OR
      (interview_duration > 0 AND interview_duration <= 480)
    )
    """)

    # Check constraint for valid email format (basic)
    execute("""
    ALTER TABLE prospects
    ADD CONSTRAINT prospects_email_format_check
    CHECK (email ~* '^[^\\s]+@[^\\s]+\\.[^\\s]+$')
    """)
  end

  def down do
    drop table(:prospects)
  end
end
