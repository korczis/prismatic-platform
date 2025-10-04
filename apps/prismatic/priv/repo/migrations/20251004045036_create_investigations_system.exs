defmodule Prismatic.Repo.Migrations.CreateInvestigationsSystem do
  use Ecto.Migration

  def change do
    # Investigation Templates - Generic, configurable investigation definitions
    create table(:investigation_templates, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :name, :string, null: false
      add :slug, :string, null: false
      add :category, :string, null: false
      add :description, :text
      add :duration_hours, :integer

      # Data-driven configuration stored as JSONB
      add :data_sources, :jsonb, default: "[]", null: false
      add :report_sections, :jsonb, default: "[]", null: false
      add :workflow_config, :jsonb, default: "{}", null: false
      add :pricing_config, :jsonb, default: "{}", null: false
      add :metadata, :jsonb, default: "{}", null: false

      # Status and versioning
      add :active, :boolean, default: true, null: false
      add :version, :string

      timestamps()
    end

    create unique_index(:investigation_templates, [:slug])
    create index(:investigation_templates, [:category])
    create index(:investigation_templates, [:active])

    # Investigations - Actual investigation instances
    create table(:investigations, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :template_id, references(:investigation_templates, type: :uuid, on_delete: :restrict),
        null: false

      # Target and client data (flexible JSON)
      add :target_data, :jsonb, null: false
      add :client_data, :jsonb

      # Investigation configuration (overrides template defaults)
      add :config, :jsonb, default: "{}", null: false

      # Status and progress
      add :status, :string, default: "pending", null: false
      add :priority, :string, default: "normal", null: false
      add :progress_percentage, :integer, default: 0, null: false

      # Workflow tracking
      add :current_stage, :string
      add :workflow_state, :jsonb, default: "{}", null: false

      # Results and deliverables
      add :findings, :jsonb, default: "{}", null: false
      add :report_data, :jsonb, default: "{}", null: false
      add :report_generated_at, :utc_datetime

      # Pricing and payment
      add :price, :decimal, precision: 10, scale: 2
      add :currency, :string, default: "EUR"
      add :payment_status, :string, default: "pending", null: false
      add :paid_at, :utc_datetime

      # Metadata
      add :metadata, :jsonb, default: "{}", null: false
      add :assigned_to, :string
      add :due_at, :utc_datetime
      add :completed_at, :utc_datetime

      timestamps()
    end

    create index(:investigations, [:template_id])
    create index(:investigations, [:status])
    create index(:investigations, [:priority])
    create index(:investigations, [:assigned_to])
    create index(:investigations, [:due_at])
    create index(:investigations, [:payment_status])
    create index(:investigations, [:inserted_at])

    # Data Source Results - Raw and processed data from connectors
    create table(:data_source_results, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :investigation_id, references(:investigations, type: :uuid, on_delete: :delete_all),
        null: false

      # Connector information
      add :connector_name, :string, null: false
      add :connector_version, :string

      # Data storage
      add :raw_data, :jsonb
      add :processed_data, :jsonb
      add :metadata, :jsonb, default: "{}", null: false

      # Status and timing
      add :status, :string, default: "pending", null: false
      add :fetched_at, :utc_datetime
      add :processing_completed_at, :utc_datetime
      add :error_message, :text

      timestamps()
    end

    create index(:data_source_results, [:investigation_id])
    create index(:data_source_results, [:connector_name])
    create index(:data_source_results, [:status])
    create index(:data_source_results, [:fetched_at])

    # Target Segments - Configurable prospect segmentation (alfa/omega, etc.)
    create table(:target_segments, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :name, :string, null: false
      add :slug, :string, null: false
      add :description, :text

      # Segmentation criteria (data-driven)
      add :criteria, :jsonb, default: "{}", null: false
      add :outreach_config, :jsonb, default: "{}", null: false
      add :metadata, :jsonb, default: "{}", null: false

      # Metrics
      add :conversion_metrics, :jsonb, default: "{}", null: false

      add :active, :boolean, default: true, null: false

      timestamps()
    end

    create unique_index(:target_segments, [:slug])
    create index(:target_segments, [:active])

    # Prospects - Sales/outreach targets
    create table(:prospects, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :segment_id, references(:target_segments, type: :uuid, on_delete: :nilify_all)

      # Contact information
      add :name, :string, null: false
      add :company, :string
      add :title, :string
      add :email, :string
      add :phone, :string
      add :linkedin_url, :string

      # Segmentation and scoring
      add :segment_type, :string # "alfa", "omega", custom
      add :score, :decimal, precision: 5, scale: 2
      add :priority, :string, default: "normal"

      # Outreach tracking
      add :status, :string, default: "not_contacted", null: false
      add :last_contact_at, :utc_datetime
      add :next_action, :string
      add :next_action_at, :utc_datetime

      # Metadata
      add :metadata, :jsonb, default: "{}", null: false
      add :notes, :text

      timestamps()
    end

    create index(:prospects, [:segment_id])
    create index(:prospects, [:segment_type])
    create index(:prospects, [:status])
    create index(:prospects, [:score])
    create index(:prospects, [:last_contact_at])
    create index(:prospects, [:email])

    # Outreach Activities - Track all sales interactions
    create table(:outreach_activities, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :prospect_id, references(:prospects, type: :uuid, on_delete: :delete_all), null: false

      # Activity details
      add :type, :string, null: false # "linkedin_dm", "email", "call", "demo"
      add :channel, :string, null: false # "linkedin", "email", "phone"
      add :subject, :string
      add :message, :text
      add :template_used, :string

      # Status
      add :status, :string, default: "sent", null: false # "sent", "delivered", "read", "replied"
      add :response_received, :boolean, default: false

      # Timing
      add :sent_at, :utc_datetime
      add :delivered_at, :utc_datetime
      add :read_at, :utc_datetime
      add :replied_at, :utc_datetime

      # Response tracking
      add :response_text, :text
      add :sentiment, :string # "positive", "negative", "neutral"

      # Metadata
      add :metadata, :jsonb, default: "{}", null: false

      timestamps()
    end

    create index(:outreach_activities, [:prospect_id])
    create index(:outreach_activities, [:type])
    create index(:outreach_activities, [:status])
    create index(:outreach_activities, [:sent_at])
    create index(:outreach_activities, [:response_received])
  end
end
