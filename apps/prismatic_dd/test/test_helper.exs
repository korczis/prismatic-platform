ExUnit.start()

# Start the application for tests
Application.ensure_all_started(:prismatic_dd)

# Configure Ecto Sandbox for concurrent test isolation
Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)
