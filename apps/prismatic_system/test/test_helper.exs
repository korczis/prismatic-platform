# Ensure PubSub is available for tests that need it
{:ok, _} = Application.ensure_all_started(:phoenix_pubsub)

# Start PubSub if not already running
case Phoenix.PubSub.Supervisor.start_link(name: Prismatic.PubSub) do
  {:ok, _pid} -> :ok
  {:error, {:already_started, _pid}} -> :ok
end

ExUnit.start()
