defmodule AiDrift.Repo do
  @moduledoc """
  Ecto repository for AI Drift Calibration Laboratory database operations.

  This module provides database access layer using PostgreSQL as the backend.
  It handles all persistent data operations for the AI drift detection system.
  """

  use Ecto.Repo,
    otp_app: :ai_drift,
    adapter: Ecto.Adapters.Postgres
end
