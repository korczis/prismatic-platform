# Test script to verify mycelial heartbeat is functioning
require Logger

# Subscribe to heartbeat topic
Phoenix.PubSub.subscribe(Prismatic.PubSub, "prismatic:heartbeat")

Logger.info("Subscribed to prismatic:heartbeat topic, waiting for heartbeat...")

# Wait for first heartbeat (should arrive within 1 second)
receive do
  {:prismatic, "prismatic:heartbeat", payload} ->
    Logger.info("✅ HEARTBEAT RECEIVED!")
    Logger.info("Payload version: #{payload["v"]}")
    Logger.info("Timestamp: #{payload["t"]}")
    Logger.info("Data keys: #{inspect(Map.keys(payload["data"]))}")
    Logger.info("Inflight: #{payload["data"]["inflight"]}")
    Logger.info("OK: #{payload["data"]["ok"]}")
    Logger.info("Failed: #{payload["data"]["failed"]}")
    Logger.info("Timeout: #{payload["data"]["timeout"]}")
    Logger.info("Avg Latency: #{payload["data"]["avg_latency_ms"]}ms")

    Logger.info("\n✅ MYCELIAL INTEGRATION VERIFICATION: SUCCESS")
    Logger.info("Runtime.Coordinator is publishing heartbeats every 1000ms")
    Logger.info("Event spine is operational with versioned payloads (v=#{payload["v"]})")
after
  3_000 ->
    Logger.error("❌ TIMEOUT: No heartbeat received within 3 seconds")
    Logger.error("This indicates Runtime.Coordinator may not be functioning correctly")
end
