defmodule Prismatic.Repo.Migrations.CreateHawkeyeCustomerTables do
  use Ecto.Migration

  def change do
    # Create customer tiers enum
    execute """
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'customer_tier') THEN
        CREATE TYPE customer_tier AS ENUM ('starter', 'growth', 'enterprise');
      END IF;
    END
    $$;
    """

    # Create customers table
    create table(:hawkeye_customers, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :name, :string, null: false
      add :company_name, :string, null: false
      add :company_domain, :string
      add :tier, :customer_tier, null: false, default: "starter"
      add :status, :string, default: "active"
      add :api_key, :string, null: false
      add :api_secret_hash, :string, null: false
      add :beacon_script_id, :string

      # Rate limiting configuration
      add :rate_limit_per_minute, :integer, default: 60
      add :rate_limit_per_hour, :integer, default: 1000
      add :rate_limit_per_day, :integer, default: 10000

      # Quotas based on tier
      add :monthly_event_quota, :integer, default: 10000
      add :data_retention_days, :integer, default: 30
      add :max_sessions_per_month, :integer, default: 1000

      # Features enabled
      add :features, {:array, :string}, default: []
      add :allowed_domains, {:array, :string}, default: []

      # Billing and contact
      add :billing_email, :string
      add :technical_contact_email, :string
      add :technical_contact_name, :string

      # Beta program
      add :is_beta_customer, :boolean, default: false
      add :beta_feedback_enabled, :boolean, default: true
      add :beta_expires_at, :utc_datetime

      # Analytics
      add :total_events_processed, :integer, default: 0
      add :total_sessions_tracked, :integer, default: 0
      add :last_activity_at, :utc_datetime

      add :metadata, :map, default: %{}

      timestamps()
    end

    create unique_index(:hawkeye_customers, [:api_key])
    create unique_index(:hawkeye_customers, [:company_domain])
    create index(:hawkeye_customers, [:tier])
    create index(:hawkeye_customers, [:status])
    create index(:hawkeye_customers, [:is_beta_customer])

    # Create customer usage tracking table
    create table(:hawkeye_customer_usage, primary_key: false) do
      add :id, :uuid, primary_key: true

      add :customer_id, references(:hawkeye_customers, type: :uuid, on_delete: :delete_all),
        null: false

      add :date, :date, null: false
      add :hour, :integer

      # Usage metrics
      add :events_count, :integer, default: 0
      add :sessions_count, :integer, default: 0
      add :unique_visitors_count, :integer, default: 0
      add :api_calls_count, :integer, default: 0
      add :enrichment_calls_count, :integer, default: 0

      # Performance metrics
      add :avg_response_time_ms, :float
      add :p95_response_time_ms, :float
      add :p99_response_time_ms, :float
      add :error_count, :integer, default: 0
      add :rate_limit_hits, :integer, default: 0

      timestamps(updated_at: false)
    end

    create unique_index(:hawkeye_customer_usage, [:customer_id, :date, :hour])
    create index(:hawkeye_customer_usage, [:customer_id])
    create index(:hawkeye_customer_usage, [:date])

    # Create API audit log
    create table(:hawkeye_api_audit_log, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :customer_id, references(:hawkeye_customers, type: :uuid, on_delete: :delete_all)
      add :endpoint, :string, null: false
      add :method, :string, null: false
      add :status_code, :integer
      add :request_id, :string
      add :ip_address, :inet
      add :user_agent, :text
      add :request_body, :text
      add :response_body, :text
      add :response_time_ms, :integer
      add :error_message, :text

      timestamps(updated_at: false)
    end

    create index(:hawkeye_api_audit_log, [:customer_id])
    create index(:hawkeye_api_audit_log, [:inserted_at])
    create index(:hawkeye_api_audit_log, [:request_id])

    # Add foreign key to visitor_sessions for customer tracking
    execute """
    DO $$
    BEGIN
      IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name = 'visitor_sessions' AND column_name = 'customer_id'
      ) THEN
        ALTER TABLE visitor_sessions ADD COLUMN customer_id UUID REFERENCES hawkeye_customers(id);
        CREATE INDEX visitor_sessions_customer_id_idx ON visitor_sessions(customer_id);
      END IF;
    END
    $$;
    """
  end

  def down do
    # Remove customer_id from visitor_sessions
    execute """
    ALTER TABLE visitor_sessions DROP COLUMN IF EXISTS customer_id;
    """

    drop table(:hawkeye_api_audit_log)
    drop table(:hawkeye_customer_usage)
    drop table(:hawkeye_customers)

    execute "DROP TYPE IF EXISTS customer_tier;"
  end
end
