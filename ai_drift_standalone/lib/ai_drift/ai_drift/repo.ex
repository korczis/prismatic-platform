defmodule AiDrift.Repo do
  @moduledoc """
  Ecto repository for AI Drift application database operations.

  This module provides the database access layer for AI Drift, handling all
  persistent data operations for drift detection, baselines, risk scoring,
  and alert management.

  ## Tables Managed

  - `ai_drift_events` - Event ingestion with TTL policy
  - `ai_drift_baselines` - Computed baselines for drift detection
  - `ai_drift_detections` - Detected drift events with severity
  - `ai_drift_risk_scores` - Calculated risk scores
  - `ai_drift_alerts` - Generated alerts from drift detection
  - `ai_drift_audit_trail` - Complete audit trail for compliance
  - `ai_drift_lineage` - System lineage and change tracking
  """

  use Ecto.Repo,
    otp_app: :ai_drift_standalone,
    adapter: Ecto.Adapters.Postgres
end
