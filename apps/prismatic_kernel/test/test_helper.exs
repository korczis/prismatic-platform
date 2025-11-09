ExUnit.start()

# Ensure Phoenix.PubSub application is started
Application.ensure_all_started(:phoenix_pubsub)

# Start PubSub for kernel tests using Supervisor child spec
# Phoenix.PubSub 2.x creates internal Registry automatically
unless Process.whereis(PrismaticKernel.PubSub) do
  pubsub_spec = {Phoenix.PubSub, name: PrismaticKernel.PubSub}
  {:ok, _supervisor} = Supervisor.start_link([pubsub_spec], strategy: :one_for_one)
end
