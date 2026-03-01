ExUnit.start()

# Start the application for testing
Application.ensure_all_started(:prismatic_intelligence_fusion)

# Start a test PubSub if PrismaticWeb.PubSub is not available
# This enables tests that use PubSub without requiring the full web stack
unless Process.whereis(PrismaticWeb.PubSub) do
  {:ok, _} = Phoenix.PubSub.Supervisor.start_link(name: PrismaticWeb.PubSub, adapter: Phoenix.PubSub.PG2)
end

# Test configuration
ExUnit.configure(
  exclude: [:slow, :integration],
  timeout: 10_000,
  max_failures: 10
)

# Test support modules
Code.require_file("support/test_case.ex", __DIR__)
Code.require_file("support/session_factory.ex", __DIR__)
Code.require_file("support/pubsub_helpers.ex", __DIR__)