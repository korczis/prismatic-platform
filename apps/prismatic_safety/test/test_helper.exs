# Start PubSub for tests that require broadcasting (if not already started)
case Phoenix.PubSub.Supervisor.start_link(name: Prismatic.PubSub) do
  {:ok, _} -> :ok
  {:error, {:already_started, _}} -> :ok
end

ExUnit.start()
