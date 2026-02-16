System.put_env("AI_DRIFT_REQUIRE_AUTH", "false")

ExUnit.start()

# Start the application for tests
{:ok, _} = Application.ensure_all_started(:app_ai_drift)
{:ok, _} = Application.ensure_all_started(:app_ai_drift_web)

# Setup Ecto SQL Sandbox for test isolation
Ecto.Adapters.SQL.Sandbox.mode(AppAiDrift.Repo, :manual)
