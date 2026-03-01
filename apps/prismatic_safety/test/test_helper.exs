# Start PubSub for tests that require broadcasting (if not already started)
# Ensure phoenix_pubsub application is running (needed with --no-start)
Application.ensure_all_started(:phoenix_pubsub)

case Phoenix.PubSub.Supervisor.start_link(name: Prismatic.PubSub) do
  {:ok, _} -> :ok
  {:error, {:already_started, _}} -> :ok
end

ExUnit.start()
