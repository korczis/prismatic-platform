defmodule AiDriftStandalone.Repo do
  @moduledoc """
  Ecto repository for AI Drift Standalone application database operations.

  This module provides the database access layer for AI Drift in standalone mode,
  handling all persistent data operations for drift detection, baselines, risk scoring,
  and alert management.

  ## Database Configuration

  The repository connects to `ai_drift_standalone_dev` database in development mode.
  This is separate from the umbrella application's database to ensure complete isolation.

  ## Tables Managed

  - `ai_drift_events` - Event ingestion with TTL policy
  - `ai_drift_baselines` - Computed baselines for drift detection
  - `ai_drift_detections` - Detected drift events with severity
  - `ai_drift_risk_scores` - Calculated risk scores
  - `ai_drift_alerts` - Generated alerts from drift detection
  - `ai_drift_audit_trail` - Complete audit trail for compliance
  - `ai_drift_lineage` - System lineage and change tracking
  - `ai_drift_decisions` - Decision records (governance)
  - `ai_drift_non_conclusions` - Non-conclusion tracking
  - `ai_drift_narratives` - Narrative records
  - `ai_drift_timing_context` - Timing context for decisions
  - `ai_drift_risk_accumulation` - Risk accumulation tracking
  - `ai_drift_alert_routes` - Alert routing configuration

  ## Multi-tenancy Support

  All tables include `organization_id` field for multi-tenant isolation.
  Use `Ecto.Query.where(query, organization_id: ^org_id)` in all queries.

  ## Usage

      # Insert a new event
      AiDriftStandalone.Repo.insert(%AiDrift.Core.Event{
        event_type: "decision",
        event_data: %{...},
        organization_id: org_id
      })

      # Query with multi-tenancy
      import Ecto.Query

      AiDrift.Core.Event
      |> where(organization_id: ^org_id)
      |> where(event_type: "decision")
      |> AiDriftStandalone.Repo.all()
  """

  use Ecto.Repo,
    otp_app: :ai_drift_standalone,
    adapter: Ecto.Adapters.Postgres

  @doc """
  Initialize the repository with default configuration.
  """
  def init(_type, config) do
    # Ensure we use the standalone database
    config = Keyword.put(config, :database, "ai_drift_standalone_dev")
    {:ok, config}
  end
end