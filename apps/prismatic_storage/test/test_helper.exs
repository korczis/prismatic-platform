# Start PubSub for failover tests (required for degraded mode notifications)
# Phoenix.PubSub 2.x uses supervised start
ExUnit.start()

# ARCHER SUPREME FIX: Conditional PubSub startup to prevent "already started" conflicts
# During umbrella tests, PubSub may already be running from another app
case Process.whereis(Prismatic.PubSub) do
  nil ->
    {:ok, _} =
      Supervisor.start_link(
        [{Phoenix.PubSub, [name: Prismatic.PubSub]}],
        strategy: :one_for_one,
        name: PrismaticStorage.Test.PubSubSupervisor
      )

    IO.puts("Started Prismatic.PubSub for prismatic_storage tests")

  _pid ->
    IO.puts("Prismatic.PubSub already running, skipping startup")
end
