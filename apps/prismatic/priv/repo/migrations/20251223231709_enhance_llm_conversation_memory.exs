defmodule Prismatic.Repo.Migrations.EnhanceLlmConversationMemory do
  @moduledoc """
  Enhances LLM tables for Unified Command integration Phases 3-6.

  Adds:
  - Session-based conversation memory with relevance scoring
  - Quality gate validation tracking
  - Agent bridge invocation logging
  - Cost tracking enhancements

  Part of ARCHER SUPREME Unified LLM Integration mission.
  """

  use Ecto.Migration

  def change do
    # ==========================================================================
    # Phase 3: Conversation Memory Enhancements
    # ==========================================================================

    # Add relevance scoring to llm_turns
    alter table(:llm_turns) do
      add_if_not_exists :relevance_score, :float, default: 1.0
      add_if_not_exists :context_priority, :string, default: "normal"
      add_if_not_exists :embedding_vector, {:array, :float}
    end

    create_if_not_exists index(:llm_turns, [:relevance_score])
    create_if_not_exists index(:llm_turns, [:context_priority])

    # Create llm_sessions table for session management
    create_if_not_exists table(:llm_sessions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :session_key, :string, null: false
      add :user_id, :string
      add :provider, :string
      add :model, :string
      add :context_window_tokens, :integer, default: 8000
      add :max_messages, :integer, default: 100
      add :status, :string, default: "active"
      add :metadata, :map, default: %{}
      add :last_activity_at, :utc_datetime
      add :expires_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:llm_sessions, [:session_key])
    create_if_not_exists index(:llm_sessions, [:user_id])
    create_if_not_exists index(:llm_sessions, [:status])
    create_if_not_exists index(:llm_sessions, [:last_activity_at])
    create_if_not_exists index(:llm_sessions, [:expires_at])

    # ==========================================================================
    # Phase 4: Quality Gate Validation Tracking
    # ==========================================================================

    create_if_not_exists table(:llm_quality_validations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :run_id, references(:llm_runs, type: :binary_id, on_delete: :delete_all)
      add :session_id, references(:llm_sessions, type: :binary_id, on_delete: :delete_all)

      # Validation results
      add :valid, :boolean, null: false
      add :quality_score, :float
      add :issues, {:array, :string}, default: []
      add :warnings, {:array, :string}, default: []

      # Gates checked
      add :gates_checked, {:array, :string}, default: []
      add :gate_results, :map, default: %{}

      # Retry tracking
      add :retry_count, :integer, default: 0
      add :final_attempt, :boolean, default: true

      # Request/response details
      add :original_prompt, :text
      add :response_content, :text
      add :provider, :string
      add :model, :string

      # Timing
      add :validation_duration_ms, :integer

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:llm_quality_validations, [:run_id])
    create_if_not_exists index(:llm_quality_validations, [:session_id])
    create_if_not_exists index(:llm_quality_validations, [:valid])
    create_if_not_exists index(:llm_quality_validations, [:quality_score])
    create_if_not_exists index(:llm_quality_validations, [:provider])
    create_if_not_exists index(:llm_quality_validations, [:inserted_at])

    # ==========================================================================
    # Phase 5: Cost Tracking Enhancements
    # ==========================================================================

    # Add tenant tracking to llm_costs
    alter table(:llm_costs) do
      add_if_not_exists :tenant_id, :string
      add_if_not_exists :user_id, :string
      add_if_not_exists :trace_id, :string
      add_if_not_exists :cost_type, :string, default: "inference"
    end

    create_if_not_exists index(:llm_costs, [:tenant_id])
    create_if_not_exists index(:llm_costs, [:user_id])
    create_if_not_exists index(:llm_costs, [:trace_id])
    create_if_not_exists index(:llm_costs, [:cost_type])
    create_if_not_exists index(:llm_costs, [:inserted_at])

    # Create llm_cost_quotas table
    create_if_not_exists table(:llm_cost_quotas, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :tenant_id, :string, null: false

      # Daily quotas
      add :daily_requests, :integer, default: 10_000
      add :daily_tokens, :integer, default: 1_000_000
      add :daily_cost_usd, :decimal, precision: 10, scale: 2, default: 100.0

      # Monthly quotas
      add :monthly_requests, :integer, default: 250_000
      add :monthly_tokens, :integer, default: 25_000_000
      add :monthly_cost_usd, :decimal, precision: 10, scale: 2, default: 2500.0

      # Warning thresholds (percentage)
      add :warning_threshold, :float, default: 0.8
      add :hard_limit_enabled, :boolean, default: false

      # Status
      add :is_active, :boolean, default: true

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists unique_index(:llm_cost_quotas, [:tenant_id])
    create_if_not_exists index(:llm_cost_quotas, [:is_active])

    # Create llm_cost_alerts table
    create_if_not_exists table(:llm_cost_alerts, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :tenant_id, :string, null: false
      add :alert_type, :string, null: false
      add :metric, :string, null: false
      add :current_value, :float, null: false
      add :limit_value, :float, null: false
      add :percentage, :float
      add :message, :text
      add :acknowledged_at, :utc_datetime
      add :resolved_at, :utc_datetime
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:llm_cost_alerts, [:tenant_id])
    create_if_not_exists index(:llm_cost_alerts, [:alert_type])
    create_if_not_exists index(:llm_cost_alerts, [:metric])
    create_if_not_exists index(:llm_cost_alerts, [:inserted_at])

    # ==========================================================================
    # Phase 6: Agent Bridge Invocation Logging
    # ==========================================================================

    create_if_not_exists table(:llm_agent_invocations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :run_id, references(:llm_runs, type: :binary_id, on_delete: :delete_all)
      add :session_id, references(:llm_sessions, type: :binary_id, on_delete: :delete_all)

      # Agent details
      add :agent_id, :string, null: false
      add :command_format, :string
      add :parameters, :map, default: %{}

      # Execution results
      add :status, :string, null: false
      add :result, :map
      add :error_message, :text

      # Timing
      add :duration_ms, :integer
      add :queued_at, :utc_datetime
      add :started_at, :utc_datetime
      add :completed_at, :utc_datetime

      # Context
      add :trigger_content, :text
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists index(:llm_agent_invocations, [:run_id])
    create_if_not_exists index(:llm_agent_invocations, [:session_id])
    create_if_not_exists index(:llm_agent_invocations, [:agent_id])
    create_if_not_exists index(:llm_agent_invocations, [:status])
    create_if_not_exists index(:llm_agent_invocations, [:inserted_at])

    # ==========================================================================
    # Summary View (for dashboard queries)
    # ==========================================================================

    execute """
            CREATE OR REPLACE VIEW llm_cost_summary AS
            SELECT
              c.tenant_id,
              c.provider,
              c.model,
              DATE(c.inserted_at) as date,
              COUNT(*) as request_count,
              SUM(c.input_tokens) as total_input_tokens,
              SUM(c.output_tokens) as total_output_tokens,
              SUM(c.input_tokens + c.output_tokens) as total_tokens,
              SUM(c.total_cost_usd) as total_cost
            FROM llm_costs c
            GROUP BY c.tenant_id, c.provider, c.model, DATE(c.inserted_at)
            ORDER BY date DESC, total_cost DESC
            """,
            "DROP VIEW IF EXISTS llm_cost_summary"
  end
end
