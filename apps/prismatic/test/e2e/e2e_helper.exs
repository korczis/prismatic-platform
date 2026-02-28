# E2E Test Helper
# Loaded automatically for E2E tests

# Load E2E support modules
Code.require_file("test/e2e/support/e2e_case.ex", File.cwd!())
Code.require_file("test/e2e/support/mock_agent_server.ex", File.cwd!())
Code.require_file("test/e2e/support/investigation_factory.ex", File.cwd!())

IO.puts("✅ E2E test support modules loaded")
