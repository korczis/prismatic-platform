ExUnit.start()

# Start the application for tests
Application.ensure_all_started(:prismatic_dd)

# Start Prismatic.Repo if not already started (needed for DB-dependent tests)
case Prismatic.Repo.start_link() do
  {:ok, _pid} -> :ok
  {:error, {:already_started, _pid}} -> :ok
  {:error, reason} -> IO.warn("Could not start Prismatic.Repo: #{inspect(reason)}")
end

# Configure Ecto Sandbox for concurrent test isolation
try do
  Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)
rescue
  _ -> IO.warn("Ecto Sandbox mode not set - Prismatic.Repo unavailable")
end
