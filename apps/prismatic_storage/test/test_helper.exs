# Start PubSub for failover tests (required for degraded mode notifications)
# Phoenix.PubSub 2.x uses supervised start
ExUnit.start()

# Start PubSub under a temporary supervisor for the test run
Supervisor.start_link([{Phoenix.PubSub, [name: Prismatic.PubSub]}], strategy: :one_for_one)
