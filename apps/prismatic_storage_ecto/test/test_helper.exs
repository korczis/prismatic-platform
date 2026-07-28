# 🚀 BUILD ACCELERATION: Optimized parallel test execution
ExUnit.start(
  # Enable maximum parallelism - utilize all CPU cores
  max_cases: System.schedulers_online() * 2,
  # Optimize for large test suites
  timeout: 60_000,
  # Better test reporting
  formatters: [ExUnit.CLIFormatter],
  # Capture logs for debugging
  capture_log: true
)

# Create the storage table once, non-transactionally, so it is visible to
# every sandboxed checkout (including concurrently spawned Task processes)
# rather than being rolled back with each test's own transaction.
Ecto.Adapters.SQL.Sandbox.checkout(TestRepo, sandbox: false)

Ecto.Adapters.SQL.query!(TestRepo, """
CREATE TABLE IF NOT EXISTS prismatic_storage (
  key VARCHAR(500) PRIMARY KEY,
  value TEXT NOT NULL,
  inserted_at TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW()
)
""", [])

Ecto.Adapters.SQL.Sandbox.checkin(TestRepo)
Ecto.Adapters.SQL.Sandbox.mode(TestRepo, :manual)
