defmodule PrismaticWeb.Repo.Migrations.CreateScheduledFollowUps do
  @moduledoc """
  Creates scheduled_follow_ups table for automated prospect follow-up management.

  PLAT-3032: Add automated follow-up scheduling.

  ## Schema Overview

  - **scheduled_follow_ups**: Scheduled follow-up actions for prospects with
    automated execution tracking and cancellation support.

  ## Features

  - Flexible follow-up sequences (email, LinkedIn, phone)
  - Smart timing with business hours and time zone support
  - Status tracking (pending, executed, cancelled, failed)
  - Execution result storage for debugging and analytics
  - Comprehensive indexing for query performance
  - Foreign key relationship to prospects table
  """

  use Ecto.Migration

  def up do
    # Create scheduled_follow_ups table
    create table(:scheduled_follow_ups, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Foreign key to prospects
      add :prospect_id, references(:prospects, type: :binary_id, on_delete: :delete_all),
        null: false,
        comment: "Prospect receiving the follow-up"

      # Follow-up sequence information
      add :sequence_type, :string,
        null: false,
        comment:
          "Type of follow-up sequence (initial_outreach, interview_reminder, response_follow_up, etc.)"

      add :step_number, :integer,
        null: false,
        comment: "Step number in the sequence (1, 2, 3, etc.)"

      # Scheduling information
      add :scheduled_at, :utc_datetime,
        null: false,
        comment: "When this follow-up should be executed"

      add :follow_up_type, :string,
        null: false,
        comment: "Type of follow-up action (email, linkedin, phone, sms)"

      add :template_id, :string,
        null: false,
        comment: "Template identifier to use for this follow-up"

      # Execution tracking
      add :status, :string,
        null: false,
        default: "pending",
        comment: "Current status (pending, executed, cancelled, failed)"

      add :executed_at, :utc_datetime,
        comment: "When this follow-up was actually executed"

      add :execution_result, :map,
        comment: "Result details from delivery service (message_id, delivery_status, etc.)"

      add :cancelled_reason, :string,
        comment: "Why this follow-up was cancelled (prospect_responded, converted, etc.)"

      add :cancelled_at, :utc_datetime,
        comment: "When this follow-up was cancelled"

      # Retry tracking
      add :retry_count, :integer,
        null: false,
        default: 0,
        comment: "Number of retry attempts"

      add :max_retries, :integer,
        null: false,
        default: 3,
        comment: "Maximum number of retry attempts"

      add :last_error, :text,
        comment: "Last error message if execution failed"

      timestamps(type: :utc_datetime)
    end

    # Foreign key index for prospect lookups
    create index(:scheduled_follow_ups, [:prospect_id],
             name: :scheduled_follow_ups_prospect_id_idx,
             comment: "Optimize lookups by prospect"
           )

    # Index on scheduled_at for processing pending follow-ups
    # Note: Cannot use NOW() in index predicate, so we index all pending with scheduled_at
    create index(:scheduled_follow_ups, [:status, :scheduled_at],
             where: "status = 'pending'",
             name: :scheduled_follow_ups_due_idx,
             comment: "Optimize queries for due follow-ups"
           )

    # Index on status for filtering
    create index(:scheduled_follow_ups, [:status],
             name: :scheduled_follow_ups_status_idx,
             comment: "Optimize filtering by status"
           )

    # Composite index for sequence tracking
    create index(:scheduled_follow_ups, [:prospect_id, :sequence_type, :step_number],
             name: :scheduled_follow_ups_sequence_idx,
             comment: "Optimize sequence tracking queries"
           )

    # Index on follow_up_type for analytics
    create index(:scheduled_follow_ups, [:follow_up_type],
             name: :scheduled_follow_ups_type_idx,
             comment: "Optimize analytics by follow-up type"
           )

    # Composite index for pending follow-ups processing
    create index(:scheduled_follow_ups, [:status, :scheduled_at],
             where: "status = 'pending'",
             name: :scheduled_follow_ups_pending_idx,
             comment: "Optimize pending follow-up processing"
           )

    # Check constraint for valid sequence types
    execute("""
    ALTER TABLE scheduled_follow_ups
    ADD CONSTRAINT scheduled_follow_ups_sequence_type_check
    CHECK (sequence_type IN (
      'initial_outreach',
      'interview_reminder',
      'interview_follow_up',
      'response_follow_up',
      'no_response_follow_up',
      'positive_response',
      'interested_response'
    ))
    """)

    # Check constraint for valid follow-up types
    execute("""
    ALTER TABLE scheduled_follow_ups
    ADD CONSTRAINT scheduled_follow_ups_follow_up_type_check
    CHECK (follow_up_type IN (
      'email',
      'linkedin',
      'phone',
      'sms'
    ))
    """)

    # Check constraint for valid status values
    execute("""
    ALTER TABLE scheduled_follow_ups
    ADD CONSTRAINT scheduled_follow_ups_status_check
    CHECK (status IN (
      'pending',
      'executed',
      'cancelled',
      'failed'
    ))
    """)

    # Check constraint for positive step numbers
    execute("""
    ALTER TABLE scheduled_follow_ups
    ADD CONSTRAINT scheduled_follow_ups_step_number_check
    CHECK (step_number > 0)
    """)

    # Check constraint for non-negative retry counts
    execute("""
    ALTER TABLE scheduled_follow_ups
    ADD CONSTRAINT scheduled_follow_ups_retry_count_check
    CHECK (retry_count >= 0 AND retry_count <= max_retries)
    """)

    # Check constraint for scheduled_at in the future (for pending)
    execute("""
    ALTER TABLE scheduled_follow_ups
    ADD CONSTRAINT scheduled_follow_ups_scheduled_at_check
    CHECK (
      status != 'pending' OR
      scheduled_at >= inserted_at
    )
    """)
  end

  def down do
    drop table(:scheduled_follow_ups)
  end
end
