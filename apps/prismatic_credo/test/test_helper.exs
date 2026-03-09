# Ensure Credo application is started (its services are needed for SourceFile.parse/2)
{:ok, _} = Application.ensure_all_started(:credo)

# Load test support modules
Code.require_file("support/credo_test_helper.ex", __DIR__)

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
