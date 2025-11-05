# Start PubSub for failover tests (required for degraded mode notifications)
{:ok, _} =
  Phoenix.PubSub.start_link(
    name: Prismatic.PubSub,
    adapter: Phoenix.PubSub.PG2
  )

ExUnit.start()
