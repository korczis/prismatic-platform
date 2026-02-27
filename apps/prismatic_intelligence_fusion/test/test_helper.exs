ExUnit.start()

# Start the application for testing
Application.ensure_all_started(:prismatic_intelligence_fusion)

# Test configuration
ExUnit.configure(
  exclude: [:slow, :integration],
  timeout: 10_000,
  max_failures: 10
)

# Test support modules
Code.require_file("support/test_case.exs", __DIR__)
Code.require_file("support/session_factory.exs", __DIR__)
Code.require_file("support/pubsub_helpers.exs", __DIR__)