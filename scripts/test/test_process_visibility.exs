#!/usr/bin/env elixir

# Test script to check PubSub and Coordinator availability

IO.puts("=== Checking Process Visibility ===")
IO.puts("")

# Check if application is started
case Application.ensure_all_started(:prismatic) do
  {:ok, apps} ->
    IO.puts("✅ Started applications: #{inspect(apps)}")
  {:error, reason} ->
    IO.puts("❌ Failed to start application: #{inspect(reason)}")
end

IO.puts("")

# Check PubSub
case Process.whereis(Prismatic.PubSub) do
  nil ->
    IO.puts("❌ Prismatic.PubSub: NOT FOUND")
  pid ->
    IO.puts("✅ Prismatic.PubSub: #{inspect(pid)}")
    IO.puts("   Alive: #{Process.alive?(pid)}")

    # Try to get node name
    try do
      node_name = Phoenix.PubSub.node_name(Prismatic.PubSub)
      IO.puts("   Node name: #{inspect(node_name)}")
    rescue
      e ->
        IO.puts("   Error getting node name: #{inspect(e)}")
    end
end

IO.puts("")

# Check Coordinator
case Process.whereis(Prismatic.Runtime.Coordinator) do
  nil ->
    IO.puts("❌ Prismatic.Runtime.Coordinator: NOT FOUND")
  pid ->
    IO.puts("✅ Prismatic.Runtime.Coordinator: #{inspect(pid)}")
    IO.puts("   Alive: #{Process.alive?(pid)}")
end

IO.puts("")

# Try to subscribe to a test topic
IO.puts("=== Testing PubSub Subscription ===")
test_topic = "test:visibility:#{:rand.uniform(10000)}"

try do
  :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, test_topic)
  IO.puts("✅ Successfully subscribed to #{test_topic}")

  # Try to broadcast
  :ok = Phoenix.PubSub.broadcast(Prismatic.PubSub, test_topic, {:test, "message"})
  IO.puts("✅ Successfully broadcast to #{test_topic}")

  # Check if we received it
  receive do
    {:test, "message"} ->
      IO.puts("✅ Successfully received broadcast message")
  after
    1000 ->
      IO.puts("❌ Did not receive broadcast message")
  end

  :ok = Phoenix.PubSub.unsubscribe(Prismatic.PubSub, test_topic)
  IO.puts("✅ Successfully unsubscribed from #{test_topic}")
rescue
  e ->
    IO.puts("❌ PubSub operation failed: #{inspect(e)}")
    IO.puts("   #{Exception.format(:error, e, __STACKTRACE__)}")
end

IO.puts("")
IO.puts("=== Testing Coordinator Start ===")

# Try to start a new Coordinator
case GenServer.start_link(Prismatic.Runtime.Coordinator, [], name: :test_coordinator) do
  {:ok, pid} ->
    IO.puts("✅ Started test Coordinator: #{inspect(pid)}")
    GenServer.stop(pid)
  {:error, {:already_started, pid}} ->
    IO.puts("ℹ️  Coordinator already running: #{inspect(pid)}")
  {:error, reason} ->
    IO.puts("❌ Failed to start Coordinator: #{inspect(reason)}")
end
