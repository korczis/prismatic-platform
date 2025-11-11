ExUnit.start()

# Ensure required applications are started
Application.ensure_all_started(:phoenix_pubsub)

# Start PubSub for kernel tests
# Phoenix.PubSub.Supervisor creates a Registry with the same name as the PubSub
# This Registry is required for subscribe/broadcast operations to work
unless Process.whereis(PrismaticKernel.PubSub) do
  # Start PubSub directly - it will automatically start Phoenix.PubSub.Supervisor
  # which creates the required Registry
  {:ok, _pid} = Phoenix.PubSub.Supervisor.start_link(name: PrismaticKernel.PubSub)

  # Wait for both the PubSub supervisor and Registry to fully initialize
  # The Registry is created as a child of Phoenix.PubSub.Supervisor
  Process.sleep(150)

  # Verify both PubSub and Registry are running
  unless Process.whereis(PrismaticKernel.PubSub) do
    raise "Failed to start PrismaticKernel.PubSub Registry for tests"
  end

  # Verify we can access the Registry
  try do
    Registry.keys(PrismaticKernel.PubSub, self())
  rescue
    ArgumentError -> raise "PrismaticKernel.PubSub Registry not properly initialized"
  end
end
