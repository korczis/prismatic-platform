ExUnit.start(exclude: [:integration, :skip])

# Start the application for tests
{:ok, _} = Application.ensure_all_started(:ai_drift_standalone)

# Start AiDriftWeb.Endpoint for controller tests
{:ok, _} = AiDriftWeb.Endpoint.start_link()

# Setup Ecto SQL Sandbox for test isolation
Ecto.Adapters.SQL.Sandbox.mode(AiDrift.Repo, :manual)
